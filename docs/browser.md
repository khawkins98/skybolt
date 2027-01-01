# Play Skybolt in a browser

## Godot edition

[Open the current game](https://khawkins98.github.io/skybolt/) in a desktop browser with WebGL 2 and hardware acceleration. Use a keyboard and mouse. Follow the [game controls](desktop.md#controls) for Capture the Flag, Zombie Run, Adventure Mode, Turning Halls and Boss Battle. When the game asks, click inside it to look around with the mouse. The browser starts in **Performance** mode. Change **Graphics** in Settings to use higher detail.

The browser stores your progress on this device. Use the same browser and site to continue. If Skybolt is already open, return to that tab or close it and reload the new one. Clearing site data clears browser progress. Recorded prompts play in the game. Reading clues aloud also depends on the voices available in your browser.

See [Build and deploy the Godot browser game](maintenance.md#build-and-deploy-the-godot-browser-game) for the export and checks.

## Earlier Three.js edition

The earlier edition has its own arenas, boost durations and local save.

[Play the earlier game](https://khawkins98.github.io/skybolt/classic/) or [download its portable HTML file](https://khawkins98.github.io/skybolt/classic/Skybolt.html). Open **Skybolt.html** in a desktop browser with WebGL 2 and hardware acceleration. You can copy that one file to a PC or Mac. The source archive and native packages omit this file. Use the [build steps](#develop) to generate it in `dist/`.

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

## For grown-ups

The [classroom guide](learning.md) covers the 180 shared questions, the desktop additions and the answer key. England’s Years 3 and 4 provide the topic guide. Switch years freely and use the topic menu above the answers to focus on one skill. Auto changes topic after a right first answer, offers a neighbouring problem after a retry and revisits supported answers after other questions.

| Subject | Benefit to Blue Team |
| --- | --- |
| Maths | 22 seconds of faster running |
| English | 18 seconds of protection from tags and bumps |
| Science | 25 seconds of higher jumps |

Boost time stops while you think. Unused seconds carry over between completed rounds, when leaving through the pause menu and when closing or reloading the page. Earn five coins and 20 XP per puzzle. Open Spark’s portrait to choose a scarf or see the last 12 puzzle results. The practice log distinguishes first tries, examples, hints and retries. Ask which clue helped. A first try can also be a lucky guess.

Progress lives in browser storage on this device. Moving the file or changing browsers may start a fresh save. Private browsing and some local file settings limit storage. The game works without saving. The music, announcer and all 180 question prompts play from recordings inside the file. With voice on, the prompt plays on opening. Use **Question** for a replay. The optional **Choices** and clue buttons use browser speech synthesis if available. Depending on your device, this extra help may need a downloaded voice or a connection.

## Develop

Use Node.js 22.18 or later and npm. From the repository root run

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

## Code map

- [Match rules and bot steering](../src/match.ts) run in fixed simulation steps. Bots choose a role, a lane and a target, then react to threats and other runners.
- [Engine and controls](../src/engine.ts) handle cameras, keyboard and mouse input, and the HUD.
- [Arenas](../src/world.ts) and [characters](../src/models.ts) use Three.js with instanced geometry, animated rigs, shadows and particles.
- [Classroom](../src/classroom.ts), [question selection](../src/questions.ts) and [practice order](../src/practice.ts) are separate from the simulation.
- [Design brief](brief.md), [art prompts](art.md) and [audio notes](audio.md) record the original creative direction and asset production. The build bundles the Three.js, Lucide, Lilita One and Nunito licence notices.

This project targets desktop browsers. It has no mobile controls or network multiplayer.
