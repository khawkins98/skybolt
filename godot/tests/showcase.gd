extends SceneTree
## Render a fixed-step tour using the real simulation, actors, camera and HUD.
## Use a disposable save path. Each cut starts in a new location.
const Journal = preload("res://journal.gd")
const FPS = 24
var game
var count := 0
var folder := ""
var sample := false

func _initialize():
	folder = OS.get_environment("SKYBOLT_FRAMES")
	if folder.is_empty():
		printerr("Set SKYBOLT_FRAMES to an output directory.")
		quit(1)
		return
	Journal.save_path = "user://showcase_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(folder)
	sample = "--sample" in OS.get_cmdline_user_args()
	call_deferred("film")

func film():
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_process_input(false)
	game.prefs.route = 1248
	game.prefs.quality = true
	game.prefs.first = false
	game.prefs.year = 4
	game.prefs.muted = false
	game.preview()
	await shot("lobby", 36)
	await game.launch()
	print(game.track.zones)
	game.keys[KEY_W] = true
	await shot("castle",72,0.0,53)
	game.toggle_view()
	await shot("first",48,0.0,10)
	game.classroom()
	await shot("class",36)
	game.action("speed")
	await shot("question",36)
	var correct = game.journal.task.order.find(int(game.journal.question.correct))
	game.action("answer"+str((correct+1)%3))
	await shot("retry",60)
	game.action("answer"+str(correct))
	await shot("reward",48)
	game.back()
	for kind in ["village","canyon","maze","cave"]:
		var here: Dictionary
		for zone in game.track.zones:
			if zone.kind == kind:
				here = zone
		if game.prefs.first != (kind=="canyon"):
			game.toggle_view()
		game.sim.teleport(0,here.z if kind=="maze" else here.z+51)
		game.align_camera()
		game.keys[KEY_W] = true
		if kind=="maze":
			game.yaw = PI/2
			game.view = game.yaw
			game.pitch = -0.37
		await shot(kind,54,0.44 if kind=="village" else -0.14 if kind!="maze" else 0.0,12)
	game.sim.teleport(0,-778)
	game.align_camera()
	game.keys[KEY_W] = true
	await shot("flag",72)
	game.action("home")
	game.action("run")
	await game.launch()
	game.keys[KEY_W] = true
	await shot("run",96,0,45)
	print("Complete ",count," frames")
	game.queue_free()
	await process_frame
	if FileAccess.file_exists(Journal.save_path):
		DirAccess.remove_absolute(Journal.save_path)
	quit()

func shot(label: String, frames: int, pan := 0.0, leap := -1):
	print(count," • ",label)
	for i in frames:
		if i == leap:
			game.jump = true
		game._process(1.0/FPS)
		if pan:
			game.view = game.yaw + pan * sin(PI*i/frames)
			game.follow(1.0/FPS)
		if not sample or i == frames/2:
			await RenderingServer.frame_post_draw
			var frame = root.get_texture().get_image()
			var err = frame.save_jpg(folder.path_join("%05d.jpg"%count),0.96)
			if err != OK:
				quit(1)
				return
		count += 1
		if not sample or i == frames/2:
			await process_frame
