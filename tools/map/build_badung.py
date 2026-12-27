"""Build assets/maps/badung.bin from OpenStreetMap roads in Badung regency, Bali.

Source: OpenStreetMap via Overpass API, boundary relation 14613953 (Badung).
Raw Overpass JSON is cached outside the repo; re-runs reuse the cache.

Binary layout (little-endian):
  4s magic "BDG1"; f64 origin_lat; f64 origin_lon
  u32 name_count; name_count x (u16 byte_length, utf-8 bytes)
  u32 road_count; road_count x (u8 class, u8 flags, u16 name_index, u16 point_count,
                                point_count x (i32 x_dm, i32 z_dm))
  x = east, z = south, in decimetres from the origin.
"""

import json
import math
import os
import struct
import sys
import time
from pathlib import Path

import requests

ORIGIN_LAT = -8.7200
ORIGIN_LON = 115.1750
LAT0 = ORIGIN_LAT
LON0 = ORIGIN_LON
COS_LAT0 = math.cos(math.radians(LAT0))
SIMPLIFY_TOL_M = 0.5
NO_NAME = 65535

REPO = Path(__file__).resolve().parents[2]
OUT_PATH = REPO / "assets" / "maps" / "badung.bin"
CACHE_DIR = Path("C:/Users/Yves Caesario/AppData/Local/Temp/claude/s/211764423607/scratchpad/osm")

ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
]
USER_AGENT = "map-fetcher/0.1"

# Split by highway class so each request stays small enough to succeed.
HIGHWAY_GROUPS = {
    "motorway_trunk": "motorway|motorway_link|trunk|trunk_link",
    "primary": "primary|primary_link",
    "secondary": "secondary|secondary_link",
    "tertiary": "tertiary|tertiary_link",
    "unclassified_residential": "unclassified|residential",
    "living_street_service": "living_street|service",
}

CLASS_OF = {
    "motorway": 0, "motorway_link": 0, "trunk": 0, "trunk_link": 0,
    "primary": 1, "primary_link": 1,
    "secondary": 2, "secondary_link": 2,
    "tertiary": 3, "tertiary_link": 3,
    "unclassified": 4, "residential": 4,
    "living_street": 5, "service": 5,
}


def build_query(highway_regex):
    # Same selection as the requested query; "out body geom" instead of "out tags geom"
    # because node ids are needed to find junctions shared by several ways.
    return (
        '[out:json][timeout:600];rel(14613953);map_to_area->.badung;'
        f'way(area.badung)["highway"~"^({highway_regex})$"];out body geom;'
    )


def fetch_group(name, regex):
    cache_file = CACHE_DIR / f"{name}.json"
    if cache_file.exists():
        print(f"[cache] {name}: {cache_file}")
        return json.loads(cache_file.read_text(encoding="utf-8"))

    query = build_query(regex)
    last_err = None
    for attempt in range(9):
        ep = ENDPOINTS[attempt % len(ENDPOINTS)]
        try:
            r = requests.post(
                ep,
                data={"data": query},
                headers={"User-Agent": USER_AGENT, "Accept-Encoding": "gzip"},
                timeout=700,
            )
            if r.status_code != 200:
                raise RuntimeError(f"HTTP {r.status_code}")
            data = r.json()  # raises on truncated body (IncompleteRead family)
            if "elements" not in data:
                raise RuntimeError(f"no elements key: {str(data.get('remark'))[:200]}")
            if "remark" in data and "error" in str(data["remark"]).lower():
                raise RuntimeError(f"remark: {str(data['remark'])[:200]}")
            CACHE_DIR.mkdir(parents=True, exist_ok=True)
            tmp = cache_file.with_suffix(".tmp")
            tmp.write_text(json.dumps(data), encoding="utf-8")
            os.replace(tmp, cache_file)
            print(f"[fetch] {name}: {len(data['elements'])} elements from {ep}")
            return data
        except Exception as e:  # network, truncation, JSON, Overpass errors
            last_err = e
            wait = min(10 * 2 ** attempt, 120)
            print(f"[retry] {name} attempt {attempt + 1} via {ep}: {e!r}; sleep {wait}s")
            time.sleep(wait)
    raise SystemExit(f"FAILED to fetch {name} after retries: {last_err!r}")


def project(lat, lon):
    x = (lon - LON0) * 111320.0 * COS_LAT0
    z = -(lat - LAT0) * 110540.0
    return x, z


def simplify_segment(pts, lo, hi, tol, keep):
    """Douglas-Peucker on pts[lo..hi]; marks kept indices in keep (list of bool)."""
    stack = [(lo, hi)]
    while stack:
        a, b = stack.pop()
        if b <= a + 1:
            continue
        ax, az = pts[a]
        bx, bz = pts[b]
        dx, dz = bx - ax, bz - az
        seg_len = math.hypot(dx, dz)
        best_i, best_d = -1, -1.0
        for i in range(a + 1, b):
            px, pz = pts[i]
            if seg_len == 0.0:
                d = math.hypot(px - ax, pz - az)
            else:
                d = abs(dz * (px - ax) - dx * (pz - az)) / seg_len
            if d > best_d:
                best_d, best_i = d, i
        if best_d > tol:
            keep[best_i] = True
            stack.append((a, best_i))
            stack.append((best_i, b))


def main():
    # 1. Fetch (cached) and collect elements per class group.
    ways = []  # dicts: id, cls, flags, name, nodes, pts(list of (lat,lon))
    timestamps = []
    raw_ways = 0
    for name, regex in HIGHWAY_GROUPS.items():
        data = fetch_group(name, regex)
        timestamps.append(data.get("osm3s", {}).get("timestamp_osm_base"))
        for el in data["elements"]:
            if el.get("type") != "way":
                continue
            raw_ways += 1
            tags = el.get("tags", {})
            hw = tags.get("highway")
            if hw not in CLASS_OF:
                continue
            geom = el.get("geometry")
            nodes = el.get("nodes")
            if not geom or not nodes or len(geom) != len(nodes):
                continue
            pts = [(g["lat"], g["lon"]) for g in geom]
            node_ids = list(nodes)
            oneway = tags.get("oneway", "no")
            if oneway == "-1":  # drawn against the way: flip so the road runs forward
                pts.reverse()
                node_ids.reverse()
            flags = 0
            if oneway in ("yes", "true", "1", "-1"):
                flags |= 1
            if tags.get("bridge", "no") not in ("no",):
                flags |= 2
            ways.append({
                "id": el["id"],
                "cls": CLASS_OF[hw],
                "flags": flags,
                "name": (tags.get("name") or "").strip() or None,
                "node_ids": node_ids,
                "pts": pts,
            })
    print(f"raw ways from Overpass: {raw_ways}; usable ways: {len(ways)}")
    print(f"OSM base timestamps: {sorted(set(t for t in timestamps if t))}")

    # 2. Junction nodes: node ids used by two or more distinct ways.
    node_way_count = {}
    for w in ways:
        for nid in set(w["node_ids"]):
            node_way_count[nid] = node_way_count.get(nid, 0) + 1
    shared = {nid for nid, c in node_way_count.items() if c >= 2}
    print(f"shared junction nodes: {len(shared)}")

    # 3. Name table (unique names, first-seen order).
    names = []
    name_index = {}
    for w in ways:
        if w["name"] and w["name"] not in name_index:
            name_index[w["name"]] = len(names)
            names.append(w["name"])
    assert len(names) < NO_NAME, "too many distinct names for u16 index"

    # 4. Project, simplify (keeping endpoints and junctions), convert to decimetres.
    roads = []
    pts_before = 0
    pts_after = 0
    for w in ways:
        xy = []
        for lat, lon in w["pts"]:
            xy.append(project(lat, lon))
        pts_before += len(xy)
        forced = [0, len(xy) - 1]
        for i, nid in enumerate(w["node_ids"]):
            if nid in shared:
                forced.append(i)
        forced = sorted(set(forced))
        keep = [False] * len(xy)
        for i in forced:
            keep[i] = True
        for a, b in zip(forced, forced[1:]):
            simplify_segment(xy, a, b, SIMPLIFY_TOL_M, keep)
        dm = []
        for i, (x, z) in enumerate(xy):
            if not keep[i]:
                continue
            p = (round(x * 10), round(z * 10))
            if dm and dm[-1] == p:
                continue  # identical after rounding to decimetres
            dm.append(p)
        if len(dm) < 2:
            continue
        assert len(dm) <= 65535, "way has too many points for u16 count"
        pts_after += len(dm)
        roads.append((
            w["cls"],
            w["flags"],
            name_index[w["name"]] if w["name"] else NO_NAME,
            dm,
        ))
    print(f"roads kept: {len(roads)}; points before simplify: {pts_before}; after: {pts_after}")

    # 5. Write binary.
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    out = bytearray()
    out += b"BDG1"
    out += struct.pack("<dd", ORIGIN_LAT, ORIGIN_LON)
    out += struct.pack("<I", len(names))
    for n in names:
        nb = n.encode("utf-8")
        assert len(nb) <= 65535
        out += struct.pack("<H", len(nb)) + nb
    out += struct.pack("<I", len(roads))
    for cls, flags, nidx, dm in roads:
        out += struct.pack("<BBHH", cls, flags, nidx, len(dm))
        for x, z in dm:
            out += struct.pack("<ii", x, z)
    OUT_PATH.write_bytes(bytes(out))
    print(f"wrote {OUT_PATH} ({len(out)} bytes)")

    # 6. Self-check: re-read the file and verify it.
    buf = OUT_PATH.read_bytes()
    assert len(buf) == len(out)
    assert buf[:4] == b"BDG1", "bad magic"
    lat, lon = struct.unpack_from("<dd", buf, 4)
    assert (lat, lon) == (ORIGIN_LAT, ORIGIN_LON)
    off = 20
    (n_names,) = struct.unpack_from("<I", buf, off)
    off += 4
    read_names = []
    for _ in range(n_names):
        (ln,) = struct.unpack_from("<H", buf, off)
        off += 2
        read_names.append(buf[off:off + ln].decode("utf-8"))
        off += ln
    assert read_names == names, "name table mismatch"
    (n_roads,) = struct.unpack_from("<I", buf, off)
    off += 4
    assert n_roads == len(roads), "road count mismatch"
    total_pts = 0
    min_x = min_z = float("inf")
    max_x = max_z = float("-inf")
    for ridx in range(n_roads):
        cls, flags, nidx, npts = struct.unpack_from("<BBHH", buf, off)
        off += 6
        assert cls <= 5 and flags <= 3
        assert nidx == NO_NAME or nidx < n_names
        assert npts >= 2
        for p in range(npts):
            x, z = struct.unpack_from("<ii", buf, off)
            off += 8
            min_x, max_x = min(min_x, x), max(max_x, x)
            min_z, max_z = min(min_z, z), max(max_z, z)
        total_pts += npts
    assert off == len(buf), "trailing bytes or truncated file"
    assert total_pts == pts_after
    print("self-check OK")
    print(f"road count: {n_roads}")
    print(f"point count: {total_pts}")
    print(f"file size: {len(buf)} bytes")
    print(f"x range (m): {min_x / 10:.1f} .. {max_x / 10:.1f}")
    print(f"z range (m): {min_z / 10:.1f} .. {max_z / 10:.1f}  (negative = north)")


if __name__ == "__main__":
    sys.exit(main())
