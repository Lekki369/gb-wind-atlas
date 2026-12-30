"""Turn NOAA's El Niño and NAO text files into one JSON file for the app.

NOAA's server does not allow browser calls, so a scheduled job runs this.
Usage: python3 tool/build_climate.py [output.json] [--if-due]
With --if-due, it does nothing when the output is less than six hours old.
"""

import argparse
import json
import re
import urllib.request
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

CPC = "https://www.cpc.ncep.noaa.gov"
SOURCES = {
    "weekly": f"{CPC}/data/indices/wksst9120.for",
    "traditional": f"{CPC}/data/indices/oni.ascii.txt",
    "relative": f"{CPC}/data/indices/RONI.ascii.txt",
    "nao_monthly": f"{CPC}/products/precip/CWlink/pna/norm.nao.monthly.b5001.current.ascii",
    "nao_daily": "https://ftp.cpc.ncep.noaa.gov/cwlinks/norm.daily.nao.cdas.z500.19500101_current.csv",
}
# NOAA changes each file once a day at most, at different times.
FRESH_FOR = timedelta(hours=6)
SEASONS = "DJF JFM FMA MAM AMJ MJJ JJA JAS ASO SON OND NDJ".split()
EVENTS = (1982, 1997, 2015, 2026)
EVENT_LENGTH = 17  # DJF of the first year to AMJ of the next


def download(url):
    with urllib.request.urlopen(url, timeout=40) as response:
        return response.read().decode("utf-8", errors="replace")


def check(value, limit, label):
    if abs(value) > limit:
        raise ValueError(f"Implausible {label}: {value}")
    return value


def weekly(text, keep=60):
    rows = []
    for line in text.splitlines():
        match = re.match(r"\s*(\d{2}[A-Z]{3}\d{4})(.*)", line)
        if not match:
            continue
        # Negative anomalies touch the previous column, as in "20.3-0.5".
        numbers = [float(n) for n in re.findall(r"-?\d+\.\d", match.group(2))]
        if len(numbers) != 8:
            raise ValueError(f"Unexpected weekly row: {line!r}")
        day = datetime.strptime(match.group(1).title(), "%d%b%Y").date()
        rows.append([day.isoformat(), check(numbers[5], 8, "Niño 3.4 anomaly")])
    return rows[-keep:]


def seasonal(text):
    values = {}
    for line in text.splitlines():
        parts = line.split()
        if len(parts) >= 3 and parts[0] in SEASONS:
            values[int(parts[1]), SEASONS.index(parts[0])] = check(
                float(parts[-1]), 8, "seasonal anomaly"
            )
    if len(values) < 900:
        raise ValueError(f"Only {len(values)} seasons")
    events = {}
    for year in EVENTS:
        steps = ((year + i // 12, i % 12) for i in range(EVENT_LENGTH))
        events[str(year)] = [values[step] for step in steps if step in values]
    return events


def nao_monthly(text, keep=24):
    rows = []
    for line in text.splitlines():
        parts = line.split()
        if len(parts) == 3:
            year, month, value = int(parts[0]), int(parts[1]), float(parts[2])
            rows.append([f"{year}-{month:02d}", round(check(value, 6, "NAO"), 2)])
    return rows[-keep:]


def nao_daily(text, keep=45):
    rows = []
    for line in text.splitlines():
        parts = line.split(",")
        if len(parts) != 4 or not parts[0].strip().isdigit() or not parts[3].strip():
            continue
        day = date(*(int(part) for part in parts[:3]))
        rows.append([day.isoformat(), round(check(float(parts[3]), 8, "NAO"), 2)])
    return rows[-keep:]


def build(today):
    text = {name: download(url) for name, url in SOURCES.items()}
    data = {
        "version": 1,
        "generated": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "weekly": weekly(text["weekly"]),
        "seasons": {k: seasonal(text[k]) for k in ("relative", "traditional")},
        "nao": {
            "monthly": nao_monthly(text["nao_monthly"]),
            "daily": nao_daily(text["nao_daily"]),
        },
    }
    for label, rows, limit in (
        ("weekly sea temperature", data["weekly"], 21),
        ("daily NAO", data["nao"]["daily"], 14),
    ):
        age = (today - date.fromisoformat(rows[-1][0])).days
        if not 0 <= age <= limit:
            raise ValueError(f"Latest {label} is {age} days old")
    if len(data["nao"]["monthly"]) < 24:
        raise ValueError("Monthly NAO is incomplete")
    return data


def is_due(file, now):
    """Whether the file is old, or cannot be read."""
    try:
        made = datetime.fromisoformat(json.loads(file.read_text())["generated"])
        return now - made >= FRESH_FOR
    except Exception:  # Whatever is wrong with the file, making it again fixes it.
        return True


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path, nargs="?", default="assets/climate.json")
    parser.add_argument("--if-due", action="store_true")
    options = parser.parse_args()
    target, now = options.output, datetime.now(timezone.utc)
    if options.if_due and not is_due(target, now):
        print(target, "is new enough")
        raise SystemExit

    result = build(now.date())
    target.write_text(json.dumps(result, separators=(",", ":")) + "\n")
    print(target, "weekly to", result["weekly"][-1], "NAO to", result["nao"]["daily"][-1])
