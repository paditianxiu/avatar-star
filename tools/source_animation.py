"""Read the original skeleton/animation formats and preserve them in glTF.

The client samples .anim tracks at 96 Hz (AnimationTrack::GetFrameRate).
Mesh palettes are local name tables, not indices into the complete skeleton.
"""
from __future__ import annotations

import struct
from pathlib import Path

import numpy as np

FPS = 96.0


def read_skeleton(path: Path) -> list[dict]:
    data = path.read_bytes()
    magic, count = struct.unpack_from("<II", data)
    assert magic == 0x600
    offset = 16  # Skip the virtual root; parent indices include that root.
    bones = []
    for _ in range(count - 1):
        parent, length = struct.unpack_from("<iI", data, offset)
        offset += 8
        name = data[offset:offset + length].decode().rstrip("\0")
        offset += length
        bones.append({"name": name, "parent": parent - 1})
    transforms = struct.unpack_from("<I", data, offset)[0]
    assert transforms == count
    offset += 32
    for bone in bones:
        values = struct.unpack_from("<7f", data, offset)
        offset += 28
        bone["translation"] = list(values[:3])
        q = np.array(values[3:])
        bone["rotation"] = (q / np.linalg.norm(q)).tolist()
    return bones


def transform_matrix(position, rotation):
    x, y, z, w = rotation
    matrix = np.eye(4)
    matrix[:3, :3] = [
        [1 - 2*y*y - 2*z*z, 2*x*y - 2*z*w, 2*x*z + 2*y*w],
        [2*x*y + 2*z*w, 1 - 2*x*x - 2*z*z, 2*y*z - 2*x*w],
        [2*x*z - 2*y*w, 2*y*z + 2*x*w, 1 - 2*x*x - 2*y*y],
    ]
    matrix[:3, 3] = position
    return matrix


def bind_matrices(bones):
    matrices = []
    for bone in bones:
        matrix = transform_matrix(bone["translation"], bone["rotation"])
        if bone["parent"] >= 0:
            matrix = matrices[bone["parent"]] @ matrix
        matrices.append(matrix)
    return matrices


def read_animation(path: Path) -> dict[str, np.ndarray]:
    data = path.read_bytes()
    magic, count = struct.unpack_from("<II", data)
    assert magic == 0x500
    offset = 8
    tracks = {}
    for _ in range(count):
        length = struct.unpack_from("<I", data, offset)[0]
        offset += 4
        name = data[offset:offset + length].decode().rstrip("\0")
        offset += length
        frames, floats = struct.unpack_from("<II", data, offset)
        offset += 8
        assert floats == frames * 7, (path, name, frames, floats)
        values = np.frombuffer(data, dtype="<f4", count=floats, offset=offset).copy().reshape(frames, 7)
        values[:, 3:] /= np.linalg.norm(values[:, 3:], axis=1)[:, None]
        # q and -q are identical; use a continuous hemisphere for interpolation.
        for frame in range(1, frames):
            if np.dot(values[frame - 1, 3:], values[frame, 3:]) < 0:
                values[frame, 3:] *= -1
        tracks[name] = values
        offset += floats * 4
    return tracks


def accessor(document, binary, values, kind, component=5126, target=None):
    while len(binary) % 4:
        binary.append(0)
    array = np.asarray(values, dtype={5126: "<f4", 5123: "<u2", 5125: "<u4"}[component])
    view = {"buffer": 0, "byteOffset": len(binary), "byteLength": array.nbytes}
    if target is not None:
        view["target"] = target
    view_index = len(document["bufferViews"])
    document["bufferViews"].append(view)
    binary.extend(array.tobytes())
    result = {"bufferView": view_index, "componentType": component, "count": len(array), "type": kind}
    if kind in ("SCALAR", "VEC3") and component == 5126:
        result["min"] = np.atleast_1d(array.min(axis=0)).tolist()
        result["max"] = np.atleast_1d(array.max(axis=0)).tolist()
    index = len(document["accessors"])
    document["accessors"].append(result)
    return index


def add_rig(document, binary, bones):
    first = len(document["nodes"])
    for bone in bones:
        document["nodes"].append({key: bone[key] for key in ("name", "translation", "rotation")})
    roots = []
    for index, bone in enumerate(bones):
        parent = bone["parent"]
        if parent < 0:
            roots.append(first + index)
        else:
            document["nodes"][first + parent].setdefault("children", []).append(first + index)
    document["scenes"][0]["nodes"].extend(roots)
    inverses = [np.linalg.inv(matrix).T.reshape(16) for matrix in bind_matrices(bones)]
    inv_accessor = accessor(document, binary, inverses, "MAT4")
    skin_index = len(document.setdefault("skins", []))
    document["skins"].append({"name": "AvatarSkin", "inverseBindMatrices": inv_accessor,
                                 "joints": list(range(first, first + len(bones))), "skeleton": roots[0]})
    return skin_index, {bone["name"]: first + i for i, bone in enumerate(bones)}


def add_skin_attributes(document, binary, obj, palette, bones, fallback="head"):
    bone_ids = {bone["name"]: i for i, bone in enumerate(bones)}
    joints, weights = [], []
    vertex_count = len(obj["vertex_data"])
    # Some rigid weapon parts have no skin stream; bind them to their source part.
    for indices, source_weights in zip(obj.get("bone_indices", [[]] * vertex_count), obj.get("bone_weights", [[]] * vertex_count)):
        mapped = [(bone_ids[palette[index]], max(0.0, weight)) for index, weight in zip(indices, source_weights)
                  if weight > 0.00001 and index < len(palette) and palette[index] in bone_ids]
        if not mapped:
            mapped = [(bone_ids.get(fallback, 0), 1.0)]
        total = sum(weight for _, weight in mapped)
        joints.append([index for index, _ in mapped] + [0] * (4 - len(mapped)))
        weights.append([weight / total for _, weight in mapped] + [0.0] * (4 - len(mapped)))
    return {"JOINTS_0": accessor(document, binary, joints, "VEC4", 5123, 34962),
            "WEIGHTS_0": accessor(document, binary, weights, "VEC4", target=34962)}


def add_animation(document, binary, name, path, bone_nodes):
    add_animation_tracks(document, binary, name, read_animation(path), bone_nodes)


def add_animation_tracks(document, binary, name, tracks, bone_nodes):
    animation = {"name": name, "channels": [], "samplers": []}
    times = {}
    for bone, frames in tracks.items():
        if bone not in bone_nodes:
            continue
        count = len(frames)
        if count not in times:
            times[count] = accessor(document, binary, np.arange(count) / FPS, "SCALAR")
        for channel, values, kind in [("translation", frames[:, :3], "VEC3"), ("rotation", frames[:, 3:], "VEC4")]:
            output = accessor(document, binary, values, kind)
            sampler = len(animation["samplers"])
            animation["samplers"].append({"input": times[count], "output": output, "interpolation": "LINEAR"})
            animation["channels"].append({"sampler": sampler, "target": {"node": bone_nodes[bone], "path": channel}})
    document.setdefault("animations", []).append(animation)


def save_gltf(document, binary, path):
    import json
    path.parent.mkdir(parents=True, exist_ok=True)
    path.with_suffix(".bin").write_bytes(binary)
    document["buffers"] = [{"uri": path.with_suffix(".bin").name, "byteLength": len(binary)}]
    path.write_text(json.dumps(document, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
