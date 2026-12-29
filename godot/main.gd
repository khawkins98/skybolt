extends Node

const Journal = preload("journal.gd")
const Track = preload("track.gd")
const Music = preload("sound.gd")
const Overlay = preload("overlay.gd")
const Mode = preload("mode.gd")
const STEP := 1.0 / 60.0

var journal := Journal.new()
var prefs: Dictionary = journal.data
var audio := Music.new()
var ui := Overlay.new()
var state := "lobby"
var mode := "flag"
var exploring := false
var sim
var track
var arena
var party
var camera: Camera3D
var rear_view: SubViewport
var rear_camera: Camera3D
var stage: Node3D
var started := false
var travel_seen: Array = []
var keys := {}
var jump := false
var dash := false
var yaw := 0.0
var view := 0.0
var pitch := -0.22
var boom := 6.1
var timer := 0.0
var accumulator := 0.0
var on_pad := false
var announcement := ""
var announce_left := 0.0
var modal_timer := 0.0
var active_zone := -1
var reward := 0
var record := false
var frozen_round := false
var return_page := "lobby"
var reading_parts: Array[Dictionary] = []
var reading_index := 0
var missing_reader := false
var last_click_page := ""
var seed_input := ""
var practice_count := 0
var drag_slot := -1
var drag_from := Vector2.ZERO
var drag_at := Vector2.ZERO
var quiz_context := {"kind": "boost", "on_correct": Callable(), "on_wrong": Callable()}

func _reset_quiz_context() -> void:
	quiz_context = {"kind": "boost", "on_correct": Callable(), "on_wrong": Callable()}

func _update_camera_near() -> void:
	if camera:
		camera.near = 0.06 if prefs.first else 0.25

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(audio)
	audio.setup(prefs)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(ui)
	ui.setup(self)
	apply_preferences()
	preview()

func _notification(what):
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		drag_slot = -1
		if state == "play":
			change("pause")
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		journal.write()

func preview():
	track = Track.new(mode, prefs.route)
	var key = mode + str(prefs.route)
	if not prefs.discoveries.has(key):
		prefs.discoveries[key] = []
	travel_seen = prefs.discoveries[key]

func apply_preferences():
	get_viewport().msaa_3d = Viewport.MSAA_2X if prefs.quality else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.0 if prefs.quality else 0.7
	if arena and arena.sun:
		arena.sun.shadow_enabled = prefs.quality
	if sim:
		sim.easy = prefs.easy
	if DisplayServer.get_name() != "headless":
		var full = DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if full != prefs.fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if prefs.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	audio.sync(state not in ["lobby","play"])
	journal.write()

func change(page: String) -> void:
	keys.clear()
	drag_slot = -1
	if page == "play" and state != "loading":
		# A held movement key survives reading, a jump or dash never does.
		for code: Key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			if Input.is_physical_key_pressed(code):
				keys[code] = true
	dash = false
	jump = false
	state = page
	modal_timer = 0
	ui.reset()
	if stage:
		stage.process_mode = Node.PROCESS_MODE_INHERIT if state=="play" else Node.PROCESS_MODE_DISABLED
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if state=="play" else Input.MOUSE_MODE_VISIBLE
	audio.sync(page not in ["play","lobby"])

func _dispose():
	_reset_quiz_context()
	if stage:
		stage.queue_free()
	stage = null
	rear_view = null
	rear_camera = null
	party = null
	arena = null
	camera = null
	sim = null

func launch():
	_dispose()
	change("loading")
	await get_tree().process_frame
	await get_tree().process_frame
	started = false
	on_pad = false
	jump = false
	dash = false
	record = false
	frozen_round = false
	announce_left = 0
	active_zone = -1
	accumulator = 0
	practice_count = 0
	stage = Node3D.new()
	add_child(stage)
	camera = Camera3D.new()
	camera.far = 590
	_update_camera_near()
	stage.add_child(camera)
	camera.current = true
	sim = load("res://match.gd").new(track,prefs.easy)
	sim.player.name = prefs.player_name
	sim.explore = exploring
	if exploring:
		sim.runners.resize(1)
	sim.boosts = prefs.boosts
	sim.cue.connect(event)
	arena = load("res://world.gd").new()
	stage.add_child(arena)
	arena.build(track)
	party = load("res://actors.gd").new()
	stage.add_child(party)
	party.build(sim,prefs.scarf)
	if Mode.of(mode).has_rear_view and not exploring:
		rear_view = SubViewport.new()
		rear_view.size = Vector2i(320,180)
		rear_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		stage.add_child(rear_view)
		rear_camera = Camera3D.new()
		rear_view.add_child(rear_camera)
		rear_camera.far = 110
		rear_camera.fov = 43
		rear_camera.current = true
	apply_preferences()
	align_camera()
	discover()
	change("play")
	if not exploring:
		audio.say(mode)

func align_camera():
	yaw = 0
	view = 0
	pitch = -0.075 if prefs.first else -0.22
	boom = 6.1
	_update_camera_near()
	arena.focus_on(sim.player.pos)
	follow(0.25)
	party.update(0.2,camera,prefs.first)

func toggle_view():
	prefs.first = not prefs.first
	pitch = -0.075 if prefs.first else -0.22
	_update_camera_near()
	if sim:
		follow(0.25)
		party.update(0.0,camera,prefs.first)
		notify("First person" if prefs.first else "Third person",1.3)
	journal.write()

func notify(message: String, life := 2.2):
	announcement = message
	announce_left = life

func event(key: String, message: String, actor):
	if key in ["star","dash","tag","jumpFX","splash"]:
		audio.fx(key)
	elif key in ["grab","score","checkpoint"]:
		audio.say(key)
	elif key=="pad":
		audio.fx("dash")
	if message != "":
		notify(message)
	if actor and party and key in ["star","tag","score","grab","checkpoint","pad","splash"]:
		party.burst(actor,9 if key == "star" else 36)
	if actor == sim.player and prefs.turn and Mode.of(mode).has_auto_turn:
		if key == "grab":
			yaw = PI
		elif key == "score" or message.begins_with("Tagged!"):
			yaw = 0.0

func discover():
	var n = track.zone_index(sim.player.pos.z)
	if n == active_zone:
		return
	active_zone = n
	var place = track.zones[n].name
	if not travel_seen.has(place):
		travel_seen.append(place)
		prefs.xp += 5
		journal.write()
		if started and announce_left <= 0.0:
			notify("Discovered " + place + "    +5 XP",2.5)

func finish():
	if frozen_round:
		return
	frozen_round = true
	reward = sim.coins + 2*sim.tags + 5*sim.player.score
	if not exploring:
		reward += 10
		prefs.xp += 35
		prefs.rounds += 1
		if Mode.of(mode).has_records:
			var id = str(prefs.route)
			record = prefs.records.get(id,INF) > sim.elapsed
			if record:
				prefs.records[id] = sim.elapsed
			if sim.caught == 0:
				reward += 10
		audio.say("victory")
	prefs.coins += reward
	journal.write()
	change("finish")

func classroom() -> void:
	_reset_quiz_context()
	return_page = state
	audio.say("classroom")
	change("classroom")

func return_label() -> String:
	return {"pause":"Back to pause","play":"Back to game","lobby":"Back to lobby"}[return_page]

func back() -> void:
	match state:
		"play":
			change("pause")
		"pause":
			change("play")
		"map":
			change(return_page)
		"classroom","question","success":
			audio.stop()
			_reset_quiz_context()
			change(return_page)
		"topics","read":
			audio.stop()
			change("question")
		"quit":
			change("pause")
		"finish":
			action("home")
		"controls","settings":
			change("pause" if sim else "lobby")
		"worlds","locker":
			change("lobby")

func start_quiz(power_kind: String, context: Dictionary = {}) -> void:
	quiz_context = {
		"kind": context.get("kind", "boost"),
		"on_correct": context.get("on_correct", Callable()),
		"on_wrong": context.get("on_wrong", Callable()),
	}
	journal.begin(power_kind)
	open_puzzle()

func open_puzzle():
	audio.prepare_question(journal.question)
	change("question")
	audio.hear_question(journal.target_word())

func submit(slot: int):
	if state != "question" or slot < 0 or journal.task.missed.has(slot):
		return
	audio.stop()
	var word := journal.target_word()
	var award_boost: bool = quiz_context.kind == "boost"
	if journal.answer(slot, award_boost):
		practice_count += 1
		audio.fx("reward")
		if word.is_empty():
			audio.say(journal.power)
		else:
			audio.pronounce(word)
		var on_correct: Callable = quiz_context.on_correct
		if on_correct.is_valid():
			_reset_quiz_context()
			on_correct.call(journal.question)
		else:
			change("success")
	else:
		journal.task.preview = -1
		ui.selected = ""
		audio.fx("retry")
		if not word.is_empty():
			audio.pronounce(word)
		elif journal.task.missed.size()==1:
			audio.say("retry")
		var on_wrong: Callable = quiz_context.on_wrong
		if on_wrong.is_valid():
			on_wrong.call(journal.question, journal.task.missed.size())

func action(id: String):
	if state == "loading":
		return
	audio.fx("click")
	match id:
		"flag","run":
			mode = id
			preview()
		"home":
			audio.stop()
			journal.write()
			_dispose()
			change("lobby")
		"close","resume","dismiss":
			back()
		"controls","locker","pause","settings","quit":
			change(id)
		"topics":
			audio.stop()
			change(id)
		"worlds":
			seed_input = ""
			change("worlds")
		"map":
			return_page = state
			change("map")
		"roll","apply":
			if id == "roll":
				prefs.route = randi_range(1000,9999)
			elif int(seed_input)>0:
				prefs.route = int(seed_input)
			seed_input = ""
			preview()
			journal.write()
		"expedition":
			exploring = not exploring
		"view":
			toggle_view()
		"music","voice","muted","easy","turn","quality","fullscreen":
			prefs[id] = not prefs[id]
			apply_preferences()
		"sensitivity":
			prefs.sensitivity = 0.6 if prefs.sensitivity > 1.2 else prefs.sensitivity + 0.4
			apply_preferences()
		"play":
			launch()
		"collect":
			finish()
		"classroom":
			classroom()
		"year3","year4":
			prefs.year = int(id[-1])
			journal.write()
		"speed","shield","jump","another":
			start_quiz(journal.power if id=="another" else id)
		"model":
			journal.task.step += 1
			if journal.task.support == "Solo":
				journal.task.support = "Model"
		"hear_question":
			audio.hear_question(journal.target_word())
		"sound_out":
			audio.sound_out()
		"hear_word":
			audio.pronounce(journal.target_word())
		"hear_mine":
			if journal.task.preview >= 0:
				audio.pronounce(journal.word_for(journal.task.preview))
		"check_word":
			submit(journal.task.preview)
		"Hint","Example":
			journal.help(id)
			audio.stop()
		"Listen":
			audio.stop()
			reading_parts = journal.reading_parts()
			reading_index = 0
			missing_reader = false
			change("read")
		"read_part":
			if not audio.read(journal.narration(reading_index)):
				missing_reader = true
				ui.selected = "next_part"
		"prev_part":
			audio.stop()
			reading_index = maxi(0,reading_index-1)
			ui.selected = "next_part"
		"next_part":
			audio.stop()
			if reading_index + 1 == reading_parts.size():
				back()
			else:
				reading_index += 1
		"subjects":
			audio.stop()
			change("classroom")
		_:
			if id.begins_with("answer"):
				var slot = int(id[-1])
				if journal.task.missed.has(slot):
					return
				if journal.is_tiles():
					journal.task.preview = slot
					ui.selected = ""
					audio.pronounce(journal.word_for(slot))
				else:
					submit(slot)
			elif id.begins_with("topic"):
				journal.choose_topic(int(id.substr(5)))
				open_puzzle()
			elif id.begins_with("scarf"):
				prefs.scarf = int(id[-1])
				journal.write()
			elif id.begins_with("warp") and exploring:
				var zone = track.zones[int(id.substr(4))]
				if travel_seen.has(zone.name):
					var dest: Vector3 = sim.player.spawn if zone == track.zones[0] else track.safe_point(zone.z)
					sim.teleport(dest.x,dest.z)
					align_camera()
					discover()
					change(return_page)
					notify(zone.name)
	ui.queue_redraw()

func _input(e):
	if state == "loading":
		return
	if e is InputEventKey:
		var key = e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
		if not e.pressed:
			keys.erase(key)
			return
		if e.echo:
			return
		if key == KEY_F11 or (key == KEY_F and e.meta_pressed and e.ctrl_pressed):
			action("fullscreen")
		elif key == KEY_ESCAPE:
			back()
		elif state=="play":
			match key:
				KEY_E: classroom()
				KEY_M: action("map")
				KEY_V: toggle_view()
				KEY_Q: yaw += PI
				KEY_P: change("pause")
				KEY_SPACE: jump = true
				KEY_SHIFT: dash = true
				_: keys[key] = true
		elif state=="read" and key in [KEY_LEFT,KEY_RIGHT]:
			action("prev_part" if key==KEY_LEFT else "next_part")
		elif state=="question" and key in [KEY_1,KEY_2,KEY_3]:
			action("answer"+str(key-KEY_1))
		elif state=="question" and key in [KEY_ENTER,KEY_KP_ENTER] and journal.is_tiles() and ui.selected == "":
			action("check_word")
		elif state=="question" and key==KEY_B:
			action("hear_word" if journal.is_tiles() else "model")
		elif state=="worlds" and ((key>=KEY_0 and key<=KEY_9) or (key>=KEY_KP_0 and key<=KEY_KP_9)):
			if seed_input.length()<6:
				var digit: int = key - KEY_0 if key <= KEY_9 else key - KEY_KP_0
				seed_input += str(digit)
				ui.queue_redraw()
		elif state=="worlds" and key==KEY_BACKSPACE:
			seed_input = seed_input.left(-1)
			ui.queue_redraw()
		elif state=="worlds" and key in [KEY_ENTER,KEY_KP_ENTER] and seed_input!="":
			action("apply")
		elif key == KEY_V and state in ["lobby","pause"]:
			toggle_view()
		elif key == KEY_E and state in ["lobby","pause"]:
			classroom()
		elif key==KEY_M and state=="pause":
			action("map")
		elif key==KEY_M and state=="map":
			back()
		else:
			ui.keyboard(key,e.shift_pressed)
	elif e is InputEventMouseMotion:
		if state=="play":
			yaw += e.screen_relative.x*0.0025*prefs.sensitivity
			pitch = clampf(pitch-e.screen_relative.y*0.0021*prefs.sensitivity, -1.2 if prefs.first else -0.9,1.14 if prefs.first else 0.25)
		else:
			drag_at = e.position-ui.margin
			ui.hover(e.position)
			if drag_slot >= 0:
				ui.queue_redraw()
	elif e is InputEventMouseButton and not e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and drag_slot >= 0:
			var id := "answer"+str(drag_slot)
			drag_slot = -1
			ui.queue_redraw()
			var point: Vector2 = e.position-ui.margin
			if ui.drop_zone().grow(20).has_point(point) or ui.targets.get(id,Rect2()).has_point(point):
				action(id)
	elif e is InputEventMouseButton and e.pressed:
		# Keep a double-click on a subject from answering the question beneath it.
		if e.double_click and last_click_page != state:
			return
		last_click_page = state
		if state == "play":
			if e.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_LEFT]:
				dash = true
		elif e.button_index == MOUSE_BUTTON_LEFT:
			ui.hover(e.position)
			if state=="question" and journal.is_tiles() and ui.pointed.begins_with("answer"):
				drag_slot = int(ui.pointed[-1])
				drag_from = e.position-ui.margin
				drag_at = drag_from
			elif state=="question" and ui.BOARD.has_point(e.position-ui.margin):
				action("hear_word" if journal.is_tiles() else "model")
			elif ui.pointed != "":
				action(ui.pointed)

func axis(plus,minus):
	return int(keys.has(plus))-int(keys.has(minus))

func _process(dt):
	timer += dt
	modal_timer += dt
	if state=="play" or state=="question":
		announce_left = maxf(0,announce_left-dt)
	if state=="play":
		advance(minf(dt,0.12))
	if state in ["play", "lobby", "loading"] or announce_left > 0.0 or drag_slot >= 0:
		ui.queue_redraw()

func advance(dt: float):
	yaw += axis(KEY_RIGHT,KEY_LEFT)*2.65*dt
	view = lerp_angle(view,yaw,1.0-exp(-17*dt))
	var motion = Vector2(axis(KEY_D,KEY_A),axis(KEY_S,KEY_W)+axis(KEY_DOWN,KEY_UP)).rotated(yaw)
	started = started or motion.length_squared()>0.0 or jump or dash
	var p = sim.player
	accumulator += dt
	while accumulator >= STEP:
		if started:
			sim.tick(STEP,motion.limit_length(),jump,dash)
			dash = false
			jump = false
		accumulator -= STEP
	arena.focus_on(p.pos)
	follow(dt)
	party.update(dt,camera,prefs.first)
	discover()
	if sim.done:
		finish()
		return
	var touching := false
	for pad in track.pads_near(p.pos.z):
		if pad.kind=="classroom" and p.pos.distance_to(Vector3(pad.x,pad.y,pad.z))<2.4:
			touching = true
	if touching and not on_pad:
		classroom()
	on_pad = touching

func follow(dt: float):
	var p = sim.player
	var forward := Vector3(sin(view),0,-cos(view))
	var look := forward*cos(pitch)+Vector3.UP*sin(pitch)
	var eye: Vector3 = p.pos+Vector3.UP*1.6
	var fov := 74.0 if prefs.first else 63.0
	if prefs.first:
		camera.position = eye
		camera.look_at(eye+look)
	else:
		var target = eye + Vector3.UP*0.24
		var distance := 6.15
		for i in range(1,26):
			var d = i*0.25
			var pos = target-look*d
			var blocked = pos.y < track.height_at(pos.x,pos.z)+0.4 or pos.y > arena.camera_limit(pos.x,pos.z)
			for b in track.around(pos.z):
				if pos.y<b.y+b.h+0.32 and absf(pos.x-b.x)<b.w/2+0.34 and absf(pos.z-b.z)<b.d/2+0.34:
					blocked=true
					break
			if blocked:
				distance = maxf(0.30,d-0.42)
				break
		boom = minf(distance,boom+dt*10.0)
		camera.position = target-look*boom
		camera.look_at(target+look*2.7+Vector3.UP*0.3)
	if p.dash>0.0:
		fov += 9
	elif p.rush>0.0 or sim.boosts.speed>0:
		fov += 3
	camera.fov = lerpf(camera.fov,fov,1-exp(-11*dt))

	if rear_camera:
		var nearest = sim.runners[4]
		var average := 0.0
		for i in range(4,8):
			var z = sim.runners[i]
			if z.pos.z<nearest.pos.z:
				nearest = z
			average += z.pos.x * .25
		var front = Vector3(average,track.height_at(nearest.pos.x,nearest.pos.z),nearest.pos.z)
		rear_camera.position = front+Vector3(0,3.8,-7.2)
		rear_camera.look_at(front+Vector3(0,1.35,1))
