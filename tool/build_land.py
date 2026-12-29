"""Build the world map outline from Natural Earth 1:110m land (public domain)."""

import json
import urllib.request
from pathlib import Path

URL = (
    "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/"
    "master/geojson/ne_110m_land.geojson"
)

if __name__ == "__main__":
    with urllib.request.urlopen(URL, timeout=40) as response:
        features = json.load(response)["features"]
    rings = []
    for feature in features:
        geometry = feature["geometry"]
        parts = geometry["coordinates"]
        for polygon in parts if geometry["type"] == "MultiPolygon" else [parts]:
            ring = [[round(x, 1), round(y, 1)] for x, y, *_ in polygon[0]]
            if max(y for _, y in ring) > -60:  # Antarctica has no pins
                rings.append(ring)
    Path("assets/world_land.json").write_text(json.dumps(rings, separators=(",", ":")) + "\n")
    print(len(rings), "land outlines")
