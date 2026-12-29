"""Build the turbine positions from OpenStreetMap.

© OpenStreetMap contributors. The output is under the Open Database License.
"""

import json
import urllib.parse
import urllib.request
from pathlib import Path

URL = "https://overpass-api.de/api/interpreter"
QUERY = """[out:csv(::lat,::lon;false;",")][timeout:80];
node["power"="generator"]["generator:source"="wind"](49.8,-8.7,61.0,3.2);
out skel;"""


def in_great_britain(lat, lon):
    ireland = (lat < 55.25 and lon < -5.42) or (lat < 55.45 and lon < -5.95)
    continent = (lat < 51.2 and lon > 1.5) or (lat < 51.8 and lon > 2.4)
    return not ireland and not continent


if __name__ == "__main__":
    request = urllib.request.Request(
        URL,
        urllib.parse.urlencode({"data": QUERY}).encode(),
        {"User-Agent": "wind-map-build/0.1"},
    )
    with urllib.request.urlopen(request, timeout=90) as response:
        rows = [tuple(map(float, r.split(","))) for r in response.read().decode().split()]
    turbines = sorted({(round(a, 3), round(o, 3)) for a, o in rows if in_great_britain(a, o)})
    if len(turbines) < 10_000:
        raise SystemExit(f"Only {len(turbines)} turbines: OpenStreetMap's answer looks incomplete.")
    path = Path("assets/turbines.json")
    path.write_text(json.dumps(turbines, separators=(",", ":")) + "\n")
    print(len(turbines), "turbines", path.stat().st_size)
