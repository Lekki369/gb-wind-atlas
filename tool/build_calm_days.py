"""Keep the record behind the Calm days page up to date.

For every day in the UK since 2009, the file has the power that came from the wind,
from the sun and from everything together, and the weather behind it: the wind
speed at the wind farms, the type of weather, and what today's wind farms would
have made.

Power: the National Energy System Operator (NESO), historic generation mix.
Weather: ERA5, through Open-Meteo. It comes five or six days late, so the newest
days use ECMWF's IFS model until then.

Usage: python3 tool/build_calm_days.py [output.json] [--if-due]
It takes assets/calm_days.json, adds the days since then, and writes it to the
output or back to where it was. With --if-due, it does nothing when the output
already has the newest day. research/calm_days.py builds the whole record again.
"""

import argparse
import gzip
import json
import math
import time
import urllib.parse
import urllib.request
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from zoneinfo import ZoneInfo

HOUR = 3600
RECORD = Path(__file__).resolve().parent.parent / "assets/calm_days.json"
UK = ZoneInfo("Europe/London")
NESO = "https://api.neso.energy/api/3/action/datastore_search"
GENERATION_MIX = "f93d1835-75bc-43e5-84ad-12472b180a98"
OPEN_METEO = "https://archive-api.open-meteo.com/v1/archive"

# The most rows that NESO sends at once. It asks for no more than two requests a
# minute.
PAGE = 32000
NESO_PAUSE = 31
# It also corrects its newest days a little, so the last ones are read again.
CORRECTED = timedelta(35)
# It has all of a day about two hours after the day ends. This leaves an hour spare.
NESO_DELAY = timedelta(hours=3)
# Longer than ERA5 has ever needed.
ERA5_DELAY = timedelta(15)

# What the file has for each day. Power is the day's average in MW, and wind speed
# is in m/s. A value that is not known is null, or "-" for the type of weather.
NUMBERS = ("wind", "solar", "supply", "today", "speed")

# Where the Lamb weather types read the air pressure, from north to south.
PRESSURE_POINTS = [
    *((65, -10), (65, 0)),
    *((60, -20), (60, -10), (60, 0), (60, 10)),
    *((55, -20), (55, -10), (55, 0), (55, 10)),
    *((50, -20), (50, -10), (50, 0), (50, 10)),
    *((45, -10), (45, 0)),
]
COMPASS = ("N", "NE", "E", "SE", "S", "SW", "W", "NW")


def get(url, query):
    address = f"{url}?{urllib.parse.urlencode(query, safe=',')}"
    request = urllib.request.Request(address, headers={"Accept-Encoding": "gzip"})
    for wait in (35, 70, None):
        try:
            with urllib.request.urlopen(request, timeout=180) as response:
                body = response.read()
                if response.headers.get("Content-Encoding") == "gzip":
                    body = gzip.decompress(body)
            return json.loads(body)
        except OSError:
            if wait is None:
                raise
            time.sleep(wait)


# Days


def uk_hours(day):
    """When each hour of a UK day starts, in seconds since 1970.

    There are 24, but 23 and 25 on the days when the clocks change.
    """
    start, end = (
        int(datetime(d.year, d.month, d.day, tzinfo=UK).timestamp())
        for d in (day, day + timedelta(1))
    )
    return range(start, end, HOUR)


def days_from(first, last):
    return [first + timedelta(n) for n in range((last - first).days + 1)]


# Power


def half_hours(start):
    """{half hour: [wind, wind from small farms, solar, supply] in MW}

    NESO estimates the small farms, which feed local networks. Supply is
    everything together, imports included.
    """
    halves, offset = {}, 0
    while not halves or min(halves) > start:
        if offset:
            time.sleep(NESO_PAUSE)
        rows = get(
            NESO,
            {
                "resource_id": GENERATION_MIX,
                "fields": "_id,DATETIME,WIND,WIND_EMB,SOLAR,GENERATION",
                "sort": "DATETIME desc",
                "limit": min(PAGE, (int(time.time()) - start) // (HOUR // 2) + 1),
                "offset": offset,
            },
        )["result"]["records"]
        if not rows:
            break
        offset += len(rows)
        for row in rows:
            time_utc = datetime.fromisoformat(row["DATETIME"]).replace(tzinfo=timezone.utc)
            megawatts = [row[name] for name in ("WIND", "WIND_EMB", "SOLAR", "GENERATION")]
            if all(value not in (None, "") for value in megawatts):
                halves[int(time_utc.timestamp())] = [float(value) for value in megawatts]
    return halves


def daily_power(halves):
    """{day: {"wind", "solar" and "supply": MW}} for each complete day."""
    first, last = (
        datetime.fromtimestamp(half, UK).date() for half in (min(halves), max(halves))
    )
    result = {}
    for day in days_from(first, last):
        rows = [
            halves.get(half)
            for hour in uk_hours(day)
            for half in (hour, hour + HOUR // 2)
        ]
        if None not in rows:
            wind, small, solar, supply = (sum(column) / len(rows) for column in zip(*rows))
            result[day] = {"wind": wind + small, "solar": solar, "supply": supply}
    return result


# Weather


def hourly(model, field, places, first, last):
    """{hour: [value at each place]}, without the hours that are not in yet."""
    answer = get(
        OPEN_METEO,
        {
            "latitude": ",".join(str(place[0]) for place in places),
            "longitude": ",".join(str(place[1]) for place in places),
            "hourly": field,
            "models": model,
            "start_date": first.isoformat(),
            "end_date": last.isoformat(),
            "wind_speed_unit": "ms",
            "timeformat": "unixtime",
            "timezone": "GMT",
            # The default prefers land, which is wrong for wind farms at sea.
            "cell_selection": "nearest",
        },
    )
    if len(answer) != len(places):
        raise ValueError("Open-Meteo did not answer for every place")
    columns = [place["hourly"][field] for place in answer]
    return {
        hour: list(values)
        for hour, *values in zip(answer[0]["hourly"]["time"], *columns)
        if None not in values
    }


def weather_type(pressures):
    """The Lamb weather type at midday, for example "A", "SW" or "CNW".

    A is high pressure and C is low pressure over Britain. A direction is where
    the wind comes from, and U is light wind from no clear direction. The method
    is from Jenkinson and Collison (1977) and Jones and others (1993).
    """
    p = [None, *pressures]
    west = (p[12] + p[13]) / 2 - (p[4] + p[5]) / 2
    south = 1.74 * ((p[5] + 2 * p[9] + p[13]) / 4 - (p[4] + 2 * p[8] + p[12]) / 4)
    flow = math.hypot(west, south)
    middle = (p[8] + p[9]) / 2
    turning = (
        1.07 * ((p[15] + p[16]) / 2 - middle)
        - 0.95 * (middle - (p[1] + p[2]) / 2)
        + 1.52
        * (
            (p[6] + 2 * p[10] + p[14]) / 4
            - (p[5] + 2 * p[9] + p[13]) / 4
            - (p[4] + 2 * p[8] + p[12]) / 4
            + (p[3] + 2 * p[7] + p[11]) / 4
        )
    )
    if flow < 6 and abs(turning) < 6:
        return "U"
    centre = "C" if turning > 0 else "A"
    if abs(turning) > 2 * flow:
        return centre
    direction = COMPASS[round(math.degrees(math.atan2(-west, -south)) / 45) % 8]
    return direction if abs(turning) < flow else centre + direction


def curve(knots, values, speed):
    """What a power curve gives at a wind speed.

    It is straight between knots and flat after the last one.
    """
    for low, high, start, end in zip(knots, knots[1:], values, values[1:]):
        if speed < high:
            return start + (end - start) * (speed - low) / (high - low)
    return values[-1]


def describe_weather(model, day, winds, pressures):
    """{"today", "speed" and "weather"} for a day, or None if some is not in yet.

    "today" is what today's wind farms would have made, in MW. "speed" counts each
    wind farm by its capacity.
    """
    hours = uk_hours(day)
    midday = int(datetime(day.year, day.month, day.day, 12, tzinfo=timezone.utc).timestamp())
    if midday not in pressures or any(hour not in winds for hour in hours):
        return None
    made = blown = 0
    for hour in hours:
        for (_, _, kind, capacity), speed in zip(model["places"], winds[hour]):
            made += capacity * curve(model["knots"], model[kind], speed)
            blown += capacity * speed
    capacity = sum(place[3] for place in model["places"])
    return {
        "today": made / len(hours),
        "speed": blown / len(hours) / capacity,
        "weather": weather_type(pressures[midday]),
    }


# The file


def write_days(record, rows):
    """Put {day: {name: value}} into the record, which has a gap for each new day."""
    columns = record["days"]
    first = date.fromisoformat(record["first"])
    types = columns["weather"].split()
    for day, values in rows.items():
        index = (day - first).days
        for column in (*(columns[name] for name in NUMBERS), types):
            empty = "-" if column is types else None
            column.extend([empty] * (index + 1 - len(column)))
        for name, value in values.items():
            if name == "weather":
                types[index] = value
            else:
                columns[name][index] = round(value, 1) if name == "speed" else round(value)
    columns["weather"] = " ".join(types)


def update(record, today):
    """Add every complete day up to yesterday, and read the newest ones again."""
    model = record["model"]
    settled = date.fromisoformat(record["settled"])
    first = settled + timedelta(1)
    power = daily_power(half_hours(uk_hours(min(first, today - CORRECTED))[0]))
    write_days(record, power)
    made = [day for day in power if day >= first]
    if not made:
        raise ValueError(f"NESO has no complete day since {settled}")

    # In summer a day in the UK starts at 23:00 UTC on the day before.
    span = first - timedelta(1), min(max(made), today - timedelta(1))
    places = [place[:2] for place in model["places"]]
    final = [
        hourly("era5", "wind_speed_100m", places, *span),
        hourly("era5", "pressure_msl", PRESSURE_POINTS, *span),
    ]
    newest = max(span[0], span[1] - ERA5_DELAY), span[1]
    winds = hourly("ecmwf_ifs", "wind_speed_100m", places, *newest) | final[0]
    pressures = hourly("ecmwf_ifs", "pressure_msl", PRESSURE_POINTS, *newest) | final[1]
    write_days(
        record,
        {day: describe_weather(model, day, winds, pressures) or {} for day in made},
    )
    # The next run starts after the last day in a row that will not change again.
    while (day := settled + timedelta(1)) in made and describe_weather(model, day, *final):
        settled = day
    record["settled"] = settled.isoformat()


def newest_day(now):
    """The newest day that should be in the record."""
    return (now - NESO_DELAY).date() - timedelta(1)


def has_day(record, day):
    """Whether the record has a day's power and its weather."""
    columns = [*(record["days"][name] for name in NUMBERS), record["days"]["weather"].split()]
    index = (day - date.fromisoformat(record["first"])).days
    return all(index < len(column) and column[index] not in (None, "-") for column in columns)


def is_due(file, now):
    """Whether the file lacks the newest day, or cannot be read."""
    try:
        return not has_day(json.loads(file.read_text()), newest_day(now))
    except Exception:  # Whatever is wrong with the file, making it again fixes it.
        return True


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path, nargs="?", default=RECORD)
    parser.add_argument("--if-due", action="store_true")
    options = parser.parse_args()
    target, now = options.output, datetime.now(timezone.utc)
    if options.if_due and not is_due(target, now):
        print(target, "already has", newest_day(now))
        raise SystemExit

    record = json.loads(RECORD.read_text())
    update(record, now.date())
    target.write_text(json.dumps(record, separators=(",", ":")) + "\n")
    newest = {name: record["days"][name][-1] for name in NUMBERS}
    print(target, "has", len(record["days"]["wind"]), "days. The newest:", newest)
    print("Weather is final to", record["settled"])
