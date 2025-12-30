"""Prepare the two color and wind charts for the game during export.

Run after exporting vegetation from Blender. Only files in art/botany
change. Batch outputs are interchangeable across Mac and Linux.
"""
import struct
from pathlib import Path
import numpy as np

LIBRARY = Path(__file__).resolve().parents[1] / 'Godot' / 'art' / 'botany'
HEADER = struct.Struct('<4sII')


def arrays(raw):
    version, count, index_count = HEADER.unpack_from(raw)
    bytes_per_vertex = {b'BIO3': 64, b'BIO4': 56}[version]
    if len(raw) != HEADER.size + count * bytes_per_vertex + index_count * 4:
        raise ValueError("Unexpected mesh size")
    if not count or not index_count or index_count % 3:
        raise ValueError("Empty or incomplete surface")
    off = HEADER.size

    def read(width):
        nonlocal off
        data = np.frombuffer(raw, '<f4', count*width, off).reshape(count, width)
        off += data.nbytes
        return data

    vertices = read(3)
    normals = read(3)
    if version == b'BIO3':
        tints = read(3)
        pigments = read(3)
        if np.any(pigments):
            raise ValueError("Alternate pigments need BIO3")
        wind = read(4)
    else:
        rgba = read(4)
        if not np.all(rgba[:, 3] == 1):
            raise ValueError("Expected opaque vertex colors")
        tints = rgba[:, :3]
        ordinary, alternate = read(2), read(2)
        wind = np.empty((count, 4), '<f4')
        wind[:, [0, 3]] = ordinary
        wind[:, 1:3] = alternate
    indices = np.frombuffer(raw, '<i4', index_count, off).reshape(-1, 3)
    if np.min(indices) < 0 or np.max(indices) >= count:
        raise ValueError("Broken face index")
    return vertices, normals, tints, wind, indices


def encode(data):
    vertices, normals, tints, wind, indices = data
    count = len(vertices)
    rgba = np.ones((count, 4), '<f4')
    rgba[:, :3] = tints
    # These are the exact five packed arrays that RenderingServer needs.
    return b''.join([
        HEADER.pack(b'BIO4', count, indices.size),
        vertices.tobytes(), normals.tobytes(), rgba.tobytes(),
        wind[:, [0, 3]].tobytes(), wind[:, 1:3].tobytes(), indices.tobytes(),
    ])


def prepare(folder=LIBRARY):
    converted = count = previous = current = total = 0
    for path in sorted(folder.glob('*.bio')):
        raw = path.read_bytes()
        data = arrays(raw)
        compact = encode(data)
        decoded = arrays(compact)
        if any(not np.array_equal(src, dest) for src, dest in zip(data, decoded)):
            raise ValueError(f"{path} failed to round trip")
        if raw != compact:
            temp = path.with_suffix('.bio.pending')
            temp.write_bytes(compact)
            temp.replace(path)
            converted += 1
        count += 1
        previous += len(raw)
        current += len(compact)
        total += len(data[0])
    if not count:
        raise FileNotFoundError(f"No botanical library under {folder}")
    print(f"{count} meshes checked. {total:,} vertices. "
          f"{converted} repacked. {previous:,} to {current:,} bytes.")


if __name__ == '__main__':
    prepare()
