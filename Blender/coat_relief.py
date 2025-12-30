#!/usr/bin/env python3
"""Build the periodic four-channel height map used by pelt.gdshader.

Run "python3 Blender/coat_relief.py" with NumPy, or use Blender in background
mode with "--python Blender/coat_relief.py" to use its bundled NumPy.
Treat RGBA as data. The channels store scales, hide, fur and contour feathers.
Import losslessly with mipmaps and no alpha border processing.
Positive U points to roots, negative U to tips.
"""
from pathlib import Path
import struct
import zlib

import numpy as np


SIZE = 512
OUTPUT = Path(__file__).resolve().parents[1] / "Godot/assets/materials/coat_relief.png"
rng = np.random.default_rng(22173)
v, u = np.indices((SIZE, SIZE), dtype=float) / SIZE


def ease(t):
    t = t.clip(0, 1)
    return t * t * (3 - 2 * t)


def sample(grid, x, y):
    height, width = grid.shape
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    wx, wy = ease(x - ix), ease(y - iy)
    a, b = ix % width, (ix + 1) % width
    c, d = iy % height, (iy + 1) % height
    return ((grid[c, a] * (1 - wx) + grid[c, b] * wx) * (1 - wy)
            + (grid[d, a] * (1 - wx) + grid[d, b] * wx) * wy)


def noise(nx, ny, x=u, y=v):
    return sample(rng.standard_normal((ny, nx)), x * nx, y * ny)


def cells(nx, ny, jitter, tip):
    # Curved Voronoi boundaries let one lip tuck under the next.
    x = u * nx + .074 * noise(5, 6) + .014 * noise(19, 23)
    y = v * ny + .062 * noise(6, 5) + .013 * noise(25, 22)
    seeds = rng.random((ny, nx, 4)) - .5
    best, runner = np.full_like(x, 20.), np.full_like(x, 20.)
    px, py, tint = np.zeros_like(x), np.zeros_like(y), np.zeros_like(x)
    for row in (-1, 0, 1):
        j = np.rint(y).astype(int) + row
        stagger = (j % 2) * .5
        for col in (-1, 0, 1):
            i = np.rint(x - stagger).astype(int) + col
            a, b, radius, pigment = seeds[j % ny, i % nx].transpose(2, 0, 1)
            dy = y - j + b * jitter
            dx = x - i - stagger + a * jitter - tip * dy ** 2
            d = dx ** 2 + .85 * dy ** 2 + radius * jitter * .19
            near = d < best
            runner = np.where(near, best, np.minimum(d, runner))
            px, py, tint = [np.where(near, val, prev) for val, prev in
                            ((dx, px), (dy, py), (pigment, tint))]
            best = np.minimum(best, d)
    return px, py, tint, runner - best


def layers(nx, ny, taper, feather=False):
    # Offset rows of convex plates. At each pixel keep the overlapping
    # tip nearest the head, and the distance to the next plate above it.
    x = u * nx + .097 * noise(5, 6) + .017 * noise(21, 18)
    y = v * ny + .071 * noise(6, 5) + .012 * noise(19, 23)
    if feather:
        x += .052 * noise(32, 103) + .047 * noise(17, 28)
        y += .021 * noise(37, 19)
    seeds = rng.random((ny, nx, 4)) - .5
    px = np.full_like(x, 4.)
    py, edge, tint = np.zeros_like(x), np.zeros_like(y), np.zeros_like(x)
    next_lip = np.full_like(x, 4.)
    for row in (-1, 0, 1):
        j = np.rint(y).astype(int) + row
        stagger = (j % 2) * .5
        for col in (-1, 0, 1):
            i = np.rint(x - stagger).astype(int) + col
            a, b, radius, pigment = seeds[j % ny, i % nx].transpose(2, 0, 1)
            dx, dy = x - i - stagger + .143 * a, y - j + .125 * b
            width = .794 + .127 * radius + taper * dx
            border = 1. - np.sqrt((dx / .913) ** 2 + (dy / width) ** 2)
            top = (dx < px) & (border >= 0.)
            px, py, edge, tint = [np.where(top, val, prev) for val, prev in
                                  ((dx, px), (dy, py), (border, edge), (pigment, tint))]
            next_lip = np.where((border < 0.) & (dx < -.3), np.minimum(-border, next_lip), next_lip)
    assert px.max() < 1
    return px, py, tint, edge, next_lip


def scales():
    x, y, tint, edge, cover = layers(9, 10, .088)
    keel = np.exp(-143 * (y - .122 * x * tint) ** 2)
    striae = noise(34, 174, u, v + .008 * x ** 2)
    face = .46 + .152 * tint - .195 * x - .166 * y ** 2 + .142 * keel
    shade = .36 * (1 - ease(cover / .173)) + .196 * (1 - ease(edge / .079))
    return face - shade + .028 * striae + .021 * noise(261, 253)


def hide():
    x, y, tint, edge = cells(25, 33, .86, .06)
    primary = 1 - ease(edge / .22)
    fine = 1 - ease(cells(56, 68, .91, .019)[3] / .32)
    fold = np.exp(-48 * noise(7, 17, u, v + .006 * noise(18, 12)) ** 2)
    pores = ease((noise(177, 184) - .61) * .78)
    return (.58 + .19 * tint - .093 * (x ** 2 + y ** 2) - .209 * primary
            - .14 * fine - .127 * fold - .146 * pores + .045 * noise(250, 252))


def fur():
    coat = .46 + .063 * noise(11, 73) + .048 * noise(26, 162)
    for _ in range(6800):
        x, y = rng.integers(SIZE, size=2)
        length = int(rng.triangular(37, 98, 209))
        offset = np.arange(length)
        t = offset / length
        row = y + t * rng.normal(0., 4.) + np.sin(np.pi * t) * rng.uniform(-2.6, 2.6)
        index = np.floor(row).astype(int) + np.arange(-3, 4)[:, None]
        width = rng.uniform(1.29, 2.95) * (1 - .69 * t)
        radius = (index - row) / width
        value = .4 + rng.uniform(-.229, .226) + .219 * t
        opacity = ease(1 - np.abs(radius) * .65) * ease(t * 6.) * ease((1 - t) * 6.)
        at = index % SIZE, (x - offset) % SIZE
        coat[at] += opacity * (value + .07 * radius - coat[at])
    wave = 2.8 * noise(6, 7) + .827 * noise(11, 15) + .497 * noise(26, 26)
    return sample(coat, u * SIZE, v * SIZE + wave)


def plumage():
    x, y, tint, edge, cover = layers(5, 8, .286, True)
    width = abs(y + .157 * tint * x - .061 * x * x)
    shaft = np.exp(-556 * width ** 2)
    vane = x + .976 * width + .973 * width ** 2 + .012 * noise(21, 34)
    barbs = noise(92, 18, vane / 5, v)
    shadow = .304 * (1 - ease(cover / .292)) + .113 * (1 - ease(edge / .077))
    return (.486 + .176 * tint - .212 * x - .196 * width + .247 * shaft
            - shadow + .164 * barbs + .098 * np.sin(77 * vane))


def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))


def build():
    grid = []
    for channel in (scales, hide, fur, plumage):
        h = channel()
        h = .5 + .151 * (h - h.mean()) / h.std()
        grid.append(np.rint(h * 255).clip(1, 254).astype(np.uint8))
    rows = np.stack(grid, axis=2)
    data = b"".join(b"\0" + row.tobytes() for row in rows)
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)
    OUTPUT.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                       + chunk(b"IDAT", zlib.compress(data, 9)) + chunk(b"IEND", b""))
    print(f"{OUTPUT.name}  {SIZE} x {SIZE}  {OUTPUT.stat().st_size} bytes")


if __name__ == "__main__":
    build()
