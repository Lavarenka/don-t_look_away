"""Build look 7 from the shipped look 6 GLB. Run with Blender 4.5 -b -P look7.py.
Use Blender meshes for the sculpt, keeping the exact bind matrices, original
split edges, secondary UVs and animation paths in the source GLB.
"""
from pathlib import Path
import json
import struct
import bpy
import numpy as np

root = Path(__file__).resolve().parents[2] / "models/spirit3"
src = (root / "look6/anya.glb").read_bytes()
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


def sculpt(material, xyz):
    x, y, z = xyz.T.copy()
    if material in ("skin_head", "mouth", "teeth", "lashes", "eyes"):
        # Softer cheekbones, shorter lower face. Preserve the eye and lip seals.
        front = ramp(.045, .119, z)
        chin = ramp(1.556, 1.475, y) * ramp(1.395, 1.46, y)
        cheek = np.exp(-((abs(x)-.047)/.026)**2-((y-1.54)/.023)**2) * front
        nose = np.exp(-(x/.014)**2-((y-1.54)/.013)**2) * front
        x *= 1 + .046*cheek - .048*chin + .025*ramp(1.59, 1.65, y)
        y += .009*chin + .003*ramp(1.599, 1.69, y)
        z += .004*cheek - .003*nose - .003*chin
    elif material == "gown":
        # Narrow channels between old pleats, slight unevenness to the hem.
        a = np.arctan2(x, z-.026)
        skirt = ramp(.83,.23,y)
        fold = (np.sin(23*a+4*y)*.0028 + np.sin(39*a-5*y)*.0016)*skirt
        x += np.sin(a)*fold
        z += np.cos(a)*fold
        y += ramp(.38,.15,y)*(.007*np.sin(7*a)+.004*np.sin(16*a))
    return np.column_stack([x,y,z])


def groom(xyz, color, triangles):
    x,y,z = xyz.T.copy()
    t,seed = color[:,:2].T / 65535.0
    # Use connected ribbons, not the quantized random color (shared by many locks).
    parent = list(range(len(x)))
    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for a,b,c in triangles.tolist():
        parent[find(b)] = parent[find(c)] = find(a)
    ribbons = {}
    for i in range(len(x)):
        ribbons.setdefault(find(i), []).append(i)
    for j,ids in enumerate(ribbons.values()):
        # Move the centre of each section as a unit and taper the edges.
        _,k = np.unique(t[ids], return_inverse=True)
        k = k.ravel()
        def center(v):
            return (np.bincount(k,v[ids])/np.bincount(k))[k]
        cx,cy,cz = map(center, (x,y,z))
        side = 1 if cx[np.argmin(abs(cy-1.57))] > .002 else -1
        w = ramp(.055,.121,cz)*ramp(1.68,1.588,cy)*ramp(.103,.044,abs(cx))
        part = .044 if side > 0 else .053
        if len(ids) <= 32 and j%4 == 0:
            part *= .47
        target = side*(part+.38*abs(cx)+.006*np.sin(cy*25+j)-.016*ramp(1.53,1.42,cy))
        x[ids] += w * (target-cx-.32*(x[ids]-cx))
        z[ids] -= w * (.005+.011*ramp(1.50,1.37,cy))
        # Soften abrupt turns in the silhouette without shifting the parting
        # or narrowing the cards. Filter across sections, not across the width.
        for v in (x,z):
            line = np.bincount(k,v[ids])/np.bincount(k)
            smooth = line.copy()
            for _ in range(2):
                smooth[1:-1] += .23*np.diff(smooth,n=2)
            v[ids] += (smooth-line)[k]*ramp(1.69,1.555,cy)
    x *= 1.0 + .026*ramp(1.48,1.65,y)
    # Shorten only the ends, leaving roots and shoulder contact unchanged.
    y += .004*ramp(1.60,1.69,y)
    y += np.maximum(1.385-y,0) * (.25 + .10*seed)
    wave = np.sin(t*10+seed*29) + .37*np.sin(t*19+seed*41)
    x += wave*t*t*.012
    z += np.sin(t*13+seed*19)*t*t*.006
    return np.column_stack([x,y,z])


def unit(v):
    return v / np.maximum(np.linalg.norm(v,axis=1,keepdims=True), 1.e-8)


for mesh in doc["meshes"]:
    for prim in mesh["primitives"]:
        mat = doc["materials"][prim["material"]]["name"]
        if mat == "skin_body":
            continue
        attr = prim["attributes"]
        p = view(attr["POSITION"])
        original = p.copy()
        pos = groom(p, view(attr["COLOR_0"]), view(prim["indices"]).reshape(-1,3)) if mat == "hair" else sculpt(mat,p)
        # Blender recomputes the ribbon normals for the new part. For the face
        # transport split normals through the sculpt to avoid visible UV seams.
        geo = bpy.data.meshes.new(mat)
        geo.from_pydata(pos.tolist(), [], view(prim["indices"]).reshape(-1,3).tolist())
        geo.update()
        assert len(geo.vertices) == len(p)
        geo.vertices.foreach_get("co", p.ravel())
        normal = view(attr["NORMAL"])
        tangent = view(attr["TANGENT"])[:,:3]
        if mat == "hair":
            smooth = np.empty_like(normal)
            geo.vertices.foreach_get("normal", smooth.ravel())
            normal[:] = unit(.18*smooth+.82*normal)
        else:
            bitangent = np.cross(normal,tangent)
            along = sculpt(mat,original+tangent*.0001)-p
            across = sculpt(mat,original+bitangent*.0001)-p
            normal[:] = unit(np.cross(along,across))
            tangent[:] = unit(along)
        tangent[:] = unit(tangent-normal*(normal*tangent).sum(axis=1,keepdims=True))
        assert np.isfinite(p).all() and np.isfinite(normal).all()
        acc = doc["accessors"][attr["POSITION"]]
        acc.update(min=p.min(axis=0).tolist(),max=p.max(axis=0).tolist())
        if mat == "skin_head":
            # Rest coordinates in vertex color for procedural skin details.
            face = np.clip((original-[0,1.54,.06])/[.21,.38,.24]+.5,0,1)
        bpy.data.meshes.remove(geo)

# Add a new buffer view rather than replacing any of the rig's UVs.
rgb = np.column_stack([face,np.ones(len(face))])
raw = np.round(rgb*65535).astype("<u2").tobytes()
doc["meshes"][0]["primitives"][0]["attributes"]["COLOR_0"] = len(doc["accessors"])
doc["accessors"].append(dict(bufferView=len(doc["bufferViews"]),componentType=5123,
                            type="VEC4",count=len(face),normalized=True))
doc["bufferViews"].append(dict(buffer=0,byteOffset=len(blob),byteLength=len(raw),target=34962))
data = bytes(blob)+raw
doc["buffers"][0]["byteLength"] = len(data)
header = json.dumps(doc,separators=(",",":")).encode()
header += b" "*(-len(header)%4)
dst = root/"look7/anya.glb"
dst.parent.mkdir(exist_ok=True)
dst.write_bytes(struct.pack("<4sIII4s",b"glTF",2,28+len(header)+len(data),len(header),b"JSON")
                + header + struct.pack("<I4s",len(data),b"BIN\0") + data)
print("Saved",dst)
