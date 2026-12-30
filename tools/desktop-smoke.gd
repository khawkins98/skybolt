extends Node

## Loaded as an autoload in an extracted release. Keep the game's real main scene.
func _ready() -> void:
	if OS.get_user_data_dir().get_file() != "SkyboltSmoke":
		push_error("Expected a disposable Skybolt profile")
		get_tree().quit(1)
		return
	for type in ["SkyboltHalls", "SkyboltRules", "SkyboltCourse", "SkyboltTerrain", "SkyboltLayout", "SkyboltSpatial", "SkyboltCrowd"]:
		if not ClassDB.class_exists(type):
			push_error("Missing native class " + type)
			get_tree().quit(1)
			return
	await get_tree().process_frame
	var app = get_tree().current_scene
	app.set_process(false)
	app.set_process_input(false)
	for mode: String in ["flag", "run", "adventure", "boss_battle", "halls"]:
		var boss := mode == "boss_battle"
		app.action(mode if boss else "play_" + mode)
		for frame in 5:
			await get_tree().process_frame
		if app.state != "play" or not app.stage or not app.sim or app.sim.mode != ("run" if boss else mode) or app.sim.boss_rush != boss:
			push_error("Failed to start " + mode)
			get_tree().quit(1)
			return
		for i in 120:
			app.sim.tick(1.0 / 60.0, Vector2.UP, i % 60 == 0, i == 0, i % 20 == 0)
		if not app.sim.player.pos.is_finite() or app.sim.elapsed <= 0.0:
			push_error("Simulation did not advance in " + mode)
			get_tree().quit(1)
			return
		print("Played ", mode, " with ", app.sim.runners.size(), " runners")
		app.action("home")
		await get_tree().process_frame
	# Windows GUI builds can have no console. Require a marker even on exit 0.
	var result := FileAccess.open("user://smoke-result.txt", FileAccess.WRITE)
	result.store_line("all modes passed")
	result.close()
	get_tree().quit(0)
