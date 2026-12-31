# Bloomwild handoff

**Status.** The wildlife album is finished and the full headless suite passes, 227 of 227 scenes. The project identifies itself as 1.10.0. No new release has been published. Open items below need an Apple Silicon Mac, a person at the controls, or a decision.

**Latest changes, from the first Mac playtest.** New lineages start with a tutorial. Footsteps were rebuilt and are quieter. There are four skill trees on key 6. Animals have levels, and Charm and Might decide which ones you can befriend or bring down. DNA is harder to earn and strong parts unlock later. The Parts shop now replaces the original mouth, eyes, ears, nose, crest, back, feet and tail. The footsteps were judged by measurement only, so they still need a listen on a Mac.

**Aim.** The game should feel like a finished commercial release. The latest pass added consequences and links between systems: a rival who takes DNA when you fall, parts learned at half price from animals you know, a short pause on clean hits and 24 feats on key 7.

## Where to resume

Use the capitalized `/workspace/Bloomwild` project. The lowercase `/workspace/bloomwild` is a separate web project. All paths below are relative to the capitalized folder unless marked absolute. Open `Godot/project.godot` in Godot 4.7.2 Standard. Blender libraries use 4.3.2. See [BUILD.md](BUILD.md) for imports, generators, tests and export, and [README.md](README.md) for controls.

Keep the focus on the creature stage. The player and wildlife should share the same anatomy builder. Priorities are believable animal movement and forms, free placement of purchased parts, a spacious island with distinct ecosystems, readable encounters, sound, progression and a simple UI. Tribal play is deferred. Physika's use is confined to offline rockfall work in `Blender/chert.py`. No new runtime dependency is planned.

## 1. Finish the optional wildlife album

Done. All four photographs, the two guide tabs, the coats and the tests work through the normal UI. Keep the original eight field studies and completion reward independent.

| Key | Required photograph | Paint reward |
| --- | --- | --- |
| moth | Jewel comet visiting a lantern tail or angler lure on a dry night | Verdigris |
| roar | Ridgeback Colossus bellowing at Longwater | Garnet |
| wingmates | Both birds answering the player's flight call | Starling |
| breach | Deepbell leaping clear of the sea | Blue pearl |

- [x] Start with `Godot/simulation/studies.gd`. It defines MOMENTS, card, ledger, finish, gallery_target and filing rules. Check the wiring in journey.gd, archive.gd, markings.gd, bloomwild.gd and ui/editor.gd before changing save data.
- [x] In `Godot/world/viewfinder.gd`, add recognition to scan. Use visible, unobstructed subjects at a useful projected size. Require the bellow or breach phase, two distinct called birds in frame, or a visiting moth close to the visible light. Respect requested focus and use the correct album for repeat shots. Guard optional nodes in test doubles.
- [x] Check `Godot/world/photophores.gd`, signs.gd and pollinators.gd. A single existing moth should approach the fitted light when the animal is still. Test a bent mirrored lure and lantern tail against their animated tips. Keep the guest and focus stable while the photo camera moves or lighting changes. Check withdrawal on movement, rain, daylight and travel.
- [x] Add Field studies and Rare sightings tabs to `Godot/ui/studies.gd` and route actions in ui/folio.gd. Check counts, hints, map targets, capture banner, enlargement, replacement, controller focus and compact screens. Review photo cues in sound/motifs.gd.
- [x] Connect markings.sheen to `Godot/actors/beast.gd` and `Godot/shaders/pelt.gdshader`. The editor slider alone does not produce iridescence. Check angle-dependent color on skin, feathers and fur. Zero must preserve existing coats. Review any pending fur shader work before merging.
- [x] Add photophores and rare_album tests under `Godot/tests` and register in `tools/qa.py`. Cover all four real captures, missed shots, frozen poses, one-time rewards, old saves, reload, coat undo and the eight-study reward. Update the player guide and build notes.

## 2. Review graphics and gameplay in the current project

- [x] The sea ended in a hard edge below the horizon above about 190 m, with streaked clouds beneath it. The lower sky in `shaders/moons.gdshader` now matches the live fog. Checked with software rendering by day and night, clear and overcast, on several headings.
- [x] Recheck the treetops crown and flight views. Earlier captures showed rectangular ocean gaps at altitude. The water shader and flight HUD changed after those captures. Verify the horizon from multiple headings and heights.
- [x] The forest ended abruptly about 320 m away. `world/woodline.gd` now carries it to the haze with one card per tree, for under 1% more triangles in the views compared. Cards match the meshes in place, size and brightness at the handover. `tests/woodline.tscn` checks for gaps and doubles.
- [x] Compare close and distant cliff shading, grass bending and recovery, and fur in motion. Shaded cliffs were almost black up close and now receive light from the ground. Grass parts and recovers over about six seconds and needed no change. Tufts on thinly furred legs had dark, square roots, fixed in `shaders/pelt.gdshader` without a rebake. All of this was judged from software rendering. Check exposure and frame cost on a Mac.
- [ ] Play a fresh lineage through feeding, social and combat paths, purchasing and editing anatomy, nesting, inheritance, rogues, the Colossus, flight and swimming. Check pacing, instructions, controller navigation, save recovery, ambient transitions and encounter cues on real hardware. Visual quality and performance on Apple Silicon remain unverified.

## 3. Re-establish a clean test baseline

Done on Linux. Two failures were fixed. `proving` crashed because field-test animals have no id in `ecology.separate`. `field_transfer` compared baked normals bit for bit, and one of 91,275 differed by 0.00007 on another processor. It now allows 0.00015. The notes below record the earlier interrupted run.

The interrupted full run used an earlier isolated copy. See `/workspace/scratch/buildlogs/QA21A.log`. It reported failures in borrow and epic, plus unexpected save files in gamepad, sleep, moonpool, first_choices and riverbank. Fixes were attempted. A later focused run in beacon22A.log passed 221 pollinator checks and 322 Longwater checks. Those results do not validate the new moth interaction or the full suite.

After importing, run from the project root with an isolated test profile as described in BUILD.md.

```sh
python3 tools/qa.py --quick
python3 tools/qa.py --skip-import borrow gamepad sleep moonpool first_choices riverbank epic pollinators studies
python3 tools/qa.py --skip-import field_pacing wanderer_calls skyward canopy treetops
python3 tools/qa.py --skip-import
```

Preserve the full log and investigate unexpected saves before changing expectations. Earlier focused checks covered field pacing, trails, water marks, stampedes and canopy traversal. The updated Blender Field Guide was checked across 45 armatures and six poses. See gallery21C.log and galleryspace22B.log in the same log folder. Repeat affected checks if rigs or meshes change.

## 4. Package and deliver

- [ ] Check free space first. At pause the workspace had about 2.4 GB free and /tmp/codex-swift had 3.6 GB. Allow room for the QA copy, app, archives and a clean extraction. Keep existing downloads, partial frames and source assets intact.
- [ ] Follow the Apple Silicon export section in BUILD.md after QA passes. Run `python3 tools/check_bundle.py build/Bloomwild-Mac.zip --project Godot` and `python3 tools/source_bundle.py`. Check that new files are included and test a clean source extraction.
- [ ] Test launch, saves, controller, Metal rendering, audio and performance on an Apple Silicon Mac. The Linux environment cannot verify Mac launch or install the app on the user's computer. The planned build is ad hoc signed and unnotarized.
- [ ] Only after verification, update the matching Mac and source downloads and checksums together. Recheck the download page and links. Existing artifacts are under `/workspace/deliveries`. Portal work is in `/workspace/scratch/portal`.
- [ ] Optional media work can follow the game. First Flight and the main field film already exist. Longwater stopped partway through rendering, with frame 600 recorded in fields20C.log. Inspect the last complete frame before resuming. Coldlight remains to render and edit. Preserve the camera20f snapshot under /tmp/codex-swift/bloomwild-rehearsals and its referenced assets. These scratch paths are local to this environment.
