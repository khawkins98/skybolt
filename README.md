# Skybolt • Island Rush

Skybolt is a local 3D game for Lucian, age nine. Play on a keyboard and mouse with computer teammates and opponents. There are no accounts, adverts, online opponents or purchases.

For a new mission, follow [How we build and test a learning game](docs/learning-game-workflow.md). It connects learning design, Godot checks and simulated playtests. It includes a participant brief, a review sheet and an example from the classroom.

## Desktop edition · Godot 4.8

Read the [desktop play guide](docs/desktop.md) for a gentle first trip, controls and rules. The 4v4 flag course spans 1.6 km between bases. Zombie Run covers 3.6 km through 18 districts. Generate a world or return by number. Choose Free roam to explore without rivals. Use **V** to switch first and third person, **E** to pause for a puzzle and **M** for the map.

The [visual classroom](docs/visual-learning.md) opens all 198 puzzles with a model. Try English → Sound tiles, Year 3 Maths → Build arrays or Year 4 Maths → Same amount. Each prompt has an offline AI recording. Replay it with **Hear question**. Spelling practice adds 21 spoken words and six **Sound it out** recordings. See the [audio guide](docs/audio.md) for what the device voice can read.

Open [godot/project.godot](godot/project.godot) in Godot 4.8 stable and press F5. The project includes its question bank and assets. To build releases from source use the matching 4.8 stable export templates, Bash, Node 22.18+ and Python 3. Set GODOT to the editor executable if it is not called godot.

```sh
godot --headless --path godot --import
godot --headless --path godot --script tests/journey_test.gd
godot --headless --path godot --script tests/visual_test.gd
godot --headless --path godot --script tests/match_test.gd -- --full
GODOT=godot ./tools/build-native.sh
```

The build script refreshes the 180 shared questions, art and audio, includes [18 desktop activities](godot/assets/visuals.json) and writes Windows x64, universal macOS and Linux x64 ZIPs to build/. The desktop game needs no Node installation. The local packages are development builds without a verified publisher identity. See the [iteration log](docs/overnight.md) for test results and [learning guide](docs/learning.md) for topics and answer keys.

[Track generation](godot/track.gd) supplies the same geometry to the [simulation](godot/match.gd) and [streamed scenery](godot/world.gd). [Runners](godot/actors.gd) use animated rigs and first-person gloves. The [desktop controller](godot/main.gd) connects the world, [menus](godot/overlay.gd) and [learning journal](godot/journal.gd).

## Reuse the questions

Start with the [teaching handbook](docs/teaching-methods.md) for worked examples, research links and ways to raise the challenge. The [bank guide](question-bank/README.md) explains the JSON format, the offline viewer and how to add material outside Godot. A host game chooses its own rewards and practice order.

[bank.json](question-bank/bank.json) is the editable source. It holds 198 questions in 66 topics covering 55 skills. [The Skybolt adapter](src/questions.ts) selects the published IDs and preserves their release order. Run `npm run bank:sync` after editing and commit both refreshed Godot data files with the source. Keep model parameters, drawings and voice clips aligned with any changes. New topics and years stay outside the game until a matching model, menus and release selection are ready.

```sh
npm run bank:check
npm test
# Use a graphical session or Xvfb for Godot's off-screen drawing.
GODOT=godot npm run bank:build
npm run bank:test
```

The build produces **build/Question-library.html** for offline browsing and **build/Question-bank.zip** for another game. The pack includes the question data, 457 visual steps, 198 narrated prompts, 21 spoken words, six sound-out clips, two guides, filter and validation helpers, and a viewer that can be rebuilt with Node alone. The export draws the models without opening a player profile. The browser test requires Playwright Chromium and exercises both viewers, word playback, the filtered download and adding another year to a temporary copy.

## Earlier browser edition

The remaining sections describe the separate, smaller browser game. Its worlds, durations and saves differ from the desktop edition.

### Play

Open **Skybolt.html** in a desktop browser with WebGL 2 and hardware acceleration. You can copy that one file to a PC or Mac. The release archive includes it alongside the source. When building from Git, use the commands below to generate it in `dist/`.

1. Choose **Capture the Flag** or **Zombie Run** and press **Play**. The round waits for your first move.
2. Hold **W** to run forward. Press **Space** to clear the yellow arrows on the middle route. You can also take a side bridge.
3. Press **E** or walk onto the open book pad near your start. The whole game pauses while you solve a puzzle. You can also charge up from the lobby.
4. Choose a year and subject. Try an answer or use **Example** or **Hint**. A miss removes that choice and shows help. There is no timer, points penalty or limit on retries. A correct answer gives the whole team a power-up.

| Control | Action |
| --- | --- |
| W A S D | Move relative to the camera |
| Mouse drag | Look around |
| Left and right arrows | Turn |
| Up and down arrows | Forward and back |
| Space | Jump |
| Shift or right click | Dash briefly through rivals |
| Q | Turn around |
| E | Enter the classroom |
| 1, 2, 3 or click | Pick an answer |
| Esc | Pause, resume or close a panel |

**Capture the Flag** is four against four. Bring Red’s flag back to the blue square twice to win. You can score while your own flag is away. Touch rivals on your half to tag them or chase the player holding your flag. A tag sends the runner to their base and restores the flag. Your team-mates take other routes, steal the flag and guard home. Watch the mini-map for the yellow player arrow and outlined flag carriers.

**Zombie Run** is a 140-metre race with three checkpoints. Watch the pack in the small rear-view camera. Jump or weave between hurdles. Getting caught gives you a bounce and a head start. Cross the finish line to record a best time. Avoid every bump for five extra coins.

**Rookie mode** starts on. It keeps you on the islands, slows rivals and protects your first flag delivery. You can turn it off in Settings. Auto-turn points the camera towards your next destination after a flag pickup or score. Turn it off separately for manual camera control. If rendering is slow, disable High detail.

### For grown-ups

The [classroom guide](docs/learning.md) explains the 180 questions and the answer key. England’s Years 3 and 4 provide the topic guide. Switch years freely and use the topic menu above the answers to focus on one skill. Auto introduces related problems together, offers a neighbouring problem after a retry and revisits supported answers after other questions.

| Subject | Benefit to Blue Team |
| --- | --- |
| Maths | 22 seconds of faster running |
| English | 18 seconds of protection from tags and bumps |
| Science | 25 seconds of higher jumps |

Boost time stops while you think. Unused seconds carry over between completed rounds and when leaving through the pause menu. Earn five coins and 20 XP per puzzle. Open Lucian’s portrait to choose a scarf or see the last 12 puzzle results. The practice log distinguishes first tries, examples, hints and retries. Ask which clue helped. A first try can also be a lucky guess.

Progress lives in browser storage on this device. Moving the file or changing browsers may start a fresh save. Private browsing and some local file settings limit storage. The game works without saving. The music, announcer and all 180 question prompts play from recordings inside the file. With voice on, the prompt plays on opening. Use **Question** for a replay. The optional **Choices** and clue buttons use browser speech synthesis if available. Depending on your device, this extra help may need a downloaded voice or a connection.

### Develop

Use Node.js 22.18 or later and npm. From this repository run

```sh
npm ci
npm run dev
```

Open the local address Vite prints. To run checks and create both a hosted build and the portable game, run

```sh
npm test
npm run build
npx playwright install chromium
npm run test:browser
```

Browser checks use headless Chromium and require its operating system dependencies. They write screenshots to `test-results/`. They check the portable file offline, walk the menus and sample both games, then replay complete rounds with fixed time steps and selected rendered frames. The unit tests use the real arena collision geometry. Builds generate `dist/index.html` with its assets, as well as a self-contained `dist/Skybolt.html`.

### Code map

- [Match rules and bot steering](src/match.ts) run in fixed simulation steps. Bots choose a role, a lane and a target, then react to threats and other runners.
- [Engine and controls](src/engine.ts) handle cameras, keyboard and mouse input, and the HUD.
- [Arenas](src/world.ts) and [characters](src/models.ts) use Three.js with instanced geometry, animated rigs, shadows and particles.
- [Classroom](src/classroom.ts), [question selection](src/questions.ts) and [practice order](src/practice.ts) are separate from the simulation.
- [Design brief](docs/brief.md), [art prompts](docs/art.md) and [audio notes](docs/audio.md) record the original creative direction and asset production. The build bundles the Three.js, Lucide, Lilita One and Nunito licence notices.

This project targets desktop browsers. It has no mobile controls or network multiplayer.
