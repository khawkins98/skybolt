extends SceneTree

## Exercise the same pause, puzzle, movement and replay paths as the desktop.
const Journal = preload("../journal.gd")
const Match = preload("../match.gd")
const Track = preload("../track.gd")
const Halls = preload("../halls/round.gd")

var checks := 0
var errors := 0
var app

func _initialize() -> void:
	Journal.save_path = "user://halls_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	call_deferred("_exercise")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	app._input(event)

func _walk() -> void:
	_key(KEY_Q)
	for i in 200:
		app._process(0.1)
		if app.sim.halls.near_door >= 0 or app.state != "play":
			break
	_key(KEY_Q, false)
	_check(app.sim.halls.near_door >= 0, "Q finds a door along a clear trail")

func _answer(correct: bool) -> void:
	var journal: Journal = app.journal
	var slot: int = journal.task.order.find(int(journal.question.correct))
	if not correct:
		slot = (slot + 1) % 3
	_key(KEY_1 + slot)
	if journal.is_tiles():
		_check(app.state == "question" and journal.task.preview == slot, "A tile previews without crossing")
		_key(KEY_ENTER)
	_check(app.state == "play" and app.sim.halls.opening >= 0, "The same transition follows either answer")

func _passage() -> void:
	var old = app.sim.halls.plan
	for i in 16:
		app._process(0.1)
	_check(app.sim.halls.plan != old and app.sim.halls.opening == -1, "The doorway leads to a new floor")
	_check(app.view == 0.0 and app.sim.player.pos == app.sim.halls.plan.spawn, "Face the new corridor on arrival")

func _exercise() -> void:
	_walk_worlds()
	_jump_gum()
	_split_paths()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	app.prefs.route = 1248
	app.prefs.boosts.speed = 16.0
	app.prefs.year = 3
	app.prefs.muted = false
	app.prefs.voice = true
	await process_frame
	await process_frame
	_check(app.ui.targets.has("play_halls"), "Solo maze available from the lobby")
	app.action("expedition")
	await app.launch("halls")
	_check(app.audio.speaker.stream == app.audio.clips.halls, "The guide introduces the solo goal")
	var halls: Halls = app.sim.halls
	var j: Journal = app.journal
	_check(not app.exploring and not app.map_view and not app.rear_view, "Free roam cannot bypass the puzzles")
	_check(not app.bosses and app.sim.runners.size() == 1, "Solo play with no course enemies")
	var start: Vector3 = app.sim.player.pos
	_key(KEY_M)
	app._process(0.1)
	_check(halls.guiding and app.state == "play" and app.sim.player.pos == start, "M illuminates a trail without walking")
	_key(KEY_Q)
	_key(KEY_D)
	app._process(0.1)
	_check(is_zero_approx(app.yaw) and not halls.walking and app.sim.player.pos.x > start.x, "Steering cancels Q without turning the camera")
	_key(KEY_Q, false)
	_key(KEY_D, false)
	_key(KEY_V)
	_check(app.first_view() and is_equal_approx(app.camera.position.y, 1.6), "Switch to eye height")
	_key(KEY_V)
	_key(KEY_ESCAPE)
	_key(KEY_E)
	_key(KEY_M)
	_check(app.state == "pause", "Pause shortcuts cannot start team activities")
	_key(KEY_ESCAPE)
	_walk()
	_key(KEY_E)
	_check(app.state == "question" and app.quiz_context.kind == "door", "E asks the door puzzle")
	_check(app.audio.prompt_clip != null and j.question.subject == j.SUBJECTS[halls.plan.doors[halls.near_door].subject], "Recorded question matches door")
	var question: String = j.question.id
	var subject := j.power
	var elapsed: float = app.sim.elapsed
	app._process(1.0)
	_check(app.sim.elapsed == elapsed, "The world waits through reading")
	_key(KEY_ESCAPE)
	_check(app.state == "play" and halls.opened == 0 and halls.route.remaining() == 5, "Backing out leaves the door closed")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	app._input(click)
	_check(j.question.id == question and app.state == "question", "Click reopens the same question")
	var coins: int = app.prefs.coins
	_answer(false)
	_check(halls.route.remaining() == 6 and halls.opened == 1, "First wrong turn adds a step")
	_check(app.prefs.coins == coins and app.announce_left == 0 and app.audio.reading.is_empty(), "Quiet detour with no penalty alert")
	app._process(0.1)
	var before_pause := halls.amount
	_key(KEY_ESCAPE)
	app._process(1.0)
	_check(halls.amount == before_pause, "Pause freezes a turning door")
	_key(KEY_ESCAPE)
	_key(KEY_E)
	_check(halls.opened == 1 and app.state == "play", "No second submission during a crossing")
	_passage()
	_check(halls.visitor == "moth", "A moth waits along the new route")
	app.sim.player.pos = halls.visitor_pos
	app._process(0.05)
	_check(halls.haste > 0.0 and halls.visitor.is_empty(), "Moth grants speed")
	app.sim.player.pos = halls.plan.treasures[0]
	app._process(0.1)
	app._process(0.1)
	_check(halls.treasure.is_empty() and app.sim.coins == 5, "Pick up a sun coin once")
	for door in halls.plan.doors:
		if door.subject == subject:
			app.sim.player.reset_to(door.pos + door.normal * 2.0)
	app._process(0.1)
	_key(KEY_E)
	_check(j.question.id == question and j.task.show == "Hint" and j.task.missed.size() == 1, "The same subject offers a scaffolded retry")
	_answer(true)
	_check(app.prefs.coins == coins + 5 and halls.route.remaining() == 5, "Retry earns full credit")
	_passage()
	for i in 5:
		if halls.treasure == "shield":
			app.sim.player.pos = halls.plan.treasures[0]
			app._process(0.1)
			_check(halls.gum_guard, "Keep a gum shield through a door")
		if halls.visitor == "gum":
			_check(halls.gum_guard, "Gum shield carries across a room")
			app.sim.player.pos = halls.visitor_pos
			app._process(0.1)
			_check(not halls.gum_guard and halls.slow == 0.0, "One shield blocks one gum encounter")
			halls.visitor = "gum"
			app.sim.player.pos = halls.visitor_pos
			app._process(0.1)
			_check(halls.slow > 0.0 and app.danger_flash == 0.0 and app.sim.player.hp == app.sim.player.max_hp, "Gum slows, never hurts")
		_walk()
		_key(KEY_E)
		if app.state != "question":
			_check(false, "Followed a trail to a puzzle")
			break
		_answer(true)
		_passage()
	_check(halls.plan.finale and not app.sim.done and app.state == "play", "Find daylight and still get to walk out")
	var bank: int = app.prefs.coins
	var tokens: int = app.prefs.tokens
	var rounds: int = app.prefs.rounds
	_key(KEY_W)
	for frame in 44:
		app._process(0.1)
	_key(KEY_W, false)
	_check(app.state == "finish" and app.sim.done and app.prefs.rounds == rounds + 1, "Walk through the arch to finish")
	_check(app.audio.speaker.stream == app.audio.clips.halls_exit, "The maze ends with the guide instead of team narration")
	app.finish()
	_check(app.reward == 45 and app.round_tokens == 8, "Results show door credits as well as the exit payout")
	_check(app.prefs.coins == bank + 15 and app.prefs.tokens == tokens + 2 and not app.record, "One exit payout with found coins, no race record")
	_check(app.prefs.boosts.speed == 16.0 and app.prefs.boosts.shield == 0 and app.prefs.boosts.jump == 0, "The maze keeps team boosts intact")
	# Let the audio mixer release the last voice before tearing down the stage.
	app.action("muted")
	await create_timer(0.1).timeout
	app.action("replay")
	for i in 5:
		await process_frame
	_check(app.state == "play" and app.sim.halls != halls and app.sim.halls.route.remaining() == 5, "Replay gets fresh rules")
	_check(app.sim.coins == 0 and app.sim.player.pos == start and app.sim.halls.treasure == "coin", "Replay restores spawn and treasure")
	app.action("home")
	_check(app.exploring and not app.prefs.discoveries.has("halls1248"), "The maze leaves the lobby setting and map discoveries untouched")
	app.action("expedition")
	await app.launch("flag")
	_check(app.sim.halls == null and app.sim.runners.size() == 8 and app.sim.boosts.speed == 16.0, "Return to a normal round")
	app.action("home")
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(Journal.save_path)
	print("Skybolt Turning Halls: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _walk_worlds() -> void:
	for world in range(1210, 1226):
		var sim := Match.new(Track.new("halls", world))
		var halls := sim.halls
		for i in 16:
			halls.assist(true, false)
			for step in 250:
				sim.tick(0.1, Vector2.ZERO, false, false)
				if sim.done or halls.near_door >= 0:
					break
			if sim.done:
				break
			_check(halls.near_door >= 0, "Reach a door in world %d" % world)
			halls.enter_door(i % 3 != 0)
			sim.tick(1.5, Vector2.ZERO, false, false)
		_check(sim.done and halls.plan.finale, "Escape a mix of right and wrong turns in world %d" % world)

func _jump_gum() -> void:
	for jump in [false, true]:
		var sim := Match.new(Track.new("halls", 1248))
		var halls := sim.halls
		halls.visitor = "gum"
		halls.visitor_pos = sim.player.pos + Vector3.FORWARD * 10
		halls.plan.treasures[1] = halls.visitor_pos
		# A straight lane. Leap about two metres before meeting the gum.
		var closest := INF
		for i in 120:
			sim.tick(Match.STEP, Vector2.UP, jump and i == 69, false)
			closest = minf(closest, sim.player.pos.distance_to(halls.visitor_pos))
		_check((halls.slow == 0.0) == jump, "A jump clears gum on a direct approach")
		_check(closest < 2.0, "Jump test passes over the visitor")

func _split_paths() -> void:
	var paths: Array[Dictionary] = []
	for correct in [true, false]:
		var sim := Match.new(Track.new("halls", 1248))
		var halls := sim.halls
		sim.player.pos = halls.plan.doors[0].pos + Vector3.BACK
		sim.tick(Match.STEP, Vector2.ZERO, false, false)
		halls.enter_door(correct)
		sim.tick(1.5, Vector2.ZERO, false, false)
		paths.append(halls.plan.walls)
	_check(paths[0] != paths[1], "Different answers change the physical corridors")
