"""Every day since 2009, as it was and as it would be with today's wind farms.

Wind made far less of Britain's electricity in 2009 than it does now. Was that the
weather, or were there too few wind farms? This gives today's wind farms the
weather of every day since then, so that the years can be compared.

It learns two power curves, one for the sea and one for the land, in the same way
as wind_forecast.py. The wind comes from ERA5, a record of past weather that uses
one method for every year. What the curves have to match is everything that the
wind could have made: output, NESO's estimate for small wind farms, and the power
that the grid told farms to turn down. An hour with little wind counts for more in
the fit, because those hours decide whether a day is calm. That was added after the
first test below: with every hour counted the same, the curves gave calm days about
150 MW too much.

A day is calm when wind makes less than 12% of the electricity supplied. For
today's wind farms, that means 12% of what Britain uses now in the same month, so
only the weather differs between years.

How it is tested: each week of 2026 is estimated by a model that had seen nothing
from that week or from the two days before it.

Usage: python3 research/calm_days.py
Writes assets/calm_days.json. The first run downloads for about 20 minutes, because
both sources limit how much they give in a minute. It keeps its files in the
temporary folder, so the next run takes about two minutes.
"""

import json
import statistics
import sys
import time
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tool"))
import build_calm_days as record_of  # noqa: E402
import wind_forecast as forecast  # noqa: E402
from build_calm_days import PRESSURE_POINTS, days_from, uk_hours  # noqa: E402
from wind_forecast import ASSETS, DAY, HOUR, KEPT, SIZE, START, moment, monday  # noqa: E402

FIRST = date(2009, 1, 1)
CALM = 0.12


def kept(name, make):
    """What `make` returns. It is kept for the next run."""
    path = KEPT / f"calm-{name}.json"
    if not path.exists():
        KEPT.mkdir(exist_ok=True)
        path.write_text(json.dumps(make(), separators=(",", ":")))
    return json.loads(path.read_text())


def load_halves(newest):
    """NESO's record of every half hour since 2009."""
    name = f"power-{newest}"
    rows = kept(name, lambda: list(record_of.half_hours(uk_hours(FIRST)[0]).items()))
    return dict(rows)


def load_weather(year, cells, newest):
    """({hour: wind speed at each cell}, {hour: pressure at each point})"""
    span = date(year, 1, 1), min(date(year, 12, 31), newest)
    return tuple(
        dict(kept(f"{field}-{span[1]}", lambda: list(record_of.hourly("era5", field, places, *span).items())))
        for field, places in (("wind_speed_100m", cells), ("pressure_msl", PRESSURE_POINTS))
    )


def cell_of(farm):
    """The middle of the ERA5 square that a wind farm is in."""
    return tuple(round(farm[name] * 4) / 4 for name in ("latitude", "longitude"))


def test(climbed, could, halves, sums):
    """Estimate 2026 week by week, each with a model that had not seen it."""
    estimates = {}
    for week in range(monday(moment("2026-01-05")), max(could), 7 * DAY):
        model = forecast.fit(sums, week - 2 * DAY)
        for hour in range(week, week + 7 * DAY, HOUR):
            if hour in could:
                estimates[hour] = forecast.predict(model, climbed[hour])
    errors, calls = [], Counter()
    last = datetime.fromtimestamp(max(could), timezone.utc).date()
    for day in days_from(date(2026, 1, 5), last):
        hours = uk_hours(day)
        if any(hour not in estimates for hour in hours):
            continue
        estimate, true = (
            statistics.mean(values[hour] for hour in hours) for values in (estimates, could)
        )
        errors.append(estimate - true)
        supply = statistics.mean(
            halves[half][3] for hour in hours for half in (hour, hour + HOUR // 2)
        )
        calls[true / supply < CALM, estimate / supply < CALM] += 1
    result = {
        "days": len(errors),
        "error": round(statistics.mean(map(abs, errors))),
        "average": round(statistics.mean(could[hour] for hour in estimates)),
        "calm": calls[True, True] + calls[True, False],
        "found": calls[True, True],
        "falseAlarms": calls[False, True],
    }
    print(f"\nTest on 2026: {result}, bias {statistics.mean(errors):+.0f} MW")
    return result


def describe_year(arguments):
    model, year, cells, newest = arguments
    winds, pressures = load_weather(year, cells, newest)
    column = [cells.index(tuple(place[:2])) for place in model["places"]]
    at_places = {hour: [speeds[i] for i in column] for hour, speeds in winds.items()}
    days = days_from(date(year, 1, 1), min(date(year, 12, 31), newest))
    return {
        day: described
        for day in days
        if (described := record_of.describe_weather(model, day, at_places, pressures))
    }


if __name__ == "__main__":
    today = datetime.now(timezone.utc).date()
    # ERA5 is about six days behind.
    newest = date.fromisoformat(sys.argv[1]) if len(sys.argv) > 1 else today - timedelta(6)
    farms = json.loads((ASSETS / "wind_farms.json").read_text())["farms"]
    cells = sorted({cell_of(farm) for farm in farms})
    halves = load_halves(newest)

    # What the wind could have made in each hour, from the half hours around it.
    end = moment((newest + timedelta(1)).isoformat())
    turned_down = forecast.load_turned_down(end, forecast.wind_units())
    climbed, could = {}, {}
    for year in range(2025, newest.year + 1):
        winds, _ = load_weather(year, cells, newest)
        for hour, speeds in winds.items():
            around = hour - HOUR // 2, hour
            if hour >= START and all(half in halves for half in around):
                speed = dict(zip(cells, speeds))
                climbed[hour] = forecast.climb([speed[cell_of(farm)] for farm in farms], farms)
                could[hour] = statistics.mean(
                    halves[half][0] + halves[half][1] + turned_down.get(half, 0) for half in around
                )
    weight = {hour: 10_000 / (megawatts + 1000) for hour, megawatts in could.items()}
    sums = forecast.daily_sums(
        {hour: [weight[hour] * part for part in climbed[hour]] for hour in could},
        {hour: weight[hour] * megawatts for hour, megawatts in could.items()},
    )
    tested = test(climbed, could, halves, sums)

    # Farms that are still being built count by the share of them that is running.
    curves, share = forecast.fit(sums, max(could) + 1)
    running = Counter()
    for farm in farms:
        kind = "sea" if farm["offshore"] else "land"
        running[*cell_of(farm), kind] += farm["capacity"] * (1 if farm["opened"] else share)
    power = record_of.daily_power(halves)
    year_ago = max(power) - timedelta(364)
    model = {
        "made": newest.strftime("%Y-%m"),
        "knots": forecast.KNOTS,
        "sea": forecast.at_knots(curves[:SIZE]),
        "land": forecast.at_knots(curves[SIZE:]),
        "places": [[*place, round(megawatts)] for place, megawatts in sorted(running.items())],
        # What Britain uses now in each month, from January, in MW.
        "supply": [
            round(
                statistics.mean(
                    values["supply"]
                    for day, values in power.items()
                    if day >= year_ago and day.month == month
                )
            )
            for month in range(1, 13)
        ],
        "test": tested,
    }

    record = {
        "first": FIRST.isoformat(),
        "settled": newest.isoformat(),
        "model": model,
        "days": {**{name: [] for name in record_of.NUMBERS}, "weather": ""},
    }
    record_of.write_days(record, power)
    years = range(FIRST.year, newest.year + 1)
    with ProcessPoolExecutor(4) as pool:
        for rows in pool.map(describe_year, [(model, year, cells, newest) for year in years]):
            record_of.write_days(record, rows)
    # The days since then come from the tool that adds one every day.
    record_of.update(record, today)
    (ASSETS / "calm_days.json").write_text(json.dumps(record, separators=(",", ":")) + "\n")

    columns = record["days"]
    print("\nCalm days in each year: as it was, and with today's wind farms")
    for year in years:
        was = now = 0
        for index, day in enumerate(days_from(FIRST, FIRST + timedelta(len(columns["wind"]) - 1))):
            if day.year == year:
                wind, supply, made = (columns[n][index] for n in ("wind", "supply", "today"))
                was += wind is not None and wind / supply < CALM
                now += made is not None and made / model["supply"][day.month - 1] < CALM
        print(f"  {year}  {was:3}  {now:3}")
    print("Took", round(time.process_time()), "s of computing here")
