"""Print COLOR_0 statistics of glb files (to check sRGB vs linear storage).
Usage: python3 tools/chars_vcol_stats.py A.glb [B.glb ...]"""
import json
import struct
import sys
import numpy as np


def colors(path):
    b = open(path, "rb").read()
    jl = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    bin_off = 20 + jl + 8
    out = []
    for m in j["meshes"]:
        for prim in m["primitives"]:
            if "COLOR_0" not in prim["attributes"]:
                continue
            acc = j["accessors"][prim["attributes"]["COLOR_0"]]
            bv = j["bufferViews"][acc["bufferView"]]
            ct = {5126: np.float32, 5121: np.uint8, 5123: np.uint16}[acc["componentType"]]
            n = {"VEC3": 3, "VEC4": 4}[acc["type"]]
            a = np.frombuffer(b, dtype=ct, count=acc["count"] * n,
                              offset=bin_off + bv.get("byteOffset", 0) + acc.get("byteOffset", 0)).reshape(-1, n)
            a = a.astype(np.float64)
            if ct == np.uint8:
                a /= 255
            elif ct == np.uint16:
                a /= 65535
            out.append((acc["componentType"], a))
    return out


for p in sys.argv[1:]:
    for ct, a in colors(p):
        print(p, "type", ct, "mean", a[:, :3].mean(0).round(3), "max", a[:, :3].max(0).round(3))
