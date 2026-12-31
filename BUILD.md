# Editing and rebuilding Bloomwild

The archives already include the generated Godot meshes, materials, sounds, thumbnails and relief map. Extract the folder to a writable location. Open `Godot/project.godot` with **Godot 4.7.2 Standard** to play or change the game. The first import creates `Godot/.godot`. Blender, Node and Python are optional for playing.

## Art libraries

Open any of these in **Blender 4.3.2**. Save a separate copy before running generators, which overwrite the corresponding library and runtime meshes.

| File in `Blender/` | What to edit |
| --- | --- |
| `Anatomy.blend` | Component library for head shapes, appendages, jaws and details |
| `Field Guide.blend` | 45 assembled animals with armatures and actions for calls, walking, running and biting, frames 1–97 |
| `Paws.blend` | Soles, digits and claws at multiple detail levels |
| `Aquatic.blend` | Opalfin and Veilray, including preview swim cycles |
| `Shell gardens.blend` | Two ribbed valves, feeding plumes and root fibres. Scrub frames 1–69 to preview the hinge action. |
| `Pollinators.blend` | Copper swift and jewel comet, with articulated wings and flower visits over 96 frames |
| `Appendages.blend`, `Feeding.blend`, `Visage.blend` | Fitted parts, jaws and facial organs |
| `Airways.blend`, `Regalia.blend`, `Armory.blend`, `Streamers.blend` | Respiratory organs, crowns, armor and trailing ornaments |
| `Chert.blend` | Three stone impacts at 40 fps. Choose the matching camera and scrub frames 1–97. |
| `Ridgeback.blend` | The Colossus's distinctive parts |
| `Starfall.blend`, `Thickets.blend`, `Meadows.blend`, `Titans.blend` | Trees, understory, grasses and the tallest canopy species |
| `Streams.blend`, `Ford.blend`, `Spindrift.blend` | Channels, crossing and waterfalls |
| `Highlands.blend` | Editable landscape with 44 nest markers, 12 watercourses and 52,875 vegetation and rock instances plus nine giant trees |

`Field Guide.blend` is for posing and inspecting the assembled shapes. In the game, `Godot/actors/physique.gd` defines a changing skeleton, `sculpt.gd` builds the skin, `beast.gd` drives the pose and `simulation/grafts.gd` keeps surface attachments in place. To change a base component, edit the matching library or its generator. Preserve custom vertex attributes and export keys. The individual components are stored under `Godot/art` in the project’s `.bio` mesh format. The plant and anatomy exporter evaluates Blender modifiers. After changing a mesh, rebake the population cache and check the result in the editor and the wild.

The island starts with the model under `tools/source/world`. The runtime combines that with the survey in `Godot/art/highlands`, the tables in `Godot/assets/catalog` and the extensions under `Godot/simulation`. The 4096-pixel chart uses the same elevation and vegetation data. Changing the landscape in `Highlands.blend` affects that scene only. Use `Blender/highlands.py` and `Blender/glen.py` to change the playable ground. `Godot/world` handles streaming and rendering, `Godot/shaders` contains the materials and `Godot/simulation` handles behavior, events, saves and progression.

## Prepare the tools

These commands use a macOS shell in the extracted `Bloomwild` folder. Adjust the executable paths if you installed a different app name. Tested tool versions include Node 24, npm 11, Python 3.12 and the application versions above.

```sh
export GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
export BLENDER="/Applications/Blender.app/Contents/MacOS/Blender"
"$GODOT_BIN" --headless --path Godot --import
python3 tools/qa.py --quick
```

Run `python3 tools/qa.py` for the whole headless suite. The runner creates an isolated copy and test saves. Single tests can be selected by name, for example `python3 tools/qa.py --skip-import hatch studies paws fitted pack rares shape placed_eyes tracking pollinators` after import. These tests exercise logic. Check rendered frames separately with a GPU.

`tests/rare_album.tscn` photographs the four rare sightings in a running world. It covers frames taken too early or too late, repeat shots, old saves, coat undo, controller focus and the separate eight-study reward. `tests/photophores.tscn` compares every fitted light with the glowing skin around it and follows one moth through a visit, a frozen photograph and each reason to leave. Run the album in a window with `godot --path Godot res://tests/rare_album.tscn -- --qa --manual` to save its frames under `playtest/captures`.

Iridescence depends on the viewing angle, so it lives in `shaders/pelt.gdshader` and is skipped at zero. A GLB export keeps the base colors and cannot carry the shift.

## Rebuild the island and model libraries

You can skip this section to modify gameplay, compose animals or work on materials. Regeneration overwrites sculpted files. Work in a copy. The intermediate geometry is written to `work/`. The Python landscape tools require NumPy, SciPy and zstandard. The optional processed texture scripts may also use Pillow. Allow several GB for the elevation arrays. Node 24 includes the Zstandard reader for the map.

```sh
export PATH="$(dirname "$BLENDER"):$PATH"
(cd tools && npm ci && ./node_modules/.bin/tsx generate.ts)
python3 Blender/glen.py
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/streams.py
python3 Blender/highlands.py
python3 Blender/catchments.py
python3 Blender/weathering.py
python3 Blender/stratus.py
python3 Blender/windwater.py
python3 Blender/ford.py --blend
python3 Blender/spindrift.py --blend
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/nacre.py -- --save
(cd tools && npm run atlas)
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/build_library.py -- --anatomy
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/build_library.py -- --botany
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/aquatic.py -- --save-aquatic
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/paws.py -- --save-paws
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/pollinators.py
for library in appendant feeding visage airways regalia armory streamers ridgeback thickets tussocks titans
do
  "$BLENDER" -b --factory-startup --python-exit-code 1 --python "Blender/$library.py"
done
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/coat_relief.py
```

For hand edits to an existing Blender library, use the appropriate exporter instead of regenerating its contents. For example, to export a saved copy of the anatomy library that you have edited in place, run the following command.

```sh
"$BLENDER" -b Blender/Anatomy.blend --python-exit-code 1 --python Blender/export_assets.py
```

The same exporter reads `Starfall.blend`. The paws library includes an **Export Paws** text block. For the fish, edit `Blender/aquatic.py` to regenerate the paired meshes, swim data and library together.

The last material generator uses the copy of NumPy included with Blender. It writes a periodic 512 × 512 field to `Godot/assets/materials/coat_relief.png`. Red, green, blue and alpha encode scale ridges, hide, fur and feathers. Keep mipmaps on, alpha border processing off and lossless import enabled. The skin shader samples this field in local creature coordinates, so the surface follows the moving rig.

### Refresh Highlands

Run `python3 Blender/catchments.py` once on a fresh `highlands.py` output. The shipped files already contain this pass. It carves the Longwater pasture, the southern cirque and the basalt rim. It then replants the forest, adjusts trunk colliders and builds a 4 m map of moisture, shade, wind exposure and stand age. The grass, terrain shader and understory use the same field. For non-destructive comparisons, pass `--source` and `--dest` with separate paths to directories containing the raw survey and the new output.

With the updated data in `Godot/art/highlands`, run `python3 Blender/weathering.py` and `python3 Blender/stratus.py` in that order. These update the drainage texture and the elevations where cloud banks form. Then rebuild the coast and use `(cd tools && npm run atlas)` for the matching in-game map.

The horizon survey in `art/highlands/horizon.dat` supplies the height limits of each 64 m square. `world/terrain.gd` uses these limits for the bounding boxes and to keep narrow summits visible from the opposite side of the island. Run `python3 tools/qa.py --skip-import skyline stratus` after changing a ridge or a detail threshold. The tests compare neighbouring mesh edges through the distance transitions and sample the visible terrain against the elevation data.

After editing an existing shoreline, run `python3 Blender/highlands.py --roots` to move submerged trees and their collision shapes uphill and update swimming clearance. This preserves the existing placement order. Fish keep their home pools where the water is still deep and wide enough.

After changing relief or tree placement, run `python3 Blender/windwater.py` to update shore distances, wind exposure, the reflected skyline and both wave spectra in `Godot/art/highlands/windwater.dat`. This needs only the local height and canopy surveys, NumPy, SciPy and zstandard.

Keep the fruit IDs and row order in `Godot/assets/catalog/orchard.json` stable. These 1,080 records follow the 635 original food sites. Saved cooldowns, herd feeding grounds and the plants near the outer dens all depend on their locations. After changing the ground, run `python3 tools/qa.py --skip-import forage_sites migration frontier` from the project root. Move only the individual plants that lost their clearance, and check the matching endpoint in `simulation/migration.gd` if a herd feeds there.

Render and simulate the same ground by running the survey after changing the terrain, water, placements, nest coordinates or vegetation models. The Blender project takes the editable terrain from Godot, including the close-detail patches under the river.

```sh
"$GODOT_BIN" --headless --path Godot --import
"$GODOT_BIN" --headless --path Godot res://tests/island_layout.tscn -- --qa
python3 Blender/leaf_buffers.py
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/field_study.py
"$BLENDER" -b Blender/Highlands.blend --python-exit-code 1 --python Blender/check_survey.py
```

Run `python3 Blender/leaf_buffers.py` after exporting a plant or rock library. It checks every vertex, normal, color, wind coordinate and triangle during conversion. The default build stores the resulting color and UV arrays in `BIO4` files so the game can read them directly. Godot and the Blender field study also accept unconverted `BIO3` exports.

## The distant forest

Tree meshes stop at `extent` in `Godot/world/foliage.gd`. `world/woodline.gd` plants one card for every tree at its own root, and `shaders/woodline.gdshader` hides those inside that distance. After changing a `_sky` tree mesh or its materials, photograph the six forms again. This step needs a renderer.

```sh
"$GODOT_BIN" --path Godot res://tests/bake_woodline.tscn -- --qa
"$GODOT_BIN" --headless --path Godot --import
python3 tools/qa.py --skip-import woodline
```

## Rebake the population and rigged examples

```sh
"$GODOT_BIN" --headless --path Godot --import
"$GODOT_BIN" --headless --path Godot res://tests/bake.tscn -- --qa
"$GODOT_BIN" --headless --path Godot res://tests/gallery.tscn -- --qa
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/field_guide.py
"$BLENDER" -b "Blender/Field Guide.blend" --python-exit-code 1 --python Blender/check_gallery.py
```

The last step checks posed vertices in the saved scene against Godot samples. Open collection **05 • Builder and sea studies** to compare Copper mantle, Shoal diver and Deepbell. The two builder recipes live in `Godot/tests/studies_catalog.gd`. The row in `Godot/tests/mantle.tscn` is made through the editor controls and checked against the export recipe. To refresh the illustrated catalog, run these with graphics available and the editor closed.

```sh
"$BLENDER" -b Blender/Anatomy.blend --python-exit-code 1 --python Blender/render_details.py
for scene in plates shapes portraits paws placed_eyes nest_plates faces showcase
do
  "$GODOT_BIN" --path Godot --resolution 1280x800 --disable-vsync "res://tests/$scene.tscn" -- --qa --plates
done
"$GODOT_BIN" --headless --path Godot --import
```

### Reefs and Deepbells

The release includes both detail levels of the reef library. To regenerate the 27 forms, their material atlas, the Suncup, the light field and the sound bank, run these from the project root.

```sh
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/reef.py
"$BLENDER" -b --factory-startup --python-exit-code 1 --python Blender/heartreef.py -- --save
python3 Blender/refractor.py
python3 Audio/deepsound.py
```

Re-export hand edits to `Blender/Reef.blend` with `Blender/export_assets.py`. When altering the outline of a solid formation, update the collision boundaries alongside it. `Blender/Suncup.blend` is a pose study. Edit the curves in `heartreef.py` for the animated mesh used in the game. `refractor.py` projects refracted light into a repeating 72-frame field. The underwater shader reconstructs distances from the depth buffer and applies the moving light to animals, stones and plants in world space.

`Godot/simulation/downcurrent.gd` holds the navigation and rescue rules. Add a nursery there, check its connections with `tests/deepwater.tscn`, and dress its approaches in `world/reef.gd`. `simulation/tidebells.gd` places three family routes. The mother and both calves use the same Deepbell body plan from `simulation/templates.gd`. After changing that plan, rebake the population and refresh the plates. `tests/deepbells.tscn` follows the families around the island, exercises pitches, rewards and reloading, and checks seabed clearance. The sound test is `tests/deepsound.tscn`. Pass `-- --qa --capture` for a stereo recording check.

The GLB exporter includes the four-second **Swim** loop and **Field study** on the same armature. The pose comparison in `Blender/check_transfer.py` reads eight reference samples from each action. Re-export old study files with their accompanying motion records before running it.

The mother follows the same route when breaching. The ascent, entry and drag in `simulation/sounding.gd` use simulation time. `world/deepbells.gd` places spray at the exit and re-entry points. `shaders/breaker.gdshader` animates drops and mist while `shaders/water.gdshader` disturbs reflections around the impact. `Audio/deepsound.py` generates the localized water strike. Use `tests/sounding.tscn` to recheck the path, slope clearance and call eligibility. `tests/porpoise.tscn` and `tests/waterline.tscn` check framing and support captures.

### Coldlight

In a night swim the ray selected by the contact call comes from the existing school. The shore distance samples keep a sandbar from joining two pools acoustically. The approach uses the swimmer’s regular obstacle checks and separation. Nine visible fins can stir the plankton at once. Paw waves and the wake use the existing water film. The glow on a hide is evaluated in bind space, so the rank, pose or proportions can change without losing the spots. Animated GLB files carry the markings in the editable recipe, plus the night value in a second UV set and an embedded emissive ramp. Run the `coldlight`, `moonpool`, `markings` and `transfer` tests with `tools/qa.py`. Use `--qa quick emit coldlight` with `tests/portable.tscn` and check the output with `Blender/check_transfer.py`.

## Audio

The nine album masters are in `Godot/sound/score`. Six further instrumental pieces in `Godot/sound/interludes` play during long builder sessions or respond to the time, weather and your progress through the island. The playlist, region changes and mixing are controlled by scripts under `Godot/sound`. To regenerate the effects and environmental loops from the included audio inputs, make a Python virtual environment with NumPy and SciPy, make sure FFmpeg with libvorbis is on PATH, then run `python3 Audio/design.py`. This overwrites the sound effects and landscape loops. Run `python3 Audio/resonance.py --review work/calls.wav` to rebuild the thirteen vocal registers, the mouth motion curves in `Godot/sound/calls.json` and a review reel. Create `work/` first or omit the review option. Then run `python3 Audio/foley.py --preview work/foley.wav` to rebuild `Godot/sound/foley.dat` and `Godot/sound/phrasing.json`. The FOL3 bank stores 24 kHz effects. The phrase timings keep the jaw and throat in sync with the vocal recordings. Reimport the project in Godot afterward.

Field sound uses a dedicated 3D listener. It turns with the view and stays within 5.61 m of the animal when you zoom out. The guide and studio pause live calls during a preview. A field test switches to the draft animal. Free flight uses the existing slipstream loop, with pitch and gain following the climb, glide, dive and flare.

Run `godot --headless --audio-driver Dummy --path Godot res://tests/audio.tscn -- --qa` to check the listener, overlapping attack warnings, preview controls and flying companions. The corresponding `res://tests/audio_campaign.tscn` and `res://tests/audio_journey.tscn` scenes check score and field transitions. Add `--minutes=48 --cutovers` after `--qa` for a long island walk with menu and studio breaks.

Run `python3 Audio/highwood.py` after rebuilding the titan meshes. The script reads leaf and branch positions from the three full-detail meshes, then writes `Godot/sound/branches.json` and `Godot/sound/landscape/highwood.dat`. These small tables keep the sources in place as the renderer changes detail. `python3 tools/qa.py --skip-import highwood` checks them against the trees in the game, follows each ascent, and verifies the four short reward phrases and the pause for a flock answering a call.

### Footsteps

`Audio/footsteps.py` writes the 52 dry footstep recordings into the bank. `Audio/foley.py` runs it last. To hear a change without rebuilding the bank, run `python3 Audio/footsteps.py --preview steps.wav`. Playback level and pitch are in `foot()` in `sound/performance.gd`.

## Field calls

Hold Sense to test the listening gait. `Godot/simulation/prowl.gd` samples the line of sight, hearing and scent of nearby wildlife using the simulation clock. Pick a still adult and try both sides of the wind. `sound/call.gd` captures the voice recipe at the end of the phrase. The save keeps its timbre, pitch and second voice so it can reproduce the sound even after the animal has gone. Matching a voice in the builder takes the current anatomy and body size into account.

Run `python3 tools/qa.py --skip-import prowl listening voices gamepad colonies` after importing. The scenes exercise stealth at different frame rates, the playable approach and answer, the studio and its mixer, and the handling of player-created species in reused territories.

## Routes and running

`simulation/caudal.gd` derives swimming thrust from the tail. `simulation/wilderness.gd` applies fitted parts, habitat rewards and instincts. The route planner chooses a walking and swimming cost profile for the animal. `ui/crossings.gd` measures the final path against the actual shoreline, independently of those costs. Run `tests/crossings.tscn` to compare the Echo Bloom routes and swim distances for an Ash stalker, the same animal with fins and a Tide viper.

`simulation/gallop.gd` records actual land travel, the approach and the landing. `tests/gallop.tscn` exercises speed, stamina, jumps, interruptions and pack movement at different time steps. `tests/first_choices.tscn` checks the early branch in Journey and previews of new rewards.

## Yearling outings and wind

`Godot/simulation/outings.gd` handles your three yearlings, the route back to the clutch and the call each youngster keeps. The game saves a voice description alongside each completed lesson. Loading reconstructs the three berry bushes by ID before restoring their harvest timers. An unfinished call resumes at the step where you teach it. Records without outings keep their existing brood.

Run `python3 tools/qa.py --skip-import outings first_outings home nursery breeze meadows botany pollinators` to test the outings, real input, temporary interruptions, and the connection between prowl, weather and wind across the vegetation.

The nine crown paths use the tree centers and heights in the island survey. Each launch point and the altitude where a straight climb gives way to a turn are in `Godot/simulation/canopy_flight.gd`. Check the gaps again after moving the trees or changing the branch geometry. The bank follows a tangent, with a radial correction for drift. The wings, duet locks, motion, saves and flock are shared with open flight. Only the first ascent per tree awards a new palette and DNA.

Run `python3 tools/qa.py --skip-import skyward canopy treetops` to check all 49 updrafts, climbs at 24, 60 and 90 Hz, interrupted climbs, birds, saves and the route from the map to the new palette in the builder.

## Shell gardens

`Blender/nacre.py` writes four indexed mesh surfaces to `Godot/art/nacre.dat`. The Blender scene and runtime share the same rest geometry. `simulation/nacre.gd` defines each feeding group, timing pattern and coat recipe. `world/valves.gd` animates the hinges. The shader adds nacre, growth bands and individual feeler movement. The entry in Paint reuses the same recipe. The assigned animals carry the colors in individual materials without changing their species mesh or their relatives elsewhere.

## Ridgeback stone

The creature throws banded chert. The bank has two dry fractures and a softer landing for wet silt. `Godot/art/chert.dat` holds the original surface, the reference coordinates for its mineral veins, 48 fragment meshes, their rotations, positions and ground clearances, plus one sound cue per fracture. The strike itself runs in the combat simulation. These samples only drive the secondary movement. Godot turns each take toward the source of the throw and places the fragments on the local bank or river bed. The water is animated separately.

The standalone Python engine from [Physika 0.4.2](https://github.com/voyager-so/physika) is an optional authoring dependency. Playing, exporting and opening the Blender scene require no Physika installation. The app ships the result of our own scene, with no engine binaries, add-on or simulation caches. Run these commands from the project root to regenerate it. Use a fresh environment for the Python tools.

```sh
python3 -m venv .chert-env
.chert-env/bin/python -m pip install "physika==0.4.2" numpy scipy
.chert-env/bin/python Blender/chert.py --write
"$BLENDER" -b --factory-startup --python-exit-code 1 -P Blender/chert_studio.py
"$BLENDER" -b Blender/Chert.blend --python-exit-code 1 -P Blender/chert_studio.py -- verify
```

The Blender project contains editable linear keys. Edit the recipes in `Blender/chert.py` and regenerate both files to change the in-game motion. Manual tweaks inside Blender stay in that file. `tests/river_stone.tscn` checks the three impacts, contact sounds, controls and reduced-motion mode.

## Jaws, color and stance

`Blender/feeding.py` builds the primary jaws and extra mounted mouths. Each tooth has two cap vertices after its rings. The surface channel in [1, 2) stores `1 + root_cap / 32768`. The tip cap follows the root. Keep vertex order when editing these meshes. Stations from 4 to 1005 identify bills. Stations starting at 2048 identify the curved split jaw. In both cases the fractional part divided by 0.91 gives the angle in turns. Run `enamel`, `feeding`, `gular` and `fauces` after changing teeth, bills or gums. The enamel test isolates each jaw from the body’s breathing motion before measuring tooth movement.

Change species markings in `Godot/simulation/markings.gd` and tune individual starting forms in `simulation/morphology.gd`. The masks in `shaders/markings.gdshaderinc` and the pattern in `shaders/pelt.gdshader` have matching dry color calculations in `actors/coat_sample.gd` for GLB export. The animated GLB has a baked approximation of the dry game material. The 3D viewer supplies lighting. Run the `markings` and `pigment` tests after changing either path. After changing a wildlife recipe, rebuild the population and the reference libraries.

The optional standing balance guide in `ui/stance_guide.gd` uses `simulation/balance.gd`. Its estimate ignores cosmetic attachments and external loads. Run the `posture` and `locomotion` scenes to compare resting support with the moving joints.

The prebuilt population uses the same templates and sculptor as the editor. Whenever the generated geometry or binding layout changes, update the edition prefix in `Wild.recipe_key`, then run the population bake before testing `field_transfer` and `arrival`. For changes to resting joint shapes or stride recovery, run the optional stress scene from `Godot/` with `godot --headless --audio-driver Dummy res://tests/extreme_legs.tscn -- --qa stress`. Add `alternate` to sample twice as many poses.

### Repeating a part on the skin

`Godot/simulation/part_row.gd` samples the surface in the rest pose. It places a saved group at each target distance, adjusts the spacing as the row tapers and raycasts against the sculpted back and tail plates. `Godot/ui/rows.gd` previews this on a temporary draft. Keep commits ordinary attachments in one edit, so every descendant can still be repositioned or saved to the parts shelf. The 32-placement budget counts each child in a group. The full group must fit.

Run `python3 tools/qa.py --skip-import part_row row_tools crafted inheritance` to check the surface contacts, drag handles, price, group links, undo and inheritance.

## Balance

- `simulation/skills.gd` holds the skill trees, species levels, Charm and Might. A species level comes from its health, using `RANKS`.
- `GROWTH` and `COST` in `simulation/parts.gd` set when body parts unlock and what they cost. `STANDARD` in the same file and `DIETS` in `simulation/faces.gd` hold the levels of the other parts.
- DNA income is in `consume`, `credit_hunt` and the duet reward in `simulation/encounters.gd`, and in `payment` in `simulation/ranges.gd`. The `campaign` test plays the whole story and prints the DNA left at the end. That was about 470 after spending about 25, against roughly 1,270 for every part.
- `simulation/nemesis.gd` holds the rival: what it takes, how it grows and how a rivalry ends. `lessons` in `simulation/parts.gd` works out which parts the lineage has learned from animals it knows. `simulation/feats.gd` lists the feats.
- `simulation/tutorial.gd` lists the lessons. `ui/coach.gd` draws them.

## Save files and chapter history

The field saves a detached snapshot on a background worker. Manual saves and slot changes join any active writer first. The prior readable save is stored beside its replacement as `.backup`. `simulation/keepsakes.gd` stores the founder and each chapter’s final design separately from purchases. `world/portrait.gd` renders a single unobstructed camera view into the live scene when possible. The record falls back to chapter art if a shot is unavailable. Original designs can always be inspected independently of their pictures.

`tests/milestones.tscn` checks field progression, a cold restore, viewing an earlier organism, copying it into the studio and undoing it. `tests/safekeeping.tscn` stresses large saves with full paint and sculpt data. `tests/continuity.tscn` checks ally identity, movement, shell rewards, recovery from a truncated primary and the backup. Each file test uses temporary or QA-only storage.

## Test and export

Install the **4.7.2 stable export templates** from the Godot editor. The macOS preset exports a universal executable, including arm64, with an ad hoc signature. It has no Developer ID or Apple notarization. For personal local builds use the commands below. Public distribution would require your own signing and notarization setup.

```sh
mkdir -p build
"$GODOT_BIN" --headless --path Godot --import
python3 tools/qa.py --skip-import
"$GODOT_BIN" --headless --path Godot --export-release "Apple Silicon" "$PWD/build/Bloomwild-Mac.zip"
python3 tools/check_bundle.py build/Bloomwild-Mac.zip --project Godot
```

To exercise the packaged game on a Mac, expand the ZIP into `build`, then use the game’s built-in playtest. It writes under `~/Library/Application Support/Bloomwild/playtest`. The static bundle checks do not verify the behavior of Metal or Gatekeeper.

```sh
"build/Bloomwild.app/Contents/MacOS/Bloomwild" --resolution 1440x900 -- --qa --manual --verify
```

`python3 tools/source_bundle.py` makes a new source ZIP under `build`. The archive excludes intermediate caches and local settings. To verify a fresh extraction on macOS, from the folder containing this file run `shasum -a 256 -c SHA256SUMS`.

For a CPU-only timing breakdown of walking among herds, rotating in the fen and standing still, run the optional profile in the source project. It measures the script and scene updates for a fixed 60 Hz simulation. Use the Godot profiler on your target machine to measure Metal rendering and frame rates.

```sh
"$GODOT_BIN" --headless --path Godot res://tests/field_times.tscn -- --qa steps=600
```

## Credits

Third-party notices live under `Godot/assets` and in the in-game credits. See `Godot.txt` for engine notices, `Three.txt` for authoring geometry, `icons/Lucide.txt` for icon credits, `fonts` for the font licenses and `materials/Poly Haven.txt` for creators and links to the CC0 surface photographs. Keep these files with the game.

Landform details use two public-domain United States Geological Survey 3D Elevation Program (3DEP) 1/3 arc-second elevation tiles, [San Juan Mountains](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/13/TIFF/current/n38w108/USGS_13_n38w108.tif) and [Sierra Nevada](https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/13/TIFF/current/n37w119/USGS_13_n37w119.tif). The game resamples, blends and reshapes local folds into its own island. The included `folds.dat` is sufficient to rebuild the terrain offline. To replace it with new tiles, run these commands with GDAL and the two TIFFs in the project root. The current USGS tiles can change.

```sh
mkdir -p work/dem
gdal_translate -of ENVI -ot Float32 -projwin -107.99 37.994 -107.46 37.725 USGS_13_n38w108.tif work/dem/sanjuan.raw
gdal_translate -of ENVI -ot Float32 -projwin -118.63 36.87 -118.132 36.561 USGS_13_n37w119.tif work/dem/sierra.raw
python3 Blender/highlands.py --inputs work/dem
```

Follow the rebuild instructions from the catchments step onward.

