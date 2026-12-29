# Skybolt development

The game lives here. The main desktop edition is in `godot/`. The earlier browser edition remains independently playable. Both editions use `src/questions.ts`, `public/art` and `public/audio`. Run `tools/build-native.sh` to refresh the copies and package native releases. Each game keeps its own local progress.

Use the [EL4CTEO Godot skills](https://github.com/EL4CTEO/godot-skills/tree/94f4bc909ae102d491c8e20521fccd480fdff365) for Godot work. Start with `godot-core` and select the relevant modules. This checkout targets [Godot 4.8 stable](https://docs.godotengine.org/en/4.8/). Verify behaviour against the installed engine. The project uses SceneTree script tests. The core skill's script runner or Godot CLI runs both suites without an add-on.

For learning design and simulated playtests, use the learning missions and user journey skills. See [the brief](docs/brief.md), [play guide](docs/desktop.md) and [iteration log](docs/overnight.md). Keep feedback supportive, quizzes untimed and personal progress on the player's device.
