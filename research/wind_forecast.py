"""A wind power forecast for Great Britain, scored against the official one.

A weather model says, a day ahead, how hard the wind will blow at each wind farm
on the map. Two power curves, one for the sea and one for the land, turn that
into megawatts. Both curves are learned from what the farms really did.

What it forecasts is output plus the power that the grid told farms to turn
down. The official forecast is for the same thing.

How it is tested:
- Both forecasts for an hour use what was known 17 to 26 hours before it.
- Each week is forecast by a model that had seen nothing from that week or from
  the two days before it.
- The settings below were chosen on January to August 2026. The test starts on
  1 September 2026.
- One change came after the first test. That version was off by 1,013 MW on
  average, because it gave the new farms one share for the whole past while they
  were starting up fast. Working out their share from the last 30 days, every
  week, brought that to 755 MW. The test months showed the fault, so they flatter
  the result a little. The past week in the app is the stricter test.

Data: Elexon (output, turned-down power, official forecast) and Open-Meteo
(ECMWF weather forecasts). Both are free and need no key.

Usage: python3 research/wind_forecast.py
Writes assets/wind_model.json. The first run downloads for about five minutes
and keeps its files in the temporary folder, so the next run is quick.
"""

import gzip
import json
import math
import random
import statistics
import tempfile
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path

HOUR, DAY = 3600, 86400
ASSETS = Path(__file__).resolve().parent.parent / "assets"
KEPT = Path(tempfile.gettempdir()) / "wind-forecast"
ELEXON = "https://data.elexon.co.uk/bmrs/api/v1"
OPEN_METEO = "https://previous-runs-api.open-meteo.com/v1/forecast"

# The curves are straight between these wind speeds, in m/s. Turbines shut down
# in storms, so the last stretch is the only one in which a curve can fall.
KNOTS = [0, 3, 6, 9, 12, 15, 20, 25]
*RISING, STORM = zip(KNOTS, KNOTS[1:])
SIZE = len(RISING) + 1  # Numbers that describe one curve.
# Forecasts often have a front arriving an hour or two early or late, so each
# hour uses the average of this many hours on each side.
NEARBY = 2
HALF_LIFE = 130 * DAY  # An hour this old counts half as much in the fit.
SHARE_PERIOD = 30 * DAY  # How often the share of the new farms can change.


def moment(text):
    """Seconds since 1970 for an ISO date or time in UTC."""
    parsed = datetime.fromisoformat(text)
    return int(parsed.replace(tzinfo=parsed.tzinfo or timezone.utc).timestamp())


def date(seconds):
    return datetime.fromtimestamp(seconds, timezone.utc).strftime("%Y-%m-%d")


START = moment("2025-10-01")  # Open-Meteo has no day-ahead wind before this.
TEST = moment("2026-09-01")
# Open-Meteo's copy of these weeks has gaps, and winds that differ from the
# weather model's own runs.
FAULTY = range(moment("2026-03-26"), moment("2026-05-07"))


# Downloads


def fetch(name, url, pick, pause=0):
    """What `pick` takes from a JSON answer. It is kept for the next run."""
    kept = KEPT / f"{name}.json"
    if kept.exists():
        return json.loads(kept.read_text())
    request = urllib.request.Request(url, headers={"Accept-Encoding": "gzip"})
    for wait in (5, 20, 60, None):
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                body = response.read()
                if response.headers.get("Content-Encoding") == "gzip":
                    body = gzip.decompress(body)
            break
        except OSError:
            if wait is None:
                raise
            time.sleep(wait)
    picked = pick(json.loads(body))
    KEPT.mkdir(exist_ok=True)
    kept.write_text(json.dumps(picked, separators=(",", ":")))
    time.sleep(pause)
    return picked


def periods(end, days):
    return [(t, min(t + days * DAY, end)) for t in range(START, end, days * DAY)]


def load_output(end):
    """{half hour: MW of wind generated}"""

    def one(period):
        first, last = date(period[0]), date(period[1] - DAY)
        return fetch(
            f"output-{first}-{last}",
            f"{ELEXON}/datasets/FUELHH/stream?fuelType=WIND"
            f"&settlementDateFrom={first}&settlementDateTo={last}",
            lambda rows: [[r["startTime"], r["generation"]] for r in rows],
        )

    with ThreadPoolExecutor(4) as pool:
        return {moment(t): mw for rows in pool.map(one, periods(end, 14)) for t, mw in rows}


def load_official(end):
    """{hour: [(when it was published, MW)]}"""

    def one(period):
        first, last = date(period[0]), date(period[1])
        return fetch(
            f"official-{first}-{last}",
            f"{ELEXON}/datasets/WINDFOR/stream"
            f"?publishDateTimeFrom={first}T00:00Z&publishDateTimeTo={last}T00:00Z",
            lambda rows: [[r["startTime"], r["publishTime"], r["generation"]] for r in rows],
        )

    official = {}
    with ThreadPoolExecutor(4) as pool:
        for rows in pool.map(one, periods(end, 14)):
            for hour, published, mw in rows:
                official.setdefault(moment(hour), []).append((moment(published), mw))
    return official


def wind_units():
    """Elexon's codes for every wind farm that reports to it."""
    return fetch(
        f"units-{date(time.time())}",
        f"{ELEXON}/reference/bmunits/all",
        lambda rows: sorted(
            r["elexonBmUnit"] for r in rows if r["fuelType"] == "WIND" and r["elexonBmUnit"]
        ),
    )


def load_turned_down(end, units):
    """{half hour: MW that the grid told wind farms not to generate}"""
    query = "&".join(f"bmUnit={unit}" for unit in units)

    def total(answer):
        megawatts = {}
        for row in answer["data"]:
            # Volumes are in MWh over half an hour, and below zero.
            change = -2 * (row["totalVolumeAccepted"] or 0)
            megawatts[row["startTime"]] = megawatts.get(row["startTime"], 0) + change
        return [[start, round(mw, 1)] for start, mw in megawatts.items()]

    def one(day):
        url = f"{ELEXON}/balancing/settlement/acceptance/volumes/all/bid/{date(day)}"
        return fetch(f"turned-down-{date(day)}", f"{url}?format=json&{query}", total)

    with ThreadPoolExecutor(8) as pool:
        days = pool.map(one, range(START, end, DAY))
        return {moment(t): mw for rows in days for t, mw in rows}


def load_wind(end, farms):
    """{hour: [m/s at each farm]}, 100 m up, forecast 24 to 29 hours ahead."""
    field = "wind_speed_100m_previous_day1"
    places = "&".join(
        f"{name}={','.join(str(farm[name]) for farm in farms)}"
        for name in ("latitude", "longitude")
    )
    wind = {}
    for first, last in periods(end, 14):
        times, *speeds = fetch(
            f"wind-{date(first)}-{date(last)}",
            f"{OPEN_METEO}?models=ecmwf_ifs&hourly={field}&wind_speed_unit=ms"
            f"&cell_selection=nearest&start_date={date(first)}"
            f"&end_date={date(last - DAY)}&{places}",
            lambda rows: [rows[0]["hourly"]["time"], *(r["hourly"][field] for r in rows)],
            pause=6,  # Each farm counts as a call, and 600 a minute are free.
        )
        for hour, *at_farms in zip(times, *speeds):
            if None not in at_farms:
                wind[moment(hour)] = at_farms
    return wind


# The model
#
# Seven numbers describe a curve: how much it rises in each of the six stretches
# up to 20 m/s, and its output at 25 m/s. The wind at a farm has climbed all of
# the lower stretches and part of the one it is in. So the forecast is a sum of
# (capacity that has climbed a stretch) x (its rise), which is linear, and least
# squares can find the numbers. None can be below zero.


def climb(speeds, farms):
    """Capacity that goes with each number: sea, land, new sea, new land."""
    capacity = [0.0] * (4 * SIZE)
    for speed, farm in zip(speeds, farms):
        group = (0 if farm["offshore"] else 1) + (0 if farm["opened"] else 2)
        storm = farm["capacity"] * part_of(STORM, speed)
        for i, stretch in enumerate(RISING):
            capacity[group * SIZE + i] += (farm["capacity"] - storm) * part_of(stretch, speed)
        capacity[group * SIZE + SIZE - 1] += storm
    return capacity


def part_of(stretch, speed):
    """How far through a stretch the wind speed is, from 0 to 1."""
    low, high = stretch
    return min(1, max(0, (speed - low) / (high - low)))


def smooth(climbed):
    """Average each hour with the hours around it."""
    result = {}
    for t in climbed:
        near = [climbed.get(t + step * HOUR) for step in range(-NEARBY, NEARBY + 1)]
        near = [values for values in near if values]
        result[t] = [sum(column) / len(near) for column in zip(*near)]
    return result


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def daily_sums(climbed, could):
    """The sums that least squares needs, for each day."""
    sums = {}
    for t, mw in could.items():
        x = climbed[t]
        if t // DAY not in sums:
            sums[t // DAY] = [[0.0] * len(x) for _ in x], [0.0] * len(x)
        products, targets = sums[t // DAY]
        for i, value in enumerate(x):
            if value:
                targets[i] += value * mw
                products[i] = [p + value * other for p, other in zip(products[i], x)]
    return sums


def fit(sums, end):
    """Both curves, and the share of the new farms that is running.

    The share gets one value for every 30 days, counted back from `end`. The
    curves depend on the shares and the shares on the curves, so this works out
    each in turn until they settle. Returns the newest share.
    """
    size = 2 * SIZE  # Finished farms come first in the sums, then new ones.
    finished, new = range(size), range(size, 2 * size)
    blocks = {}
    for day, (products, targets) in sums.items():
        age = end - day * DAY
        if age <= 0:
            continue
        weight = 0.5 ** (age / HALF_LIFE)
        name = (age - 1) // SHARE_PERIOD
        if name not in blocks:
            blocks[name] = [[0.0] * 2 * size for _ in range(2 * size)], [0.0] * 2 * size
        p, t = blocks[name]
        for i in range(2 * size):
            t[i] += weight * targets[i]
            p[i] = [total + weight * value for total, value in zip(p[i], products[i])]

    shares = dict.fromkeys(sorted(blocks), 0.0)
    while True:
        products = [[0.0] * size for _ in finished]
        targets = [0.0] * size
        for name, share in shares.items():
            p, t = blocks[name]
            for i in finished:
                targets[i] += t[i] + share * t[size + i]
                for j in finished:
                    # (finished + share x new) squared, term by term.
                    products[i][j] += (
                        p[i][j]
                        + share * (p[i][size + j] + p[size + i][j])
                        + share * share * p[size + i][size + j]
                    )
        curves = never_negative(products, targets)
        before = dict(shares)
        for name, (p, t) in blocks.items():
            missing = dot(curves, [t[i] - dot(p[i][:size], curves) for i in new])
            if_all_ran = dot(curves, [dot(p[i][size:], curves) for i in new])
            shares[name] = min(1, max(0, missing / if_all_ran)) if if_all_ran else 0
        if max(abs(shares[name] - before[name]) for name in shares) < 1e-4:
            return curves, shares[min(shares)]


def never_negative(products, targets):
    """Least squares in which no answer is below zero (Lawson and Hanson, 1974).

    Answers start at zero. Each round frees the one that would help most, then
    puts back any that this pushes below zero.
    """
    size = len(targets)
    answers, free = [0.0] * size, []
    too_small = 0
    while True:
        gains = [
            0 if i in free or not products[i][i]
            else (targets[i] - dot(products[i], answers)) / math.sqrt(products[i][i])
            for i in range(size)
        ]
        too_small = too_small or 1e-9 * max(gains)
        if max(gains) <= too_small:
            return answers
        free.append(gains.index(max(gains)))
        while True:
            trial = solve(
                [[products[i][j] for j in free] for i in free],
                [targets[i] for i in free],
            )
            if min(trial) > 0:
                break
            step = min(answers[i] / (answers[i] - v) for i, v in zip(free, trial) if v <= 0)
            for i, value in zip(free, trial):
                answers[i] += step * (value - answers[i])
            free = [i for i in free if answers[i] > 1e-12]
        answers = [0.0] * size
        for i, value in zip(free, trial):
            answers[i] = value


def solve(rows, targets):
    """Simultaneous equations by Gaussian elimination."""
    rows = [[*row, target] for row, target in zip(rows, targets)]
    size = len(rows)
    for i in range(size):
        pivot = max(range(i, size), key=lambda r: abs(rows[r][i]))
        rows[i], rows[pivot] = rows[pivot], rows[i]
        for r in range(i + 1, size):
            factor = rows[r][i] / rows[i][i]
            rows[r] = [a - factor * b for a, b in zip(rows[r], rows[i])]
    answers = [0.0] * size
    for i in reversed(range(size)):
        answers[i] = (rows[i][size] - dot(rows[i][i + 1 : size], answers[i + 1 :])) / rows[i][i]
    return answers


def predict(model, climbed):
    curves, share = model
    return dot(curves, climbed[: 2 * SIZE]) + share * dot(curves, climbed[2 * SIZE :])


def at_knots(numbers):
    """One curve's output at each knot, as a share of capacity."""
    *rises, storm = numbers
    values = [0.0]
    for rise in rises:
        values.append(values[-1] + rise)
    return [round(value, 4) for value in (*values, storm)]


# The test


def newest_known(published, hour):
    """The official forecast that was out when our weather forecast was.

    Our wind comes from the weather model run that started 24 to 29 hours before
    the hour. A run is out within 7 hours of its start.
    """
    run = hour // (6 * HOUR) * (6 * HOUR) - DAY
    known = [issue for issue in published if issue[0] <= run + 7 * HOUR]
    return max(known)[1] if known else None


def monday(t):
    return (t // DAY - (t // DAY + 3) % 7) * DAY


def score(errors):
    return {
        "error": round(statistics.mean(map(abs, errors))),
        "bias": round(statistics.mean(errors)),
    }


def chance_range(gaps):
    """Where the average of `gaps` {hour: MW} would fall 95% of the time.

    Errors last for hours, so this redraws whole stretches of three days.
    """
    stretches = {}
    for t, gap in gaps.items():
        stretches.setdefault(t // (3 * DAY), []).append(gap)
    stretches = [(sum(values), len(values)) for values in stretches.values()]
    draw = random.Random(1)
    means = []
    for _ in range(4000):
        drawn = draw.choices(stretches, k=len(stretches))
        means.append(sum(total for total, _ in drawn) / sum(count for _, count in drawn))
    means.sort()
    return [round(means[100]), round(means[-101])]


def compare(name, hours, ours, official, could):
    """Both forecasts, and "the same as yesterday", over the same hours."""
    hours = [t for t in hours if t in ours and t - DAY in could]
    result = {
        "from": date(min(hours)),
        "to": date(max(hours)),
        "hours": len(hours),
        "average": round(statistics.mean(could[t] for t in hours)),
        "official": score([official[t] - could[t] for t in hours]),
        "ours": score([ours[t] - could[t] for t in hours]),
        "yesterday": score([could[t - DAY] - could[t] for t in hours]),
        "oursMinusOfficial": chance_range(
            {t: abs(ours[t] - could[t]) - abs(official[t] - could[t]) for t in hours}
        ),
    }
    print(f"\n{name}: {result['from']} to {result['to']}, {len(hours)} hours")
    print(f"  could generate {result['average']:,} MW on average")
    for key in ("official", "ours", "yesterday"):
        print(f"  {key:10} average error {result[key]['error']:6,}  bias {result[key]['bias']:+6,}")
    print("  our error minus the official one, 95% range:", result["oursMinusOfficial"])
    return result


if __name__ == "__main__":
    today = int(time.time()) // DAY * DAY
    farms = json.loads((ASSETS / "wind_farms.json").read_text())["farms"]
    units = wind_units()
    output, published = load_output(today), load_official(today)
    turned_down = load_turned_down(today, units)
    climbed = smooth({t: climb(speeds, farms) for t, speeds in load_wind(today, farms).items()})

    could, official = {}, {}
    for t in climbed:
        halves = (t - HOUR // 2, t)
        known = newest_known(published.get(t, []), t)
        if t in FAULTY or known is None or any(half not in output for half in halves):
            continue
        could[t] = statistics.mean(output[h] + turned_down.get(h, 0) for h in halves)
        official[t] = known

    sums = daily_sums(climbed, could)
    first = monday(moment("2026-01-01"))
    # A week can be forecast once the days up to two before it are over.
    models = {
        week: fit(sums, week - 2 * DAY) for week in range(first, today + 2 * DAY + 1, 7 * DAY)
    }
    ours = {t: predict(models[monday(t)], climbed[t]) for t in could if t >= first}

    settings = [t for t in could if moment("2026-01-01") <= t < TEST]
    compare("Months used to choose the settings", settings, ours, official, could)
    test = compare("Test", [t for t in could if t >= TEST], ours, official, could)
    result = {
        "knots": KNOTS,
        "nearby": NEARBY,
        "new": [farm["id"] for farm in farms if not farm["opened"]],
        # Enough weeks for the app to show the past seven days.
        "models": [
            {
                "from": date(week),
                "share": round(share, 4),
                "sea": at_knots(curves[:SIZE]),
                "land": at_knots(curves[SIZE:]),
            }
            for week, (curves, share) in list(models.items())[-3:]
        ],
        "test": test,
        "units": units,
    }
    (ASSETS / "wind_model.json").write_text(json.dumps(result, separators=(",", ":")) + "\n")
    print("\nThe newest model:", json.dumps(result["models"][-1]))
