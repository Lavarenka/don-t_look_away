"""Rebuild look 8 from the shipped look 7 with Blender 4.5 -b -P look8.py.
Keep all face data, the rig, animation paths, UVs and the original triangle budget.
"""
from pathlib import Path
import json
import struct
import bpy
import numpy as np

root = Path(__file__).resolve().parents[2] / "models/spirit3"
src = (root / "look7/anya.glb").read_bytes()
n = struct.unpack_from("<I", src, 12)[0]
doc = json.loads(src[20:20+n])
blob = bytearray(src[28+n:])
dt = {5126: "<f4", 5123: "<u2", 5121: "u1", 5125: "<u4"}


def view(i):
    a = doc["accessors"][i]
    v = doc["bufferViews"][a["bufferView"]]
    assert "byteStride" not in v
    width = 1 if a["type"] == "SCALAR" else int(a["type"][-1])
    return np.ndarray((a["count"], width), dt[a["componentType"]], blob,
                      v.get("byteOffset", 0) + a.get("byteOffset", 0))


def ramp(a, b, x):
    u = np.clip((x-a)/(b-a), 0, 1)
    return u*u*(3-2*u)



def groom(p, color, uv):
    # Each card is an ordered strip of vertex pairs. Keep the roots and original
    # skinning. Split the lengths into clumps, shorter near the face.
    assert np.allclose(uv[::2,1],uv[1::2,1])
    starts = np.flatnonzero(uv[::2,1] == 0)*2
    rng = np.random.default_rng(148)
    for start,end in zip(starts, [*starts[1:],len(p)]):
        ids = slice(start,end)
        strip = p[ids].reshape(-1,2,3)
        center = strip.mean(axis=1)
        edges = strip - center[:,None,:]
        u = uv[ids][::2,1]
        assert np.all(np.diff(u)>0)
        under = color[start,2] > 0
        fine = len(u) <= 15
        seed = rng.uniform()
        color[ids,1] = int(seed * 65535)
        x,y,z = center.T
        near = np.argmin(abs(y-1.39))
        side = 1 if x[near] > 0 else -1
        front = z[near] > .048
        # Explicit side of the dress for the final, animated collision pass.
        color[ids,3] = 65535 if front else 0
        lock = int(np.clip((abs(x[near]) if front else x[near]+.155)/.032,0,10))
        phase = 1.75*lock+1.2*side + seed*.44
        # A ragged, layered cut. Stagger the two sides and thin the dense lining.
        tip = (1.144 if front else 1.03) + .041*np.sin(phase*2) + .093*(seed-.5)
        if front:
            tip += side*.036 + .095*(lock==1) - .06*(lock==3)
        if under:
            tip += .05
        if fine:
            tip -= .038
        height = min(1.50, y[0]-.04)
        if y[-1] < height-.07:
            y[:] += (tip-y[-1])*np.clip((height-y)/(height-y[-1]),0,1)
        fall = ramp(1.555,1.26,y)
        wave = (.013*np.sin(27*y+phase)+.006*np.sin(45*y+phase*.6))
        sway = .018*np.sin(phase*1.4) + .010*(seed-.5)
        x += fall*(wave+sway)
        z += fall*(.009*np.cos(24*y+phase) + (seed-.5)*.013)
        if front:
            # Fan out over the front of the shoulders instead of falling through the sleeve.
            x += fall * (side*(.044 + .017*lock + .55*wave) - x) * .64
            depth = .135 - .018*ramp(.09,.18,abs(x)) + .013*seed
            z -= .031*fall
            z += ramp(1.48,1.265,y)*np.maximum(0,depth-z)
            # Isolated wisps crossing the temples.
            if fine and seed < .25:
                x -= side * .027 * np.exp(-((y-1.553)/.08)**2)
                z += .012*ramp(1.65,1.59,y)
        else:
            z -= ramp(1.515,1.32,y)*np.maximum(0,z+.094+.016*seed)
            z += .022*fall
        # Make ends pointed and keep creases between neighbouring locks visible.
        width = 1 - ramp(.19,.6,u)*(.57 if under else .24)
        width *= 1 - .80*ramp(.62,1,u)
        for v in (x,z):
            v[1:-1] += .19*np.diff(v,n=2)
        strip[:] = center[:,None,:]+edges*width[:,None,None]
        # Round the two edges independently around the temples. A broad strip
        # can otherwise keep a pointed corner even after smoothing its centre.
        falloff = ramp(1.685,1.60,y)*ramp(1.36,1.48,y)
        for _ in range(3):
            strip[1:-1] += .235*falloff[1:-1,None,None]*np.diff(strip,n=2,axis=0)


def unit(v):
    return v / np.maximum(np.linalg.norm(v,axis=1,keepdims=True), 1.e-8)


for mesh in doc["meshes"]:
    for prim in mesh["primitives"]:
        mat = doc["materials"][prim["material"]]["name"]
        if mat != "hair":
            continue
        attr = prim["attributes"]
        p = view(attr["POSITION"])
        groom(p,view(attr["COLOR_0"]),view(attr["TEXCOORD_0"]))
        geo = bpy.data.meshes.new(mat)
        geo.from_pydata(p.tolist(), [], view(prim["indices"]).reshape(-1,3).tolist())
        geo.update()
        normal = view(attr["NORMAL"])
        tangent = view(attr["TANGENT"])[:,:3]
        smooth = np.empty_like(normal)
        geo.vertices.foreach_get("normal", smooth.ravel())
        # Keep the highlight on the outer side of a two-sided lock.
        smooth *= np.where((smooth*normal).sum(axis=1,keepdims=True)<0,-1,1)
        normal[:] = unit(.49*smooth+.51*normal)
        tangent[:] = unit(tangent-normal*(normal*tangent).sum(axis=1,keepdims=True))
        assert np.isfinite(p).all() and np.isfinite(normal).all()
        acc = doc["accessors"][attr["POSITION"]]
        acc.update(min=p.min(axis=0).tolist(),max=p.max(axis=0).tolist())
        bpy.data.meshes.remove(geo)

data = bytes(blob)
doc["buffers"][0]["byteLength"] = len(data)
header = json.dumps(doc,separators=(",",":")).encode()
header += b" "*(-len(header)%4)
dst = root/"look8/anya.glb"
dst.parent.mkdir(exist_ok=True)
dst.write_bytes(struct.pack("<4sIII4s",b"glTF",2,28+len(header)+len(data),len(header),b"JSON")
                + header + struct.pack("<I4s",len(data),b"BIN\0") + data)
print("Saved",dst)
