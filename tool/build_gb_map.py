"""Build the coastlines for the wind map from Natural Earth 1:10m (public domain)."""

import json
import urllib.request
from pathlib import Path

URL = (
    "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/"
    "master/geojson/ne_10m_admin_0_countries.geojson"
)
# Wider than the map can pan, so the cut edges stay out of sight.
WEST, SOUTH, EAST, NORTH = -25, 43, 22, 67


def clip(ring):
    """Cut a ring to the box, one side at a time (Sutherland-Hodgman)."""
    sides = [
        (0, WEST, 1), (0, EAST, -1),
        (1, SOUTH, 1), (1, NORTH, -1),
    ]
    for axis, limit, sign in sides:
        result = []
        for a, b in zip(ring[-1:] + ring[:-1], ring):
            a_in, b_in = ((p[axis] - limit) * sign >= 0 for p in (a, b))
            if a_in != b_in:
                t = (limit - a[axis]) / (b[axis] - a[axis])
                result.append([a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])])
            if b_in:
                result.append(b)
        ring = result
        if not ring:
            break
    return ring


def simplify(points, tolerance):
    """Drop points that are closer than the tolerance to the line (Douglas-Peucker)."""
    if len(points) < 3:
        return points
    (x0, y0), (x1, y1) = points[0], points[-1]
    length = ((x1 - x0) ** 2 + (y1 - y0) ** 2) ** 0.5

    def distance(p):
        if length == 0:
            return ((p[0] - x0) ** 2 + (p[1] - y0) ** 2) ** 0.5
        return abs((x1 - x0) * (y0 - p[1]) - (x0 - p[0]) * (y1 - y0)) / length

    index = max(range(1, len(points) - 1), key=lambda i: distance(points[i]))
    if distance(points[index]) <= tolerance:
        return [points[0], points[-1]]
    return simplify(points[: index + 1], tolerance)[:-1] + simplify(points[index:], tolerance)


if __name__ == "__main__":
    with urllib.request.urlopen(URL, timeout=60) as response:
        features = json.load(response)["features"]
    land = {"gb": [], "other": []}
    for feature in features:
        geometry = feature["geometry"]
        parts = geometry["coordinates"]
        for polygon in parts if geometry["type"] == "MultiPolygon" else [parts]:
            ring = clip([[x, y] for x, y, *_ in polygon[0]])
            if len(ring) < 4:
                continue
            x, y = ring[0]
            # Northern Ireland is part of the UK but not of Great Britain's grid.
            northern_ireland = x < -5.4 and 54 < y < 55.35
            gb = feature["properties"]["ADM0_A3"] == "GBR" and not northern_ireland
            ring = simplify(ring, 0.002 if gb else 0.008)
            if len(ring) >= 4:
                land["gb" if gb else "other"].append(
                    [[round(x, 3), round(y, 3)] for x, y in ring]
                )
    path = Path("assets/gb_map.json")
    path.write_text(json.dumps(land, separators=(",", ":")) + "\n")
    print({k: (len(v), sum(map(len, v))) for k, v in land.items()}, path.stat().st_size)
