# Maintaining Skybolt

Use the repository root for these commands. The Godot 4.8 game uses the same Rust simulation on desktop and Web. The earlier Three.js edition uses TypeScript. An ordinary launch opens the player's local profile. Use the script suites or a disposable OS account for tests. See [CONTRIBUTING.md](../CONTRIBUTING.md) for commit, PR, and documentation conventions.

## Start from a clean checkout

Install Node.js 22.18 or later with npm, Bash, the Godot 4.8 stable editor and [stable Rust](https://rustup.rs/) (1.94 or later). Use a native toolchain with a linker. Check that `cargo --version` works in the terminal you use for npm. In Bash you can run `source "$HOME/.cargo/env"` after installing rustup. On Windows use Git Bash and the MSVC Rust toolchain with Visual Studio C++ Build Tools, on Linux x86-64 install build-essential and on macOS install Xcode Command Line Tools. Set `GODOT` to an absolute executable path if `godot` is missing from PATH. For example, on macOS you can use `export GODOT="/Applications/Godot.app/Contents/MacOS/Godot"`.

```sh
npm ci
npm run build:rust
npm run bank:check
npm test
npm run test:rust
npm run test:native
```

After `build:rust`, open [project.godot](../godot/project.godot) in the editor and press **F5**. For a terminal launch run `godot --headless --path godot --import` first, then `godot --path godot`. Close the game and editor before rebuilding the extension, especially on Windows. The [build script](../tools/build-rust.sh) stages the release library in `godot/native/bin/`. Its filename must match the [extension descriptor](../godot/native/skybolt.gdextension). If a native class is missing, rebuild, reimport and check the first extension loading error. The test, board and export scripts build their libraries automatically.

- **test:rust** runs the [Rust workspace](../native/Cargo.toml) tests. Use `cargo test --manifest-path native/Cargo.toml -p skybolt-core --locked` for the engine-independent rules only. Run `cargo fmt --manifest-path native/Cargo.toml --all --check` and `cargo clippy --manifest-path native/Cargo.toml --workspace --all-targets --locked -- -D warnings` before submitting Rust changes.
- **bank:check** checks the authored bank, generated lesson files, shared asset copies and released speech coverage without changing files.
- **test** runs Node tests for the adapters, answer keys, media checks, browser practice and match logic.
- **test:native** imports the project and runs the profile, journey, hall plan, solo maze, shifting walls, hallway battles, discoveries, classroom, actor, native terrain and spatial queries, terrain rendering, harvest scenery, warm-up, flag bot, field cover, race, workshop, simulation, route and navigation suites with Godot. The [route suite](../godot/tests/route_test.gd) walks a loop through two districts, follows the Adventure road and visits every chest in two mirrored layouts. The [navigation suite](../godot/tests/home_test.gd) checks travel to map pins and back to the road. The tests need no display, export templates or test add-on. The profile suite deliberately tests failed saves. For complete flag, chase and Adventure squad replays plus every map pin in both layouts, run `npm run test:native -- --full`.

[Pull request checks](../.github/workflows/checks.yml) run Prettier, **bank:check**, **test**, the classic browser build with its offline test, Rust formatting, `skybolt-core` tests and the Godot suites. Run clippy and the remaining browser checks locally when relevant.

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

For a narrower comparison use `godot --headless --path godot --script tests/simulation_bench.gd`. This [simulation replay](../godot/tests/simulation_bench.gd) measures 720 ticks per mode after 120 warm-up ticks. It reports microseconds, including data transfer to Rust. The trace hashes every runner position after every step. Compare the same engine, OS, inputs and world before comparing times. A changed hash calls for investigation even if the player ends in the same place. Alternate builds on an otherwise idle machine. Use the [Godot profiler](https://docs.godotengine.org/en/4.8/tutorials/performance/cpu_optimization.html) for frame costs beyond the simulation.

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
| Question or spelling audio | [Classroom recordings](audio.md) | Godot owns the files. The browser build copies matching prompts, clues and choices. The portable pack includes audio for its selected items. |
| Practice and rewards | [Desktop journal](../godot/journal.gd), [browser order](../src/practice.ts) and [browser rewards](../src/classroom.ts) | Each host chooses when to offer review. A retry earns the full reward. Keep the saved question ID stable when changing a title. |
| Adventure gathering and crafting | [Workshop](../godot/workshop.gd), [crafting screen](../godot/workbench.gd), [resource placement](../godot/adventure_country.gd), [ore and hit effects](../godot/world/harvest.gd) | A match owns a backpack, partial damage and cleared IDs. The renderer hides only the matching instances in each terrain batch. Crafting uses the existing Blacksmith equipment rules. |
| Capture the Flag building | [Cover placement](../godot/field_cover.gd), [cover meshes](../godot/cover_view.gd) | Each match maintains up to three temporary blocks. Movement, combat and bots query the combined collision data. Placement and expiry leave the seeded track unchanged. |
| Adventure camps | [Camp rules](../godot/adventure_camp.gd) | Each Adventure match starts with fresh shop prices, stall timers and scout rewards. The overlay reads prices from the same camp that handles purchases. [Offers](../godot/offers.gd) words each one for narration and the confirm button. |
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

The desktop game separates rules from presentation at a [Godot Rust extension](https://github.com/godot-rust/gdext). [The core](../native/core/src/lib.rs) has no engine or third-party dependencies. [The bridge](../native/bridge/src/lib.rs) converts Godot values to Rust types. GDScript orchestrates each step, runs combat and bot behaviours, presents the world and saves progress. The [binding API level](https://godot-rust.github.io/book/toolchain/godot-version.html) is 4.5. We test and ship with Godot 4.8. Commit [Cargo.lock](../native/Cargo.lock) when updating bindings and keep compiled libraries out of Git.

1. **For a variant**, follow Boss Battle. [Scenario selection and scoring](../native/core/src/scenario.rs) reuse the Zombie Run course without writing a race time. [The launch script](../godot/scenario.gd) equips the player, stages the fights and shares the selected Rust rules with the match. The controller applies each payout once. Use a unique prefix for new timed modes. Check [save compatibility](#save-compatibility).
2. **For a new mode**, add its ID to the Rust `Mode` enum and [Godot mode catalogue](../godot/mode.gd). Supply a [starting roster](../native/core/src/roster.rs) and decide how to win. [Course progression](../native/core/src/progress.rs) emits at most one stop, checkpoint or finish per step for gated courses. Add a dedicated rule module for a different objective. Keep new state local to the match, as in [Race](../godot/race.gd) and [Workshop](../godot/workshop.gd).
3. **Connect the mode** to one step handler in [Match.tick](../godot/match.gd). The player moves and collects pickups before the mode updates actors and resolves objectives. Pass the match into rule methods for one step. Avoid storing a reference back to the match in an object it owns. Roaming leaves team and goal updates idle. [Lobby cards](../godot/interface.gd) send `play_<id>`. [The controller](../godot/main.gd) creates a fresh launch on replay. After a wait check that the launch is still current before touching the stage.
4. **Test a full round** with `npm run test:native -- --full`. Extend the [match tests](../godot/tests/match_test.gd) for scoring, the [journeys](../godot/tests/journey_test.gd) for classroom pause, resume and replay, and the [warm-up tests](../godot/tests/warm_up_test.gd) for cancellation. Check that replay starts fresh, rewards arrive once and free roam leaves records alone.

#### Turning Halls

[The Rust route](../native/core/src/halls.rs) tracks visits and hidden distance to daylight. A direct trip needs five correct answers. Every miss changes the layout, but only the first miss per two steps of net progress adds a step. Even with repeated detours, eight correct answers suffice. Keep both transitions identical. [The journal](../godot/journal.gd) shares solved-puzzle history across the game and keeps unfinished maze attempts separate from classroom attempts. Fresh maze questions vary the position of the correct answer across recent doors and within a subject. Reopening a question keeps the same choices in the same order.

[The maze round](../godot/halls/round.gd) owns one [floor plan](../godot/halls/plan.gd) at a time. The lobby reserves a separate maze number for the next launch, including a manual selection. Launch consumes it once and rolls another for replay. The outdoor world remains in the profile. A given maze number reproduces the entrance, then door choices and answer outcomes seed later layouts. The optional back door folds in a separate seed without advancing the Rust route. Manual exploration can also reveal a passage. Original four-digit numbers keep their small entrance. The nearest door is the default. **M** selects a specific doorway for the current hall. Staircase pictures can direct the same trail to a prize. Walls, movement, camera clearance, pickups and the optional trail share that grid. [The stage](../godot/halls/stage.gd) switches [room geometry](../godot/halls/view.gd) under the transition and reuses the [creature meshes](../godot/halls/curios.gd). [The plan suite](../godot/tests/halls_plan_test.gd) compares paths with an independent flood fill. [The playthrough suite](../godot/tests/halls_test.gd) covers door outcomes, controls, hints, contacts, interruption, replay and payouts.

The maze owns three optional systems. [Shifts](../godot/halls/shifts.gd) retracts interior walls off camera or when the keeper opens a passage. The grid updates immediately. A revision tells the stage to rebuild the shell in place. [Battle](../godot/halls/battle.gd) handles line of sight, sword contact, pursuit and temporary slows. [Finds](../godot/halls/finds.gd) places loot and villagers and owns the satchel. Only the current match’s coins and gems enter a trade. [Villager interactions](../godot/halls/villagers.gd) pause the simulation, and riddles never enter the lesson history. The [guest models](../godot/halls/guests.gd) read these systems for animation. Add changes to the corresponding [shift](../godot/tests/halls_shifts_test.gd), [battle](../godot/tests/halls_battle_test.gd) or [discovery](../godot/tests/halls_finds_test.gd) suite and check both camera views at an occupied doorway.

#### Share the world between rules and rendering

For the outdoor modes, [Track](../godot/track.gd) builds the seeded layout and supplies elevation samples to [Rust terrain](../native/core/src/terrain.rs) once. All runners and scenery use the same height function. Replays share the decoded [collision index](../native/core/src/spatial.rs) until a permanent geometry edit. Place sky platforms before starting a match. Insert solids through `Track._block()` so both the map and live matches receive them. Keep `smashed_blocks` as one dictionary and mutate it in place. Temporary cover sends updates only when placed or expired. [The spatial tests](../godot/tests/spatial_native_test.gd) check that mining and cover stay local to a match even when two games share a track.

Pass hot data in batches. [Crowd movement](../native/core/src/crowd.rs) receives the whole squad in one call per step. Roster order determines which runner moves first in a tight space. Match Godot's single-precision vectors and double-precision scalars at each calculation boundary, then rerun the replay and [terrain fixtures](../godot/tests/terrain_native_test.gd).

To add an Adventure district, insert its entry in `ADVENTURE_ZONES` in the [mode catalogue](../godot/mode.gd). Give it four landmark names and four supplies. A camp has a scout tip in place of supplies. The three camps mark the start of the three stages. Terrain, monster strength and rally positions follow these entries. Adding a fourth stage also needs new enemies, camp dialogue and HUD support.

Use [Track](../godot/track.gd) for gate numbers, trigger distances and positions. For example, `track.gate_z(track.warden_gate())` locates the Warden on courses of different lengths. Keep the [route tests](../godot/tests/route_test.gd) in sync with any intentional changes to these boundaries.

[world.gd](../godot/world.gd) delegates rendering to the style named by `world_style` in [mode.gd](../godot/mode.gd) (currently `arcade_islands` in [style_arcade.gd](../godot/world/style_arcade.gd) for Capture the Flag, and `dungeons` in [style_dungeons.gd](../godot/world/style_dungeons.gd), shared by both Zombie Run's chase camera and Adventure Mode's isometric camera), built on [biome_palette.gd](../godot/world/biome_palette.gd), [builder.gd](../godot/world/builder.gd) and [props.gd](../godot/world/props.gd). The `dungeons` style also uses its own kits and shaders, described in [Build the Dungeons world](art.md#build-the-dungeons-world). [Actors](../godot/actors.gd), [bosses](../godot/bosses.gd) and the [HUD](../godot/hud.gd) display that state. [HUD layers](../godot/hud_layers.gd) redraw a panel only when a value passed to it changes, so pass every value it draws. Keep scoring and bot behaviour in the simulation so the [match suite](../godot/tests/match_test.gd) can run without a renderer.

In Adventure, [the countryside generator](../godot/adventure_country.gd) adds surfaces, paths, places and solid footprints to Track. It has a separate random seed so adding trees leaves the main route’s loot unchanged. Keep playable geometry here so the [district map](../godot/adventure_map.gd) and [3D scenery](../godot/world/countryside.gd) agree. Place IDs link map pins to bonus stars. The match records collected places for the current trip.

[Adventure steering](../godot/adventure_guide.gd) uses [a local path search](../godot/home_path.gd) when Q needs to reach a pin or rejoin the road. The controller passes that direction through ordinary movement and cancels assistance when the player steers. Keep the physics and rewards in the simulation.

[Flag bots](../godot/flag_bots.gd) assign one eligible runner to each dropped flag and check sight before targeting an opponent. The [flag bot tests](../godot/tests/flag_ai_test.gd) cover recovery, escort, stealth and lane changes. Use [FlagRound](../godot/flag_round.gd) to give, drop or return a flag, including in tests. A runner’s `carry` status follows `held_flag`. Resolve scoring before [contact tags](../godot/flag_combat.gd) so the winning runner cannot be tagged after the final point.

In Adventure, [monsters](../godot/adventure_mobs.gd) handle pursuit, strikes and respawning outside safe camps. A stalled bot requests a [short local route](../godot/bot_route.gd) with a retry delay. Keep this separate from the longer player-requested route so a crowd of pursuers never needs to plan across a district every frame. When changing a solid footprint, update it through Track so the row and cell indexes agree.

After the runners separate, [CourseEvents](../godot/course_events.gd) applies the Rust course decision in Zombie Run and Adventure. It handles checkpoints, gates and boss answers. Boss Battle pays the Dragon bonus and skips the race placement prize. The [journey test](../godot/tests/journey_test.gd) checks the payout through the classroom.

The [race rules](../godot/race.gd) manage places, hearts, rivals, monster spawns, fireballs and the giant in Zombie Run. `sim.race` is empty in the other modes, so call `sim.giant_turn()` or `sim.giant_moment()` from shared code. During a giant moment the player cannot see the road, so the race steers for them. The [race suite](../godot/tests/race_test.gd) starts moments along whole courses to prove that nobody falls or gets stuck. It also covers lives, gear and climbing in Capture the Flag. [creature.gd](../godot/actors/creature.gd) builds the piglins, Blazes, Endermen and the dragon’s face.

Lives in Capture the Flag come back only with food. Before moving food or changing how often rivals hit, play whole rounds on many layouts and compare how often the player loses all three.

## Save compatibility

[Profile](../godot/profile.gd) owns `user://skybolt_v2.json`. The journal, settings and live match share its data and boost dictionaries. Restore them before starting a match and update them in place. Desktop saves use a sidecar lock during writes and compare the file with the snapshot the session opened. A stale session asks the player to restart before saving again. Keep the sidecar in place so every writer locks the same file. The Godot Web edition stores this profile in IndexedDB and takes a tab lock before loading it. The classic edition has its own browser save. Saves stay out of the reusable pack.

Keep existing record keys stable. World 1248 uses `1248` for Zombie Run and `adv_1248` for Adventure. Older versions counted Boss Battle as a full race. Loading drops times under 60 seconds only for numeric race keys, so a short game with its own prefix can keep its best time.

Recognised unversioned saves migrate to version 2. Invalid fields in a known format fall back individually. Unreadable or unsupported profiles stay untouched for the session. A yellow lobby notice warns that new progress is temporary. For a failed write the game can retry on its next save. Windows deletes the old save before renaming its `.new` replacement, so a crash can leave `.new` on its own. The next launch checks and restores it. An existing save always takes priority, even a damaged one. Keep the original file before investigating. Check permissions, available space and the save version. Test format changes on copies and add migration fixtures to [profile_test.gd](../godot/tests/profile_test.gd).

## Export the question library

Use Python 3 on PATH as `python3` and a graphical session with Godot. On Linux, Xvfb can provide the display. Export templates are unnecessary. After `npm ci`, install Playwright Chromium and its required system libraries for the tests.

```sh
npx playwright install chromium
npm run bank:build
npm run bank:test
```

Open `build/Question-library.html` offline. To try the handoff, unzip `build/Question-bank.zip` and run `node practice.mjs` inside the extracted `Question-bank` folder. This checks a selection of fractions and spelling using the shipped files. The [pack test](../tests/library.mjs) exercises both viewers, shuffled previews, narration checks, filtered downloads and a future year.

## Package the desktop game

Run [Desktop packages](../.github/workflows/desktop.yml) manually from the Actions tab to build the Windows, macOS and Linux ZIPs and smoke-test each on a hosted runner. Download the `Skybolt-desktop` artifact from the completed run.

To publish a release, tag a reviewed commit on `main` with a version in the form `vMAJOR.MINOR.PATCH`. For example:

```sh
git tag -a v1.0.0 -m "Skybolt v1.0.0"
git push origin refs/tags/v1.0.0
```

The tag starts the same build and smoke tests. Once all three pass, the workflow creates the GitHub Release with the tested ZIPs attached. Check the Actions run if a release does not appear.

Install the export templates matching the 4.8 stable editor and make Python 3 available as `python3`. Use `./tools/build-native.sh --host` for a single local platform. For a universal Mac export install both standard libraries with `rustup target add x86_64-apple-darwin aarch64-apple-darwin`.

To cross-build all three archives from Linux x86-64, install `python3-venv` on Ubuntu and add the `bin` directory of [LLVM-MinGW 20261215](https://github.com/mstorsjo/llvm-mingw/releases/tag/20261215) (UCRT, Linux x86-64) to PATH. Use the `gnullvm` target. A GNU/MSVCRT cross-build passed archive checks but failed to initialise on Windows with error 1114. The [desktop workflow](../.github/workflows/desktop.yml) includes the same setup.

```sh
rustup target add x86_64-pc-windows-gnullvm x86_64-apple-darwin aarch64-apple-darwin
python3 -m venv build/cross
source build/cross/bin/activate
python3 -m pip install cargo-zigbuild==0.25.1 ziglang==0.15.2
./tools/build-native.sh
```

The [build script](../tools/build-native.sh) syncs assets, verifies speech coverage, exports the selected targets and runs [package checks](../tools/check-packages.py). It replaces the corresponding archives in `build/`. Check `import.log` and each target log there if export fails.

Each archive includes the [play guide](desktop.md) as `Play guide.txt`. Keep the Windows DLL and Linux shared object beside their executables. The universal Mac bundle includes both CPU architectures. Package checks cover executable and library architectures, the extension entry point, embedded resources and the presence of Mac signature data.

Run `python3 tools/test-package.py` on each target system with its ZIP in `build/`, or pass a ZIP path. The [smoke test](../tools/test-package.py) extracts the archive into a temporary directory and launches the shipped executable headlessly with a disposable profile. Windows and Linux advance all five games, including Boss Battle and Turning Halls. macOS checks the unmodified app bundle through lobby startup. Report which platforms you tested and use the [frame benchmark](#check-frame-pacing) for rendering performance.

## Build and deploy the Godot browser game

On Linux, use the Godot 4.8 stable editor and install its matching export templates, including `web_dlink_nothreads_release.zip`. Install Emscripten 6.0.12 with [emsdk](https://github.com/emscripten-core/emsdk) and source its `emsdk_env.sh` before building. Keep the stable Rust toolchain for the editor library. Install the pinned nightly toolchain for WebAssembly:

```sh
rustup toolchain install nightly-2026-12-29 --profile minimal --component rust-src --target wasm32-unknown-emscripten
tools/build-web.sh
npx playwright install chromium
node tests/godot-web.mjs
```

The [build script](../tools/build-web.sh) writes `build/web/` and adds the browser profile lock to the generated launcher. Serve that directory over HTTP on localhost or HTTPS on a public host. Keep the HTML, JavaScript, game pack and Wasm files together. The single-threaded export works on GitHub Pages without custom cross-origin isolation headers. A browser without Web Locks can play with temporary progress. The [browser smoke test](../tests/godot-web.mjs) launches all five modes, checks a classroom answer and verifies reload persistence and duplicate-tab protection.

In **Settings → Pages**, choose **GitHub Actions** as the source. The [Pages workflow](../.github/workflows/pages.yml) builds and tests each update to `main` before deployment. You can also run it from the Actions tab. It hosts the Godot game at the site root and keeps the Three.js build at `classic/`.

When upgrading Godot, update the editor, export templates and Web toolchain together. The Web target pins a godot-rust revision with the [32-bit Variant alignment fix](https://github.com/godot-rust/gdext/pull/1732). Revisit that pin when a published binding includes the fix. For the earlier game, follow [Three.js browser development](browser.md#develop).
