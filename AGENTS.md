# Skybolt development

Start with the [maintenance guide](docs/maintenance.md) for setup, source ownership, save compatibility and verification. Keep the [README](README.md) focused on playing and choosing a path. Update the relevant guide and its executable example together. The [iteration log](docs/overnight.md) records earlier runs and local tooling.

Use the [EL4CTEO Godot skills](https://github.com/EL4CTEO/godot-skills/tree/94f4bc909ae102d491c8e20521fccd480fdff365) for Godot work. Start with `godot-core` and select the relevant modules. This checkout targets [Godot 4.8 stable](https://docs.godotengine.org/en/4.8/). Verify behaviour against the installed engine. The project uses SceneTree script tests without an add-on.

Edit [the bank](question-bank/bank.json) and run `npm run bank:sync` before testing. Commit intended changes to the Godot mirrors with their sources. Never run playtests against a learner's save. Follow [the learning game workflow](docs/learning-game-workflow.md) for lesson design and simulated journeys. Keep feedback supportive, quizzes untimed and personal progress on the player's device.
