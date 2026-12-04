"""Farb-Abgleich für zugekaufte Requisiten (Rune Blót).

Zugekaufte Modelle bringen eigene, oft dunkle und unruhige Texturfarben mit. Dieses Werkzeug
zieht die Vertex-Farben jedes Modells auf die Palette der Insel: Fels, Holz, Grün.
Die Helligkeitsunterschiede der Vorlage bleiben als Facetten-Abstufung erhalten.

Aufruf:  python3 tools/harmonize_pack.py QUELLORDNER ZIELORDNER
"""
import json
import struct
import sys
import os
import numpy as np


def hx(s):
    return np.array([int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


RAMPS = {
    "rock": [hx("5b5754"), hx("7a756f"), hx("9c968d")],
    "wood": [hx("4f3625"), hx("6b4a32"), hx("96704b")],
    "green": [hx("41602a"), hx("5f8038"), hx("8aa44a")],
    "cloth": [hx("b3a68c"), hx("cfc3a6"), hx("e6dcc3")],
    "iron": [hx("2e2c2e"), hx("45434a"), hx("67656c")],
}
FORCE = {
    "rocks": "rock", "cairn": "rock", "grave": "rock",
    "bush": "green", "fern": "green", "grass": "green",
    "fence": "wood", "palisade": "wood", "logs": "wood", "sign": "wood", "cart": "wood", "barrow": "wood",
    "rack": "wood", "jug": "cloth", "pot": "cloth", "brazier": "iron",
}


def ramp(name, t):
    a, b, c = RAMPS[name]
    t = t[:, None]
    return np.where(t < 0.5, a + (b - a) * (t * 2.0), b + (c - b) * (t * 2.0 - 1.0))


def harmonize(name, col):
    rgb = col[:, :3].astype(np.float64)
    lum = rgb @ np.array([0.3, 0.59, 0.11])
    lo, hi = np.percentile(lum, 4), np.percentile(lum, 96)
    t = np.clip((lum - lo) / max(hi - lo, 1e-4), 0.0, 1.0)
    t = 0.12 + 0.76 * t
    mx = rgb.max(axis=1)
    mn = rgb.min(axis=1)
    sat = (mx - mn) / np.maximum(mx, 1e-4)
    r, g, b = rgb[:, 0], rgb[:, 1], rgb[:, 2]
    green = (g > r * 1.06) & (g > b * 1.06)
    grey = sat < 0.2
    red = (r > g * 1.6) & (r > b * 1.6) & (sat > 0.45)
    forced = None
    for key, val in FORCE.items():
        if name.startswith(key):
            forced = val
    out = ramp("wood", t)
    out[grey] = ramp("rock", t)[grey]
    out[green] = ramp("green", t)[green]
    if forced in ("rock", "green", "cloth", "iron"):
        out = ramp(forced, t)
        if forced == "rock":
            out[green & (sat > 0.3)] = ramp("green", t)[green & (sat > 0.3)]  # Moos darf bleiben
    elif forced == "wood":
        out = ramp("wood", t)
        if name.startswith("rack"):
            cloth = grey & (lum > np.percentile(lum, 55))
            out[cloth] = ramp("cloth", t)[cloth]
    if name.startswith("lantern") or name.startswith("campfire"):
        out[red] = np.clip(rgb[red] * 1.5, 0, 1)
    res = col.astype(np.float64).copy()
    res[:, :3] = np.clip(out, 0.0, 1.0)
    return res


def process(src, dst):
    data = open(src, "rb").read()
    magic, version, length = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67
    jlen, jtype = struct.unpack_from("<II", data, 12)
    js = json.loads(data[20:20 + jlen])
    boff = 20 + jlen
    blen, btype = struct.unpack_from("<II", data, boff)
    bin_ = bytearray(data[boff + 8:boff + 8 + blen])
    name = os.path.basename(src).split(".")[0]
    done = set()
    for mesh in js["meshes"]:
        for prim in mesh["primitives"]:
            ai = prim["attributes"].get("COLOR_0")
            if ai is None or ai in done:
                continue
            done.add(ai)
            acc = js["accessors"][ai]
            bv = js["bufferViews"][acc["bufferView"]]
            n = acc["count"]
            comps = {"VEC3": 3, "VEC4": 4}[acc["type"]]
            ct = acc["componentType"]
            dt, scale = {5126: ("<f4", 1.0), 5123: ("<u2", 65535.0), 5121: ("u1", 255.0)}[ct]
            start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
            stride = bv.get("byteStride", 0)
            item = np.dtype(dt).itemsize * comps
            assert stride in (0, item), "verschachtelte Puffer werden nicht unterstützt"
            arr = np.frombuffer(bytes(bin_[start:start + n * item]), dtype=dt).reshape(n, comps).astype(np.float64) / scale
            new = harmonize(name, arr)
            raw = (new * scale).round().astype(dt) if ct != 5126 else new.astype(dt)
            bin_[start:start + n * item] = raw.tobytes()
    out = bytearray(data)
    out[boff + 8:boff + 8 + blen] = bin_
    open(dst, "wb").write(out)
    print("OK", name)


def main():
    src, dst = sys.argv[1], sys.argv[2]
    os.makedirs(dst, exist_ok=True)
    for f in sorted(os.listdir(src)):
        if f.endswith(".glb"):
            process(os.path.join(src, f), os.path.join(dst, f))


main()
