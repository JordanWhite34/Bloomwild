"""Check a Bloomwild macOS export without unpacking it. Requires only Python 3.

Pass --project PATH to compare the exported resources with a Godot source tree.
The checks establish internal consistency. Only macOS can assess Gatekeeper,
developer identity, notarization and a real launch.
"""
import argparse
import hashlib
import json
import math
from pathlib import Path, PurePosixPath
import plistlib
import re
import stat
import struct
import zipfile


ROOT = "Bloomwild.app/Contents/"
PACK = "Resources/Bloomwild.pck"
BUNDLE_ID = "games.bloomwild.creature"
CPUS = {0x0100000C: "arm64", 0x01000007: "x86_64"}
HASHES = {1: hashlib.sha1, 2: hashlib.sha256, 3: hashlib.sha256, 4: hashlib.sha384}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def safe_path(name):
    path = PurePosixPath(name)
    require(name and not path.is_absolute() and ".." not in path.parts
            and "\\" not in name, "Invalid archive path: " + name)


def check_directory(code, directory, special, label):
    # A Mach-O CodeDirectory records one digest per executable page.
    # Its negative slots bind Info.plist, CodeResources and the signing metadata.
    (_, length, version, flags, hashes, ident, nspecial, pages, limit,
     width, kind, _, exponent) = struct.unpack_from(">9I4B", directory)
    require(kind in HASHES and width == {1: 20, 2: 32, 3: 20, 4: 48}[kind],
            label + ": unsupported code digest")
    digest = HASHES[kind]
    require(bytes(directory[ident:ident + len(BUNDLE_ID) + 1]) == BUNDLE_ID.encode() + b"\0",
            label + ": code and bundle identifiers differ")
    if version >= 0x20300 and limit == 0:
        limit, = struct.unpack_from(">Q", directory, 56)
    require(limit == len(code) and 0 < exponent <= 30,
            label + ": signature does not cover the executable")
    step = 1 << exponent
    require(pages == (limit + step - 1) // step and hashes + pages * width <= length
            and nspecial >= 3 and hashes >= nspecial * width,
            label + ": invalid page or metadata count")
    for slot in range(1, nspecial + 1):
        start = hashes - slot * width
        expected = digest(special[slot]).digest()[:width] if slot in special else bytes(width)
        require(directory[start:start + width] == expected,
                f"{label}: signed metadata mismatch in slot {slot}")
    for index in range(pages):
        start = hashes + index * width
        page = code[index * step:(index + 1) * step]
        require(directory[start:start + width] == digest(page).digest()[:width],
                f"{label}: executable checksum mismatch on page {index}")
    return pages, bool(flags & 2)


def check_signature(code, signature, info, resources, label):
    magic, length, count = struct.unpack_from(">3I", signature)
    require(magic == 0xFADE0CC0 and 12 + 8 * count <= length <= len(signature),
            label + ": invalid embedded signature")
    special = {1: info, 3: resources}
    directories = []
    for index in range(count):
        slot, offset = struct.unpack_from(">2I", signature, 12 + index * 8)
        tag, size = struct.unpack_from(">2I", signature, offset)
        require(offset >= 12 + 8 * count and size >= 8 and offset + size <= length,
                label + ": invalid signature entry")
        blob = signature[offset:offset + size]
        if tag == 0xFADE0C02:
            directories.append(blob)
        elif slot < 0x1000:
            require(slot not in special, label + ": duplicate signed metadata")
            special[slot] = blob
    require(directories, label + ": missing code directory")
    results = [check_directory(code, cd, special, label) for cd in directories]
    signing = "ad hoc" if any(adhoc for _, adhoc in results) else "identity unverified"
    print(f"{label} Mach-O, {results[0][0]:,} pages checked against "
          f"{len(results)} code directories, signing {signing}")


def check_executable(data, info, resources):
    magic, count = struct.unpack_from(">II", data)
    require(magic == 0xCAFEBABE and 1 <= count <= len(CPUS), "Expected a universal Mac executable")
    seen = set()
    for index in range(count):
        cpu, _, base, size, _ = struct.unpack_from(">5I", data, 8 + index * 20)
        require(cpu in CPUS and cpu not in seen, "Unexpected or duplicate Mac architecture")
        seen.add(cpu)
        label = CPUS[cpu]
        require(size > 16_000_000 and base + size <= len(data), label + ": incomplete executable")
        image = memoryview(data)[base:base + size]
        magic, arch, _, filetype, commands, command_size, _, _ = struct.unpack_from("<8I", image)
        require(magic == 0xFEEDFACF and arch == cpu and filetype == 2,
                label + ": invalid Mach-O header")
        pos = 32
        end = pos + command_size
        found = False
        for _ in range(commands):
            cmd, n = struct.unpack_from("<II", image, pos)
            require(n >= 8 and pos + n <= end <= size, label + ": invalid load command")
            if cmd == 0x1D:  # LC_CODE_SIGNATURE
                offset, length = struct.unpack_from("<II", image, pos + 8)
                require(not found and n >= 16 and end <= offset and offset + length <= size,
                        label + ": invalid signature location")
                check_signature(image[:offset], image[offset:offset + length], info, resources, label)
                found = True
            pos += n
        require(found and pos == end, label + ": missing signature or incomplete load commands")
    require(0x0100000C in seen, "Missing Apple Silicon executable")


def compare_project(project, entries):
    require((project / "project.godot").is_file(), "Expected a Godot project at " + str(project))
    missing, changed = [], []
    for source in project.rglob("*"):
        rel = source.relative_to(project)
        if rel.parts[0] == "tests" or any(x.startswith(".") for x in rel.parts):
            continue
        if source.suffix in (".uid", ".cfg", ".godot", ".import") or not source.is_file():
            continue
        name = rel.as_posix()
        if not any(name + suffix in entries for suffix in ("", ".remap", ".import")):
            missing.append(name)
        elif name in entries and entries[name] != source.read_bytes():
            changed.append(name)
    problems = []
    for problem, names in (("missing from export", missing), ("changed since export", changed)):
        if names:
            problems.append(f"{len(names)} project files {problem}: {', '.join(sorted(names)[:5])}")
    require(not problems, "\n".join(problems))
    print("All project resources present. Unconverted asset contents match the source.")


def verify_call_bank(entries):
    bank = json.loads(bytes(entries["sound/calls.json"]))
    required = set("stone hollow horn trumpet tide snarl air reed rattle click purr titan hawk".split())
    require(isinstance(bank, dict) and required <= bank.keys(), "Missing a voice profile")
    for tag, profile in bank.items():
        require(isinstance(profile, dict), "Invalid profile for " + tag)
        path = "sound/effects/v_" + tag + ".wav.import"
        require(path in entries, "Missing call audio: " + path)
        duration = profile.get("seconds")
        levels = profile.get("level")
        require(isinstance(duration, (int, float)) and math.isfinite(duration) and 0 < duration < 60,
                "Invalid call duration: " + tag)
        require(isinstance(levels, list) and len(levels) > 2 and any(levels)
                and all(type(x) is int and 0 <= x <= 255 for x in levels),
                "Invalid mouth animation: " + tag)
    print(f"Verified {len(bank)} voice profiles, audio references and mouth animation curves")


def verify_foley(data, phrases, profiles):
    require(len(data) > 16, "Missing gameplay sounds")
    magic, size, rate, payload = struct.unpack_from("<4sIII", data)
    require(magic == b"FOL3" and rate == 24000 and 16 + size + payload == len(data), "Invalid Foley header")
    items = json.loads(bytes(data[16:size+16]))
    require(isinstance(items, dict) and items, "Missing Foley index")
    offset = 0
    for tag, (start, length, channels, loop) in items.items():
        require(start == offset and channels in (1, 2) and loop in (0, 1)
                and length >= 96 and length % (channels*2) == 0, "Invalid clip: " + tag)
        offset += length
    require(offset == payload, "Truncated Foley samples")
    notes = json.loads(bytes(phrases))
    required = {"song_" + voice + str(i) for voice in json.loads(bytes(profiles)) for i in range(3)}
    require(isinstance(notes, dict) and set(notes) == required, "Missing or unexpected call phrases")
    for name, curve in notes.items():
        require(name in items and isinstance(curve, dict), "Missing phrase audio or motion for " + name)
        _, size, channels, looping = items[name]
        seconds = curve.get("seconds")
        levels = curve.get("level")
        require(not looping and isinstance(seconds, (int, float))
                and abs(seconds - size / (rate * 2 * channels)) <= 1 / rate,
                "Wrong vocal duration for " + name)
        require(isinstance(levels, list) and len(levels) > 2 and any(levels)
                and all(type(x) is int and 0 <= x <= 255 for x in levels),
                "Invalid vocal response for " + name)
    print(f"Verified {len(items)} gameplay recordings at {rate} Hz and {len(notes)} song envelopes")


def check_pack(data, project=None):
    # Godot 4.7 stores a directory after the file data. Entry offsets are
    # relative to the data area. MD5 is the checksum specified by this format.
    magic, version, major, minor, patch, flags, base, index = struct.unpack_from("<4s5I2Q", data)
    require(magic == b"GDPC" and version == 4 and flags == 2 and 40 <= base < index < len(data),
            "Expected a plain, self-contained Godot v4 pack")
    count, = struct.unpack_from("<I", data, index)
    pos = index + 4
    entries = {}
    view = memoryview(data)
    for _ in range(count):
        length, = struct.unpack_from("<I", data, pos)
        pos += 4
        require(0 < length <= 4096 and pos + length + 36 <= len(data), "Invalid pack entry")
        name = data[pos:pos + length].rstrip(b"\0").decode("utf-8")
        safe_path(name)
        pos += length
        offset, size, checksum, entry_flags = struct.unpack_from("<QQ16sI", data, pos)
        pos += 36
        start = base + offset
        require(name not in entries and entry_flags == 0 and start + size <= index,
                "Duplicate or invalid pack entry: " + name)
        require(not name.startswith("tests/"), "Test resource in release: " + name)
        body = view[start:start + size]
        require(hashlib.md5(body).digest() == checksum, "Godot checksum mismatch: " + name)
        entries[name] = body
    for name in ("project.binary", "assets/terrain/island.map", "assets/catalog/island.json",
                 "assets/catalog/wilds.json", "assets/catalog/orchard.json", "scenes/bloomwild.tscn.remap", "simulation/wild.gd.remap",
                 "sound/foley.dat", "sound/foley_bank.gd.remap", "sound/calls.json", "sound/phrasing.json", "sound/call.gd.remap", "actors/growth.gd.remap",
                 "art/nacre.dat", "art/suncup.dat", "world/deepbells.gd.remap", "simulation/tidebells.gd.remap", "world/suncup.gd.remap", "world/reef.gd.remap", "world/valves.gd.remap", "art/focusing.dat", "sound/landscape/downcurrent.dat",
                 "sound/landscape/highwood.dat", "sound/branches.json", "sound/highwood.gd.remap",
                 "world/pelagic.gd.remap", "simulation/downcurrent.gd.remap", "ui/dive_meter.gd.remap",
                 "art/highlands/windwater.dat", "art/highlands/relief.dat", "art/highlands/canopy.dat", "art/highlands/field.dat"):
        require(name in entries, "Missing startup resource: " + name)
    for stem in ("atelier", "crag", "hollow", "homeward", "lanterns", "veil"):
        name = "sound/interludes/" + stem + ".mp3.import"
        require(name in entries, "Missing landscape music: " + stem)
    verify_call_bank(entries)
    verify_foley(entries["sound/foley.dat"], entries["sound/phrasing.json"], entries["sound/calls.json"])
    settings = bytes(entries["project.binary"])
    for name in (b"res://scenes/bloomwild.tscn", b"res://simulation/wild.gd"):
        require(name in settings, "Missing startup setting: " + name.decode())
    links = 0
    for name, body in entries.items():
        if name.endswith((".import", ".remap")):
            paths = re.findall(rb'(?m)^path(?:\.\w+)?="res://([^"]+)"', body)
            require(paths, "No exported target for " + name)
            for target in paths:
                require(target.decode() in entries, "Missing target for " + name + ": " + target.decode())
                links += 1
    print(f"Godot {major}.{minor}.{patch} pack, {count:,} files and {links:,} resource links verified")
    if project is not None:
        compare_project(Path(project), entries)


def verify(app, project=None):
    with zipfile.ZipFile(app) as archive:
        names = archive.namelist()
        require(len(set(names)) == len(names), "Duplicate ZIP entry")
        for name in names:
            safe_path(name)
        # ZipFile verifies the CRC on each full read. Only test leftover files
        # separately, so we don't have to decompress the game and engine twice.
        unread = set(names)

        def read(name):
            unread.discard(name)
            return archive.read(name)

        info = read(ROOT + "Info.plist")
        plist = plistlib.loads(info)
        exe = ROOT + "MacOS/" + plist["CFBundleExecutable"]
        require(plist["CFBundleIdentifier"] == BUNDLE_ID, "Unexpected bundle identifier")
        require(archive.getinfo(exe).external_attr >> 16 & stat.S_IXUSR, "Missing executable permission")
        require(read(ROOT + "Resources/icon.icns")[:4] == b"icns", "Invalid Mac icon")
        plistlib.loads(read(ROOT + "Resources/PrivacyInfo.xcprivacy"))
        limits = plist["LSMinimumSystemVersionByArchitecture"]
        require("arm64" in limits, "Missing minimum macOS for Apple Silicon")
        version = plist["CFBundleVersion"]
        short = plist.get("CFBundleShortVersionString", "")
        require(short and (version == short or version.startswith(short + ".")), "Bundle version mismatch")
        print("Minimum macOS", limits, "version", version)
        resources = read(ROOT + "_CodeSignature/CodeResources")
        check_executable(read(exe), info, resources)
        seals = plistlib.loads(resources)["files2"]
        require(PACK in seals, "Game data missing from signed resources")
        for name in names:
            if name.startswith(ROOT + "Resources/") and not name.endswith("/"):
                require(name[len(ROOT):] in seals, "Unsigned game resource: " + name)
        for name, entry in seals.items():
            body = read(ROOT + name)
            require(hashlib.sha256(body).digest() == entry["hash2"], "Resource mismatch: " + name)
            if name == PACK:
                require(len(body) > 90_000_000, "Unexpectedly small game pack")
                check_pack(body, project)
        for name in unread:
            archive.read(name)
        print("All resource checksums verified. Game data", archive.getinfo(ROOT + PACK).file_size, "bytes")
        print("Gatekeeper, notarization and launch still require a Mac.")
    return True


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path, help="Bloomwild-Mac.zip")
    parser.add_argument("--project", type=Path, help="Optional path to the Godot project directory")
    args = parser.parse_args()
    try:
        verify(args.app, args.project)
    except (OSError, KeyError, ValueError, struct.error, zipfile.BadZipFile, plistlib.InvalidFileException) as exc:
        parser.exit(1, f"Bundle check failed: {exc}\n")
