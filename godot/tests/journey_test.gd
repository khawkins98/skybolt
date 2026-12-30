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
	check(app.ui.selected=="play_run","One Down from Capture the Flag reaches Zombie Run")
	key(KEY_DOWN)
	check(app.ui.selected=="store","Second Down reaches Outfit Store")
	key(KEY_UP)
	check(app.ui.selected=="play_run","Up returns to Zombie Run")
	key(KEY_UP)
	check(app.ui.selected=="play_flag","Up returns to Capture the Flag")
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
	check(app.sim.player.pos.z < app.track.respawn_z - 15.0,"Physical W advances the player")
	check(app.map_view != null and app.map_camera != null,"Overview 3D camera active in CTF")
	key(KEY_F)
	app._process(0.02)
	check(app.sim.bolts.size() >= 1,"F fires a Bolt Blaster shot in CTF")
	key(KEY_C)
	app._process(0.02)
	check(app.sim.player.crouch,"Holding C crouches in CTF")
	key(KEY_C, false)
	for fx_ctf in ["bolt", "shock", "cloak"]:
		check(app.audio.effects.has(fx_ctf) and app.audio.effects[fx_ctf] != null,"CTF audio FX loaded: " + fx_ctf)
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
	var pad_clear := true
	for p_entry in app.track.pads_near(0.0):
		if p_entry.kind == "classroom" and Vector2(float(p_entry.x), float(p_entry.z)).length() < 9.0:
			pad_clear = false
	check(pad_clear, "J-02: Start Classroom pad shifted clear of Zombie Run respawn (0, 0)")
	app.event("splash", "Jetpack rescue!", app.sim.player)
	check(app.pad_grace > 1.0, "J-02: Jetpack rescue sets pad_grace cooldown")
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
	# Locker identity & skin selection persist and propagate to the player rig.
	app.action("locker")
	app.action("edit_name")
	app.name_input = "Bolt"
	app.action("save_name")
	app.action("skin2")
	check(app.prefs.player_name == "Bolt" and app.prefs.skin == 2,"Locker saves custom name and skin")
	var identity_reload := Journal.new()
	check(identity_reload.data.player_name == "Bolt" and identity_reload.data.skin == 2,"Name and skin reload from disk")
	# Restore exact default name for consistency.
	app.action("edit_name")
	app.name_input = "Lucian"
	app.action("save_name")
	app.back()
	# Outfit Store: live 3D try-on preview, Reset, individual purchase, and Full Set bundle purchase.
	var pre_store_tokens: int = app.prefs.tokens
	app.prefs.coins = maxi(app.prefs.coins, 120)
	app.action("store")
	check(app.state == "store","Store button opens Outfit Store")
	check(app.store_preview != null and app.store_preview.rig != null,"Store creates live 3D preview rig")
	var coins_before_trade: int = app.prefs.coins
	app.action("trade_token")
	check(app.prefs.coins == coins_before_trade - 100 and app.prefs.tokens == pre_store_tokens + 1,"Trading 100 coins grants +1 token")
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
	check(app.prefs.unlocked.hats.has(1) and app.prefs.squad_gear[0].hat == 1 and app.prefs.tokens == tokens_start - 1,"Buy & Equip deducts 1 token, unlocks and equips Royal Crown on Lucian")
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
	app.sim.teleport(0, -2992.0)
	app._process(0.05)
	check(app.state == "encounter" and app.sim.active_encounter.get("boss", "") == "warden","Deep Warden triggers encounter UI")
	app.action("enc_speed")
	var w_slot: int = j.task.order.find(int(j.question.correct))
	var w_wrong: int = (w_slot + 1) % 3
	app.action("answer" + str(w_wrong))
	check(app.sim.jailed_names().size() == 1 and j.task.show == "Hint" and app.danger_flash > 0.0,"Boss wrong answer jails teammate, flashes red and shows hint")
	app.action("answer" + str(w_slot))
	check(app.state == "encounter" and int(app.sim.active_encounter.hp) == 2 and app.sim.jailed_names().is_empty(),"First hit damages Warden and frees jailed teammate")
	for hit_num in 2:
		app.action("enc_shield")
		var c_slot: int = j.task.order.find(int(j.question.correct))
		app.action("answer" + str(c_slot))
		if j.is_tiles():
			app.action("check_word")
	check(app.state == "play" and app.sim.defeated_bosses.has("warden"),"Defeating Warden resumes play toward Dragon")
	check(app.prefs.coins >= pre_boss_coins + 40,"Boss defeat banks puzzle and Warden bonus coins")
	check(app.sim.player.pos.z > -3560.0 and app.announcement.contains("Deep Warden defeated"),"The Warden win is announced on the way to the Dragon")
	app._process(0.05)
	app.event("pad", "Pip found a Sky Key! +5 coins!", app.sim.runners[1])
	check(app.announcement.contains("Deep Warden defeated"),"Routine news waits until the Warden win has been read")
	for frame in 40:
		app._process(0.05)
	app.event("pad", "Pip found a Sky Key! +5 coins!", app.sim.runners[1])
	check(app.state != "play" or app.announcement.contains("Sky Key"),"Routine news returns afterwards")
	app.sim.teleport(0, -3590.0)
	app._process(0.05)
	check(app.state == "encounter" and app.encounter_banner.contains("Deep Warden is beaten"),"The Dragon screen confirms the Warden win")
	var race_records: Dictionary = app.prefs.records.duplicate()
	app.finish()
	check(app.prefs.records == race_records and not app.record,"Boss Battle never sets a race record")
	# Zombie Run barrier gate pauses play into encounter and unlocks after 1 puzzle.
	app.action("home")
	app.action("run")
	await app.launch()
	app.started = true
	app.sim.teleport(0, -798.0)
	app._process(0.05)
	check(app.state == "encounter" and app.sim.active_encounter.get("gate", -1) == 4,"Gate 4 barrier opens encounter")
	app.action("enc_jump")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	check(app.state == "play" and app.sim.unlocked_gates.has(4),"Solving barrier unlocks Gate 4 and resumes play")
	# Regular Classroom solve frees a jailed teammate for +5 bonus coins and upgrades armor.
	app.sim.runners[1].knocked_out = true
	app.sim.runners[3].knocked_out = true
	var pre_free_coins: int = app.prefs.coins
	var pre_armor_tier: int = app.sim.player.armor_tier
	key(KEY_E)
	app.action("speed")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	check(app.state == "success" and app.freed_mate_name == "Pip, Jet" and app.sim.jailed_names().is_empty() and app.prefs.coins == pre_free_coins + 10,"Classroom puzzle frees every jailed teammate it names for +5 bonus coins")
	check(app.sim.player.armor_tier == pre_armor_tier + 1 and app.forged_armor_name != "","Classroom puzzle upgrades armor tier")
	key(KEY_ESCAPE)
	check(app.state == "play" and app.sim.jailed_names().is_empty(),"Closing Classroom returns freed teammate to road")
	# Spend coins inside Classroom to forge all the way to Netherite Armor.
	app.prefs.coins = maxi(app.prefs.coins, 120)
	key(KEY_E)
	while app.sim.player.armor_tier < 4:
		app.action("forge_armor")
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
	# Sky Jail Key pickup opens rescue encounter and frees jailed teammate for +5 coins.
	var key_item: Dictionary
	for entry in app.sim.items:
		if entry.kind == "key" and not entry.taken:
			key_item = entry
			break
	app.sim.runners[2].knocked_out = true
	var pre_rescue_coins: int = app.prefs.coins
	app.sim.teleport(key_item.pos.x, key_item.pos.z)
	app._process(0.05)
	check(app.state == "encounter" and app.sim.active_encounter.get("kind", "") == "rescue","Sky Jail Key opens rescue encounter")
	app.action("enc_jump")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	if j.is_tiles():
		app.action("check_word")
	check(app.state == "play" and app.sim.jailed_names().is_empty() and app.prefs.coins == pre_rescue_coins + 10,"Sky Jail Key rescue frees squad and awards puzzle + bonus coins")
	# Zombie catching player costs 1 heart first, flashes red, and opens Sky Jailbreak on the last heart.
	app.danger_flash = 0.0
	app.sim.player.safe = 0.0
	app.sim.player.armor_plates = 0
	app.sim.player.hp = 3
	app.sim.boosts.shield = 0.0
	app.sim.runners[4].reset_to(app.sim.player.pos + Vector3(0.4, 0, 0.4))
	app._process(0.05)
	check(app.state == "play" and app.sim.player.hp == 2 and app.danger_flash > 0.0,"First unarmored zombie hit removes 1 heart with red flash")
	app.danger_flash = 0.0
	app.sim.player.safe = 0.0
	app.sim.player.hp = 1
	app.sim.runners[4].reset_to(app.sim.player.pos + Vector3(0.4, 0, 0.4))
	app._process(0.05)
	check(app.state == "encounter" and app.sim.player.hp == 0 and app.sim.active_encounter.get("kind", "") == "jailbreak" and app.danger_flash > 0.0,"Zombie catch on last heart opens Sky Jailbreak encounter with red flash")
	app.action("enc_jump")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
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
	check(app.party._rigs[0].hat_node != null and app.party._rigs[0].hat_node.visible,"Lucian wears equipped Royal Crown in 3D")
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
	check("Dash & blast" in run_labels and not ("Bolt Blaster" in run_labels) and not ("Sneak / Hide" in run_labels),"Zombie Run controls list Dash & blast without CTF-only actions")
	check(run_goal.contains("Sky Jail") and not run_goal.contains("bounce and a head start"),"Zombie Run goal copy describes Sky Jail")
	app.action("home")
	# Window close and Cmd+Q / Ctrl+Q ask before quitting instead of closing immediately.
	check(not app.get_tree().auto_accept_quit,"Auto-accept quit disabled so close requests prompt first")
	app._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(app.state == "confirm_quit","Window close request opens Quit Skybolt confirmation")
	check(app.ui.selected == "close","J-14: Quit Skybolt defaults keyboard focus to Keep playing")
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
	check(app.ui.targets.has("play_flag") and app.ui.targets.has("play_run") and app.ui.targets.has("play_adventure") and app.ui.targets.has("store") and not app.ui.targets.has("play"),"Lobby shows four large 2x2 action cards without separate Play button")
	check(app.ui.targets["play_flag"].size.y >= 90.0 and app.ui.targets["play_run"].size.y >= 90.0 and app.ui.targets["play_adventure"].size.y >= 90.0 and app.ui.targets["store"].size.y >= 90.0,"All four lobby cards are large buttons")
	# Adventure Mode end-to-end flow: camp NPCs, chests, Blacksmith stall + free puzzle, oil drop, rally & SFX.
	for adv_fx in ["oil_splash", "chest_open", "anvil_buy", "slow_grab", "villager"]:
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
	# J-01: Classroom forge_armor in Adventure Mode uses Run Gold and reports shortfalls.
	app.sim.run_gold = 5
	app.prefs.coins = 50
	app.classroom()
	app.action("forge_armor")
	check(app.sim.player.armor_tier == 0 and app.encounter_banner != "","J-01: Adventure Classroom forge checks Run Gold and reports shortfall")
	app.sim.run_gold = 15
	app.back()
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
	app.action("buy_bs_armor")
	check(app.sim.player.armor_tier == 1,"Blacksmith Run Gold armor purchase works from stall UI")
	app.action("quiz_bs_sword")
	app.action("answer" + str(j.task.order.find(int(j.question.correct))))
	if j.is_tiles():
		app.action("check_word")
	check(app.state == "stall" and app.sim.player.sword_tier == 2,"Free Forge Classroom puzzle upgrades sword and returns to stall")
	app.action("close_stall")
	check(app.state == "play","Closing stall returns cleanly to village camp")
	var pre_oil: int = app.sim.player.oil_charges
	key(KEY_R)
	check(app.sim.player.oil_charges == pre_oil - 1 and app.sim.oil_slicks.size() >= 1,"Pressing R in Adventure drops Slippery Oil")
	app.sim.teleport(0.0, -350.0)
	app.sim.last_adv_checkpoint_z = -250.0
	app.sim.player.hp = 1
	app.sim.player.armor_plates = 0
	app.sim.player.safe = 0.0
	app.sim.boosts.shield = 0.0
	app.danger_flash = 0.0
	app.event("jailed", "Pip caught", app.sim.runners[1])
	check(app.danger_flash == 0.0,"A caught teammate does not flash the hurt warning")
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
	if j.is_tiles():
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
	app.sim.oil_slicks.append({"x": app.sim.player.pos.x, "y": app.sim.player.pos.y, "z": app.sim.player.pos.z, "r": 4.0, "life": 8.0, "max_life": 8.0})
	check(app.audio.surface_at(app.sim, app.sim.player) == "oil", "Adventure oil slick classifies as oil surface")
	app.sim.oil_slicks.clear()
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
	app.action("home")
	app.action("play_run")
	await process_frame
	await process_frame
	await process_frame
	check(app.arena.style_id() == "dungeons","Zombie Run shares dungeons world style with chase camera")
	app.action("home")
	for check_mode in ["flag", "run", "adventure"]:
		app.action(check_mode)
		app.action("controls")
		await process_frame
		await process_frame
		check(app.state == "controls","Controls panel renders in " + check_mode)
		app.back()
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(Journal.save_path)
	print("Skybolt integration: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)
