extends SceneTree

## Exercise the same handlers as the live menu, with a scratch profile.
const Journal = preload("res://journal.gd")
var errors := 0
var checks := 0
var app

func check(result: bool, label: String):
	checks += 1
	if not result:
		errors += 1
		push_error(label)

func _initialize():
	Journal.save_path = "user://test_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	call_deferred("exercise")

func key(code: Key, down := true):
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = down
	app._input(ev)

func exercise():
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	check(app.ui.counted(1,"puzzle")=="1 puzzle" and app.ui.counted(2,"coin")=="2 coins","Locker labels")
	app.action("muted")
	await process_frame
	await process_frame
	key(KEY_DOWN)
	check(app.ui.selected=="run","One Down from the flag game reaches the race")
	key(KEY_ENTER)
	check(app.mode=="run","Enter selects the race")
	key(KEY_UP)
	key(KEY_ENTER)
	check(app.mode=="flag","Up selects the flag game")
	app.action("worlds")
	for digit in [KEY_1,KEY_2,KEY_4,KEY_8,KEY_ENTER]:
		key(digit)
	check(app.track.variant == 1248 and app.prefs.route == 1248,"World number")
	app.back()
	await app.launch()
	check(app.sim.runners.size()==8 and not app.prefs.first,"Four against four at spawn")
	app._process(0.1)
	check(app.sim.elapsed == 0,"No movement before start")
	key(KEY_V)
	check(app.prefs.first and absf(app.camera.position.y-app.sim.player.pos.y-1.6)<0.01,"Eye camera")
	key(KEY_W)
	for i in 12:
		app._process(0.1)
	check(app.sim.player.pos.z < 780,"Physical W advances the player")
	var start = app.sim.player.pos
	var stamp = app.sim.elapsed
	var friend = app.sim.runners[1].pos
	var bank = app.prefs.coins
	key(KEY_E)
	app.action("year4")
	await process_frame
	await process_frame
	var click := InputEventMouseButton.new()
	click.position = Vector2(428,451) + app.ui.margin
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	app._input(click)
	await process_frame
	await process_frame
	click.double_click = true
	app._input(click)
	check(app.state=="question" and app.journal.task.support=="Solo","A subject double-click cannot submit a choice")
	var j = app.journal
	var slot = j.task.order.find(int(j.question.correct))
	var wrong = (slot+1)%3
	key(KEY_1+wrong)
	check(j.task.show=="Hint" and app.state=="question" and app.prefs.coins==bank,"Automatic help without loss")
	app.action("Hint")
	check(j.task.show=="Hint","Repeated hint stays visible")
	app.action("Example")
	check(j.task.show=="Example","Worked example")
	app.action("Listen")
	check(app.state=="read" and app.reading_parts.size()==4,"Muted reading has a question, example and two remaining choices")
	key(KEY_RIGHT)
	check(app.reading_parts[app.reading_index].text==j.question.example,"Reading keeps the example available")
	for card in app.reading_parts:
		check(card.label != "Choice %d" % (wrong+1),"Retired answers excluded from reading")
	key(KEY_ESCAPE)
	check(app.state=="question" and j.task.show=="Example" and j.task.missed==[wrong],"Reading returns to the same attempt")
	key(KEY_1+wrong)
	check(j.task.missed.size()==1,"Repeated miss ignored")
	key(KEY_ESCAPE)
	key(KEY_E)
	app.action("speed")
	check(j.task.missed==[wrong] and j.task.show=="Example","Same puzzle after reopening")
	key(KEY_1+slot)
	check(app.state=="success" and app.prefs.coins==bank+5,"Banked immediately")
	check(j.data.history.back().support=="Retry","Support recorded")
	app._process(80.0)
	check(app.sim.elapsed==stamp and app.sim.runners[1].pos==friend and app.sim.player.pos==start,"Classroom freezes team and clock")
	check(app.sim.boosts.speed==45,"Full reward while reading")
	var held := InputEventKey.new()
	held.physical_keycode = KEY_W
	held.pressed = true
	Input.parse_input_event(held)
	Input.flush_buffered_events()
	key(KEY_ESCAPE)
	check(app.keys.has(KEY_W),"Keep running when W is held through reading")
	held = InputEventKey.new()
	held.physical_keycode = KEY_W
	held.pressed = false
	Input.parse_input_event(held)
	Input.flush_buffered_events()
	check(app.prefs.first and app.state=="play","Camera and play resume")
	app._process(0.1)
	check(app.sim.boosts.speed < 45 and app.sim.boosts.speed>44,"Boost starts counting down")
	key(KEY_V)
	check(not app.prefs.first and app.camera.position.distance_to(app.sim.player.pos)>3,"Follow camera")
	app.sim.teleport(0,-799)
	app._process(0.04)
	check(app.sim.player.carry and is_equal_approx(app.yaw,PI),"Auto-turn at capture")
	key(KEY_M)
	var time_left = app.sim.boosts.speed
	app._process(95)
	check(app.state=="map" and app.sim.boosts.speed==time_left,"Map also pauses the world")
	key(KEY_M)
	key(KEY_ESCAPE)
	key(KEY_M)
	check(app.state=="map","Map shortcut from pause")
	key(KEY_M)
	check(app.state=="pause","Leaving the map preserves an existing pause")
	var frozen := float(app.sim.elapsed)
	key(KEY_E)
	await process_frame
	await process_frame
	check(app.ui.selected=="speed","First subject has keyboard focus")
	key(KEY_RIGHT)
	key(KEY_RIGHT)
	check(app.ui.selected=="jump","Two Right presses reach science")
	key(KEY_ENTER)
	check(app.state=="question" and j.power=="jump","Enter opens science")
	key(KEY_ESCAPE)
	check(app.state=="pause","Closing a question from pause is safe")
	key(KEY_E)
	await process_frame
	await process_frame
	app.ui.click(Vector2(1146,126)+app.ui.margin)
	check(app.state=="pause","Classroom X retains its own click target")
	key(KEY_E)
	app.action("shield")
	app.action("answer"+str(j.task.order.find(int(j.question.correct))))
	if j.is_tiles():
		app.action("check_word")
	check(app.state=="success","Answering from pause succeeds")
	key(KEY_ESCAPE)
	app._process(30)
	check(app.state=="pause" and app.sim.elapsed==frozen and app.sim.boosts.shield==35,"Rewards and runners wait for Resume")
	bank += 5
	app.action("quit")
	app.action("home")
	var reload = Journal.new()
	check(reload.data.coins==bank+5 and reload.data.year==4 and reload.data.route==1248,"Local profile reload")
	check(is_equal_approx(reload.data.boosts.speed,time_left),"Boost persists")
	app.action("run")
	app.action("expedition")
	await app.launch()
	check(app.sim.runners.size()==1 and not app.rear_view,"Solo run without pack")
	app.sim.teleport(0,-220)
	app._process(0.1)
	check(app.active_zone==1 and app.travel_seen.size()==2,"Discovery persisted")
	key(KEY_M)
	app.action("warp8")
	check(app.state=="map" and app.active_zone==1,"Cannot warp to unknown districts")
	app.action("warp0")
	check(app.state=="play" and app.active_zone==0 and app.sim.player.pos==app.sim.player.spawn,"Warp back to start")
	app.sim.coins = 6
	key(KEY_ESCAPE)
	app.action("collect")
	app.finish()
	check(app.state=="finish" and app.prefs.coins==bank+11,"End banks run coins once")
	app.action("home")
	app.action("expedition")
	await app.launch()
	check(app.rear_view!=null and app.sim.runners[4].zombie,"Chase and pack monitor enabled")
	key(KEY_W)
	app._process(0.1)
	app._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(app.state=="pause","Focus loss pauses")
	app.action("home")
	check(j.bank.size()==198,"Complete bank loaded")
	var ids = {}
	for year in [3,4]:
		j.data.year = year
		for subject in j.POWERS:
			j.begin(subject)
			check(j.topics.size()=={"speed":12,"shield":11,"jump":10}[subject],"Topic count")
			for t in j.topics.size():
				j.choose_topic(t)
				for k in 3:
					check(j.question.topic==j.topics[t],"Focused classroom")
					check(not ids.has(j.question.id),"Topic rotation")
					ids[j.question.id] = true
					j.help("Example")
					j.help("Hint")
					check(j.task.support=="Example","Record strongest support")
					check(j.narration().contains(j.question.hint.replace("×"," times ").replace("÷"," divided by ").replace("___"," blank ").replace("−"," minus ")),"Narrated hint")
					check(j.answer(j.task.order.find(int(j.question.correct))),"Correct shuffled answer")
					j.begin(subject)
	check(ids.size()==198,"All puzzle IDs reachable")
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(Journal.save_path)
	print("Skybolt integration: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)
