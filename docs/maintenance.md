# Maintaining Skybolt

Use the repository root for these commands. Playing in the Godot editor needs only Godot 4.8 stable. An ordinary launch opens the player's local profile. Use the script suites or a disposable OS account for tests. See [CONTRIBUTING.md](../CONTRIBUTING.md) for commit, PR, and documentation conventions.

## Start from a clean checkout

Use Node.js 22.18 or later with npm, Bash, and the Godot 4.8 stable editor. On Windows run the shell scripts in a Bash environment. Set `GODOT` to an absolute executable path if `godot` is missing from PATH. For example, on macOS you can use `export GODOT="/Applications/Godot.app/Contents/MacOS/Godot"`.

```sh
npm ci
npm run bank:check
npm test
npm run test:native
```

- **bank:check** checks the authored bank, generated lesson files, shared asset copies and released speech coverage without changing files.
- **test** runs Node tests for the adapters, answer keys, media checks, browser practice and match logic.
- **test:native** imports the project and runs the profile, journey, classroom, actor, terrain, harvest scenery, warm-up, flag bot, field cover, race, workshop, simulation, route and navigation suites with Godot. The [route suite](../godot/tests/route_test.gd) walks a loop through two districts, follows the Adventure road and visits every chest in two mirrored layouts. The [navigation suite](../godot/tests/home_test.gd) checks travel to map pins and back to the road. The tests need no display, export templates or test add-on. The profile suite deliberately tests failed saves. For complete flag, chase and Adventure squad replays plus every map pin in both layouts, run `npm run test:native -- --full`.

Run the Godot test, board export and desktop release commands one at a time in a checkout. They share the local import cache. The [historical playtest log](overnight.md) includes machine-specific paths and results from older builds.

## Check frame pacing

Run the [frame benchmark](../godot/tests/frame_bench.gd) in a graphical session with the test window in focus. It uses a disposable profile, silent audio and scripted controls. Use the same computer, resolution and engine build for both runs.

```sh
godot --path godot --script tests/frame_bench.gd --disable-vsync --audio-driver Dummy --resolution 1280x720
godot --path godot --script tests/frame_bench.gd --disable-vsync --audio-driver Dummy --resolution 1280x720 -- performance
```

Record the first run separately, then repeat with the shader cache warm. The script runs world 1248 at one simulation step per frame and reports load plus 48 warmup frames separately from 180 sampled frames per mode. Compare the median (p50) with p95, p99 and the slowest frame to catch pauses. Lower frame times are better. At 60 fps each frame has about 16.7 ms.

To compare gameplay updates without a display, run the same replay headless. Check that the player ends in the same position in both runs. The controller percentiles time `app._process()` only. A headless run cannot measure rendering or diagnose driver stalls.

```sh
godot --headless --path godot --script tests/frame_bench.gd -- performance
```

Keep scenario rules in GDScript. If updates take up too much of the frame budget, use the [Godot profiler](https://docs.godotengine.org/en/4.8/tutorials/performance/cpu_optimization.html) to identify the cost first. A self-contained calculation such as searching many bot paths together could justify a [Rust GDExtension](https://github.com/godot-rust/gdext). Compare the same replays including the cost of moving data across the language boundary. A native extension also needs builds and launch tests for every desktop target.

Windows uses Godot’s Mobile renderer with Vulkan and the engine’s [graphics fallbacks](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html). Linux and macOS keep Compatibility. To compare OpenGL on Windows, add `--rendering-method gl_compatibility` before the user arguments. [Godot’s pipeline guide](https://docs.godotengine.org/en/4.8/tutorials/performance/pipeline_compilations.html) explains why shader baking is unavailable in headless exports.

A graphics driver compiles a shader when something first needs it, which can stop play for a tenth of a second or more. [warm_up.gd](../godot/warm_up.gd) draws a speck of every mesh and material pairing while “Building world” is on screen, once for the main camera and once for the map or mirror. It looks through the stage, including hidden nodes. If an effect, scenery layer or material can first appear later, add a hidden sample when the match is built, as [actors.gd](../godot/actors.gd) does for oil and shockwaves. Share one shader file between copies instead of creating shaders in code. The [warm-up suite](../godot/tests/warm_up_test.gd) visits every district, sets off the effects and names anything that was missed. It runs without a display, so confirm the result with the frame benchmark.

The [controller](../godot/main.gd) requests [single-frame updates](https://docs.godotengine.org/en/4.8/classes/class_subviewport.html) for map scenery at 15 Hz and the chase mirror at 30 Hz. Update the inset camera only with its texture so full-rate HUD icons stay aligned. [MultiMesh](https://docs.godotengine.org/en/4.8/tutorials/performance/using_multimesh.html) culls a whole batch. Check both cameras when changing [coin visibility](../godot/actors.gd) or [terrain batches](../godot/world/builder.gd).

## Where a change belongs

| Change | Edit here | How it reaches the player |
| --- | --- | --- |
| Prompt, choices or clue | [Authoring bank](../question-bank/bank.json) | [Release adapter](../src/questions.ts) selects ordered IDs. The browser imports the shared set. [Sync](../tools/sync-bank.mjs) writes `godot/assets/bank.json` and `visuals.json`. |
| Skill or challenge level | [Bank topics and items](../question-bank/bank.json) | [Portable filters](../question-bank/select.mjs) use these fields. Editing them alone leaves the difficulty and sequence of both Skybolt games unchanged. |
| Diagram, preview or model step | [Godot lesson models](../godot/lessons/) | [Overlay](../godot/overlay.gd) presents the model. The [board exporter](../godot/tests/export_boards.gd) renders the same steps without opening a player profile. |
| Artwork, music or announcer | [Shared art](../public/art/) ([style guide](art.md)) and [game audio](../public/audio/) ([audio guide](audio.md)) | The browser uses these files directly. Sync copies WebP files to `godot/assets/` and MP3 files to `godot/assets/audio/`. |
| Question or spelling audio | [Classroom recordings](audio.md) | Godot owns the files. The browser build copies its matching prompts. The portable pack includes audio for its selected items. |
| Practice and rewards | [Desktop journal](../godot/journal.gd), [browser order](../src/practice.ts) and [browser rewards](../src/classroom.ts) | Each host chooses when to offer review. A retry earns the full reward. Keep the saved question ID stable when changing a title. |
| Adventure gathering and crafting | [Workshop](../godot/workshop.gd), [crafting screen](../godot/workbench.gd), [resource placement](../godot/adventure_country.gd), [ore and hit effects](../godot/world/harvest.gd) | A match owns a backpack, partial damage and cleared IDs. The renderer hides only the matching instances in each terrain batch. Crafting uses the existing Blacksmith equipment rules. |
| Capture the Flag building | [Cover placement](../godot/field_cover.gd), [cover meshes](../godot/cover_view.gd) | Each match maintains up to three temporary blocks. Movement, combat and bots query the combined collision data. Placement and expiry leave the seeded track unchanged. |
| Adventure friends | [Sidekick plans and personalities](../godot/sidekick.gd), [simulation](../godot/match.gd) | Each friend picks what to do next around the player. The simulation still owns movement, damage and rewards. |
| Match or controls | [Mode configuration](../godot/mode.gd), [desktop controller](../godot/main.gd), [simulation](../godot/match.gd), [runner state](../godot/runner.gd), [interface](../godot/interface.gd) | The controller routes actions and advances play at 60 simulation steps per second. The classroom pauses both teams and their timers. |

### Change one lesson

1. Find the item by ID. Solve it independently. Edit the source and keep the answer index in authored order. Use `target` for spoken spelling words so readers skip distractors. See the [bank format](../question-bank/README.md#format-1).
2. Check the matching model. For example, changing the group sizes for `m3-array-1` also affects `CELLS` in [maths.gd](../godot/lessons/maths.gd). A text edit cannot redraw the groups automatically. Replace the prompt recording and update its exact wording in the manifest after listening.
3. Run `npm run bank:sync`. Review the diff and commit the intended mirrors and Godot import metadata with their sources. Never hand-edit the generated JSON. If sync reports an orphaned asset, check for a renamed or accidentally deleted source before removing either file.
4. Repeat the checkout checks after editing. Test the changed model on a display, including a mistake, hint, replay and correct retry. Confirm the right team benefit and return path. Use the [playtest sheet](learning-game-workflow.md#a-reusable-playtest-sheet) to separate scripted evidence from learner feedback.

A draft with a missing or stale recording can still be previewed. The game skips that prompt clip and the portable exporter omits it. The release check requires the full set. Matching text and filenames cannot prove that the narrator spoke correctly.

### Add a year or start another game

For a standalone game follow [Connect another game](../question-bank/README.md#connect-another-game). Keep scoring, story and saves in that game. The exported bank supplies the question, board sequence and recordings. The [teaching handbook](teaching-methods.md) explains how to adjust difficulty independently of school year.

For a new bank-only topic, supply its own board files as described in the [bank guide](../question-bank/README.md#maintain-the-skybolt-source). Skybolt currently selects three items per released topic. Adding a year to Skybolt itself also needs models, menu capacity, profile validation and release IDs. Update both hosts' coverage and progression tests for any shared activities. Preserve old IDs for history and assign new IDs to new skills or different questions.

### Add a game mode

First decide whether the player needs a new set of rules or a different way to start an existing game.

1. **For a variant**, follow Boss Battle in [Scenario](../godot/scenario.gd). It reuses Zombie Run's course and movement, gives the player armour for the first fight and advances to the second after a win. It never writes a race time. Put setup in `start()` and calculate the final payout and record key in `score()`. The controller applies the result once and saves it.
2. **For a new mode**, register a stable ID in [Mode.SPECS](../godot/mode.gd). Specify the camera, scenery, controls, map, encounters and rewards. Give each timed mode a unique `record_format` such as `relay_%d`. An empty format disables records. Keep the uncaught bonus independent of timing. Put new rules with their own state in a match-owned object like [Race](../godot/race.gd) or [Workshop](../godot/workshop.gd). Decide how players spawn, how bots act and what ends a round.
3. **Connect the lobby** through [the interface](../godot/interface.gd). Base game cards send `play_<id>` so a mode name cannot intercept a menu action. [The controller](../godot/main.gd) creates a fresh Scenario for every launch, including replay. After any wait during loading, check that the request is still current before touching the stage. A cancelled game and its replacement can both see the loading screen.
4. **Test a full round** with `npm run test:native -- --full`. Extend the [match tests](../godot/tests/match_test.gd) for scoring, the [journeys](../godot/tests/journey_test.gd) for classroom pause, resume and replay, and the [warm-up tests](../godot/tests/warm_up_test.gd) for cancellation. Check that replay starts fresh, rewards arrive once and free roam leaves records alone.

#### Share the world between rules and rendering

Use [Track](../godot/track.gd) for gate numbers, trigger distances and positions. For example, `track.gate_z(track.warden_gate())` locates the Warden on courses of different lengths. Keep the [route tests](../godot/tests/route_test.gd) in sync with any intentional changes to these boundaries.

[Track](../godot/track.gd) defines the seeded course and collision geometry for the fixed-step simulation and [streamed scenery](../godot/world.gd). [world.gd](../godot/world.gd) delegates rendering to the style named by `world_style` in [mode.gd](../godot/mode.gd) (currently `arcade_islands` in [style_arcade.gd](../godot/world/style_arcade.gd) for Capture the Flag, and `dungeons` in [style_dungeons.gd](../godot/world/style_dungeons.gd), shared by both Zombie Run's chase camera and Adventure Mode's isometric camera), built on [biome_palette.gd](../godot/world/biome_palette.gd), [builder.gd](../godot/world/builder.gd) and [props.gd](../godot/world/props.gd). The `dungeons` style also uses its own kits and shaders, described in [Build the Dungeons world](art.md#build-the-dungeons-world). [Actors](../godot/actors.gd), [bosses](../godot/bosses.gd) and the [HUD](../godot/hud.gd) display that state. Keep scoring and bot behaviour in the simulation so the [match suite](../godot/tests/match_test.gd) can run without a renderer.

In Adventure, [the countryside generator](../godot/adventure_country.gd) adds surfaces, paths, places and solid footprints to Track. It has a separate random seed so adding trees leaves the main route’s loot unchanged. Keep playable geometry here so the [district map](../godot/adventure_map.gd) and [3D scenery](../godot/world/countryside.gd) agree. Place IDs link map pins to bonus stars. The match records collected places for the current trip.

[Adventure steering](../godot/adventure_guide.gd) uses [a local path search](../godot/home_path.gd) when Q needs to reach a pin or rejoin the road. The controller passes that direction through ordinary movement and cancels assistance when the player steers. Keep the physics and rewards in the simulation.

The [simulation](../godot/match.gd) assigns one eligible runner to each dropped flag and checks sight before targeting an opponent. The [flag bot tests](../godot/tests/flag_ai_test.gd) cover recovery, escort, stealth and lane changes. In Adventure, a stalled bot requests a [short local route](../godot/bot_route.gd) with a retry delay. Keep this separate from the longer player-requested route so a crowd of pursuers never needs to plan across a district every frame. When changing a solid footprint, update it through Track so the row and cell indexes agree.

The match owns movement and collisions in Zombie Run and hands everything else to the [race rules](../godot/race.gd): places, hearts, rivals, monsters, fireballs and the giant. `sim.race` is empty in the other modes, so call `sim.giant_turn()` or `sim.giant_moment()` from shared code. During a giant moment the player cannot see the road, so the race steers for them. The [race suite](../godot/tests/race_test.gd) starts moments along whole courses to prove that nobody falls or gets stuck. It also covers lives, gear and climbing in Capture the Flag. [creature.gd](../godot/actors/creature.gd) builds the piglins, Blazes, Endermen and the dragon’s face.

Lives in Capture the Flag come back only with food. Before moving food or changing how often rivals hit, play whole rounds on many layouts and compare how often the player loses all three.

## Save compatibility

[Profile](../godot/profile.gd) owns `user://skybolt_v2.json`. The journal, settings and live match share its data and boost dictionaries. Restore them before starting a match and update them in place. The browser game has independent browser storage. Neither save belongs in the reusable pack.

Keep existing record keys stable. World 1248 uses `1248` for Zombie Run and `adv_1248` for Adventure. Older versions counted Boss Battle as a full race. Loading drops times under 60 seconds only for numeric race keys, so a short game with its own prefix can keep its best time.

Recognised unversioned saves migrate to version 2. Invalid fields in a known format fall back individually. Unreadable or unsupported profiles stay untouched for the session. A yellow lobby notice warns that new progress is temporary. For a failed write the game can retry on its next save. Keep the original file before investigating. Check permissions, available space and the save version. Test format changes on copies and add migration fixtures to [profile_test.gd](../godot/tests/profile_test.gd).

## Export the question library

Use Python 3 on PATH as `python3` and a graphical session with Godot. On Linux, Xvfb can provide the display. Export templates are unnecessary. After `npm ci`, install Playwright Chromium and its required system libraries for the tests.

```sh
npx playwright install chromium
npm run bank:build
npm run bank:test
```

Open `build/Question-library.html` offline. To try the handoff, unzip `build/Question-bank.zip` and run `node practice.mjs` inside the extracted `Question-bank` folder. This checks a selection of fractions and spelling using the shipped files. The [pack test](../tests/library.mjs) exercises both viewers, shuffled previews, narration checks, filtered downloads and a future year.

## Package the desktop game

Install the export templates matching the 4.8 stable editor and make Python 3 available as `python3`. Run `./tools/build-native.sh`. The script syncs assets, verifies speech coverage, exports the three targets and runs [package checks](../tools/check-packages.py). It replaces `build/Skybolt-Windows.zip`, `build/Skybolt-macOS.zip` and `build/Skybolt-Linux.zip`. For export failures inspect `build/import.log` and the target log under `build/`.

Each archive includes the [play guide](desktop.md) as `Play guide.txt`. Launch on each available platform with a disposable profile and report which systems were actually played. Package checks cover executable architectures and embedded resources. For the separate WebGL build follow [browser development](browser.md#develop).
