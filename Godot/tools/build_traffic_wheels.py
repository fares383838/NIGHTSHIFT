"""Split the original traffic LODs into a body and four steerable wheel meshes."""

import json
import struct
from collections import defaultdict
from pathlib import Path


ASSETS = Path(__file__).resolve().parents[1] / "assets"
# Front station, rear station, approximate half track and tire radius in metres.
MODELS = {
    "GolfR2019TrafficMobile": (1.275, -1.365, .755, .312),
    "SkylineR34Traffic": (1.375, -1.285, .709, .324),
    "SilviaS14Traffic": (1.285, -1.225, .706, .324),
    "Porsche930Traffic": (1.225, -1.05, .757, .319),
}


def components(points, triangles):
    parents = list(range(len(points)))
    welded = {}

    def root(index):
        while index != parents[index]:
            parents[index] = parents[parents[index]]
            index = parents[index]
        return index

    for index, point in enumerate(points):
        parents[index] = welded.setdefault(tuple(round(p, 4) for p in point), index)
    for a, b, c in triangles:
        parents[root(b)] = root(a)
        parents[root(c)] = root(a)
    groups = defaultdict(list)
    for triangle in triangles:
        groups[root(triangle[0])].append(triangle)
    return groups.values()


def split(name, dimensions):
    source = (ASSETS / f"{name}.glb").read_bytes()
    json_size = struct.unpack_from("<I", source, 12)[0]
    doc = json.loads(source[20:20 + json_size])
    data = bytearray(source[28 + json_size:])
    front, rear, track, radius = dimensions
    stations = {"FL": (track, front), "FR": (-track, front),
                "RL": (track, rear), "RR": (-track, rear)}
    wheel_parts = defaultdict(list)

    def read(index):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        count = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[accessor["type"]]
        symbol = {5123: "H", 5125: "I", 5126: "f"}[accessor["componentType"]]
        codec = struct.Struct("<" + symbol * count)
        return list(codec.iter_unpack(data[start:start + accessor["count"] * codec.size]))

    def store(values, kind, component, target):
        data.extend(bytes(-len(data) % 4))
        start = len(data)
        symbol = "I" if component == 5125 else "f"
        codec = struct.Struct("<" + symbol * len(values[0]))
        for value in values:
            data.extend(codec.pack(*value))
        views = doc["bufferViews"]
        views.append({"buffer": 0, "byteOffset": start, "byteLength": len(data) - start, "target": target})
        result = {"bufferView": len(views) - 1, "type": kind, "componentType": component, "count": len(values)}
        if kind == "VEC3" and target == 34962:
            result["min"] = [min(axis) for axis in zip(*values)]
            result["max"] = [max(axis) for axis in zip(*values)]
        doc["accessors"].append(result)
        return len(doc["accessors"]) - 1

    for mesh in doc["meshes"]:
        retained = []
        for primitive in mesh["primitives"]:
            material = doc["materials"][primitive["material"]]["name"]
            if material not in {"TrafficMetal", "TrafficTrim", "GolfGolfGolftire", "GolfGolfGolfrimBC"}:
                retained.append(primitive)
                continue
            attrs = primitive["attributes"]
            points = read(attrs["POSITION"])
            indices = [index for index, in read(primitive["indices"])]
            triangles = list(zip(indices[::3], indices[1::3], indices[2::3]))
            rest = []
            for group in components(points, triangles):
                unique = {index for triangle in group for index in triangle}
                axes = list(zip(*(points[index] for index in unique)))
                minimum = list(map(min, axes))
                maximum = list(map(max, axes))
                for wheel, (x, z) in stations.items():
                    if (minimum[0] * x > 0 and maximum[0] * x > 0
                            and max(abs(minimum[0] - x), abs(maximum[0] - x)) < .23
                            and max(abs(minimum[2] - z), abs(maximum[2] - z)) < radius + .025
                            and minimum[1] > -.045 and maximum[1] < radius * 2.0 + .035):
                        wheel_parts[wheel].append((primitive, group))
                        break
                else:
                    rest.extend(group)
            if rest:
                retained.append({**primitive, "indices": store([(i,) for tri in rest for i in tri],
                                                                 "SCALAR", 5125, 34963)})
        mesh["primitives"] = retained

    for wheel, (x, z) in stations.items():
        assert sum(len(triangles) for _, triangles in wheel_parts[wheel]) >= 45, (name, wheel)
        center = (x, radius, z)
        primitives = []
        for original, triangles in wheel_parts[wheel]:
            # Combine components using the same original material and attribute buffers.
            existing = next((item for item in primitives if item[0] is original), None)
            if existing:
                existing[1].extend(triangles)
            else:
                primitives.append((original, list(triangles)))
        built = []
        for original, triangles in primitives:
            unique = sorted({i for triangle in triangles for i in triangle})
            remap = {index: slot for slot, index in enumerate(unique)}
            attrs = {}
            for channel, accessor in original["attributes"].items():
                values = read(accessor)
                chosen = [values[index] for index in unique]
                if channel == "POSITION":
                    chosen = [tuple(p - c for p, c in zip(point, center)) for point in chosen]
                attrs[channel] = store(chosen, doc["accessors"][accessor]["type"], 5126, 34962)
            index_values = [(remap[i],) for tri in triangles for i in tri]
            built.append({"attributes": attrs, "material": original["material"],
                          "indices": store(index_values, "SCALAR", 5125, 34963)})
        label = f"TrafficWheel{wheel}"
        doc["meshes"].append({"name": label, "primitives": built})
        doc["nodes"].append({"name": label, "mesh": len(doc["meshes"]) - 1, "translation": center})
        doc["scenes"][doc["scene"]]["nodes"].append(len(doc["nodes"]) - 1)
        print(name, wheel, sum(len(group) for _, group in primitives))
    assert all(mesh["primitives"] for mesh in doc["meshes"])
    data.extend(bytes(-len(data) % 4))
    doc["buffers"][0]["byteLength"] = len(data)
    encoded = json.dumps(doc, separators=(",", ":")).encode()
    encoded += b" " * (-len(encoded) % 4)
    target = ASSETS / f"{name.removesuffix('Mobile')}Wheels.glb"
    target.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(encoded) + len(data))
                       + struct.pack("<I4s", len(encoded), b"JSON") + encoded
                       + struct.pack("<I4s", len(data), b"BIN\0") + data)


if __name__ == "__main__":
    for model, dimensions in MODELS.items():
        split(model, dimensions)
