"""How British wind differs in El Niño winters and in strong NAO months.

Wind: NASA POWER monthly 50 m wind speed at eight points, 1981 to 2025.
Indices: NOAA CPC monthly NAO and Relative Oceanic Niño Index (RONI).
A strong El Niño winter has a November to January RONI of at least 1.5.

Usage: python3 research/el_nino_uk_wind.py
"""

import calendar
import json
import statistics
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "tool"))
from build_climate import SEASONS, SOURCES, download  # noqa: E402

FIRST, LAST = 1981, 2025
POINTS = {
    "Hornsea": (53.9, 1.8),
    "Dogger Bank": (54.8, 1.9),
    "East Anglia": (52.2, 2.4),
    "Irish Sea": (54.0, -3.6),
    "Moray Firth": (58.1, -2.8),
    "Firth of Forth": (56.5, -1.8),
    "Southern Uplands": (55.4, -3.7),
    "Highlands": (57.4, -4.4),
}


def wind_at(point):
    latitude, longitude = point
    url = (
        "https://power.larc.nasa.gov/api/temporal/monthly/point?parameters=WS50M"
        f"&community=RE&longitude={longitude}&latitude={latitude}"
        f"&start={FIRST}&end={LAST}&format=JSON"
    )
    return json.loads(download(url))["properties"]["parameter"]["WS50M"]


def anomalies():
    """Percent difference from each calendar month's mean, averaged over points."""
    with ThreadPoolExecutor(4) as pool:
        series = list(pool.map(wind_at, POINTS.values()))
    wind = {}
    for year in range(FIRST, LAST + 1):
        for month in range(1, 13):
            values = [s.get(f"{year}{month:02d}", -999) for s in series]
            if min(values) > 0:
                wind[year, month] = statistics.mean(values)
    normal = {
        m: statistics.mean(v for (_, month), v in wind.items() if month == m)
        for m in range(1, 13)
    }
    return {key: 100 * (v / normal[key[1]] - 1) for key, v in wind.items()}


def nao():
    rows = (line.split() for line in download(SOURCES["nao_monthly"]).splitlines())
    return {(int(r[0]), int(r[1])): float(r[2]) for r in rows if len(r) == 3}


def strong_winters():
    rows = (line.split() for line in download(SOURCES["relative"]).splitlines())
    return [
        int(r[1]) for r in rows if len(r) == 3 and r[0] == SEASONS[11] and float(r[2]) >= 1.5
    ]


def seasonal(wind, year, months):
    values = [wind.get((year if m >= 11 else year + 1, m)) for m in months]
    return None if None in values else statistics.mean(values)


def row(key, label, unit, cases):
    return {
        "id": key,
        "label": label,
        "unit": unit,
        "mean": round(statistics.mean(value for _, value in cases), 1),
        "cases": [[name, round(value, 1)] for name, value in cases],
    }


def winter_cases(wind, winters, months):
    return [
        (f"{year}/{(year + 1) % 100:02d}", value)
        for year in winters
        if (value := seasonal(wind, year, months)) is not None
    ]


def month_cases(wind, keys):
    return [(f"{calendar.month_abbr[month]} {year}", wind[year, month]) for year, month in keys]


if __name__ == "__main__":
    wind, index, winters = anomalies(), nao(), strong_winters()
    cold = [k for k in wind if k in index and k[1] in (11, 12, 1, 2, 3)]
    early = winter_cases(wind, winters, (11, 12))
    late = winter_cases(wind, winters, (1, 2, 3))
    result = {
        "period": f"{FIRST} to {LAST}",
        "naoCorrelation": round(
            statistics.correlation([wind[k] for k in cold], [index[k] for k in cold]), 2
        ),
        "rows": [
            row("nao-positive", "NAO above +1", "months", month_cases(wind, [k for k in cold if index[k] > 1])),
            row("nao-negative", "NAO below −1", "months", month_cases(wind, [k for k in cold if index[k] < -1])),
            row("el-nino-early", "Strong El Niño, Nov to Dec", "winters", early),
            row("el-nino-late", "Strong El Niño, Jan to Mar", "winters", late),
        ],
    }
    Path("assets/uk_wind.json").write_text(
        json.dumps(result, ensure_ascii=False, separators=(",", ":")) + "\n"
    )
    print("NAO correlation", result["naoCorrelation"])
    for r in result["rows"]:
        print(r["label"], r["mean"], len(r["cases"]))
