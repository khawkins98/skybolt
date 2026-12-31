# Skybolt • Island Rush

Skybolt is a local 3D game for young learners. Play with a keyboard and mouse, solo or alongside computer teammates and opponents. A classroom puzzle pauses the whole match and earns a boost for the team. There are no accounts, adverts, online opponents or purchases.

## Desktop edition · Godot 4.8

Follow the [desktop play guide](docs/desktop.md) to start an extracted build. Keep the game and its library together. To run from source, [build the Rust extension](docs/maintenance.md#start-from-a-clean-checkout) with `npm run build:rust`, then open [godot/project.godot](godot/project.godot) in Godot 4.8 stable and press **F5**. The Windows and Mac builds have no verified publisher identity. The play guide covers the platform details and controls.

In **Turning Halls**, you’re on your own in a maze of quiet, shifting corridors. Help the moths find daylight. Walk to a subject door and press **E** to try its puzzle. Hold **Q** for a guide. Press **T** to seek treasure, meet villagers or investigate the back door. Fight the occasional cupboard ambush with **F**, or simply run past.

In **Adventure Mode**, take your squad into Willow Woods or wander down Honey Lane. Use **WASD** to roam, **V** to zoom and **M** to pick a star on the map. Hold **Q** to walk to your pin or follow the main road. Try holding **left-click** on the tree and rock beside the starting path. Press **C** to craft your first upgrade.

For a gentle first round of **Zombie Run**, open the world menu, switch on **Free roam** and choose **Zombie Run**. The full race against Pip, Nova and Jet covers 3.6 km through 18 districts. In **Capture the Flag**, two teams of four compete across three floating islands with 520 m between bases. Press **B** to build cover. In these outdoor games, press **M** for the map and **E** for the classroom.

Each of the 198 [visual puzzles](docs/visual-learning.md) opens with a model and an offline AI recording. Try **Year 3 → Reading & spelling → Spelling • Sounds**. Compare *chip* and *ship* with **Hear my word** and **Sound out picture**. In **Year 4 → Maths topics → Fractions • Same amount**, compare two quarters with one half. The [grown-up’s guide](docs/learning.md) explains the topics, hints and answer keys.

## Maintain Skybolt

From the repository root, use Node.js 22.18 or later and npm. The last command also requires Bash, stable Rust and the Godot 4.8 stable editor. Set `GODOT` to its executable if it has another name.

```sh
npm ci
npm run bank:check
npm test
npm run test:native
```

The [maintenance guide](docs/maintenance.md) maps the code and data, explains save compatibility, and gives the full test and release commands. Read [CONTRIBUTING.md](CONTRIBUTING.md) for commit, PR, and documentation conventions. Edit lessons in [question-bank/bank.json](question-bank/bank.json). Run `npm run bank:sync` to refresh the Godot copies. See the [audio guide](docs/audio.md) when changing wording.

## Reuse the questions

For another game, start with the **Question-bank.zip** [export](docs/maintenance.md#export-the-question-library). Unzip it, enter the **Question-bank** folder and run `node practice.mjs`. The [bank guide](question-bank/README.md) explains how to select a skill, add a year and use the pictures and audio independently. The [teaching handbook](docs/teaching-methods.md) covers progression and visual examples. The [learning game workflow](docs/learning-game-workflow.md) connects design, implementation and simulated playtests.

## Browser edition

[Play Skybolt in your browser](https://khawkins98.github.io/skybolt/).

The Godot browser build includes all five modes and saves progress in your browser. The [browser guide](docs/browser.md) covers requirements and links to the earlier Three.js edition.
