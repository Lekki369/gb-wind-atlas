"""Build the list of large wind farms that report to Elexon.

Capacity, turbine count and status come from the government's Renewable Energy
Planning Database (REPD, Open Government Licence). Its coordinates are only used
as a starting point: several offshore ones are 20 to 130 km out. The positions
below were checked against EMODnet's offshore areas and OpenStreetMap, and this
script stops if there are no mapped turbines near one.

Run tool/build_turbines.py first.
"""

import csv
import io
import json
import urllib.request
from math import cos, hypot, radians
from pathlib import Path

ELEXON = "https://data.elexon.co.uk/bmrs/api/v1/reference/bmunits/all"
REPD = (
    "https://www.gov.uk/api/content/government/publications/"
    "renewable-energy-planning-database-quarterly-extract"
)

# id: name, latitude, longitude, Elexon units, REPD references
OFFSHORE = {
    "beatrice": ("Beatrice", 58.247, -2.882, "T_BEATO-1 T_BEATO-2 T_BEATO-3 T_BEATO-4", "2521"),
    "burbo-bank-extension": ("Burbo Bank Extension", 53.483, -3.278, "T_BRBEO-1", "2539"),
    "dogger-bank-a": ("Dogger Bank A", 54.749, 1.930, "T_DBAWO-1 T_DBAWO-2 T_DBAWO-3 T_DBAWO-4 T_DBAWO-5", "2541"),
    "dogger-bank-b": ("Dogger Bank B", 54.981, 1.668, "T_DBBWO-1 T_DBBWO-2 T_DBBWO-3 T_DBBWO-4 T_DBBWO-5", "2541"),
    "dudgeon": ("Dudgeon", 53.263, 1.382, "T_DDGNO-1 T_DDGNO-2 T_DDGNO-3 T_DDGNO-4", "2538"),
    "east-anglia-one": ("East Anglia ONE", 52.239, 2.497, "T_EAAO-1 T_EAAO-2", "2524"),
    "galloper": ("Galloper", 51.862, 2.023, "T_GANW-11 T_GANW-13 T_GANW-22 T_GANW-24", "2526"),
    "greater-gabbard": ("Greater Gabbard", 51.856, 1.922, "T_GRGBW-1 T_GRGBW-2 T_GRGBW-3", "2510"),
    "gunfleet-sands": ("Gunfleet Sands", 51.730, 1.232, "T_GNFSW-1 T_GNFSW-2", "2490 2489"),
    "gwynt-y-mor": ("Gwynt y Môr", 53.454, -3.590, "T_GYMR-15 T_GYMR-17 T_GYMR-26 T_GYMR-28", "2543"),
    "hornsea-1": ("Hornsea 1", 53.886, 1.919, "T_HOWAO-1 T_HOWAO-2 T_HOWAO-3", "2525"),
    "hornsea-2": ("Hornsea 2", 53.922, 1.690, "T_HOWBO-1 T_HOWBO-2 T_HOWBO-3", "2502"),
    "humber-gateway": ("Humber Gateway", 53.638, 0.291, "T_HMGTO-1 T_HMGTO-2", "2544"),
    "inch-cape": ("Inch Cape", 56.508, -2.167, "T_INCWO-1 T_INCWO-2 T_INCWO-3 T_INCWO-4", "2527"),
    "lincs": ("Lincs", 53.187, 0.484, "T_LNCSW-1 T_LNCSW-2", "2513"),
    "london-array": ("London Array", 51.637, 1.494, "T_LARYW-1 T_LARYW-2 T_LARYW-3 T_LARYW-4", "2511"),
    "moray-east": ("Moray East", 58.195, -2.730, "T_MOWEO-1 T_MOWEO-2 T_MOWEO-3", "2534"),
    "moray-west": ("Moray West", 58.107, -3.025, "T_MOWWO-1 T_MOWWO-2 T_MOWWO-3 T_MOWWO-4", "6158"),
    "neart-na-gaoithe": ("Neart na Gaoithe", 56.275, -2.246, "T_NNGAO-1 T_NNGAO-2", "2522"),
    "ormonde": ("Ormonde", 54.088, -3.437, "T_OMNDW-1", "2509"),
    "race-bank": ("Race Bank", 53.278, 0.851, "T_RCBKO-1 T_RCBKO-2", "2515 6501"),
    "rampion": ("Rampion", 50.665, -0.274, "T_RMPNO-1 T_RMPNO-2", "2520"),
    "robin-rigg": ("Robin Rigg", 54.756, -3.714, "T_RREW-1 T_RRWW-1", "2496 2497"),
    "seagreen": ("Seagreen", 56.593, -1.740, "T_SGRWO-1 T_SGRWO-2 T_SGRWO-3 T_SGRWO-4 T_SGRWO-5 T_SGRWO-6", "2540"),
    "sheringham-shoal": ("Sheringham Shoal", 53.136, 1.147, "T_SHRSW-1 T_SHRSW-2", "2512"),
    "sofia": ("Sofia", 54.984, 2.228, "T_SOFOW-11 T_SOFOW-12 T_SOFOW-21 T_SOFOW-22", "6556"),
    "thanet": ("Thanet", 51.431, 1.629, "T_THNTO-1 T_THNTO-2", "2499"),
    "triton-knoll": ("Triton Knoll", 53.474, 0.843, "T_TKNEW-1 T_TKNWW-1", "2532"),
    "walney-1-2": ("Walney 1 and 2", 54.063, -3.553, "T_WLNYW-1 T_WLNYO-2", "2500 2506"),
    "walney-extension": ("Walney Extension", 54.095, -3.750, "T_WLNYO-3 T_WLNYO-4", "2533"),
    "west-of-duddon-sands": ("West of Duddon Sands", 53.987, -3.469, "T_WDNSO-1 T_WDNSO-2", "2519"),
    "westermost-rough": ("Westermost Rough", 53.806, 0.150, "T_WTMSO-1", "2545"),
}
ONSHORE = {
    "aikengall": ("Aikengall II", 55.905, -2.472, "T_AKGLW-2 T_AKGLW-3", "4332 4591"),
    "arecleoch": ("Arecleoch", 55.054, -4.840, "T_ARCHW-1", "3258"),
    "bhlaraidh": ("Bhlaraidh", 57.246, -4.716, "T_BHLAW-1", "4640"),
    "black-law": ("Black Law", 55.765, -3.755, "T_BLLA-1 T_BLLA-2", "3116 4253 4580"),
    "clyde": ("Clyde", 55.473, -3.555, "T_CLDCW-1 T_CLDNW-1 T_CLDSW-1", "4011 4178"),
    "crystal-rig": ("Crystal Rig II", 55.899, -2.529, "T_CRYRW-2", "3440"),
    "cumberhead-west": ("Cumberhead West", 55.590, -3.905, "T_CUMHW-2", "3328"),
    "dorenell": ("Dorenell", 57.345, -3.132, "T_DOREW-1 T_DOREW-2", "4244"),
    "fallago-rig": ("Fallago Rig", 55.829, -2.670, "T_FALGW-1", "4059"),
    "gordonbush": ("Gordonbush", 58.090, -3.955, "T_GORDW-1 T_GORDW-2", "3662 3435"),
    "griffin": ("Griffin", 56.578, -3.732, "T_GRIFW-1 T_GRIFW-2", "4028"),
    "hadyard-hill": ("Hadyard Hill", 55.250, -4.735, "T_HADHW-1", "3109"),
    "harestanes": ("Harestanes", 55.245, -3.565, "T_HRSTW-1", "4119"),
    "kilgallioch": ("Kilgallioch", 55.000, -4.795, "T_KLGLW-1", "4386"),
    "kype-muir": ("Kype Muir", 55.625, -4.033, "T_KPMRW-1 T_KYPEW-1", "4643 4628"),
    "north-kyle": ("North Kyle", 55.360, -4.345, "T_NOKYW-1 T_NOKYW-2", "6607"),
    "pen-y-cymoedd": ("Pen y Cymoedd", 51.700, -3.600, "T_PNYCW-1", "4595"),
    "sanquhar-2": ("Sanquhar II", 55.308, -4.072, "T_SANQW-2 T_SANQW-3", "6629"),
    "south-kyle": ("South Kyle", 55.315, -4.290, "T_SOKYW-1", "4586"),
    "stronelairg": ("Stronelairg", 57.101, -4.475, "T_STLGW-1 T_STLGW-2 T_STLGW-3", "4597"),
    "viking": ("Viking", 60.315, -1.219, "T_VKNGW-1 T_VKNGW-2 T_VKNGW-3 T_VKNGW-4", "6828"),
    "whitelee": ("Whitelee", 55.675, -4.284, "T_WHILW-1 T_WHILW-2", "3489 3981 2757"),
}
# REPD lists Dogger Bank A and B as one project, and overcounts Walney Extension.
SIZE = {"dogger-bank-a": (1200, 95), "dogger-bank-b": (1200, 95), "walney-extension": (659, 87)}


def fetch(url):
    with urllib.request.urlopen(url, timeout=60) as response:
        return response.read()


if __name__ == "__main__":
    files = json.loads(fetch(REPD))["details"]["attachments"]
    link = next(f["url"] for f in files if f["url"].endswith(".csv"))
    projects = {
        row["Ref ID"]: row for row in csv.DictReader(io.StringIO(fetch(link).decode("cp1252")))
    }
    units = {u["elexonBmUnit"] for u in json.loads(fetch(ELEXON)) if u["fuelType"] == "WIND"}
    turbines = json.loads(Path("assets/turbines.json").read_text())

    farms = []
    for offshore, group in ((True, OFFSHORE), (False, ONSHORE)):
        for id_, (name, lat, lon, codes, references) in group.items():
            codes = codes.split()
            if missing := set(codes) - units:
                raise SystemExit(f"{name}: Elexon no longer lists {missing}")
            scale = cos(radians(lat))
            near = sum(hypot(a - lat, (o - lon) * scale) * 111.2 < 5 for a, o in turbines)
            if near < 5:
                raise SystemExit(f"{name}: only {near} mapped turbines within 5 km")
            rows = [projects[r] for r in references.split()]
            capacity, count = SIZE.get(id_) or (
                sum(float(r["Installed Capacity (MWelec)"].replace(",", "")) for r in rows),
                sum(int(r["No. of Turbines"]) for r in rows),
            )
            opened = [r["Operational"][-4:] for r in rows if r["Operational"]]
            farms.append({
                "id": id_,
                "name": name,
                "latitude": lat,
                "longitude": lon,
                "offshore": offshore,
                "capacity": round(capacity),
                "turbines": count,
                "opened": int(min(opened)) if len(opened) == len(rows) else None,
                "units": codes,
            })
    farms.sort(key=lambda f: -f["capacity"])
    if small := [f["name"] for f in farms if f["capacity"] < 100]:
        raise SystemExit(f"Below 100 MW: {small}")
    Path("assets/wind_farms.json").write_text(
        json.dumps({"source": link.rsplit("/", 1)[1], "farms": farms}, ensure_ascii=False, indent=1) + "\n"
    )
    print(len(farms), "farms,", sum(f["capacity"] for f in farms), "MW")
