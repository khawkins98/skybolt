extends SceneTree

## Manual, machine-dependent benchmark. Report the cost of drawing the same
## 180 frames after a short lead-in. Never use a learner's profile or input.
const Journal = preload("res://journal.gd")
const Mode = preload("res://mode.gd")
const STEP := 1.0 / 60.0
const SAMPLES := 180
const WARMUP := 48
var app

func _initialize() -> void:
	Journal.save_path = "user://frames_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	call_deferred("_exercise")

func _exercise() -> void:
	var high := "performance" not in OS.get_cmdline_user_args()
	print("Skybolt frame test  ", OS.get_name(), "  ", RenderingServer.get_current_rendering_method(),
			"  ", RenderingServer.get_video_adapter_name(), "  ", root.size, "  ", "High detail" if high else "Performance")
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	app.prefs.route = 1248
	app.next_maze = 1248
	app.prefs.easy = true
	app.prefs.muted = true
	app.prefs.quality = high
	var success := true
	for mode: String in Mode.SPECS:
		app.mode = mode
		app.preview()
		var start := Time.get_ticks_usec()
		await app.launch()
		if mode == "adventure":
			app.sim.teleport(0.0, -228.0)
			app.align_camera()
		app.keys.clear()
		app.keys[KEY_Q if mode == "adventure" else KEY_W] = true
		if not await _measure(mode, start):
			success = false
			break
	app._dispose()
	app.queue_free()
	await process_frame
	quit(0 if success else 1)

func _measure(mode: String, start: int) -> bool:
	var times := PackedFloat64Array()
	var advance := PackedFloat64Array()
	var draws := 0.0
	var primitives := 0.0
	var previous := Time.get_ticks_usec()
	var warmup_ms := 0.0
	for frame in range(-WARMUP, SAMPLES):
		if app.state != "play":
			push_error("Replay interrupted in %s by %s" % [mode, app.state])
			return false
		var before := Time.get_ticks_usec()
		app._process(STEP)
		var cpu := Time.get_ticks_usec() - before
		await process_frame
		var now := Time.get_ticks_usec()
		if frame == -1:
			warmup_ms = (now - start) * 0.001
		if frame >= 0:
			times.append((now - previous) * 0.001)
			advance.append(cpu * 0.001)
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		previous = now
	times.sort()
	advance.sort()
	var controller := "controller p50 %.2f ms  p95 %.2f ms  p99 %.2f ms" % [
		advance[SAMPLES / 2], advance[floori(SAMPLES * 0.95)], advance[floori(SAMPLES * 0.99)]]
	if DisplayServer.get_name() == "headless":
		print("%s  %s  end %s  (no rendering)" % [mode, controller, app.sim.player.pos])
		return true
	print("%s  load + warmup %.0f ms  frame p50 %.2f ms  p95 %.2f ms  p99 %.2f ms  slowest %.2f ms  %s  draws %.0f  primitives %.0f  end %s" % [
			mode, warmup_ms, times[SAMPLES / 2], times[floori(SAMPLES * 0.95)], times[floori(SAMPLES * 0.99)], times[-1],
			controller, draws / SAMPLES, primitives / SAMPLES, app.sim.player.pos])
	return true
