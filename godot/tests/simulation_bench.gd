extends SceneTree

## Compare the same fixed-step inputs across two builds using the same engine.
## No scene, profile, frame limiter, warm-up, or loading time in the samples.
const Match = preload("res://match.gd")
const Track = preload("res://track.gd")
const Mode = preload("res://mode.gd")
const WARMUP := 120
const SAMPLES := 720

func _init() -> void:
	for mode: String in Mode.SPECS:
		var sim := Match.new(Track.new(mode, 1248), true)
		if mode == "adventure":
			sim.teleport(0.0, -228.0)
		var timings := PackedInt64Array()
		var trace := PackedVector3Array()
		for tick in WARMUP + SAMPLES:
			var jump := tick % 48 == 0
			var dash := tick % 180 == 0
			var fire := tick % 45 == 0
			var start := Time.get_ticks_usec()
			sim.tick(1.0 / 60.0, Vector2.UP, jump, dash, fire)
			var us := Time.get_ticks_usec() - start
			if tick >= WARMUP:
				timings.append(us)
			if sim.done or not sim.active_encounter.is_empty():
				push_error("Replay interrupted in %s at tick %d" % [mode, tick])
				quit(1)
				return
			for actor in sim.runners:
				trace.append(actor.pos)
		timings.sort()
		print("%s  tick us  p50 %d  p95 %d  p99 %d  trace %d  player %s" % [mode,
			timings[SAMPLES / 2], timings[floori(SAMPLES * 0.95)], timings[floori(SAMPLES * 0.99)],
			hash(trace), sim.player.pos])
	quit(0)
