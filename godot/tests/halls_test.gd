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
	var line_index: int = app.sim.halls.opened % app.DOOR_LINES.size()
	_key(KEY_1 + slot)
	_check(app.state == "question" and journal.task.preview == slot, "Selecting an answer keeps the door closed")
	_key(KEY_ENTER)
	_check(app.state == "play" and app.sim.halls.opening >= 0, "The same transition follows either answer")
	_check(app.announcement == app.DOOR_LINES[line_index] and app.announce_left == 2.2, "Either answer gets the same cheerful line")

func _passage() -> void:
	var old = app.sim.halls.plan
	for i in 16:
		app._process(0.1)
	_check(app.sim.halls.plan != old and app.sim.halls.opening == -1, "The doorway leads to a new floor")
	_check(app.view == 0.0 and app.sim.player.pos == app.sim.halls.plan.spawn, "Face the new corridor on arrival")

func _exercise() -> void:
	_walk_worlds()
	_pick_doors()
	_secret()
	_jump_gum()
	_split_paths()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	app.prefs.route = 5678
	app.prefs.boosts.speed = 16.0
	app.prefs.year = 3
	app.prefs.muted = false
	app.prefs.voice = true
	await process_frame
	await process_frame
	_check(app.ui.targets.has("play_halls"), "Solo maze available from the lobby")
	app.action("expedition")
	app.action("worlds")
	app.action("switch_preview")
	var offered: int = app.track.variant
	app.action("roll")
	_check(app.track.variant != offered and app.prefs.route == 5678, "Roll just the maze")
	app.seed_input = "1248"
	app.action("apply")
	var entrance := Halls.Plan.new(app.track.variant, 0, 0, false, "")
	app.action("switch_preview")
	_check(app.mode == "flag" and app.track.variant == 5678, "Return to the saved outdoor world")
	app.action("switch_preview")
	_check(app.track.variant == 1248 and app.next_maze == 1248, "Keep a hand-picked maze number")
	await app.launch()
	_check(app.track.variant == 1248 and app.sim.halls.plan.seed_value == entrance.seed_value, "Play uses the preview")
	_check(app.audio.speaker.stream == app.audio.clips.halls, "The guide introduces the solo goal")
	var halls: Halls = app.sim.halls
	var j: Journal = app.journal
	_check(not app.exploring and not app.map_view and not app.rear_view, "Free roam cannot bypass the puzzles")
	_check(not app.bosses and app.sim.runners.size() == 1, "Solo play with no course enemies")
	var start: Vector3 = app.sim.player.pos
	_key(KEY_Q)
	_key(KEY_Q, false)
	app._process(0.1)
	_check(halls.guiding and not halls.walking and app.sim.player.pos == start, "A short Q tap lights the route without movement")
	_key(KEY_Q)
	app._process(0.1)
	_key(KEY_Q, false)
	app._process(0.1)
	_check(not halls.walking and app.sim.player.pos == start and is_zero_approx(app.yaw), "A tap spanning a frame keeps the player and camera still")
	# Reset after a failed tap check so subsequent tests are independent.
	app.sim.player.reset_to(start)
	var first := halls.destination
	_key(KEY_M)
	_check(halls.destination != first, "M picks a different subject before walking")
	app._process(0.1)
	_check(halls.guiding and app.state == "play" and app.sim.player.pos == start, "M illuminates a trail without walking")
	_key(KEY_Q)
	_key(KEY_D)
	app._process(0.1)
	_check(is_zero_approx(app.yaw) and not halls.walking and app.sim.player.pos.x > start.x, "Steering cancels Q without turning the camera")
	_key(KEY_Q, false)
	_key(KEY_D, false)
	_check(app.first_view() and is_equal_approx(app.camera.position.y, 1.6) and not app.prefs.first, "The maze starts at eye height with its own view preference")
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(30, 0)
	app.mouse_settle = 0.0
	var old_yaw: float = app.yaw
	app._input(motion)
	_check(is_equal_approx(app.yaw - old_yaw, 30 * 0.00105 * 1.65), "Maze mouse turns are quicker at the default sensitivity")
	for i in 3:
		app._input(motion)
	var split_yaw: float = app.yaw
	app.yaw = old_yaw
	motion.screen_relative = Vector2(120, 0)
	app._input(motion)
	_check(is_equal_approx(app.yaw, split_yaw), "Maze turns match across different mouse event sizes")
	app._process(0.1)
	_check(absf(angle_difference(app.view, app.yaw)) < 0.03, "The maze view keeps up with the mouse")
	app.yaw = old_yaw
	app.view = old_yaw
	_key(KEY_V)
	_check(not app.first_view() and not app.prefs.first, "Maze camera toggle leaves the outdoor preference alone")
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
	_check(app.prefs.coins == coins and app.audio.reading == app.DOOR_LINES[0], "A detour has the same narration as an opening")
	_check(app.audio.speaker.playing and app.audio.speaker.stream.resource_path == app.audio._narration_path(app.audio.reading), "The matching recording plays without system speech")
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
	_check(app.announcement_tip and app.announcement == "You found a sun coin!", "The first coin shows a pickup bubble")
	app.event("hall_sun_coin", "Sun coin   +5", app.sim.player)
	_check(not app.announcement_tip and app.announcement == "Sun coin   +5", "Later coins keep the short pickup notice")
	for door in halls.plan.doors:
		if door.subject == subject:
			app.sim.player.reset_to(door.pos + door.normal * 2.0)
	app._process(0.1)
	_key(KEY_E)
	_check(j.question.id == question and j.task.show.is_empty() and j.task.missed.is_empty(), "A returning door gives no answer feedback")
	_answer(true)
	_check(halls.visits_by_subject == {subject: 2}, "Both visits count, including the quiet detour")
	_check(halls.solved_topic == j.question.topic, "The ending remembers a solved retry")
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
	_check(halls.visits_by_subject.values().reduce(func(a, b): return a + b, 0) == 7, "The garden arch is not a puzzle door")
	_check(app.audio.speaker.stream == app.audio.clips.halls_exit, "The maze ends with the guide instead of team narration")
	app.finish()
	_check(halls.exit_coins == 10 and app.reward - app.sim.coins - halls.exit_coins == 30, "Split coins between pickups, puzzles and exit")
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
	var replay = app.sim.halls.plan
	_check(app.track.variant != 1248 and replay.walls != entrance.walls, "Play again changes the entrance")
	_check(replay.doors[0].subject != entrance.doors[0].subject, "The first visible door changes too")
	var curios = app.arena._curios
	curios._light_path(PackedVector3Array([Vector3.RIGHT * 2.0]), 0.0, Vector3.ZERO)
	_check(curios._steps.visible_instance_count > 0, "The last few steps to a prize still have arrows")
	_check(app.sim.halls.visits_by_subject.is_empty(), "A replay starts without previous visits")
	_check(app.sim.halls.solved_topic.is_empty() and app.sim.halls.sunlight == 0, "New trip resets the celebration and lights")
	_check(app.sim.coins == 0 and app.sim.player.pos == replay.spawn and app.sim.halls.treasure == "coin", "Replay restores spawn and treasure")
	app.action("home")
	_check(app.exploring and not app.prefs.discoveries.has("halls1248"), "The maze leaves the lobby setting and map discoveries untouched")
	app.action("worlds")
	var pending: int = app.track.variant
	app.back()
	await app.launch("halls")
	_check(app.track.variant == pending and app.sim.halls.plan.walls != replay.walls, "Lobby shows the next maze, not the previous one")
	app.action("home")
	await app.launch("halls")
	_check(app.track.variant != pending, "A fresh trip from the lobby needs no preview")
	app.action("home")
	app.action("expedition")
	await app.launch("flag")
	_check(app.track.variant == 5678 and app.prefs.route == 5678, "Maze changes never replace the outdoor seed")
	_check(app.sim.halls == null and app.sim.runners.size() == 8 and app.sim.boosts.speed == 16.0, "Return to a normal round")
	app.action("home")
	_browse_between_doors()
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(Journal.save_path)
	print("Skybolt Turning Halls: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _browse_between_doors() -> void:
	var j: Journal = app.journal
	j.data.year = 4
	j.begin("speed", true)
	var first_topic: String = j.question.topic
	j.answer(j.task.order.find(int(j.question.correct)), false)
	j.begin("speed", true)
	_check(j.question.topic != first_topic, "Fresh Maths doors vary the topic")
	var retry_id: String = j.question.id
	var order: Array = j.task.order.duplicate()
	var correct := order.find(int(j.question.correct))
	var wrong := (correct + 1) % 3
	j.answer(wrong, false, true)
	j.help("Hint")
	var attempts := j.pending.size()
	app.action("classroom")
	app.action("browse_speed")
	_check(app.state == "topics" and j.pending.size() == attempts, "Browsing Maths starts no new attempt")
	app.back()
	app.back()
	j.begin("speed", true)
	_check(j.question.id == retry_id and j.task.show == "Hint", "Cancelling Topics preserves the door and hint")
	j.choose_topic(j.topics.find(first_topic))
	j.begin("speed", true) # Leave a different door open without making a guess.
	_check(j.question.topic == first_topic, "A different classroom focus still takes effect")
	j.choose_topic(-1)
	j.begin("speed", true)
	_check(j.question.id == retry_id and j.task.order == order and j.task.missed.is_empty(), "Mixed doors resume the retry after focused practice")
	var coins: int = j.data.coins
	_check(j.answer(correct, false) and j.data.coins == coins + 5, "The resumed door pays the full puzzle reward")
	j.begin("speed", true)
	_check(j.question.id != retry_id, "A solved retry releases the door")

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

## Walk to each subject in turn, including starting at a different threshold.
func _pick_doors() -> void:
	for world in [2163, 1248, 6113, 3946]:
		var sim := Match.new(Track.new("halls", world))
		var halls := sim.halls
		for i in 4:
			var subjects := {}
			for choice in 3:
				halls.switch_door()
				var goal := halls.destination
				subjects[halls.plan.doors[goal].subject] = true
				halls.assist(true, false)
				_check(halls.trail[-1] == halls.plan.doors[goal].pos, "Trail previews the chosen door")
				for frame in 350:
					sim.tick(0.1, Vector2.ZERO, false, false)
					if halls.near_door == goal:
						break
				_check(halls.near_door == goal, "Reach the named subject past other doors")
			_check(subjects.size() == 3, "Switch cycles through every subject")
			var lights := halls.sunlight
			halls.enter_door(i != 2)
			sim.tick(1.3, Vector2.ZERO, false, false)
			_check(halls.sunlight >= lights and halls.sunlight >= halls.plan.theme, "The sun never sinks on a detour")
			_check(halls.plan.theme == halls.sunlight, "The wallpaper never gives a detour away")
			_check(halls.destination == halls.plan.nearest_door(sim.player.pos), "The next room starts with the nearest door")

func _secret() -> void:
	var sim := Match.new(Track.new("halls", 2163))
	var halls := sim.halls
	# The moving staircase to the right of the first Science corridor.
	sim.player.pos = Vector3(20, 0, 13.85)
	sim.tick(0.1, Vector2.ZERO, false, false)
	_check(halls.near_picture, "Find the secret in the explorer's first room")
	halls.assist(true, false)
	sim.tick(Match.STEP, Vector2.ZERO, false, false)
	halls.reveal_item()
	_check(not halls.finding_item, "Walking past a picture cannot activate its hidden action")
	halls.assist(false, false)
	sim.tick(Match.STEP, Vector2.ZERO, false, false)
	var nearest := halls.plan.nearest_door(sim.player.pos)
	halls.switch_door()
	if halls.destination == nearest:
		halls.switch_door()
	var chosen := halls.destination
	halls.reveal_item()
	halls.assist(false, false)
	_check(halls.finding_item and halls.trail[-1] == halls.plan.treasures[0], "Picture shows the hidden item")
	halls.switch_door()
	_check(not halls.finding_item and halls.destination == chosen, "M restores the chosen subject from the secret trail")
	sim.tick(0.1, Vector2.ZERO, false, false)
	halls.reveal_item()
	for i in 100:
		halls.assist(true, false)
		sim.tick(0.1, Vector2.ZERO, false, false)
	_check(not halls.walking and not halls.finding_item and sim.coins == 5, "A held Q stops at the coin")
	_check(halls.destination == chosen, "Picking up a coin keeps the chosen subject")
	_check(sim.player.pos.distance_to(halls.plan.treasures[0]) < 1.6, "Stay with the prize")
	halls.assist(false, false)
	halls.assist(true, false)
	_check(halls.walking and halls.trail[-1] == halls.plan.doors[halls.destination].pos, "Q starts a fresh walk")
