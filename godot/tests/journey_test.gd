extends SceneTree

## Exercise the same handlers as the live menu, with a scratch profile.
const BossStrike = preload("res://boss_strike.gd")
const Journal = preload("res://journal.gd")
const Match = preload("res://match.gd")
const Mode = preload("res://mode.gd")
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

func _double_click(id: String) -> InputEventMouseButton:
	await process_frame
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = app.ui.targets[id].get_center() + app.ui.margin
	for second in [false, true]:
		click.pressed = true
		click.double_click = second
		app._input(click)
		click.pressed = false
		app._input(click)
		await process_frame
	return click

func _check_boss_rotation():
	var journal := Journal.new()
	journal.bank = journal.browse("speed").slice(0, 3)
	journal.begin("speed")
	var classroom: Dictionary = journal.task
	var seen := []
	for i in 3:
		journal.begin("speed", false, true)
		check(not seen.has(journal.question.id), "A boss miss gives each puzzle a turn")
		seen.append(journal.question.id)
		var correct: int = journal.task.order.find(int(journal.question.correct))
		journal.answer((correct + 1) % 3, false)
		journal.rotate_boss_question()
	journal.begin("speed", false, true)
	check(journal.question.id == seen.front() and journal.task.missed.is_empty() and journal.task.support == "Retry", "When all puzzles have been tried, the oldest returns with all answers available")
	check(classroom.missed.is_empty() and classroom.support == "Solo", "Boss attempts leave classroom puzzles alone")

func exercise():
	_check_boss_rotation()
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	check(app.ui.counted(1,"puzzle")=="1 puzzle" and app.ui.counted(2,"coin")=="2 coins","Locker labels")
	app.action("muted")
	await process_frame
	await process_frame
	var lobby_track = app.track
	app.action("play_missing")
	check(app.state == "lobby" and app.track == lobby_track and app.sim == null, "Unknown scenarios leave the current selection alone")
	key(KEY_DOWN)
	check(app.ui.selected=="play_adventure","Down from Capture the Flag reaches Adventure")
	key(KEY_RIGHT)
	check(app.ui.selected=="store","Right from Adventure reaches Outfit Store")
	key(KEY_UP)
	check(app.ui.selected=="play_run","Up from Outfit Store reaches Zombie Run")
	key(KEY_LEFT)
	check(app.ui.selected=="play_flag","Left from Zombie Run reaches Capture the Flag")
	key(KEY_RIGHT)
	check(app.ui.selected=="play_run","Right from Capture the Flag reaches Zombie Run")
	key(KEY_DOWN)
	check(app.ui.selected=="store","Down from Zombie Run reaches Outfit Store")
	key(KEY_LEFT)
	check(app.ui.selected=="play_adventure","Left from Outfit Store reaches Adventure")
	key(KEY_DOWN)
	check(app.ui.selected=="controls","Down from Adventure reaches the footer")
	key(KEY_UP)
	check(app.ui.selected=="play_adventure","Up from Controls returns to Adventure")
	key(KEY_UP)
	check(app.ui.selected=="play_flag","Up from Adventure returns to Capture the Flag")
	key(KEY_TAB)
	check(app.ui.selected=="play_run","Tab preserves clockwise card order")
	app.ui.keyboard(KEY_TAB, true)
	check(app.ui.selected=="play_flag","Shift Tab restores the preceding card")
	var bump := InputEventMouseMotion.new()
	bump.position = Vector2(2, 2) + app.ui.margin
	app._input(bump)
	check(app.ui.selected=="play_flag","A nudged mouse over empty space keeps the keyboard's place")
	bump.position = app.ui.targets.play_run.get_center() + app.ui.margin
	app._input(bump)
	check(app.ui.selected=="" and app.ui.pointed=="play_run","Pointing at a card takes over from the keyboard")
	var lobby_ids: Array = app.ui.targets.keys()
	for i in lobby_ids.size():
		for k in range(i + 1, lobby_ids.size()):
			check(not app.ui.targets[lobby_ids[i]].intersects(app.ui.targets[lobby_ids[k]]),"Lobby: %s clear of %s" % [lobby_ids[i], lobby_ids[k]])
	for way: Callable in [app.action.bind("ask_quit"), key.bind(KEY_ESCAPE)]:
		way.call()
		check("ask_quit" in lobby_ids and app.state == "confirm_quit" and app.ui.selected == "close","Quit and Esc in the lobby ask first")
		key(KEY_ESCAPE)
		check(app.state == "lobby","Esc stays in the game")
	app.action("worlds")
	app.action("directions_1")
	check(app.map_hint_zone == 1 and app.state == "worlds", "Selecting a preview district gives directions")
	app.action("expedition")
	app.action("warp0")
	check(app.map_hint_zone == -1 and app.state == "worlds", "Free roam clears the hint and cannot teleport from a preview")
	app.action("expedition")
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
	check(app.sim.player.pos.z < app.track.respawn_z - 15.0,"Physical W advances the player")
	check(app.map_view != null and app.map_camera != null,"Overview 3D camera active in CTF")
	_check_inset(app.map_view, 15)
	key(KEY_F3)
	check(app.show_fps and app.state == "play", "Frame counter never pauses play")
	key(KEY_F3, false)
	key(KEY_F3)
	key(KEY_F3, false)
	check(not app.show_fps, "Frame counter hides on the second press")
	key(KEY_F)
	app._process(0.02)
	check(app.sim.bolts.size() >= 1,"F fires a Bolt Blaster shot in CTF")
	key(KEY_C)
	app._process(0.02)
	check(app.sim.player.crouch,"Holding C crouches in CTF")
	key(KEY_C, false)
	for fx_ctf in ["bolt", "shock", "cloak"]:
		check(app.audio.effects.has(fx_ctf) and app.audio.effects[fx_ctf] != null,"CTF audio FX loaded: " + fx_ctf)
	await _check_hud()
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
	check(j.task.preview == wrong and j.task.missed.is_empty(), "A choice is selected before checking")
	key(KEY_ENTER)
	check(j.task.show=="Hint" and app.state=="question" and app.prefs.coins==bank,"Automatic help without loss")
	app.action("Hint")
	check(j.task.show=="Hint","Repeated hint stays visible")
	app.action("Example")
	check(j.task.show=="Example","Worked example")
	check(j.clue()==j.question.example and app.audio.reading=="","A muted example is shown without speech")
	check(not j.can_read_answer(wrong) and j.can_read_answer(slot),"Retired answers excluded from reading")
	app.action("topics")
	key(KEY_ESCAPE)
	check(app.state=="question" and j.task.show=="Example" and j.task.missed==[wrong],"The topic list returns to the same attempt")
	key(KEY_1+wrong)
	check(j.task.missed.size()==1,"Repeated miss ignored")
	key(KEY_ESCAPE)
	key(KEY_E)
	app.action("speed")
	check(j.task.missed==[wrong] and j.task.show=="Example","Same puzzle after reopening")
	key(KEY_1+slot)
	key(KEY_ENTER)
	check(app.state=="success" and app.prefs.coins==bank+5,"Banked immediately")
	check(j.data.history.back().support=="Retry","Support recorded")
	app.action("topics")
	check(app.state == "topics" and app.topics_from_classroom, "Topics on a reward opens the same subject")
	key(KEY_ESCAPE)
	check(app.state == "classroom" and app.prefs.coins == bank + 5, "A completed attempt cannot be answered twice")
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
	app.sim.teleport(0, -app.track.flag_z + 1.0)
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
	# The shield must not restart a hit or discharge the original stun.
	app.sim.player.stun = 0.7
	app.notify("Zapped by Blaze!")
	key(KEY_E)
	app.action("shield")
	app.action("answer"+str(j.task.order.find(int(j.question.correct))))
	app.action("check_word")
	check(app.state=="success","Answering from pause succeeds")
	check(app.announce_left == 0.0 and is_equal_approx(app.sim.player.stun, 0.7), "Shield replaces the stale hit warning without changing stun time")
	key(KEY_ESCAPE)
	app._process(30)
	check(app.state=="pause" and app.sim.elapsed==frozen and app.sim.boosts.shield==35,"Rewards and runners wait for Resume")
	bank += 5
	app.action("quit")
	app.action("home")
	var reload = Journal.new()
	check(reload.data.coins==bank+5 and reload.data.year==4 and reload.data.route==1248,"Local profile reload")
	check(is_equal_approx(reload.data.boosts.speed,time_left),"Boost persists")
	app.preview("run")
	app.action("expedition")
	await app.launch()
	check(app.sim.runners.size()==1 and not app.rear_view,"Solo run without pack")
	_check_book()
	await _check_news()
	app.sim.teleport(0,-220)
	app._process(0.1)
	check(app.active_zone==1 and app.travel_seen.size()==2,"Discovery persisted")
	key(KEY_M)
	app.action("directions_8")
	check(app.state == "map" and app.map_hint_zone == 8 and app.active_zone == 1, "Get directions without travelling")
	app.action("warp8")
	check(app.state=="map" and app.active_zone==1,"Cannot warp to unknown districts")
	app.action("warp0")
	check(app.state=="play" and app.active_zone==0 and app.sim.player.pos==app.sim.player.spawn and app.map_hint_zone == -1,"Warp back to start and clear directions")
	app.sim.coins = 6
	key(KEY_ESCAPE)
	app.action("collect")
	app.finish()
	check(app.state=="finish" and app.prefs.coins==bank+11,"End banks run coins once")
	await _play_again()
	check(app.exploring and app.sim.explore and app.sim.runners.size() == 1 and app.sim.coins == 0, "Free roam replay starts a fresh solo trip")
	app.action("home")
	app.action("expedition")
	await app.launch()
	check(app.rear_view!=null and app.sim.runners[4].zombie,"Chase and pack monitor enabled")
	_check_inset(app.rear_view, 30)
	key(KEY_W)
	app._process(0.1)
	app._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(app.state=="pause","Focus loss pauses")
	app.action("home")
	for returned in [false, true]:
		app.launch()
		app._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		if returned:
			app._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
		while app.state == "loading":
			await process_frame
		check(app.state == ("play" if returned else "pause"),"A round loaded in the background waits on Pause")
		app.action("home")
	check(j.bank.size()==198,"Complete bank loaded")
	await _check_browse()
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
					for words in [j.question.hint, j.question.example] + j.question.choices:
						var said: String = j.speech(words)
						check(not said.strip_edges().is_empty(),"%s has something to say" % j.question.id)
						for symbol in "/×÷−+=→_":
							check(not said.contains(symbol),"%s spells out %s" % [j.question.id, symbol])
					check(j.answer(j.task.order.find(int(j.question.correct))),"Correct shuffled answer")
					j.begin(subject)
	check(ids.size()==198,"All puzzle IDs reachable")
	# Locker identity & skin selection persist and propagate to the player rig.
	app.action("locker")
	app.action("edit_name")
	app.name_input = "Bolt"
	app.action("save_name")
	app.action("skin2")
	check(app.prefs.player_name == "Bolt" and app.prefs.skin == 2,"Locker saves custom name and skin")
	var identity_reload := Journal.new()
	check(identity_reload.data.player_name == "Bolt" and identity_reload.data.skin == 2,"Name and skin reload from disk")
	app.action("edit_name")
	app.name_input = ""
	for letter in "ZoëŁ\u4e2d!":
		var typed := InputEventKey.new()
		typed.unicode = letter.unicode_at(0)
		typed.pressed = true
		app._input(typed)
	check(app.name_input == "ZoëŁ","Names accept accented letters the fonts can draw")
	# Restore exact default name for consistency.
	app.action("cancel_name")
	app.action("edit_name")
	app.name_input = "Spark"
	app.action("save_name")
	app.back()
	# Outfit Store: live 3D try-on preview, Reset, individual purchase, and Full Set bundle purchase.
	var pre_store_tokens: int = app.prefs.tokens
	app.prefs.coins = maxi(app.prefs.coins, 220)
	app.action("store")
	check(app.state == "store","Store button opens Outfit Store")
	check(app.store_preview != null and app.store_preview.rig != null,"Store creates live 3D preview rig")
	var coins_before_trade: int = app.prefs.coins
	await _double_click("trade_token")
	check(app.prefs.coins == coins_before_trade - 100 and app.prefs.tokens == pre_store_tokens + 1,"A double-click buys one token for 100 coins")
	app.prefs.tokens = 12
	var tokens_start: int = app.prefs.tokens
	app.action("member0")
	app.action("tab_hats")
	app.action("pick_item1")
	check(not app.prefs.unlocked.hats.has(1) and app.prefs.tokens == tokens_start and app.store_preview.rig.hat_node.visible,"Clicking locked Royal Crown previews it in 3D without charging")
	app.action("reset_preview")
	check(int(app.store_preview_gear.hat) == 0 and not app.store_preview.rig.hat_node.visible,"Reset reverts previewed hat back to equipped gear")
	app.action("pick_item1")
	app.action("buy_preview")
	check(app.prefs.unlocked.hats.has(1) and app.prefs.squad_gear[0].hat == 1 and app.prefs.tokens == tokens_start - 1,"Buy & Equip deducts 1 token, unlocks and equips Royal Crown on Spark")
	# Preview and buy Shadow Dragon Full Set on Pip at discounted bundle cost (8 tokens vs 11).
	app.action("member1")
	app.action("tab_sets")
	app.action("pick_item5")
	var dragon_cost: Dictionary = app.store_preview_cost()
	check(int(dragon_cost.cost) == 8 and int(dragon_cost.saved) == 3,"Shadow Dragon Full Set preview applies 3-token bundle discount")
	check(app.store_preview.rig.outfit_node.visible and app.store_preview.rig.hat_node.visible and app.store_preview.rig.cape_node.visible,"Full Set preview renders outfit, hat and wings on Pip in 3D")
	app.action("buy_preview")
	check(app.prefs.unlocked.outfits.has(5) and app.prefs.unlocked.hats.has(5) and app.prefs.unlocked.capes.has(5),"Buying Full Set unlocks outfit, hat and Dragon Wings")
	check(app.prefs.squad_gear[1].cape == 5 and app.prefs.tokens == tokens_start - 9,"Full Set equips on Pip and charges discounted 8 tokens")
	var store_reload := Journal.new()
	check(store_reload.data.squad_gear[0].hat == 1 and store_reload.data.squad_gear[1].cape == 5,"Equipped squad gear persists to disk")
	app.back()
	check(app.state == "lobby","Closing Outfit Store returns to lobby")
	# Boss Battle launcher enters Deep Warden, miss knocks out teammate, 3 hits defeat Warden.
	var pre_boss_coins: int = app.prefs.coins
	var pre_boss_tokens: int = app.prefs.tokens
	app.action("boss_battle")
	await process_frame
	for wait_i in 10:
		if app.state != "loading":
			break
		await process_frame
	check(app.sim != null and app.sim.boss_rush and app.mode == "run","Boss Battle launches near Deep Warden")
	check(app.sim.player.armor_tier == 3 and app.sim.player.armor_plates == 3,"Boss Battle starts in Diamond Armor")
	app.started = true
	check(app.sim.player.pos.z > -2965.0,"Boss Battle leaves room to see Deep Warden first")
	app.event("stage_shift", "Ender Dragon is chasing you!", app.sim.player)
	check(app.announcement.contains("Deep Warden") and not app.announcement.contains("Dragon"), "Boss Battle introduces only the current boss")
	app.action("muted")
	app.sim.teleport(0, -2992.0)
	app._process(0.05)
	check(app.state == "encounter" and app.sim.active_encounter.get("boss", "") == "warden","Deep Warden triggers encounter UI")
	check(app.audio.reading == BossStrike.INTRO, "The boss introduces answers as weapons")
	for line in [BossStrike.INTRO, BossStrike.MISS] + BossStrike.HITS.warden + BossStrike.HITS.dragon:
		check(app.audio._narration_path(line) != "", "Boss call has an offline recording " + line)
	var tile_key := "shield" + str(j.data.year)
	var previous_focus: String = j.focus.get(tile_key, "")
	j.focus[tile_key] = "Sound tiles"
	app.action("enc_shield")
	var w_slot: int = j.task.order.find(int(j.question.correct))
	var w_wrong: int = (w_slot + 1) % 3
	app.action("answer" + str(w_wrong))
	app.action("check_word")
	check(app.state == "boss_strike" and app.sim.jailed_names().size() == 1 and app.danger_flash == 0.0, "A boss miss pauses on the shot, without a player damage flash")
	var waiting: String = app.sim.jailed_names()[0]
	var retry_id: String = j.question.id
	var shield_before: float = app.sim.boosts.shield
	app.action("check_word")
	app.action("continue_boss")
	check(app.state == "boss_strike" and app.boss_strike.detail.contains(j.question.hint), "Extra checks cannot skip the miss or its hint")
	app._process(1.2)
	check(app.boss_strike.hearts() == 3 and app.sim.active_encounter.hp == 3 and app.prefs.coins == pre_boss_coins, "Miss keeps all hearts without paying a reward")
	check(app.audio.reading == BossStrike.MISS, "The miss is announced at impact")
	app.audio._after_clip()
	check(j.is_tiles() and app.audio.speaker.stream == app.audio.clips[j.target_word()], "A missed tile replays the target before the hint")
	app.audio._after_clip()
	check(app.audio.reading == j.speech(j.question.hint), "The recorded hint follows the miss")
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(app.state == "pause" and app.ui.targets.has("year3") and app.ui.targets.has("year4") and not app.ui.targets.has("classroom"), "A paused challenge offers year choices without a second reward path")
	key(KEY_E)
	check(app.state == "encounter" and app.sim.jailed_names() == [waiting], "E returns to the paused Warden with the rescue pending")
	app.action("enc_shield")
	check(j.question.id != retry_id and j.task.missed.is_empty() and j.task.preview == -1 and app.quiz_context.kind == "boss", "A miss rotates the puzzle even after pausing")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	app.action("check_word")
	check(app.state == "boss_strike" and app.boss_strike.hearts() == 3, "The shot starts with the old heart count")
	app._process(0.55)
	check(app.boss_strike.hearts() == 2, "Impact removes exactly one heart")
	check(j.is_tiles() and app.audio.following_word == j.target_word(), "A hit also replays the spelling word")
	app._process(0.65)
	app.action("continue_boss")
	check(app.state == "encounter" and int(app.sim.active_encounter.hp) == 2 and app.sim.jailed_names().is_empty(),"First hit damages Warden and frees jailed teammate")
	check(app.sim.boosts.shield == shield_before and app.sim.player.armor_tier == 3, "A paused boss retry gives a hit without a timed boost or armor")
	j.focus[tile_key] = previous_focus
	for hit_num in 2:
		app.action("enc_shield")
		var c_slot: int = j.task.order.find(int(j.question.correct))
		app.action("answer" + str(c_slot))
		app.action("check_word")
		app._process(1.2)
		check(app.audio.reading == BossStrike.HITS.warden[hit_num], "Warden hit and victory each have a recording")
		check(app.boss_strike.hearts() == 1 - hit_num, "Warden shows the remaining hearts including zero")
		app.action("continue_boss")
	check(app.state == "play" and app.sim.defeated_bosses.has("warden"),"Defeating Warden resumes play toward Dragon")
	check(app.prefs.coins >= pre_boss_coins + 40,"Boss defeat banks puzzle and Warden bonus coins")
	check(app.sim.player.pos.z > -3560.0 and app.announcement.contains("Deep Warden defeated"),"The Warden win is announced on the way to the Dragon")
	app._process(0.05)
	app.event("pad", "Pip found a Sky Key! +5 coins!", app.sim.runners[1])
	app.event("turbo", "Pip grabbed Turbo Cell!", app.sim.runners[1])
	app.event("aegis", "Pip grabbed Blast Shield!", app.sim.runners[1])
	check(app.announcement.contains("Deep Warden defeated"),"Routine news waits until the Warden win has been read")
	for frame in 40:
		app._process(0.05)
	app.event("pad", "Pip found a Sky Key! +5 coins!", app.sim.runners[1])
	check(app.state != "play" or app.announcement.contains("Sky Key"),"Routine news returns afterwards")
	app.sim.teleport(0, -3590.0)
	app._process(0.05)
	check(app.state == "encounter" and app.encounter_banner.contains("Deep Warden is beaten"),"The Dragon screen confirms the Warden win")
	var race_records: Dictionary = app.prefs.records.duplicate()
	app.prefs.calm_motion = true
	var dragon_coins: int = app.prefs.coins
	for hit_num in 4:
		app.action("enc_speed")
		app.action("answer" + str(j.task.order.find(int(j.question.correct))))
		app.action("check_word")
		app._process(1.2)
		check(app.state == "boss_strike" and app.boss_strike.hearts() == 3 - hit_num, "Four shots visibly empty the Dragon's hearts")
		check(app.boss_strike.calm and app.audio.reading == BossStrike.HITS.dragon[int(hit_num == 3)], "Calm motion keeps the dragon hit and victory calls")
		if hit_num == 3:
			check(app.frozen_round and app.sim.done, "The last heart banks the win before leaving the close-up")
		app.action("continue_boss")
	app.prefs.calm_motion = false
	app.action("muted")
	check(app.state == "finish" and app.sim.defeated_bosses.has("dragon"), "Four correct answers defeat the Dragon and end Boss Battle")
	app.finish()
	var payout: Dictionary = app._scenario.score(app.sim)
	check(app.sim.race.finish_place == 0 and app.prefs.coins == dragon_coins + 4 * 5 + 40 + payout.coins, "Boss Battle awards four puzzles and the 40-coin Dragon bonus once, without a race prize")
	check(app.reward == app.prefs.coins - pre_boss_coins and app.round_tokens == app.prefs.tokens - pre_boss_tokens, "Results show everything the round put in the bank")
	check(app.prefs.records == race_records and not app.record,"Boss Battle never sets a race record")
	await _play_again()
	check(app.sim.boss_rush and not app.exploring and app.sim.defeated_bosses.is_empty(), "Boss replay resets the fight without starting a full race")
	check(app.sim.checkpoint == 14 and app.sim.player.armor_tier == 3 and app.sim.player.pos.z == -2954.0, "Boss replay restores the original starting kit and position")
	# Zombie Run barrier gate pauses play into encounter and unlocks after 1 puzzle.
	app.action("home")
	app.preview("run")
	await app.launch()
	check(not app.sim.boss_rush and app.sim.checkpoint == 0, "Ordinary Zombie Run after a boss replay starts at the beginning")
	app.started = true
	app.sim.teleport(0, -798.0)
	app._process(0.05)
	check(app.state == "encounter" and app.sim.active_encounter.get("gate", -1) == 4,"Gate 4 barrier opens encounter")
	key(KEY_ESCAPE)
	app.action("resume")
	check(app.state == "encounter" and app.sim.active_encounter.get("gate", -1) == 4, "Resume keeps the barrier challenge")
	app.action("enc_jump")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	app.action("check_word")
	check(app.state == "play" and app.sim.unlocked_gates.has(4),"Solving barrier unlocks Gate 4 and resumes play")
	# A Classroom solve heals a heart and upgrades armor. Rivals who are out wait for a gate.
	check(app.sim.player.hp == app.sim.player.max_hp,"Opening a gate refills every heart")
	app.sim.player.hp = 1
	app.sim.runners[1].knocked_out = true
	var pre_solve_coins: int = app.prefs.coins
	var pre_armor_tier: int = app.sim.player.armor_tier
	key(KEY_E)
	app.action("speed")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	app.action("check_word")
	check(app.state == "success" and app.freed_mate_name == "" and app.sim.runners[1].knocked_out and app.prefs.coins == pre_solve_coins + 5,"A Classroom puzzle in the race does not claim to free a rival")
	check(app.sim.player.hp == 2 and app.healed,"A Classroom puzzle gives one heart back")
	check(app.sim.player.armor_tier == pre_armor_tier + 1 and app.forged_armor_name != "","Classroom puzzle upgrades armor tier")
	key(KEY_ESCAPE)
	check(app.state == "play","Closing Classroom returns to the race")
	app.sim.runners[1].revive()
	# Spend coins inside Classroom to forge all the way to Netherite Armor.
	app.prefs.coins = maxi(app.prefs.coins, 120)
	key(KEY_E)
	var old_tier: int = app.sim.player.armor_tier
	var old_coins: int = app.prefs.coins
	var earned: int = old_coins - app._starting_bank.x
	app._process(0.8) # Let the barrier prompt’s click guard expire.
	await _double_click("forge_armor")
	check(app.sim.player.armor_tier == old_tier and app.prefs.coins == old_coins and app.deal == "forge_armor", "Selecting classroom armor spends nothing")
	await _double_click("confirm_deal")
	key(KEY_ENTER)
	check(app.sim.player.armor_tier == old_tier + 1 and app.prefs.coins == old_coins - Match.FORGE_COST, "Double-clicking the classroom forge pays for one tier")
	while app.sim.player.armor_tier < 4:
		var tier: int = app.sim.player.armor_tier
		app.action("forge_armor")
		key(KEY_ENTER)
		check(app.sim.player.armor_tier == tier + 1, "Enter confirms one tier")
		if app.sim.player.armor_tier == tier:
			break
	app.action("forge_armor")
	check(app.deal == "", "The best armor leaves nothing to select")
	check(app.prefs.coins < old_coins and app.prefs.coins - app._starting_bank.x == earned, "Forging leaves the round's earnings alone")
	check(app.sim.player.armor_tier == 4 and app.sim.player.armor_plates == 4,"Forging in Classroom upgrades to Netherite Armor")
	key(KEY_ESCAPE)
	# Calm mouse steering ignores initial capture warp and clamps large spikes.
	var start_yaw: float = app.yaw
	var warp_motion := InputEventMouseMotion.new()
	warp_motion.screen_relative = Vector2(500.0, 0.0)
	app.mouse_settle = 0.1
	app._input(warp_motion)
	check(is_equal_approx(app.yaw, start_yaw),"Mouse settle ignores initial capture warp delta")
	app.mouse_settle = 0.0
	app._input(warp_motion)
	check(absf(app.yaw - start_yaw) < 0.1,"Large mouse spikes are clamped for calm steering")
	# Food on the road gives a heart back, and there is nobody to rescue.
	check(app.sim.items.all(func(entry): return entry.kind != "key"),"The race has no Sky Jail Keys")
	app.sim.player.hp = 1
	for entry in app.sim.items:
		if entry.kind == "apple" and not entry.taken:
			app.sim.teleport(entry.pos.x, entry.pos.z)
			app._process(0.05)
			check(entry.taken and app.sim.player.hp == 2 and app.announcement.contains("Apple"),"An apple heals one heart and says so")
			break
	_giant_moment()
	# Zombie catching player costs 1 heart first, flashes red, and opens Sky Jailbreak on the last heart.
	app.danger_flash = 0.0
	app.sim.player.safe = 0.0
	app.sim.player.armor_plates = 0
	app.sim.player.hp = 3
	app.sim.boosts.shield = 0.0
	app.sim.runners[4].reset_to(app.sim.player.pos + Vector3(0.4, 0, 0.4))
	app._process(0.05)
	check(app.state == "play" and app.sim.player.hp == 2 and app.danger_flash > 0.0,"First unarmored zombie hit removes 1 heart with red flash")
	# Calm motion keeps the warning but holds the camera still.
	for calm in [true, false]:
		app.prefs.calm_motion = calm
		app.shake = 0.5
		app.follow(0.02)
		check((app.camera.h_offset == 0.0 and app.camera.v_offset == 0.0) == calm,"Calm motion %s the camera shake" % ("stops" if calm else "off keeps"))
	app.shake = 0.0
	app.danger_flash = 0.0
	app.sim.player.safe = 0.0
	app.sim.player.hp = 1
	app.sim.runners[4].reset_to(app.sim.player.pos + Vector3(0.4, 0, 0.4))
	app._process(0.05)
	check(app.state == "encounter" and app.sim.player.hp == 0 and app.sim.active_encounter.get("kind", "") == "jailbreak" and app.danger_flash > 0.0,"Zombie catch on last heart opens Sky Jailbreak encounter with red flash")
	app.action("enc_jump")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	app.action("check_word")
	check(app.state == "play" and not app.sim.player.knocked_out and app.sim.player.hp == 3 and app.sim.runners[4].flung > 0.0,"Sky Jailbreak frees player, restores hearts and blasts zombie sideways")
	# New Nano Banana portraits, app icon, praise clips and synthesized chimes are wired.
	for clip_key in ["good_job", "awesome", "try_again", "iron_armor", "gold_armor", "diamond_armor", "netherite_armor", "sword", "pickaxe"]:
		check(app.audio.clips.has(clip_key) and app.audio.clips[clip_key] != null,"Audio clip loaded: " + clip_key)
	for fx_key in ["reward", "retry", "slash", "smash", "forge", "armor_clad", "armor_block", "sword_get", "pickaxe_get", "shield_bump", "creeper_hiss", "creeper_boom", "stage_shift"]:
		check(app.audio.effects.has(fx_key) and app.audio.effects[fx_key] != null,"Audio chime loaded: " + fx_key)
	check(app.ui.AVATARS.get_size() == Vector2(2304, 512),"Squad avatars atlas is 2304x512 (6 player skins + 3 mates x 2 states)")
	check(app.ui.STORE_ART.get_size() == Vector2(1920, 540),"Store items atlas is 1920x540 (6x3 grid of 320x180)")
	check(app.ui.SUBJECT_ART.get_size() == Vector2(768, 256),"Subject emblems atlas is 768x256 (3x1 grid of 256x256)")
	check(app.ui.Tiles.TILES_ART.get_size() == Vector2(1024, 864),"Sound Tiles atlas is 1024x864 (2x3 grid of 512x288)")
	check(app.ui.MODELS["Science"].LESSON_ART.get_size() == Vector2(2048, 1024),"Lesson icons atlas is 2048x1024 (8x4 grid of 256x256)")
	check(app.party._rigs.size() == 13,"All 13 Zombie Run rigs built (4 squad + 8 zombies + Goliath)")
	check(app.sim.giant_zombie() != null and app.party._rigs[8].scale.y > 2.0,"Big Zombie Goliath renders at giant scale")
	check(app.party._rigs[6]._creeper_legs.size() == 4,"Creeper rig builds 4 stubby legs")
	var creeper = app.party._rigs[6]
	creeper.runner.creeper_fuse = 0.5
	for calm in [true, false]:
		creeper.calm = calm
		var glows := {}
		for frame in 4:
			creeper.pose(0.0, frame * 0.05, app.sim, app.camera, false)
			glows[creeper.armour.get_shader_parameter("charge")] = true
		check(glows.size() == (1 if calm else 2),"A creeper about to pop %s" % ("glows steadily with Calm motion" if calm else "flickers"))
	creeper.runner.creeper_fuse = 0.0
	# Giant pursuer 3D forms switch cleanly between Big Zombie, Big Piglin and Ender Dragon.
	var g_rig = app.party._rigs[8]
	app.sim.teleport(0.0, -200.0)
	g_rig.runner.reset_to(app.sim.player.pos + Vector3(0.0, 0.0, 12.0))
	app.align_camera()
	g_rig.pose(0.05, 1.0, app.sim, app.camera, false)
	check(g_rig.visible and g_rig.torso.visible and not g_rig._piglin_root.visible and not g_rig._dragon_root.visible,"Overworld giant shows Big Zombie mesh")
	app.sim.teleport(0.0, -2000.0)
	g_rig.runner.reset_to(app.sim.player.pos + Vector3(0.0, 0.0, 12.0))
	app.align_camera()
	g_rig.pose(0.05, 1.0, app.sim, app.camera, false)
	check(g_rig.visible and not g_rig.torso.visible and g_rig._piglin_root.visible and not g_rig._dragon_root.visible,"Nether giant shows Big Piglin mesh")
	app.sim.teleport(0.0, -3050.0)
	g_rig.runner.reset_to(app.sim.player.pos + Vector3(0.0, 0.0, 12.0))
	app.align_camera()
	g_rig.pose(0.05, 1.0, app.sim, app.camera, false)
	check(g_rig.visible and not g_rig.torso.visible and not g_rig._piglin_root.visible and g_rig._dragon_root.visible,"End giant shows Ender Dragon mesh")
	app.sim.teleport(0.0, -200.0)
	g_rig.runner.reset_to(app.sim.player.pos + Vector3(0.0, 0.0, 12.0))
	app.align_camera()
	check(app.party._rigs[0].hat_node != null and app.party._rigs[0].hat_node.visible,"Spark wears equipped Royal Crown in 3D")
	check(app.party._rigs[1].cape_node != null and app.party._rigs[1].cape_node.visible,"Pip wears equipped Dragon Wings in 3D")
	var mate_helmets := {}
	var mate_bodies := {}
	var mate_scales := {}
	for i in range(1, 4):
		mate_helmets[app.party._rigs[i].helmet.mesh] = true
		mate_bodies[app.party._rigs[i].torso.mesh] = true
		mate_scales[app.party._rigs[i].scale] = true
	check(mate_helmets.size() == 3 and mate_bodies.size() == 3 and mate_scales.size() == 3,"Blue Team teammates each use distinct 3D helmets, backpacks and body scales")
	var zombie_helmets := {}
	for i in range(4, 8):
		zombie_helmets[app.party._rigs[i].helmet.mesh] = true
	check(zombie_helmets.size() == 4,"All 4 zombies use distinct 3D helmet meshes")
	var app_icon := load("res://assets/app-icon.png") as Texture2D
	check(app_icon != null and app_icon.get_size() == Vector2(512, 512),"Desktop app icon PNG loads at 512x512")
	# Controls guide labels and goal copy match the active mode.
	var flag_labels: Array[String] = []
	for pair in app.ui.Mode.of("flag").controls_pairs:
		flag_labels.append(str(pair[1]))
	var run_labels: Array[String] = []
	for pair in app.ui.Mode.of("run").controls_pairs:
		run_labels.append(str(pair[1]))
	var run_goal: String = str(app.ui.Mode.of("run").controls_goal)
	check("Bolt Blaster" in flag_labels and "Sneak / Hide" in flag_labels,"CTF controls list Bolt Blaster and Sneak / Hide")
	check("Shoot your bow" in flag_labels,"CTF controls list the bow")
	check("Dash & blast" in run_labels and "Swing or throw fire" in run_labels and not ("Bolt Blaster" in run_labels) and not ("Sneak / Hide" in run_labels),"Zombie Run controls list its own actions without CTF-only ones")
	check(run_goal.contains("Pip, Nova and Jet") and run_goal.contains("3 hearts") and run_goal.contains("food"),"Zombie Run goal copy describes the race, hearts and food")
	check(str(app.ui.Mode.of("flag").controls_goal).contains("3 lives"),"CTF goal copy describes the three lives")
	app.action("home")
	# Window close and Cmd+Q / Ctrl+Q ask before quitting instead of closing immediately.
	check(not app.get_tree().auto_accept_quit,"Auto-accept quit disabled so close requests prompt first")
	app._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(app.state == "confirm_quit","Window close request opens Quit Skybolt confirmation")
	check(app.ui.selected == "close","Quit Skybolt defaults keyboard focus to Stay")
	app.back()
	check(app.state == "lobby","Cancelling close confirmation returns to lobby")
	var cmd_q := InputEventKey.new()
	cmd_q.pressed = true
	cmd_q.keycode = KEY_Q
	cmd_q.physical_keycode = KEY_Q
	cmd_q.meta_pressed = true
	app._input(cmd_q)
	check(app.state == "confirm_quit","Cmd+Q opens Quit Skybolt confirmation")
	app.action("close")
	check(app.state == "lobby","Keep playing closes Cmd+Q confirmation")
	await process_frame
	for id: String in Mode.SPECS:
		var card: Rect2 = app.ui.targets.get("play_" + id, Rect2())
		check(card.size.y >= 90.0, "Large lobby card for " + id)
	check(app.ui.targets["store"].size.y >= 90.0 and not app.ui.targets.has("play"), "Large store card and no separate Play button")
	# Adventure Mode end-to-end flow: camp NPCs, chests, Blacksmith stall + free puzzle, bow, rally & SFX.
	for adv_fx in ["bow", "chest_open", "anvil_buy", "slow_grab", "villager"]:
		check(app.audio.effects.has(adv_fx) and app.audio.effects[adv_fx] != null,"Adventure SFX loaded: " + adv_fx)
	app.action("play_adventure")
	await process_frame
	await process_frame
	await process_frame
	check(app.mode == "adventure" and app.state == "play","Adventure Mode launches cleanly from 2x2 lobby card")
	check(app.ui.Mode.of("flag").world_style == "arcade_islands" and app.ui.Mode.of("run").world_style == "dungeons" and app.ui.Mode.of("adventure").world_style == "dungeons","Mode specs declare expected world_style")
	check(app.arena.style_id() == "dungeons","Adventure Mode uses dungeons world style")
	check(app.party._npc_nodes.size() == 9 and app.party._chest_nodes.size() >= 12,"Adventure renders 9 NPCs and >=12 chests")
	check(app.camera.fov < 45.0 and app.camera.position.y > app.sim.player.pos.y + 12.0,"Adventure uses elevated 3/4 isometric camera")
	var ahead: Vector2 = app.camera.unproject_position(app.sim.player.pos + Vector3(0, 0, -6)) - app.camera.unproject_position(app.sim.player.pos)
	check(ahead.x > 1.0 and ahead.y < -1.0 and app.screen_heading() < -0.4,"The Adventure road runs up and to the right of the screen")
	var map_right: Vector3 = app.map_camera.global_basis.x
	check(absf(map_right.dot(app.camera.global_basis.x)) > 0.99,"The overview turns with the isometric view")
	check(app.rear_view == null and app.map_view != null and app.map_camera != null,"Adventure drops rear-view mirror and enables dungeon minimap")
	_check_inset(app.map_view, 15)
	_adventure_controls()
	await _visit_village()
	# J-01: Classroom forge_armor in Adventure Mode uses Run Gold and reports shortfalls.
	app.sim.run_gold = 5
	app.prefs.coins = 50
	app.classroom()
	app.action("forge_armor")
	check(app.sim.player.armor_tier == 0 and app.encounter_banner != "","J-01: Adventure Classroom forge checks Run Gold and reports shortfall")
	check(app.deal == "", "A short purse leaves nothing to confirm")
	app.sim.run_gold = 15
	app.action("forge_armor")
	check(app.deal == "forge_armor" and app.sim.run_gold == 15, "Adventure armor waits for the confirm button")
	app.back()
	check(app.deal == "" and app.sim.player.armor_tier == 0, "Leaving the Classroom drops the offer")
	app.started = true
	var bs_npc: Dictionary
	for npc in app.track.npcs:
		if int(npc.camp) == 0 and npc.kind == "blacksmith":
			bs_npc = npc
			break
	app.sim.teleport(bs_npc.pos.x, bs_npc.pos.z)
	app._process(0.05)
	check(app.state == "stall" and app.sim.active_stall.get("kind", "") == "blacksmith","Walking up to Blacksmith opens stall UI")
	await process_frame
	app.action("craft")
	check(app.state == "craft", "The Blacksmith opens material recipes")
	key(KEY_ESCAPE)
	check(app.state == "stall", "Leaving the workshop returns to the Blacksmith")
	app._process(0.8)
	app.sim.run_gold = 50
	await _double_click("buy_bs_armor")
	check(app.sim.player.armor_tier == 0 and app.sim.run_gold == 50 and app.deal == "buy_bs_armor", "Selecting an upgrade spends nothing")
	await _double_click("confirm_deal")
	key(KEY_ENTER)
	check(app.sim.player.armor_tier == 1 and app.sim.run_gold == 35, "Double-clicking at the blacksmith pays only for the displayed tier")
	app.sim.run_gold = 100
	app.action("buy_bs_sword")
	app.ui.selected = ""
	app.ui.pointed = "buy_bs_pickaxe"
	key(KEY_ENTER)
	check(app.sim.run_gold == 100 and app.deal == "buy_bs_sword", "Enter never buys one offer while another is highlighted")
	app.ui.pointed = ""
	app.sim.run_gold = 5
	app.action("buy_bs_sword")
	check(app.deal == "" and app.sim.run_gold == 5 and app.encounter_banner.contains("Need"), "A short purse is explained on the first click")
	app.action("muted")
	app.audio.stop()
	app.ui.pointed = "buy_bs_armor"
	app._process(0.05)
	app._process(0.5)
	check(app.audio.reading == "Gold Armor, for 25 gold." and app.deal == "", "Hover reads an upgrade without selecting it")
	check(app.audio.speaker.playing and app.audio.speaker.stream.resource_path == app.audio._narration_path(app.audio.reading), "The matching recording plays without system speech")
	app.audio.stop()
	app.ui.pointed = "quiz_bs_sword"
	app._update_offer_hover(0.5)
	check(app.audio.reading == "Solve a puzzle to forge Gold Sword.", "Hover reads the puzzle offer")
	check(app.audio.speaker.playing and app.audio.speaker.stream.resource_path == app.audio._narration_path(app.audio.reading), "The matching recording plays without system speech")
	app.ui.pointed = ""
	app.action("muted")
	app.action("quiz_bs_sword")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	app.action("check_word")
	check(app.state == "stall" and app.sim.player.sword_tier == 2,"Free Forge Classroom puzzle upgrades sword and returns to stall")
	check(app.encounter_banner.ends_with(j.question.why),"The Blacksmith's reward explains the answer")
	app.action("close_stall")
	check(app.state == "play","Closing stall returns cleanly to village camp")
	await _check_trader()
	_check_bow()
	app.sim.teleport(0.0, -350.0)
	app.sim.last_adv_checkpoint_z = -250.0
	app.sim.player.hp = 1
	app.sim.player.armor_plates = 0
	app.sim.player.safe = 0.0
	app.sim.boosts.shield = 0.0
	app.danger_flash = 0.0
	app.event("jailed", "Pip caught", app.sim.runners[1])
	check(app.danger_flash == 0.0,"A caught teammate does not flash the hurt warning")
	# Teammates would step in to protect the last heart, so face this one alone.
	for i in range(1, 4):
		app.sim.runners[i].knocked_out = true
	app.sim.runners[4].reset_to(app.sim.player.pos + Vector3(0.4, 0.0, 0.4))
	for wait_i in 30:
		if app.state == "play":
			app._process(0.05)
	check(app.state == "encounter" and app.sim.active_encounter.get("kind", "") == "checkpoint_rally","Losing last heart opens Checkpoint Rally encounter")
	# Sword clicks still in flight must not choose a subject or an answer.
	await process_frame
	await process_frame
	var swing := InputEventMouseButton.new()
	swing.button_index = MOUSE_BUTTON_LEFT
	swing.pressed = true
	swing.position = Vector2(428, 451) + app.ui.margin
	for click_i in 4:
		app._input(swing)
		app._process(0.3)
	check(app.state == "encounter","Sword clicks do not answer a screen that opened mid-fight")
	app._process(0.5)
	app._input(swing)
	check(app.state == "question","A fresh click works after a short pause")
	app.back()
	check(app.state == "encounter","Leaving the puzzle returns to the rally")
	app.action("enc_jump")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	app.action("check_word")
	check(app.state == "play" and app.sim.player.hp == 3 and app.sim.player.sword_tier == 2,"Checkpoint Rally restores full hearts and keeps sword upgrade")
	app.action("home")
	# Tactile UI, surface footsteps, and 3D spatial audio pool checks.
	for new_fx in ["hover", "click", "toggle", "back", "step_grass", "step_stone", "step_wood", "step_sand", "step_snow", "step_crystal", "step_nether", "step_end", "step_oil", "step_bush", "step_land", "step_giant", "wing_flap"]:
		check(app.audio.effects.has(new_fx) and app.audio.effects[new_fx] != null, "Audio FX loaded: " + new_fx)
	check(app.audio._pool3d.is_empty(), "3D spatial audio pool cleared on returning to lobby")
	app.action("play_flag")
	await process_frame
	await process_frame
	await process_frame
	check(app.arena.style_id() == "arcade_islands","Capture the Flag keeps arcade_islands world style")
	key(KEY_B)
	app.advance(1.0 / 30.0)
	check(app.sim.cover.available() == 2 and app.cover_view.get_child(0).visible, "B builds one visible cover block at spawn")
	key(KEY_B, false)
	check(app.audio._pool3d.size() == 16, "3D spatial audio pool allocates 16 voices in play")
	var saved_pos: Vector3 = app.sim.player.pos
	var saved_hidden: bool = app.sim.player.hidden
	app.sim.player.hidden = false
	app.sim.player.pos = Vector3(0.0, app.track.height_at(0.0, 85.0), 85.0)
	check(app.audio.surface_at(app.sim, app.sim.player) == "wood", "CTF bridge classifies as wood surface")
	app.sim.player.pos = Vector3(22.0, app.track.height_at(22.0, 190.0), 190.0)
	check(app.audio.surface_at(app.sim, app.sim.player) == "grass", "CTF off-lane turf classifies as grass surface")
	app.sim.player.pos = Vector3(0.0, app.track.height_at(0.0, 240.0), 240.0)
	check(app.audio.surface_at(app.sim, app.sim.player) == "stone", "CTF paved lane classifies as stone surface")
	app.sim.player.hidden = true
	check(app.audio.surface_at(app.sim, app.sim.player) == "bush", "Stealth bush classifies as bush surface")
	app.sim.player.hidden = saved_hidden
	app.sim.player.pos = saved_pos
	# First-person walking & spatial calls execute cleanly without error.
	var prev_first: bool = app.prefs.first
	app.prefs.first = true
	app.sim.player.moving = true
	app.sim.player.air = 0.0
	app.sim.player.stride = 4.0
	app.party.update(0.05, app.camera, true, app.audio)
	app.audio.play_step(app.sim, app.sim.player, true)
	app.audio.play_step(app.sim, app.sim.runners[1], false)
	app.audio.play_land(app.sim, app.sim.player, true)
	app.audio.play_3d("step_stone", app.sim.runners[1].pos)
	app.prefs.first = prev_first
	app.ui.hover(Vector2(200.0, 450.0) + app.ui.margin)
	app.audio.play_ui("hover")
	app.action("home")
	check(app.audio._pool3d.is_empty(), "3D spatial audio pool cleared after home")
	app.action("play_adventure")
	await process_frame
	await process_frame
	await process_frame
	_check_weapon_motion()
	_check_crafting()
	await _check_workshop_inputs()
	var puddle: Dictionary = app.track.oil_puddles[0]
	app.sim.player.pos = Vector3(puddle.x, app.track.height_at(puddle.x, puddle.z), puddle.z)
	check(app.audio.surface_at(app.sim, app.sim.player) == "oil", "An Adventure oil puddle classifies as oil surface")
	app.sim.player.pos = Vector3(0.0, app.track.height_at(0.0, -900.0), -900.0)
	check(app.audio.surface_at(app.sim, app.sim.player) == "nether", "Adventure Nether zone classifies as nether surface")
	app.arena.focus_on(app.sim.player.pos)
	app.arena.update_atmosphere(1.0, "nether")
	check(app.arena._active.size() > 0, "Nether district builds cleanly in dungeons style")
	app.sim.player.pos = Vector3(0.0, app.track.height_at(0.0, -1500.0), -1500.0)
	check(app.audio.surface_at(app.sim, app.sim.player) == "end", "Adventure End zone classifies as end surface")
	app.arena.focus_on(app.sim.player.pos)
	app.arena.update_atmosphere(1.0, "end")
	check(app.arena._active.size() > 0, "End district builds cleanly in dungeons style")
	for district in app.arena._active.values():
		check(district.find_children("*", "OmniLight3D", true, false).size() <= app.arena.Bld.MAX_ZONE_LIGHTS, "District stays inside the Compatibility light budget")
	app.track.zones[0].night = true
	app.sim.player.pos = Vector3(0.0, app.track.height_at(0.0, -100.0), -100.0)
	app.arena.focus_on(app.sim.player.pos)
	app.arena.update_atmosphere(5.0, "village")
	var night_sun: float = app.arena.sun.light_energy
	check(is_equal_approx(app.arena._mood.night_sky, 1.0), "Night village shows the moonlit sky")
	app.track.zones[0].night = false
	app.arena.update_atmosphere(5.0, "village")
	check(is_zero_approx(app.arena._mood.night_sky) and app.arena.sun.light_energy > night_sun, "Day village returns to sunlight")
	_check_boss_framing()
	app.action("home")
	app.action("play_run")
	await process_frame
	await process_frame
	await process_frame
	check(app.arena.style_id() == "dungeons","Zombie Run shares dungeons world style with chase camera")
	app.action("home")
	for check_mode: String in Mode.SPECS:
		app.preview(check_mode)
		app.action("controls")
		await process_frame
		await process_frame
		check(app.state == "controls","Controls panel renders in " + check_mode)
		app.back()
	app.queue_free()
	await process_frame
	_check_door_choices()
	DirAccess.remove_absolute(Journal.save_path)
	print("Skybolt integration: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _check_door_choices() -> void:
	var j := Journal.new()
	j.profile.writable = false
	seed(1248)
	var pair := Journal.new()
	for i in 20:
		var first := pair._next_door_slot("20")
		check(first != pair._next_door_slot("20"), "Consecutive equal results move to a different position")
	var varied := Journal.new()
	varied.profile.writable = false
	varied.data.year = 3
	varied.data.history = []
	varied.begin("speed", true)
	var topic: String = varied.question.topic
	varied.answer(varied.task.order.find(int(varied.question.correct)), false)
	varied.begin("jump", true)
	varied.answer(varied.task.order.find(int(varied.question.correct)), false)
	varied.begin("speed", true)
	check(varied.question.topic != topic, "Independent Maths doors mix fresh topics across other subjects")
	var doors: Array[int] = []
	var maths: Array[int] = []
	for i in 30:
		var kind := "speed" if i % 2 == 0 else "shield"
		j.begin(kind, true)
		var order: Array = j.task.order.duplicate()
		var slot := order.find(int(j.question.correct))
		if i == 0:
			j.answer((slot + 1) % 3, false, true)
			j.begin(kind, true)
			check(j.task.order == order, "A door retry keeps every choice in place")
		order.sort()
		check(order == [0, 1, 2] and j.answer(slot, false), "A door offers each choice once")
		doors.append(slot)
		check(doors.slice(-5).count(slot) < 4, "No slot is correct for four of five mixed doors")
		if kind == "speed":
			maths.append(slot)
			check(maths.slice(-3).count(slot) < 3, "No slot is correct for three Maths doors in a row")

func _play_again() -> void:
	var previous = app.sim
	var bank: int = app.prefs.coins
	await process_frame
	await process_frame
	var replay: Rect2 = app.ui.targets.get("replay", Rect2())
	check(replay.has_area(), "Results offer Play again")
	app.ui.click(replay.get_center() + app.ui.margin)
	for frame in 6:
		if app.state != "loading":
			break
		await process_frame
	check(app.state == "play" and app.sim != previous and app.sim.track.variant == previous.track.variant, "Play again starts a new match on the same world")
	check(app.prefs.coins == bank and not app.frozen_round and app.round_tokens == 0, "Replay never pays twice or carries over result state")

func _check_book() -> void:
	var book: Dictionary = app.track.pads.filter(func(p): return p.kind == "classroom")[0]
	app.sim.teleport(book.x, book.z)
	app._process(0.05)
	check(app.state == "play" and app.on_pad, "A book prompts without interrupting play")
	key(KEY_E)
	check(app.state == "classroom", "E still opens the classroom on a book")
	key(KEY_ESCAPE)
	app._process(0.05)
	check(app.state == "play" and app.on_pad, "Resume on a book without a second pause")
	app.sim.teleport(0, 0)
	app._process(0.05)
	check(not app.on_pad, "Leaving the book clears the cue")

func _check_news() -> void:
	var rings: int = app.party._waves.size()
	app.event("turbo", "Turbo Cell! Speed burst!", app.sim.player)
	check(app.party._waves.size() == rings, "A Turbo Cell sends out no ring in Zombie Run")
	app.event("aegis", "Blast Shield! Protected!", app.sim.player)
	check(app.party._waves.size() == rings + 1 and app.announcement.contains("Blast Shield"), "A Blast Shield sends out its ring and says so")
	app.change("pause")
	await process_frame
	await process_frame
	var draws := [0]
	var count := func(): draws[0] += 1
	app.ui.draw.connect(count)
	for frame in 3:
		app._process(0.05)
		await process_frame
	app.ui.draw.disconnect(count)
	check(draws[0] == 0 and app.announce_left > 0.0, "News waits behind a menu without repainting it")
	app.back()
	app._process(1.2)
	check(app.state == "play" and app.announce_left > 0.0, "The news is still up on return to play")
	app._process(1.2)
	check(app.announce_left == 0.0, "The news clears after its usual time")

## Repaint the page once, as play does every frame, and name the HUD pieces drawn.
func _hud_frame(drawn: Array) -> Array:
	drawn.clear()
	app.ui.queue_redraw()
	await process_frame
	drawn.sort()
	return drawn.duplicate()

func _check_hud() -> void:
	var m = app.sim
	var drawn := []
	await _hud_frame(drawn)
	var pieces: Array = app.ui.hud.get_children()
	var note := func(piece): drawn.append(String(piece.paint.get_method()))
	for piece in pieces:
		piece.draw.connect(note.bind(piece))
	var live := ["_map_icons", "_world"]
	check(await _hud_frame(drawn) == live, "An idle frame redraws only name tags and map icons, got %s" % [drawn])
	for shown in [["heart", m.player, "hp", -1, "_lives"], ["score", m, "blue", 1, "_score"], ["coin", m, "coins", 1, "_wallet"]]:
		var before: int = shown[1].get(shown[2])
		var expected: Array = live + [shown[4]]
		expected.sort()
		for value: int in [before + shown[3], before]:
			shown[1].set(shown[2], value)
			check(await _hud_frame(drawn) == expected, "A changed %s is redrawn on its own frame, got %s" % [shown[0], drawn])
			check(await _hud_frame(drawn) == live, "A drawn %s then rests, got %s" % [shown[0], drawn])
	check(app.ui.targets.is_empty(), "The play HUD has nothing to click")
	app.change("pause")
	await _hud_frame(drawn)
	var buttons: Dictionary = app.ui.targets.duplicate()
	check(buttons.has("resume") and not app.ui.hud.visible, "Pause has its buttons and no HUD")
	m.coins += 1
	check(await _hud_frame(drawn) == [] and app.ui.targets == buttons, "Pause keeps its buttons and leaves the HUD alone, got %s" % [drawn])
	app.back()
	await _hud_frame(drawn)
	var wallet = pieces.filter(func(piece): return piece.paint.get_method() == "_wallet")[0]
	check("_wallet" in drawn and wallet.is_visible_in_tree() and wallet.values[0].ends_with("+%d" % m.coins), "A coin earned behind a page shows on the first frame back")
	check(app.ui.targets.is_empty(), "No Pause button stays behind in play")
	m.coins -= 1
	await _hud_frame(drawn)
	for piece in pieces:
		piece.draw.disconnect(note.bind(piece))

func _check_browse() -> void:
	var j = app.journal
	var history_size: int = j.data.history.size()
	app.action("classroom")
	for year in [3, 4]:
		app.action("year" + str(year))
		await process_frame
		await process_frame
		app.ui.click(app.ui.targets.browse_shield.get_center() + app.ui.margin)
		check(app.state == "topics" and j.power == "shield", "Go straight to Reading & spelling")
		var topic := "Finding clues" if year == 3 else "Following evidence"
		var index: int = j.topics.find(topic)
		check(index >= 0 and app.ui.TOPIC_LABELS[topic].begins_with("Reading"), "Reading is labelled in both years")
		app.action("topic" + str(index))
		check(app.state == "question" and j.question.topic == topic, "Open a reading puzzle without first playing spelling")
		app.action("topics")
		key(KEY_ESCAPE)
		check(app.state == "question", "Back from Topics keeps the puzzle")
		app.action("topics")
		app.action("topic-1")
		app.action("subjects")
		app.action("browse_jump")
		key(KEY_ESCAPE)
		check(app.state == "classroom", "Back from browsing returns to the classroom")
	app.back()
	check(app.state == "lobby" and j.data.history.size() == history_size, "Browsing does not log answers or change the exit")

func _check_weapon_motion():
	var hero = app.party._rigs[0]
	var player = app.sim.player
	const Motion = preload("res://actors/tool_motion.gd")
	var sword_mesh = hero.held_tool.mesh
	for kind in ["sword", "pickaxe"]:
		player.begin_swing(kind, 0.32, Vector2.UP)
		var tip: Vector3 = Motion.SWORD_TIP if kind == "sword" else Motion.PICK_TIP
		var points: Array[Vector3] = []
		for phase in [0.20, 0.35, 0.56]:
			player.advance_timers((phase - player.swing_progress()) * 0.32)
			hero.pose(0.05, 0.0, app.sim, app.camera, false)
			points.append(hero.to_local(hero.held_tool.to_global(tip)))
		if kind == "sword":
			check(points[0].x > 1.0 and points[1].z < -2.0 and points[2].x < -1.0, "Sword cuts right to left through the space in front of the player")
		else:
			check(hero.held_tool.mesh != sword_mesh, "Mining swaps the actual mesh in the hand")
			check(points[0].y > 2.5 and points[2].y < 0.8 and points[2].z < -1.5, "Pickaxe goes overhead and strikes low in front")
		check(hero._tool_trail.visible, "A moving %s leaves a short trail" % kind)
		player.advance_timers(player.swing)
		hero.pose(0.1, 0.0, app.sim, app.camera, false)
		check(not hero._tool_trail.visible and hero.held_tool.mesh == sword_mesh, "Guard returns cleanly after %s" % kind)
	player.begin_swing("bow", 0.34, Vector2.UP)
	player.advance_timers(0.08)
	hero.pose(0.05, 0.0, app.sim, app.camera, false)
	var grip: Vector3 = hero.to_local(hero.held_tool.global_position)
	var top: Vector3 = hero.to_local(hero.held_tool.to_global(Vector3(0, 0.79, 0.31)))
	check(hero.held_tool.mesh != sword_mesh and grip.z < -0.6 and grip.y > 0.8 and top.y > grip.y + 0.5, "The bow is held upright in front to shoot")
	check(not hero._tool_trail.visible, "A bow shot leaves no blade trail")
	player.advance_timers(player.swing)
	hero.pose(0.1, 0.0, app.sim, app.camera, false)

	# One click during recovery queues exactly one more strike, even at 30 fps.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = app.camera.unproject_position(player.pos + Vector3(5, 0.5, 0))
	click.pressed = true
	app._input(click)
	app.advance(1.0 / 30.0)
	check(absf(angle_difference(player.swing_heading, PI / 2.0)) < 0.05, "Click aims east without a preceding mouse motion")
	for i in 6:
		app.advance(1.0 / 30.0)
	key(KEY_F)
	key(KEY_F, false)
	app.advance(1.0 / 30.0)
	app.iso_mouse_pos = app.camera.unproject_position(player.pos + Vector3(-5, 0.5, 0))
	for i in 3:
		app.advance(1.0 / 30.0)
	check(absf(angle_difference(player.swing_heading, PI / 2.0)) < 0.05, "Moving the cursor cannot retarget a queued strike")
	check(player.swing > 0.25 and not app.fire, "Late F queues one strike through recovery")
	for i in 11:
		app.advance(1.0 / 30.0)
	check(player.swing <= 0.0, "Queued attacks do not repeat")
	player.begin_swing("sword", 0.32, Vector2.UP)
	player.advance_timers(0.26)
	app._input(click)
	app.advance(1.0 / 60.0)
	player.reset_to(player.pos)
	app.advance(1.0 / 60.0)
	check(player.swing == 0.0 and not app._queued_strike.is_finite(), "A queued attack is cancelled on respawn")
	# The simulation has already removed these obstacles. Debris and the
	# visible wall wait for the pick, unless we dash into the opening.
	player.begin_swing("pickaxe", 0.32, Vector2.UP)
	app.sim.recent_smashes.append(player.pos + Vector3.FORWARD * 2.0)
	app._show_breaks()
	check(not app.sim.recent_smashes.is_empty(), "A distant block waits for the pickaxe downswing")
	player.advance_timers(0.16)
	app._show_breaks()
	check(app.sim.recent_smashes.is_empty(), "Debris appears as the pickaxe lands")
	player.begin_swing("pickaxe", 0.32, Vector2.UP)
	app.sim.recent_smashes.append(player.pos + Vector3.FORWARD)
	player.dash = 0.2
	app._show_breaks()
	check(app.sim.recent_smashes.is_empty(), "Dashing into a break clears the view immediately")
	player.reset_to(player.pos)

func _check_crafting() -> void:
	var m = app.sim
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	m.teleport(-4.3, -33)
	app.align_camera()
	m.player.begin_swing("sword", 0.32, Vector2.RIGHT)
	m.player.advance_timers(0.26)
	click.pressed = true
	click.position = app.camera.unproject_position(m.player.pos + Vector3(5, 0.5, 0))
	app._input(click)
	click.pressed = false
	app._input(click)
	app.advance(1.0 / 60.0)
	app.iso_mouse_pos = app.camera.unproject_position(app.track.ground(-7.2, -33) + Vector3.UP)
	for frame in 5:
		app.advance(1.0 / 60.0)
	check(app.harvest_target.get("kind") == "tree" and m.workshop.damage.is_empty() and m.player.swing > 0.0, "Hovering over a tree cannot redirect an earlier queued swing")
	m.player.advance_timers(m.player.swing)
	m.teleport(-0.2, -33)
	app.align_camera()
	click.pressed = true
	click.position = app.camera.unproject_position(app.track.ground(-7.2, -33) + Vector3.UP)
	app._input(click)
	key(KEY_W)
	key(KEY_A)
	app.advance(1.0 / 60.0)
	check(app.harvest_target.is_empty(), "Start holding before the tree is in reach")
	for frame in 14:
		app.advance(1.0 / 60.0)
	key(KEY_W, false)
	key(KEY_A, false)
	for frame in 24:
		app.advance(1.0 / 30.0)
	click.pressed = false
	app._input(click)
	check(m.workshop.materials.wood == 2 and app.harvest_target.is_empty(), "Walking into reach while holding click fells the tree and clears its target")
	m.teleport(4.0, -33)
	app.align_camera()
	app.iso_mouse_pos = app.camera.unproject_position(app.track.ground(7.2, -33) + Vector3.UP)
	key(KEY_F)
	for frame in 24:
		app.advance(1.0 / 30.0)
	key(KEY_F, false)
	check(m.workshop.materials.stone == 2, "Hold F to mine the starter rock")
	var stamp: float = m.elapsed
	key(KEY_C)
	app._process(0.1)
	check(app.state == "craft" and m.elapsed == stamp, "Reading recipes pauses the match")
	app.action("craft_sword")
	check(m.player.sword_tier == 1 and app.deal == "craft_sword", "Selecting a recipe uses no materials")
	key(KEY_ENTER)
	key(KEY_C)
	check(app.state == "play" and m.player.sword_tier == 2 and m.workshop.xp == 4, "Equip a crafted sword and return with C")

func _check_workshop_inputs() -> void:
	var m = app.sim
	var bag = m.workshop
	m.teleport(0.0, -213.0)
	check(not bag.can_craft(m) and bag.rest_hint(m.player.pos.z).contains("1 m back"), "A missed checkpoint is only one metre back")
	m.teleport(0.0, -212.0)
	check(bag.can_craft(m), "Following the backward hint reaches crafting range")
	m.teleport(0.0, -286.5)
	check(not bag.can_craft(m) and bag.rest_hint(m.player.pos.z).contains("2 m ahead"), "Round up to reach the next checkpoint")
	m.teleport(0.0, -288.5)
	check(bag.can_craft(m), "Following the forward hint reaches crafting range")
	# Enough for two upgrades. Only a fresh click should buy the second.
	bag.materials.wood = 4
	bag.materials.stone = 4
	var start_xp: int = bag.xp
	key(KEY_C)
	await _double_click("craft_armor")
	check(m.player.armor_tier == 0 and bag.materials.wood == 4, "Double-clicking a recipe only selects it")
	var click := await _double_click("confirm_deal")
	check(m.player.armor_tier == 1 and bag.materials.wood == 2 and bag.materials.stone == 2 and bag.xp == start_xp + 2, "Double-clicking buys just one armor upgrade")
	check(app.encounter_banner.contains("Iron Armor") and app.encounter_banner.contains("+2 Craft XP"), "Double-clicking keeps the reward visible")
	app.action("craft_armor")
	click.double_click = false
	click.pressed = true
	app._input(click)
	click.pressed = false
	app._input(click)
	check(m.player.armor_tier == 2 and bag.materials.wood == 0 and bag.materials.stone == 0, "A new click can buy the next tier")
	key(KEY_C)

func _adventure_controls() -> void:
	var player = app.sim.player
	var initial_camera: bool = app.prefs.first
	var initial_height: float = app.camera.position.y
	var start: Vector3 = player.pos
	var guide = app.Guide
	var village: Dictionary = guide.objective(app.sim)
	check(village.name == app.track.zones[1].name and guide.screen_angle(app.camera, start, village.target) > 0.3, "The village road points up and right in isometric view")
	check(guide.detour(app.sim).name == "Village Scout", "First stop leads to the scout")
	var preview := Match.new(app.track)
	preview.player.pos.z = -1545
	check(guide.objective(preview).name == "Deep Warden", "Warden objective stays visible in the last stretch")
	preview.player.pos.z = -1660
	preview.defeated_bosses.warden = true
	check(guide.objective(preview).name == "Ender Dragon", "Dragon objective follows the Warden")
	key(KEY_Q)
	for frame in 15:
		app.advance(1.0 / 30.0)
	check(app.started and player.pos.z < start.z - 3.0 and absf(player.pos.x) < 0.2, "Holding Q follows the village road")
	key(KEY_D)
	for frame in 8:
		app.advance(1.0 / 30.0)
	check(player.pos.x > 1.0, "Manual steering overrides road following")
	key(KEY_D, false)
	key(KEY_Q, false)
	check(not app.keys.has(KEY_Q), "Releasing Q cancels road following")
	key(KEY_P)
	key(KEY_V)
	check(app.state == "pause" and app.iso_zoom and app.camera.position.y < initial_height and app.prefs.first == initial_camera, "Paused V zooms the Adventure camera without changing other modes")
	app.action("view")
	check(not app.iso_zoom and app.prefs.first == initial_camera, "Pause menu restores the wide camera")
	app.back()

func _check_trader() -> void:
	for npc in app.track.npcs:
		if int(npc.camp) == 0 and npc.kind == "trader":
			app.sim.teleport(npc.pos.x, npc.pos.z)
			break
	app._process(0.05)
	check(app.state == "stall" and app.sim.active_stall.get("kind") == "trader", "Walking up to the Arrow Trader opens the stall")
	app._process(0.8)
	app.sim.run_gold = 50
	app.sim.boosts.shield = 0.0
	app.sim.player.arrows = Match.QUIVER - 1
	await _double_click("buy_tr_arrows")
	check(app.sim.run_gold == 50, "Selecting arrows spends nothing")
	await _double_click("confirm_deal")
	check(app.sim.run_gold == 38 and app.sim.player.arrows == Match.QUIVER and app.encounter_banner.contains("1 arrow!"), "The trader charges once for the last arrow")
	check(not app.ui.targets.has("buy_tr_arrows") and not app.ui.targets.has("quiz_tr_arrows"), "A full quiver hides both refill offers")
	await _double_click("buy_tr_shield")
	await _double_click("confirm_deal")
	check(app.sim.run_gold == 20 and app.sim.boosts.shield == 35.0 and not app.ui.targets.has("buy_tr_shield"), "A fully charged shield removes the buy button")
	app.action("close_stall")

## R and right-click both shoot, holding keeps shooting, and letting go stops.
func _check_bow() -> void:
	var player = app.sim.player
	var shot := func(seconds: float) -> int:
		var before: int = player.arrows
		for frame in roundi(seconds * 30.0):
			app.advance(1.0 / 30.0)
		return before - player.arrows
	# Step away from the village stalls.
	app.sim.teleport(0.0, -14.0)
	shot.call(1.0)
	check(app.state == "play", "Nothing interrupts archery practice")
	app.calm = 0.0 # _process counts down the guard against stray clicks.
	player.arrows = 20
	key(KEY_R)
	app.advance(1.0 / 30.0)
	check(player.arrows == 19 and app.sim.shots.size() == 1 and player.held_kind() == "bow", "Pressing R in Adventure shoots an arrow")
	key(KEY_R, false)
	check(shot.call(1.5) <= 1, "Letting go of R stops shooting")
	key(KEY_R)
	check(shot.call(2.0) >= 3, "Holding R keeps shooting")
	key(KEY_R, false)
	shot.call(1.0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.position = Vector2(900.0, 300.0)
	click.pressed = true
	app._input(click)
	check(shot.call(0.1) == 1, "Right-click shoots towards the pointer")
	key(KEY_P)
	app.back()
	check(shot.call(1.5) == 0, "Pausing puts the bow down")
	# Villages top up the quiver, so run out on the open road.
	app.sim.teleport(0.0, -330.0)
	player.arrows = 0
	key(KEY_R)
	app.advance(1.0 / 30.0)
	check(not app.bow_held and player.arrows == 0 and player.swing <= 0.0, "An empty quiver rests the bow")
	key(KEY_R, false)

func _check_boss_framing() -> void:
	# Leave vertical room for the objective panel above and controls below.
	for gate in [1600, 1800]:
		app.sim.teleport(0.0, -gate + 20.0)
		for close in [false, true]:
			app.iso_zoom = close
			app.align_camera()
			var center: Vector2 = app.camera.get_viewport().get_visible_rect().get_center()
			var face: Vector2 = app.camera.unproject_position(Vector3(0, 8, -gate + 1))
			var feet: Vector2 = app.camera.unproject_position(app.sim.player.pos)
			check(face.y > center.y - 245 and feet.y < center.y + 305 and face.y < feet.y,
					"Boss and player clear the controls at gate %d, zoom %s" % [gate, close])

func _visit_village() -> void:
	key(KEY_M)
	await process_frame
	await process_frame
	check(app.state == "map" and app.ui.targets.has("pin_0") and app.ui.targets.has("pin_2"), "Adventure map offers both side trips")
	if not app.ui.targets.has("pin_0"):
		app.back()
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = app.ui.targets["pin_0"].get_center() + app.ui.margin
	click.pressed = true
	app._input(click)
	check(app.state == "play" and app.marked_place == 0, "Clicking Willow Woods pins its star and resumes")
	var pin: Dictionary = app.Guide.objective(app.sim, app.marked_place)
	check(pin.name == "Willow Woods" and pin.target == app.track.places[0].pos, "The main arrow follows the chosen map pin")
	key(KEY_Q)
	for frame in 200:
		app.advance(1.0 / 30.0)
		if app.marked_place < 0 or app.state != "play":
			break
	check(app.sim.found_places.has(0) and app.sim.player.pos.x < -55.0, "Hold Q walks west to the marked star")
	check(app.marked_place == -1 and not app.keys.has(KEY_Q), "Arriving stops the walk and clears the pin")
	key(KEY_Q, false)
	key(KEY_M)
	app.action("pin_2")
	key(KEY_M)
	await process_frame
	await process_frame
	check(app.ui.targets.has("pin_-1"), "A pinned destination can be cleared")
	app.action("pin_-1")
	check(app.state == "play" and app.marked_place == -1, "Clearing a destination resumes play")

## The giant catches up: the camera turns to face the player and comes back.
func _giant_moment() -> void:
	app.sim.unlocked_gates[4] = true
	app.sim.teleport(0.0, -240.0)
	app.align_camera()
	app.follow(0.25)
	check(app.camera.position.z > app.sim.player.pos.z,"The race camera starts behind the player")
	app.sim.player.velocity = Vector2(0.0, -15.0)
	app.sim.race._start_moment(app.sim)
	var hearts: int = app.sim.player.hp
	for frame in 40:
		app._process(0.05)
	var giant = app.sim.giant_zombie()
	check(app.sim.giant_turn() == 1.0 and app.camera.position.z < app.sim.player.pos.z and giant.pos.z > app.sim.player.pos.z,"The camera faces the player with the giant behind")
	var toward: Vector3 = (giant.pos - app.camera.position).normalized()
	check(toward.dot(-app.camera.global_basis.z) > 0.7,"The giant is in the middle of the picture")
	var crawler = app.party._rigs[8]
	check(crawler.torso.rotation.x < -1.0 and crawler.scale.y > 6.0,"The giant leans down on its hands to fill the picture")
	for i in 4:
		var racer = app.party._rigs[i]
		check(not racer.visible or (racer.torso.position.y > 0.6 and racer.torso.rotation.x > -0.9),"%s keeps running on two feet" % app.sim.runners[i].name)
	check(app.party._rigs[0].visible,"The player is in the picture")
	var facing: float = app.yaw
	var nudge := InputEventMouseMotion.new()
	nudge.screen_relative = Vector2(60.0, 0.0)
	app.mouse_settle = 0.0
	app._input(nudge)
	check(is_equal_approx(app.yaw, facing),"Mouse movement does not turn the runner during a giant moment")
	for frame in 90:
		app._process(0.05)
	check(app.sim.giant_turn() == 0.0 and app.camera.position.z > app.sim.player.pos.z and app.sim.player.hp >= hearts - 1,"The camera swings back behind the player")

func _check_inset(view: SubViewport, per_second: int) -> void:
	check(app.party.extra_camera == (app.map_camera if app.map_camera else app.rear_camera),
			"Pickup visibility includes the extra camera in " + app.mode)
	var original_state: String = app.state
	app.change("pause")
	check(view.render_target_update_mode == SubViewport.UPDATE_DISABLED and not app._update_inset(1.0),
			"A paused view stays frozen in " + app.mode)
	app.change(original_state)
	for rate in [60, 120]:
		var updates := 0
		for i in rate:
			# Model the automatic reset after a single render without needing a GPU.
			view.render_target_update_mode = SubViewport.UPDATE_DISABLED
			app._update_inset(1.0 / rate)
			if view.render_target_update_mode == SubViewport.UPDATE_ONCE:
				updates += 1
		check(updates == per_second, "%s auxiliary camera requested %d redraws at %d Hz" % [app.mode, updates, rate])
	app.follow(0.25)
	check(view.render_target_update_mode == SubViewport.UPDATE_ONCE, "Warp snaps both cameras in " + app.mode)
