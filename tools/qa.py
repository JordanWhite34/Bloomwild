#!/usr/bin/env python3
"""Run Bloomwild's Godot 4.7.2 tests serially in a temporary project copy.

Use 'python3 tools/qa.py --quick' for campaign and pilot, or give scene names
such as 'python3 tools/qa.py pigment refit retreat transplant'. With no names,
run every listed test. Set GODOT_BIN if Godot is outside PATH and Applications.

The project copy and its import cache are removed after each run. --skip-import
requires a source project previously imported by the Godot editor.
Settings and logs are temporary. Pilot, hatch, arrival, stocks, move_controls, recovery and nursery write lineage 1.
Campaign writes lineage 2. Pilot, hatch, arrival and campaign make backups. Curator and editor
write the designs library. Each test starts with a fresh playtest folder.
All saves must be in the temporary playtest folder. Asset generators and the
graphics-only handles test are excluded. This does not check rendered pixels.
"""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time


# Require a terminal success message. Some scenes log failures and exit zero.
TESTS = {
    "water_organs": r"^Swim joints [1-9]\d* checks, 0 failures$",
    "stratus": r"^Atmospheric survey [1-9]\d* checks, 0 failures$",
    "body_shade": r"^Body shading [1-9]\d* checks, 0 failures$",
    "swim_rig": r"^Swimming [1-9]\d* checks, 0 failures$",
    "deepbells": r"^Deepbells [1-9]\d* checks, 0 failures$",
    "highwood": r"^Highwood [1-9]\d* checks, 0 failures$",
    "deepsound": r"^Reef audio [1-9]\d* checks, 0 failures$",
    "song_controls": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "deepwater": r"^Deep water [1-9]\d* checks, 0 failures$",
    "offering_route": r"^Offering routes [1-9]\d* checks, 0 failures$",
    "integument": r"^Surface anatomy [1-9]\d* checks, 0 failures$",
    "field_stream": r"^Field stream [1-9]\d* checks, 0 failures$",
    "voicebox": r"^Voicebox [1-9]\d* checks, 0 failures$",
    "crafted": r"^Crafted [1-9]\d* checks, 0 failures$",
    "bellow": r"^Bellow [1-9]\d* checks, 0 failures$",
    "collar": r"^Collar [1-9]\d* checks, 0 failures$",
    "territory": r"^Territory [1-9]\d* checks, 0 failures$",
    "plumage": r"^Plumage [1-9]\d* checks, 0 failures$",
    "posture": r"^Posture [1-9]\d* checks, 0 failures$",
    "markings": r"^Markings [1-9]\d* checks, 0 failures$",
    "locomotion": r"^Locomotion [1-9]\d* checks, 0 failures$",
    "foot_range": r"^Foot dynamics [1-9]\d* checks, 0 failures$",
    "stance": r"^Stance [1-9]\d* checks, 0 failures$",
    "field_transfer": r"^Founder transfer [1-9]\d* checks, 0 failures$",
    "field_pacing": r"^Field pacing [1-9]\d* checks, 0 failures$",
    "streaming": r"^Streaming [1-9]\d* checks, 0 failures$",
    "migration": r"^Migration [1-9]\d* checks, 0 failures$",
    "colonies": r"^Colonies [1-9]\d* checks, 0 failures$",
    "transfer": r"^Animated export [1-9]\d* checks, 0 failures$",
    "portable": r"^Transfer [1-9]\d* checks, 0 failures$",
    "scapula": r"^Shoulder skin [1-9]\d* checks, 0 failures$",
    "gular": r"^Gular skin [1-9]\d* checks, 0 failures$",
    "flexion": r"^Leg flexion [1-9]\d* checks, 0 failures$",
    "borrow": r"^Wild templates [1-9]\d* checks, 0 failures$",
    "appendages": r"^Additional limbs [1-9]\d* checks, 0 failures$",
    "forage_sites": r"^Foraging [1-9]\d* checks, 0 failures$",
    "sizes": r"^Sliding anatomy [1-9]\d* checks, 0 failures$",
    "streamers": r"^Tail fans and dorsal fins [1-9]\d* checks, 0 failures$",
    "streamer_editor": r"^Streamer mounts verified in workshop 7$",
    "orchard": r"^Orchard [1-9]\d* checks, 0 failures$",
    "watersign": r"^Water contact [1-9]\d* checks, 0 failures$",
    "gesture": r"^Direct modelling [1-9]\d* checks, 0 failures$",
    "families": r"^Wild relatives [1-9]\d* checks, 0 failures$",
    "campaign": r"^Campaign [1-9]\d* checks\s+[1-9]\d* ticks$",
    "pilot": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "moves": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "move_controls": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "arrival": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "presentation": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "audio_campaign": r"^Campaign audio [1-9]\d* checks, 0 failures$",
    "audio": r"^Audio [1-9]\d* checks, 0 failures$",
    "responsiveness": r"^Movement input [1-9]\d* checks, 0 failures$",
    "learned_parts": r"^Living library [1-9]\d* checks, 0 failures  [1-9]\d* wild parts$",
    "gamepad": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "menu_controls": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "progression": r"^Progression [1-9]\d* checks, 0 failures$",
    "nest_games": r"^Nest games [1-9]\d* checks, 0 failures$",
    "digits": r"^Digits [1-9]\d* surfaces, [1-9]\d* triangles, 0 collapsed or reversed, 0 failures$",
    "guide_controls": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "flight_talons": r"^Articulation [1-9]\d* joint poses, [1-9]\d* skins, 0 failures$",
    "sleep": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "rest_stops": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "shelters": r"^Shelters\s+\d+ checks, 0 failures\s+43 linked nests\s+\d+ m$",
    "workbench": r"^Workbench [1-9]\d* checks, 0 failures$",
    "ancestor_menu": r"^Opening menu [1-9]\d* checks, 0 failed$",
    "hatch": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "glance": r"^Gaze [1-9]\d* checks, 0 failures$",
    "patagia": r"^Patagia [1-9]\d* checks, 0 failures$",
    "regalia": r"^[1-9]\d* crest and skin display checks, 0 failures$",
    "wings": r"^Wings [1-9]\d* checks, 0 failures$",
    "trails": r"^Trails [1-9]\d* checks, 0 failures$",
    "fitted": "^Fitted limbs passed$",
    "field_hud": r"^Field display [1-9]\d* checks, 0 failures$",
    "epicbook": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "proving": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "settlement": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "stocks": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "heirlooms": r"^Field finds \d+ checks, 0 failures$",
    "facial_integrity": r"^Facial integrity [1-9]\d* meshes, [1-9]\d* surfaces, [1-9]\d* vertices, [1-9]\d* checks, 0 failures\.$",
    "joint_hide": r"^Joint hide [1-9]\d* checks, 0 failures$",
    "fauces": r"^Fauces [1-9]\d* shapes, [1-9]\d* poses, [1-9]\d* posed triangles, 0 malformed, 0 failures\.$",
    "voices": r"^Calls [1-9]\d* checks, 0 failures$",
    "growth": r"^Lineage [1-9]\d* checks, [1-9]\d* immature poses, 0 failures$",
    "frontier": r"^Frontier [1-9]\d* checks, 0 failures$",
    "adapted": r"^Regional species [1-9]\d* checks, 0 failures$",
    "approach": r"^Approach [1-9]\d* checks, 0 failures$",
    "insertions": r"^Insertions [1-9]\d* posed faces, [1-9]\d* checks, 0 failures$",
    "part_row": r"^Part rows [1-9]\d* checks, 0 failures$",
    "row_tools": r"^Row controls [1-9]\d* checks, 0 failures$",
    "inheritance": r"^Inheritance [1-9]\d* checks, 0 failures$",
    "wild_types": r"^Crosses [1-9]\d* checks, 0 failures$",
    "variations": r"^Variation tests \d+ checks, 0 failures$",
    "botany": r"^Botany \d+ checks, 0 failures$",
    "old_growth": r"^Old growth \d+ checks, 0 failures$",
    "spindrift": r"^Spindrift [1-9]\d* checks, 0 failures$",
    "streams": r"^Headwaters \d+ checks, 0 failures$",
    "sculpt_paths": r"^Anatomical checks: \d+  failures 0$",
    "guard_hairs": r"^\d+ guard hair checks, 0 errors$",
    "river_stone": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "moonpool": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "feedback": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "reef_trial": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "priming": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "reef_controls": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "saltspring": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "first_choices": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "first_outings": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "listening": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "canopy": r"^Canopy [1-9]\d* checks, 0 failures$",
    "treetops": r"^Treetops [1-9]\d* checks, 0 failures$",
    "skyward": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "riverbank": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "first_steps": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "welcome": r"^Welcome [1-9]\d* checks, 0 failures$",
    "rhythm": r"^Rhythm [1-9]\d* checks, 0 failures$",
    "showcase": r"^Showcase 53 icons, 0 errors$",
    "paws": r"^Paw tests passed, 24 forms at 3 mesh levels, legacy mounts and pair editing$",
    "tracking": r"^Tracking [1-9]\d* checks, 0 failures$",
    "studies": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "rare_album": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "recovery": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "nursery": r"^done\s+9/9\s+errors=0$",
    "album": r"^done\s+18/18\s+errors=0$",
    "combat": r"^Combat [1-9]\d* checks, 0 errors in \d+ ticks$",
    "ecosystem": r"^Ecology [1-9]\d* checks, 0 errors over \d+ ticks",
    "retreat": r"^Retreat and refit [1-9]\d* checks, 0 failures$",
    "guardian": r"^Guardian [1-9]\d* checks, 0 failures$",
    "wanderer_calls": r"^Wanderer calls [1-9]\d* checks, 0 failures$",
    "wanderer_offers": r"^Wanderer offers [1-9]\d* checks, 0 failures$",
    "rares": r"^Rares [1-9]\d* checks, 0 failures$",
    "audio_transport": r"^Music playback [1-9]\d* checks, 0 failures$",
    "audio_program": r"^Music [1-9]\d* checks, 0 failures$",
    "crossings": r"^Crossings [1-9]\d* checks, 0 failures$",
    "porpoise": r"^Porpoise [1-9]\d* checks, 0 failures$",
    "skyline": r"^Skyline [1-9]\d* checks, 0 failures$",
    "sounding": r"^Sounding [1-9]\d* checks, 0 failures$",
    "waterline": r"^Waterline [1-9]\d* checks, 0 failures$",
    "gallop": r"^Gallop [1-9]\d* checks, 0 failures$",
    "path_gifts": r"^Path gifts [1-9]\d* checks, 0 failures$",
    "continuity": r"^Continuity [1-9]\d* checks, 0 failures$",
    "headroom": r"^Headroom [1-9]\d* checks, 0 failures$",
    "auto_field": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "safekeeping": r"^Safekeeping [1-9]\d* checks, 0 failures$",
    "milestones": r"^Milestones [1-9]\d* checks, 0 failures$",
    "shell_gardens": r"^Shell gardens [1-9]\d* checks, 0 failures$",
    "currents": r"^Currents [1-9]\d* checks, 0 failures$",
    "homeward": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "rematch": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "provisions": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "pack": r"^Pack [1-9]\d* checks, 0 failures$",
    "raids": r"^Raids [1-9]\d* checks, 0 failures$",
    "toe_contact": r"^Toe contact [1-9]\d* checks, 0 failures$",
    "armory": r"^Secondary organs [1-9]\d* checks, 0 failures$",
    "airways": r"^Airways [1-9]\d* checks, 0 failures$",
    "ridge_traits": r"^Ridge traits [1-9]\d* checks, 0 failures$",
    "hands": r"^Hands [1-9]\d* checks, 0 failures$",
    "reveal": r"^Longwater framing [1-9]\d* checks, 0 failures$",
    "stampede": r"^Stampede [1-9]\d* checks, 0 failures$",
    "epic": r"^Longwater crossing [1-9]\d* checks, 0 failures$",
    "passage": r"^Passage [1-9]\d* checks, 0 failures$",
    "broods": r"^Broods [1-9]\d* checks, 0 failures$",
    "pollinators": r"^Pollinators [1-9]\d* checks, 0 failures$",
    "photophores": r"^Photophores [1-9]\d* checks, 0 failures$",
    "woodline": r"^Woodline [1-9]\d* trees [1-9]\d* batches [1-9]\d* checks, 0 failures$",
    "attention": r"^Attention [1-9]\d* checks, 0 failures$",
    "prowl": r"^Prowl [1-9]\d* checks, 0 failures$",
    "coldlight": r"^Coldlight [1-9]\d* checks, 0 failures$",
    "scoop": r"^Scoop [1-9]\d* checks, 0 failures$",
    "launch": r"^Launch [1-9]\d* checks, 0 failures$",
    "weight_shift": r"^Weight shift [1-9]\d* checks, 0 failures$",
    "breeze": r"^Breeze [1-9]\d* checks, 0 failures$",
    "meadows": r"^Meadows [1-9]\d* checks, 0 failures$",
    "navigation": r"^Navigation [1-9]\d* checks, 0 failures$",
    "geology": r"^Geology [1-9]\d* checks, 0 failures$",
    "relief": r"^Freehand sculpting [1-9]\d* checks, 0 failures$",
    "contour_fit": r"^[1-9]\d* contour fitting checks, 0 failures$",
    "foraging": r"^Feeding motion [1-9]\d* checks, 0 failures$",
    "enamel": r"^Dentition [1-9]\d* checks, 0 failures$",
    "feeding": r"^[1-9]\d* feeding organ checks, 0 failures$",
    "visage": r"^[1-9]\d* face checks, 0 failures$",
    "shoals": r"^Shoals OK",
    "tail_terrain": r"^Tail contact [1-9]\d* samples, \d+ penetration, 0 deep, [\d.]+ summed penetration, 0 failures$",
    "sightlines": r"^Sightlines [1-9]\d* checks, 0 failures$",
    "pastern": r"^Airborne legs [1-9]\d* checks, 0 failures$",
    "caudal": r"^Caudal [1-9]\d* checks, 0 failures$",
    "flocks": r"^Flocks [1-9]\d* checks, 0 failures$",
    "soaring": r"^Soaring [1-9]\d* checks, 0 failures$",
    "lineups": r"^Lineup 72 body plans, 0 failures$",
    "family_lens": r"^Family camera [1-9]\d* checks, 0 failures$",
    "outings": r"^Outings [1-9]\d* checks, 0 failures$",
    "home": r"^Home [1-9]\d* checks, 0 failures$",
    "rivals": r"^Rival tests done [1-9]\d* checks$",
    "rival_screens": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "skills": r"^Skill tests done [1-9]\d* checks$",
    "body_parts": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "tutorial": r"^done\s+([1-9]\d*)/\1\s+errors=0$",
    "instincts": r"^Instinct tests done [1-9]\d* checks$",
    "journey": "^OK$",
    "routes": r"^Routes [1-9]\d* checks, 0 failures$",
    "curator": "Designer state OK",
    "editor": "editor OK",
    "bodyshop": "Body shop OK",
    "joints": "Joint tests done",
    "spine": "^Spine editing OK$",
    "morph": "^Direct anatomy handles OK$",
    "sockets": "Socket tests done",
    "placed_eyes": r"^Eye sockets [1-9]\d*\. Rays [1-9]\d*\. Checks [1-9]\d*\. Failures 0$",
    "shape": r"^Part shapes [1-9]\d* checks$",
    "grafts": "Graft tests done",
    "transplant": "Reparent and move an older branch onto a newer part OK",
    "refit": "Refit passed",
    "pigment": "Coat cache, paint revision, undo, redo and persistence OK",
    "speciation": r"^[1-9]\d* extreme anatomy profiles OK$",
    "rig_limits": r"^[1-9]\d* poses tested$",
    "footing": r"primary contacts, peak error .*Above 5 cm 0$",
    "animal_test": r'"invalid", 0\]',
    "desk": r'"brush": "scar"',
    "stage": "^drawing fur$",
    "tuning": r"^done .* cues$",
    **dict.fromkeys("folio heads_up earth valley living scatter survey scene_budget".split(), "^done$"),
}
FAIL = re.compile(r'(?im)^\s*(?:\w+ )?error:|assertion failed|^check failed|^failed\b|'
                  r'^warning: missing sound |^no hit |^could not find |\berrors=[1-9]|'
                  r'\b[1-9]\d* (?:errors|failures)\b|"invalid", [1-9]')
# The dummy display ignores --resolution and otherwise gives standalone
# Control scenes a square canvas. Set its minimum before loading each scene.
LAUNCHER = """extends SceneTree
func _initialize():
    root.min_size = Vector2i(1440, 900)
    call_deferred("report")
func report():
    var wild = root.get_node("Wild")
    if not wild.test_run or root.get_visible_rect().size != Vector2(1440, 900):
        push_error("Expected the QA profile and a 1440x900 canvas.")
        quit(1)
        return
    var scene = OS.get_environment("BLOOMWILD_TEST")
    if scene.is_empty():
        print("QA data ", ProjectSettings.globalize_path(wild.save_dir))
        quit()
    elif change_scene_to_file("res://tests/" + scene + ".tscn") != OK:
        quit(1)
"""


def godot_path(value):
    choices = [value] if value else ["godot", "godot4", "/Applications/Godot.app", "~/Applications/Godot.app"]
    for item in choices:
        path = Path(item).expanduser()
        if path.suffix == ".app":
            path = path / "Contents/MacOS/Godot"
        found = shutil.which(str(path)) if not path.is_file() else str(path)
        if found:
            return str(Path(found).resolve())
    raise ValueError("Godot was not found. Set GODOT_BIN to the Godot 4.7.2 editor or .app.")


def run(command, env, cwd, name, args, success, verbose):
    start = time.monotonic()
    print(f"{name:<15}", end=" ", flush=True)
    cmd = command + args + ["--", "--qa"]
    if name in ("row_tools", "song_controls", "reef_trial", "priming", "reef_controls", "saltspring", "feedback", "first_choices", "first_outings", "listening", "river_stone", "sleep", "moonpool", "skyward", "treetops", "riverbank", "auto_field", "first_steps", "milestones", "shell_gardens", "recovery", "homeward", "rematch", "provisions", "pilot", "guide_controls", "gamepad", "menu_controls", "rest_stops", "nursery", "stocks", "settlement", "proving", "epicbook", "field_hud", "album", "studies", "rare_album", "hatch", "arrival", "presentation", "tutorial", "body_parts", "rival_screens", "passage", "raids"):
        cmd.append("--manual")
    if name=="launch":cmd.extend(["--manual","--opening","--hatch"])
    if name=="wild_types":
        cmd.append("audit")
    if name in ("hatch", "arrival", "presentation", "tutorial"):
        cmd.append("--hatch")
    try:
        result = subprocess.run(cmd, cwd=cwd, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, encoding="utf-8", errors="replace",
                                timeout=1800 if name in ("campaign","fitted","rares","hatch","passage") else 1200)
    except subprocess.TimeoutExpired as exc:
        print("TIMEOUT")
        print((exc.output or b"").decode("utf-8", "replace")[-2000:])
        return None
    log = re.sub(r"\x1b\[[0-9;]*m", "", result.stdout)
    bad = FAIL.search(log)
    marker = re.search(success, log, re.M)
    ok = result.returncode == 0 and not bad and marker
    print(f"{'ok' if ok else 'FAILED'}  {time.monotonic() - start:.1f}s", flush=True)
    if verbose:
        print(log.rstrip())
    elif not ok:
        print(f"Godot exited {result.returncode}.", "Missing success message." if not marker else "")
        offset = max(0, bad.start() - 120) if bad else max(0, len(log) - 1600)
        print(log[offset:offset + 2400].rstrip())
    return log if ok else None


def check_save(name, folder):
    slot = {"campaign": 2, "rival_screens": 1, "gamepad": 1, "moonpool": 1, "riverbank": 1, "first_choices": 1, "sleep": 1, "rest_stops": 1, "pilot": 1, "homeward": 1, "rematch": 1, "recovery": 1, "nursery": 1, "hatch": 1, "arrival": 1, "stocks": 1, "settlement": 1, "epicbook": 1, "move_controls": 1, "rare_album": 1, "tutorial": 1, "rival_screens": 1}.get(name)
    filename = f"lineage-{slot}.json"
    files = {p.name for p in folder.iterdir() if p.is_file()}
    expected = {"designs.json"} if name in ("curator", "editor") else set()
    if name == "crafted":
        expected.add("crafted-parts.json")
        if json.loads((folder / "crafted-parts.json").read_text(encoding="utf-8")) != []:
            raise ValueError("Deleting a custom part left a stale entry")
    if slot:
        expected = {filename}
        if name not in ("gamepad", "moonpool", "first_choices", "nursery", "move_controls", "rare_album", "rival_screens"):
            expected.add(filename + ".backup")
    if files != expected:
        raise ValueError(f"Expected saves {sorted(expected)}, found {sorted(files)}")
    if slot:
        data = json.loads((folder / filename).read_text(encoding="utf-8"))
        progress = data["progress"]
        if data["format"] != "bloomwild" or progress["stage"] != (5 if name=="homeward" else 4 if name in ("rematch", "first_choices") else 2 if name=="riverbank" else 3 if name in ("pilot", "move_controls") else 0 if name in ("gamepad", "hatch", "arrival", "stocks", "settlement", "rare_album") else 1 if name in ("moonpool", "sleep", "epicbook", "rest_stops", "tutorial", "rival_screens") else 6):
            raise ValueError(f"Unexpected campaign progress in lineage {slot}")
        if name == "first_choices":
            if progress.get("blooms") != ["grove", "tide", "ember"] or progress.get("first_route") != "practice" or data["player"]["model"]["form"]["back"] != "plates":
                raise ValueError("First path or chosen scales were not saved")
            return
        if name == "moonpool":
            if not progress.get("coldlight") or abs(data["player"]["model"].get("markings", {}).get("glow", 0) - .88) > .00001:
                raise ValueError("The Veilray unlock or applied markings did not persist")
            return
        if name == "gamepad":
            # Starting a lineage with A writes its first save. The
            # previews before hatching must leave no earlier backup.
            if not data["player"]["name"] or not data["player"]["model"]["form"]["mouth"]:
                raise ValueError("Missing hatchling in the controller save")
            return
        if name in ("sleep", "rest_stops"):
            if progress.get("shelters") != ["den0"] or progress.get("travelTime", 0) <= 0:
                raise ValueError("Lost shelter or travel history")
        if name == "rival_screens":
            if progress.get("nemesis", {}).get("kind") != "brist" or progress["nemesis"].get("dna") != 30:
                raise ValueError("The rival or its DNA did not persist")
            return
        if name == "tutorial":
            if progress.get("lesson") != -1 or progress.get("skills") != ["hide"]:
                raise ValueError("The tutorial or first skill did not persist")
            return
        if name == "move_controls":
            if data["player"]["model"].get("technique") != "spit" or data["player"]["dna"] != 808:
                raise ValueError("Body move or price did not persist")
            return
        if name == "rare_album":
            if set(progress.get("moments", {})) != {"moth", "roar", "wingmates", "breach"} or progress.get("studies"):
                raise ValueError("The rare sightings were not saved apart from the field studies")
            if abs(data["player"]["model"].get("markings", {}).get("sheen", 0) - .66) > .00001:
                raise ValueError("The album coat did not persist")
            return
        if name in ("nursery", "recovery"):
            if progress["nursery"] != 2 or not progress["finished"]:
                raise ValueError("The completed family was not saved")
            return
        backup = json.loads((folder / (filename + ".backup")).read_text(encoding="utf-8"))
        if backup["format"] != "bloomwild" or "model" not in backup["player"]:
            raise ValueError(f"Invalid backup in lineage {slot}")
        if name == "sleep":
            if abs(data["day"] - 19 / 24) > 1e-5 or abs(backup["day"] - 370 / 1440) > 1e-5:
                raise ValueError("The evening rest or the previous dawn was lost")
            if progress["travelTime"] <= backup["progress"]["travelTime"]:
                raise ValueError("Shelter sleep did not advance the clock")
        if name == "riverbank" and (progress["friendships"] != ["puffle"] or progress["eaten"] != 2 or backup["progress"]["stage"] != 0):
            raise ValueError("First duet, meals or initial hatch did not persist")
        if name == "homeward":
            if data["player"]["model"]["form"]["back"] != "wings" or progress.get("windBest") != 9 or "homeward" in data:
                raise ValueError("The homeward landing was not saved")
        if name == "rematch" and (progress["rescued"] != 2 or data["player"]["fruits"] != 4):
            raise ValueError("The guardian retry was not saved correctly")
        if name == "epicbook" and ("stock" in data or "ridgeback" not in backup.get("stock", {})):
            raise ValueError("The ridgeback backup was lost or never reverted")
        if name == "stocks" and ("stock" in data or "brist" not in backup.get("stock", {})):
            raise ValueError("The wildlife design in the backup was lost or never reverted")
        if name == "settlement":
            if data.get("colonies") or data.get("reserve") or data.get("stock"):
                raise ValueError("The retired family is still in the save")
            archived = backup.get("reserve", [])
            if len(archived) != 1 or archived[0]["name"] != "Cinder ant" or archived[0]["habits"]["nest"] != "brood":
                raise ValueError("The backup lost the archived family or its nest")
        if name == "arrival":
            if data["player"]["model"].get("foundation") != "flint" or backup["player"]["model"].get("foundation") != "dust":
                raise ValueError("Last two arrivals did not survive as live and backup lineages")
        if name == "hatch":
            if backup["player"]["name"] != "Sava" or data["player"]["name"] != "Cala":
                raise ValueError("Changing founders lost the previous lineage")
            if data["player"]["dna"] != 18 or backup["player"]["dna"] != 8:
                raise ValueError("Incorrect founder purchase")
        if name == "campaign" and backup["progress"]["stage"] != 2:
            raise ValueError("Campaign no longer retains its stage 2 backup")
        if name == "pilot" and data["player"]["model"]["form"]["mouth"] != "shears":
            raise ValueError("Pilot's new creature was not saved")
    elif name in ("curator", "editor"):
        designs = json.loads((folder / "designs.json").read_text(encoding="utf-8"))
        if not isinstance(designs, list) or bool(designs) != (name == "editor"):
            raise ValueError(f"Unexpected designs after {name}")


def suite(args, root):
    source = args.project.resolve()
    if not (source / "project.godot").is_file():
        raise ValueError(f"No Godot project at {source}")
    selected = ["campaign", "pilot"] if args.quick else args.tests or list(TESTS)
    for name in selected:
        if not (source / "tests" / f"{name}.tscn").is_file():
            raise ValueError(f"Missing scene tests/{name}.tscn in {source}")
    if args.skip_import and not (source / ".godot/imported").is_dir():
        raise ValueError("No existing import cache. Run without --skip-import.")
    project = root / "Godot"
    env = os.environ.copy()
    for key in ("HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "APPDATA", "LOCALAPPDATA"):
        (root / key).mkdir()
        env[key] = str(root / key)
    env["CFFIXED_USER_HOME"] = env["HOME"]
    command = [godot_path(args.godot), "--headless", "--audio-driver", "Dummy",
               "--resolution", "1440x900", "--path", str(project)]
    shutil.copytree(source, project, ignore=None if args.skip_import else shutil.ignore_patterns(".godot"))

    def launch(name, options, marker):
        env["BLOOMWILD_TEST"] = name if name in TESTS else ""
        return run(command, env, project, name, options, marker, args.verbose)

    if not args.skip_import and launch("import", ["--import"], r"Godot Engine v4\.") is None:
        return 1
    # Check Godot's actual save location before any test writes to a slot.
    script = root / "launch_tests.gd"
    script.write_text(LAUNCHER, encoding="utf-8")
    command += ["--script", str(script)]
    log = launch("save directory", ["--quit-after", "10"], "^QA data ")
    if not log:
        return 1
    saves = Path(re.search(r"^QA data (.+)$", log, re.M).group(1)).resolve()
    if root not in saves.parents or saves.name != "playtest":
        raise ValueError(f"Refusing to write outside the temporary playtest folder at {saves}")
    failed = []
    for name in selected:
        # Each fixture starts with an empty library, regardless of test order.
        if saves.exists():
            saves.rename(root / f"before-{name}")
        # Worker-generated preview meshes complete on real elapsed time.
        # Leave room for loaded hosts and battery-saving CPU governors.
        output = launch(name, ["--quit-after", "10800"], TESTS[name])
        if output is None:
            failed.append(name)
            continue
        try:
            check_save(name, saves)
        except (KeyError, TypeError, ValueError, OSError) as exc:
            print(f"{name} save check failed: {exc}")
            failed.append(name)
    print(f"{len(selected) - len(failed)}/{len(selected)} scenes passed.")
    if failed:
        print("Failed scenes:", ", ".join(failed))
    return int(bool(failed))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("tests", metavar="TEST", nargs="*", help="Scene names from --list")
    parser.add_argument("--list", action="store_true", help="Print available scenes and exit")
    parser.add_argument("--quick", action="store_true", help="Run campaign and pilot only")
    parser.add_argument("--skip-import", action="store_true", help="Reuse the source project's .godot import cache")
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN"), help="Editor executable or .app")
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[1] / "Godot",
                        help="Source directory containing project.godot")
    parser.add_argument("-v", "--verbose", action="store_true", help="Print full Godot output")
    args = parser.parse_args()
    if args.list:
        print(" ".join(TESTS))
        return 0
    if args.quick and args.tests:
        parser.error("Choose --quick or individual tests")
    unknown = set(args.tests) - TESTS.keys()
    if unknown:
        parser.error("Unknown test(s) " + ", ".join(sorted(unknown)) + ". See --list.")
    if len(set(args.tests)) != len(args.tests):
        parser.error("Use each test name at most once")
    try:
        with tempfile.TemporaryDirectory(prefix="qa-bloomwild-") as folder:
            return suite(args, Path(folder).resolve())
    except (OSError, ValueError) as exc:
        parser.exit(1, f"QA failed: {exc}\n")


if __name__ == "__main__":
    sys.exit(main())
