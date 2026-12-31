"""Package the portable Bloomwild project with a verified SHA256 manifest."""
import argparse
import hashlib
from pathlib import Path, PurePosixPath
import os
import tempfile
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
PREFIX = "Bloomwild/"
INCLUDE = (
    "README.md", "BUILD.md",
    "Blender/*.py", "Blender/*.blend",
    "Audio/design.py", "Audio/resonance.py", "Audio/foley.py", "Audio/deepsound.py", "Audio/highwood.py", "Audio/sessions/*.wav",
    "tools/source/**/*.ts", "tools/atlas.ts", "tools/generate.ts",
    "tools/package.json", "tools/package-lock.json",
    "tools/qa.py", "tools/check_bundle.py", "tools/source_bundle.py",
    "Godot/**/*",
)
# No local settings, import caches, build products or credentials.
FORMATS = {
    ".bio", ".cfg", ".dat", ".hdr", ".gd", ".gdshader", ".gdshaderinc", ".godot",
    ".import", ".jpg", ".json", ".map", ".mp3", ".ogg", ".png", ".res",
    ".svg", ".tscn", ".ttf", ".txt", ".uid", ".wav", ".webp", ".md",
}
ALREADY_COMPRESSED = {".mp3", ".ogg", ".webp", ".jpg", ".png"}
REQUIRED = {
    "Godot/project.godot", "Godot/bloomwild.gd", "Godot/export_presets.cfg",
    *("Godot/sound/interludes/" + name + ".mp3" for name in ("atelier", "crag", "hollow", "homeward", "lanterns", "veil")),
    "Godot/art/shoals/currents.dat", "Godot/assets/catalog/island.json", "Godot/assets/catalog/orchard.json",
    "Blender/Starfall.blend", "Blender/Anatomy.blend", "Blender/Field Guide.blend",
    "Blender/windwater.py", "Godot/art/highlands/windwater.dat",
    "Blender/Chert.blend", "Blender/chert.py", "Blender/chert_studio.py", "Godot/art/chert.dat",
    "Audio/deepsound.py", "Godot/sound/landscape/downcurrent.dat",
    "Audio/highwood.py", "Godot/sound/landscape/highwood.dat", "Godot/sound/branches.json", "Godot/sound/highwood.gd",
    "Blender/refractor.py", "Godot/art/focusing.dat", "Blender/Reef.blend", "Godot/world/reef.gd",
    "Godot/world/deepbells.gd", "Godot/simulation/tidebells.gd", "Godot/shaders/blowhole.gdshader",
    "Blender/Suncup.blend", "Blender/heartreef.py", "Godot/art/suncup.dat",
    "Blender/Shell gardens.blend", "Godot/art/nacre.dat",
    "Blender/Paws.blend", "Blender/Pollinators.blend", "Blender/Aquatic.blend", "tools/package-lock.json",
    "Blender/Highlands.blend", "Blender/Ford.blend", "Blender/Ridgeback.blend", "Blender/Titans.blend",
    "Audio/design.py", "Audio/resonance.py", "Audio/foley.py", "README.md", "BUILD.md",
    "Godot/sound/foley.dat", "Godot/sound/calls.json", "Godot/sound/phrasing.json", "Godot/art/highlands/folds.dat", "Godot/art/highlands/relief.dat",
}


def inventory():
    found = {}
    for pattern in INCLUDE:
        for path in ROOT.glob(pattern):
            name = path.relative_to(ROOT)
            if not path.is_file() or any(s.startswith(".") for s in name.parts):
                continue
            if name.parts[0] == "Godot":
                if path.suffix not in FORMATS or (path.suffix == ".cfg" and path.name != "export_presets.cfg"):
                    raise ValueError(f"Unexpected project file {name}, review before including")
            if path.is_symlink() or not path.resolve().is_relative_to(ROOT):
                raise ValueError(f"External reference in {name}")
            key = name.as_posix()
            if any(c in key for c in "\n\r\\:"):
                raise ValueError(f"Invalid file name {key}")
            found[key] = path
    missing = REQUIRED - set(found)
    if missing:
        raise ValueError(f"Missing sources {sorted(missing)}")
    if len({k.casefold() for k in found}) != len(found):
        raise ValueError("Source paths collide on a case insensitive volume")
    return dict(sorted(found.items()))


def write(archive, name, data):
    meta = ZipInfo(PREFIX + name)
    meta.create_system = 3
    meta.external_attr = 0o100644 << 16
    method = ZIP_STORED if PurePosixPath(name).suffix in ALREADY_COMPRESSED else ZIP_DEFLATED
    archive.writestr(meta, data, compress_type=method, compresslevel=4)


def verify(path, hashes):
    with ZipFile(path) as z:
        names = z.namelist()
        if len(names) != len(hashes) + 1 or len(set(names)) != len(names):
            raise ValueError("Unexpected archive inventory")
        sums = z.read(PREFIX + "SHA256SUMS").decode().splitlines()
        if sums != [f"{digest}  {key}" for key, digest in hashes.items()]:
            raise ValueError("Manifest mismatch in ZIP")
        for name, value in hashes.items():
            data = z.read(PREFIX + name)
            if hashlib.sha256(data).hexdigest() != value:
                raise ValueError(f"Checksum mismatch for {name}")


def pack(dest):
    sources = inventory()
    dest = dest.resolve()
    if dest.suffix.lower() != ".zip":
        raise ValueError("Choose a ZIP filename")
    dest.parent.mkdir(parents=True, exist_ok=True)
    hashes = {}
    total = 0
    with tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        target = Path(tmp) / dest.name
        with ZipFile(target, "w") as z:
            for key, path in sources.items():
                data = path.read_bytes()
                total += len(data)
                write(z, key, data)
                hashes[key] = hashlib.sha256(data).hexdigest()
            sums = "".join(f"{digest}  {key}\n" for key, digest in hashes.items())
            write(z, "SHA256SUMS", sums.encode())
        verify(target, hashes)
        os.replace(target, dest)
    print(f"Verified {len(hashes)} files, {total} bytes extracted, {dest.stat().st_size} bytes compressed")
    with dest.open("rb") as fh:
        print(hashlib.file_digest(fh, "sha256").hexdigest(), dest.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", nargs="?", type=Path, default=ROOT/"build"/"Bloomwild-source.zip")
    pack(parser.parse_args().output)

