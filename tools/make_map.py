"""Projects Natural Earth (public domain) state outlines into a compact map for the tour screen."""
import json, math, pathlib, sys
src = json.load(open(sys.argv[1], encoding="utf-8"))
out = pathlib.Path(__file__).parent.parent / "assets/data/us_map.json"
R = math.radians
def albers(lon, lat, p1, p2, lat0, lon0):
    n = (math.sin(R(p1)) + math.sin(R(p2))) / 2
    c = math.cos(R(p1)) ** 2 + 2 * n * math.sin(R(p1))
    rho = math.sqrt(c - 2 * n * math.sin(R(lat))) / n
    rho0 = math.sqrt(c - 2 * n * math.sin(R(lat0))) / n
    if lon > 0: lon -= 360
    t = n * R(lon - lon0)
    return rho * math.sin(t), -(rho0 - rho * math.cos(t))
def project(name, lon, lat):
    if name == "Alaska":
        x, y = albers(lon, lat, 55, 65, 50, -154)
        return x * 0.42 - 0.36, y * 0.42 + 0.27
    if name == "Hawaii":
        x, y = albers(lon, lat, 8, 18, 13, -157)
        return x - 0.17, y + 0.36
    return albers(lon, lat, 29.5, 45.5, 37.5, -96)
states = {}
for f in src["features"]:
    n = f["properties"]["name"]; g = f["geometry"]
    polys = [g["coordinates"]] if g["type"] == "Polygon" else g["coordinates"]
    states[n] = []
    for p in polys:
        ring = [project(n, *c[:2]) for c in p[0][:-1]]
        states[n].append([round(v, 4) for xy in ring for v in xy])
sites = {"colorado": ("Colorado", -106.4, 39.4), "vermont": ("Vermont", -72.8, 44.4), "michigan": ("Michigan", -88.4, 47.2),
         "utah": ("Utah", -112.0, 38.3), "california": ("California", -119.9, 38.9), "alaska": ("Alaska", -145.8, 61.2)}
pins = {k: [round(v, 4) for v in project(*a)] for k, a in sites.items()}
out.write_text(json.dumps({"states": states, "pins": pins}, separators=(",", ":")))
xs = [v for s in states.values() for r in s for v in r[::2]]; ys = [v for s in states.values() for r in s for v in r[1::2]]
print(min(xs), max(xs), min(ys), max(ys), pins, out.stat().st_size)
