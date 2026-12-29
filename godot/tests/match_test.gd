extends SceneTree

## skybolt-godot --headless --path godot --script tests/match_test.gd
## Add -- --full to play both large courses all the way through at 60 Hz.
const Track = preload("res://track.gd")
const Match = preload("res://match.gd")
const Runner = preload("res://runner.gd")
const STEP := 1.0 / 60.0
const IDLE := Vector2.ZERO
const NORTH := Vector2.UP

var errors := 0
var checks := 0
var events: Array[String] = []

func _init() -> void:
	for mode in ["flag","run"]:
		for layout in [0,1,7,1248,8127,9999]:
			var track := Track.new(mode,layout)
			_geometry(track)
			if mode=="run":
				_maze_entry(track)
		_explore(mode)
	_flags()
	_race()
	_encounters_and_revives()
	_physics()
	_support()
	if "--full" in OS.get_cmdline_user_args():
		_game("flag",true,true,1248)
		_game("flag",false,false,8127)
		_game("run",true,true,9999)
	print("Skybolt simulation: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors < 25:
			push_error(message)

func _on_cue(key: String, _msg: String, _actor: Runner) -> void:
	events.append(key)

func _geometry(t: Track) -> void:
	var flag := t.mode == "flag"
	check(t.zones.size()==(8 if flag else 18),"Unexpected district count")
	var duplicate := Track.new(t.mode,t.variant)
	check(duplicate.surfaces == t.surfaces and duplicate.blocks == t.blocks,"Layout seed changed geometry")
	var next := Track.new(t.mode,t.variant+1)
	check(next.surfaces != t.surfaces and next.blocks != t.blocks,"Successive routes are identical")
	var kinds := {}
	var names := {}
	for zone in t.zones:
		kinds[zone.kind] = true
		names[zone.name] = true
		check(t.zone_at(zone.z)==zone.name,"Name mismatch at district centre")
	check(names.size() == t.zones.size(),"District name reused on same route")
	for kind in ["castle","village","canyon","maze","cave"]:
		check(kinds.has(kind),"Missing district "+kind)
	for surface in t.surfaces:
		check(surface.y0 > -20 and surface.y1 > -20,"Scenery suspended over an unmodelled surface")
		var mid := t.height_at(surface.x, surface.z)
		check(is_equal_approx(mid,(surface.y0+surface.y1)/2.0),"Slope disagrees with visible surface")
		check(absf(surface.y1-surface.y0) <= surface.d*0.31,"Excessively steep slope")
	for item in t.pickups:
		var p: Vector3 = item.pos
		check(p.y > -20, "Pickup in void")
		for b in t.around(p.z):
			if absf(p.x-b.x) <= b.w*0.5 and absf(p.z-b.z) <= b.d*0.5:
				check(p.y > b.y+b.h, "Pickup inside obstacle at "+str(p))
	for item in t.items:
		var p: Vector3 = item.pos
		check(p.y > -20, "Item in void")
		for b in t.around(p.z):
			if absf(p.x-b.x) <= b.w*0.5 + 0.5 and absf(p.z-b.z) <= b.d*0.5 + 0.5:
				check(p.y > b.y+b.h or absf(p.x-b.x) > b.w*0.5, "Item inside obstacle at "+str(p))
	for pad in t.pads:
		for b in t.around(pad.z):
			check(absf(pad.x-b.x) > b.w*0.5+0.5 or absf(pad.z-b.z) > b.d*0.5+0.5, "Pad blocked")
	if not flag:
		var book_count := 0
		for pad in t.pads:
			if pad.kind == "classroom":
				book_count += 1
		check(book_count >= 19, "Mid-district Classroom Books present on run")
	for z in range(-800 if flag else -3600,801 if flag else 1):
		for x in ([-52,0,52] if flag else [-10,-5,0,5,10]):
			check(t.height_at(x,z) > -20, "Missing lane over void")
			for b in t.around(z):
				if absf(b.x-x) < b.w*0.5+0.45 and absf(b.z-z) < b.d*0.5+0.45:
					check(b.h <= 1.5, "Unjumpable object across main route")

func _maze_entry(t: Track) -> void:
	var m := Match.new(t)
	m.explore = true
	m.runners.resize(1)
	for zone in t.zones:
		if zone.kind != "maze":
			continue
		for side in [-1,1]:
			var entry := t.safe_point(zone.z)
			m.teleport(entry.x,entry.z)
			for i in 120:
				m.tick(STEP,Vector2(side,0),false,false)
				if absf(m.player.pos.x) >= 28:
					break
			check(side*m.player.pos.x >= 28,"Maze entrance blocked in %s" % zone.name)
			for i in 150:
				m.tick(STEP,Vector2(-side,0),false,false)
				if absf(m.player.pos.x)<1: break
			check(absf(m.player.pos.x)<1,"Cannot return from %s" % zone.name)

func _explore(mode: String) -> void:
	var m := Match.new(Track.new(mode,741))
	m.explore = true
	m.runners.resize(1)
	m.teleport(0,-800 if mode == "flag" else -3601)
	m.tick(STEP,IDLE,false,false)
	check(not m.player.carry and not m.done and m.checkpoint == 0,"Exploration incorrectly advances the match")
	m.teleport(700,300)
	check(m.player.pos.y > -20,"Unsafe map warp")
	for zone in m.track.zones:
		m.teleport(0,zone.z)
		var entry := m.player.pos
		m.tick(STEP,NORTH,false,false)
		check(m.player.pos.z < entry.z, "Player stuck after warp into "+zone.name)

func _flags() -> void:
	var m := Match.new(Track.new("flag"))
	m.cue.connect(_on_cue)
	events.clear()
	m.teleport(0,-799)
	m.tick(STEP,IDLE,false,false)
	check(m.carrier(1)==m.player and "grab" in events,"First flag pickup")
	m.teleport(0,-700)
	m.player.safe = 0
	var rival := m.runners[6]
	rival.reset_to(m.player.pos)
	m.tick(STEP,IDLE,false,false)
	check(m.player.carry and m.player.stun==0,"Rookie first trip protection")
	m.teleport(0,800)
	m.tick(STEP,IDLE,false,false)
	check(m.blue==1 and not m.done and "score" in events,"First score")
	m.teleport(0,-405)
	var pip := m.runners[1]
	pip.reset_to(m.player.pos+Vector3.BACK*2)
	pip.carry = true
	m.tick(STEP,IDLE,false,false)
	check(m.carrier(1)==m.player and not pip.carry,"Team relay")
	m.teleport(0,800)
	m.tick(STEP,IDLE,false,false)
	check(m.done and m.blue==2 and events.count("finish")==1,"Second score did not finish")
	m.tick(1.0,NORTH,true,true)
	check(events.count("finish")==1,"Repeated finish on frozen round")
	m = Match.new(Track.new("flag"),false)
	rival = m.runners[4]
	rival.reset_to(m.player.pos)
	rival.carry = true
	rival.cooldown = 1.0
	m.tick(STEP,IDLE,false,false)
	check(not rival.carry and m.tags==1 and rival.stun>0,"Tagging did not save flag")
	m.teleport(0,-700)
	rival.reset_to(m.player.pos)
	rival.stun=0.0
	rival.safe=0.0
	m.player.safe=0.0
	m.player.carry=true
	m.tick(STEP,IDLE,false,true)
	check(m.player.carry,"Dash should stop tag")
	m.player.dash=0.0
	rival.reset_to(m.player.pos)
	m.tick(STEP,IDLE,false,false)
	check(not m.player.carry and m.player.pos.z < -600 and m.player.stun>0,"Standard checkpoint reset")

func _race() -> void:
	var m := Match.new(Track.new("run"),false)
	m.cue.connect(_on_cue)
	events.clear()
	for gate in range(1,18):
		m.teleport(0,-gate*200-2)
		m.tick(STEP,IDLE,false,false)
		if not m.active_encounter.is_empty():
			if m.active_encounter.kind == "boss":
				for hit in range(m.active_encounter.hp):
					m.encounter_correct()
			else:
				m.encounter_correct()
			m.teleport(0,-gate*200-2)
			m.tick(STEP,IDLE,false,false)
		check(m.checkpoint==gate,"Gate missed")
	check(events.count("checkpoint")==17,"Checkpoint announcement repeated")
	m.player.pos.x = 16.0
	for i in 45:
		m.tick(STEP,IDLE,false,false)
	check("splash" in events and absf(m.player.pos.z+3400)<1,"Course edge did not restore checkpoint")
	m.player.safe=0.0
	m.runners[4].reset_to(m.player.pos)
	m.tick(STEP,IDLE,false,false)
	check(m.caught==1 and m.player.knocked_out,"Zombie catch sends player to Sky Jail")
	check(m.active_encounter.get("kind","") == "jailbreak" and "jailbreak" in events,"Sky Jailbreak encounter emitted")
	m.encounter_correct()
	m.teleport(0,-3590.0)
	m.tick(STEP,IDLE,false,false)
	check(m.active_encounter.get("boss", "") == "dragon","Ender Dragon guards the finish")
	for hit in range(4):
		m.encounter_correct()
	check(m.done and m.defeated_bosses.has("dragon"),"Defeating Ender Dragon finishes the run")

func _encounters_and_revives() -> void:
	var t := Track.new("run", 1248)
	var m := Match.new(t, true)
	var z_early := m._zombie_pace(m.runners[4])
	check(z_early < 14.0, "Rookie shamblers start slow")
	m.teleport(0, -3200.0)
	var z_late := m._zombie_pace(m.runners[4])
	check(z_late > z_early + 2.0, "Higher districts increase zombie pace")
	m.boosts.speed = 5.0
	check(is_equal_approx(m._zombie_pace(m.runners[4]), z_late), "Zombies do not speed up when player is boosted")
	m.boosts.speed = 0.0
	# Flank recycling pulls far-behind and far-ahead zombies back onto the side edges with fade-in.
	m.teleport(0, -400.0)
	m.runners[4].reset_to(t.ground(0, -340.0))
	m.runners[6].reset_to(t.ground(0, -505.0))
	m.tick(STEP, IDLE, false, false)
	check(absf(m.runners[4].pos.x) > 10.0 and m.runners[4].pos.z > m.player.pos.z and m.runners[4].spawn_fade > 0.0, "Far-behind zombie recycles to side flank with fade")
	check(absf(m.runners[6].pos.x) > 10.0 and m.runners[6].pos.z - m.player.pos.z < -50.0 and m.runners[6].spawn_fade > 0.0, "Far-ahead zombie recycles far downrange with fade")
	# Collectible items do not leak across replays and blast nearby zombies.
	var other := Match.new(t, true)
	var turbo: Dictionary
	var aegis: Dictionary
	var magnet: Dictionary
	var key_item: Dictionary
	for entry in m.items:
		if entry.kind == "turbo" and turbo.is_empty():
			turbo = entry
		elif entry.kind == "aegis" and aegis.is_empty():
			aegis = entry
		elif entry.kind == "magnet" and magnet.is_empty():
			magnet = entry
		elif entry.kind == "key" and key_item.is_empty():
			key_item = entry
	check(not key_item.is_empty(), "Sky Jail Key spawns on Zombie Run")
	m.teleport(turbo.pos.x, turbo.pos.z)
	m.runners[4].reset_to(m.player.pos + Vector3(3.0, 0, 2.0))
	m.tick(STEP, IDLE, false, false)
	check(m.player.rush > 4.0 and m.items_collected == 1 and not other.items[turbo.id].taken, "Turbo item isolated per replay")
	check(m.runners[4].flung > 0.0 and absf(m.runners[4].knock_vel.x) > 15.0, "Turbo Cell blasts nearby zombies sideways")
	m.teleport(aegis.pos.x, aegis.pos.z)
	m.runners[5].reset_to(m.player.pos + Vector3(-5.0, 0, 2.0))
	m.tick(STEP, IDLE, false, false)
	check(m.player.safe > 5.0 and m.runners[5].flung > 0.0 and absf(m.runners[5].knock_vel.x) > 15.0, "Blast Shield flings zombies sideways")
	m.runners[1].knocked_out = true
	m.teleport(magnet.pos.x, magnet.pos.z)
	m.runners[6].reset_to(m.player.pos + Vector3(4.0, 0, -2.0))
	m.tick(STEP, IDLE, false, false)
	check(m.player.magnet > 9.0 and not m.runners[1].knocked_out and m.runners[6].flung > 0.0, "Team Core enables magnet, frees jailed squad and blasts zombies")
	# Sky Jail Key awards coins + blast when free, or opens rescue encounter when squad jailed.
	var pre_key_coins := m.coins
	m.teleport(key_item.pos.x, key_item.pos.z)
	m.runners[4].reset_to(m.player.pos + Vector3(4.0, 0, 2.0))
	m.tick(STEP, IDLE, false, false)
	check(m.coins == pre_key_coins + 5 and m.runners[4].flung > 0.0 and m.active_encounter.is_empty(), "Sky Key awards coins and blasts when nobody jailed")
	var key_item2: Dictionary
	for entry in m.items:
		if entry.kind == "key" and not entry.taken:
			key_item2 = entry
			break
	m.runners[2].knocked_out = true
	m.teleport(key_item2.pos.x, key_item2.pos.z)
	m.tick(STEP, IDLE, false, false)
	check(m.active_encounter.get("kind", "") == "rescue", "Sky Key opens rescue encounter when teammate jailed")
	var rescue_res := m.encounter_correct()
	check(rescue_res.bonus_coins == 5 and m.jailed_names().is_empty(), "Sky Key rescue frees squad and awards bonus coins")
	# Dashing into a zombie blasts it sideways off the edge.
	m.player.safe = 0.0
	m.player.cooldown = 0.0
	m.runners[7].reset_to(m.player.pos + Vector3(0.8, 0, -0.8))
	m.tick(STEP, NORTH, false, true)
	check(m.runners[7].flung > 0.0 and absf(m.runners[7].knock_vel.x) > 15.0, "Dash blasts nearby zombie sideways")
	# Zombie catching a teammate sends them to Sky Jail; free_jailed_mate() frees them.
	m.teleport(0, -120.0)
	m.runners[2].reset_to(t.safe_point(-100.0))
	m.runners[2].safe = 0.0
	m.runners[4].reset_to(m.runners[2].pos + Vector3(0.4, 0, 0.4))
	m.tick(STEP, IDLE, false, false)
	check(m.runners[2].knocked_out and m.jailed_names().has(m.runners[2].name), "Zombie sends teammate to Sky Jail")
	var freed := m.free_jailed_mate()
	check(freed == m.runners[2].name and not m.runners[2].knocked_out and m.revives >= 1, "free_jailed_mate frees jailed teammate")
	# Player capture opens Sky Jailbreak; other zombies keep shambling forward instead of stalling.
	m.teleport(0, -200.0)
	m.runners[1].knocked_out = true
	m.player.safe = 0.0
	m.runners[4].reset_to(m.player.pos + Vector3(0.3, 0, 0.3))
	m.runners[5].reset_to(m.player.pos + Vector3(-2.0, 0, 4.0))
	m.tick(STEP, IDLE, false, false)
	check(m.player.knocked_out and m.active_encounter.get("kind", "") == "jailbreak", "Player catch triggers Sky Jailbreak")
	var z5_before := m.runners[5].pos.z
	m.tick(STEP * 12.0, IDLE, false, false)
	check(m.runners[5].pos.z < z5_before - 1.0, "Other zombies keep shambling past jailed player")
	m.runners[4].reset_to(m.player.pos + Vector3(3.0, 0, 2.0))
	m.encounter_correct()
	check(not m.player.knocked_out and m._standing_mates().size() == 3 and m.runners[4].flung > 0.0, "Sky Jailbreak frees everyone and blasts nearby zombies")
	# Runner separation prevents overlapping active runners.
	m.runners[1].reset_to(t.safe_point(-240.0))
	m.runners[2].reset_to(m.runners[1].pos)
	m._separate_runners()
	check(m.runners[1].flat().distance_to(m.runners[2].flat()) >= 1.14, "Runner separation keeps active runners apart")
	# Barriers lock progression until solved.
	m.teleport(0, -802.0)
	m.tick(STEP, IDLE, false, false)
	check(m.active_encounter.get("gate", -1) == 4 and m.player.pos.z >= -795.0, "Gate 4 barrier blocks passage")
	m.encounter_correct()
	check(m.unlocked_gates.has(4) and m.active_encounter.is_empty(), "Solving barrier unlocks gate 4")
	# Deep Warden (3 HP): wrong hit jails teammate, right hit frees one and damages boss.
	m.teleport(0, -2995.0)
	m.tick(STEP, IDLE, false, false)
	check(m.active_encounter.get("boss", "") == "warden" and m.active_encounter.hp == 3, "Deep Warden spawns at Gate 15")
	var ko_name := m.encounter_wrong()
	check(ko_name != "" and m._standing_mates().size() == 2, "Boss wrong choice sends one teammate to Sky Jail")
	var hit := m.encounter_correct()
	check(hit.revived_name == ko_name and m.active_encounter.hp == 2 and m._standing_mates().size() == 3, "Boss hit frees jailed teammate")
	m.encounter_correct()
	var defeat := m.encounter_correct()
	check(defeat.boss_defeated == "warden" and defeat.bonus_coins == 25 and m.defeated_bosses.has("warden"), "Deep Warden defeated after 3 hits")

func _physics() -> void:
	var t := Track.new("flag",3652)
	var m := Match.new(t)
	m.explore=true
	m.runners.resize(1)
	var other := Match.new(t)
	m.teleport(0,780)
	m.tick(STEP,IDLE,false,false)
	check(m.coins==1 and not other.stars.any(func(item):return item.taken),"Pickups leaked across replay")
	m.teleport(0,758)
	m.tick(STEP,NORTH,false,false)
	check(m.player.rush>2,"Acceleration strip missed")
	m.teleport(52,760)
	m.tick(STEP,NORTH,false,false)
	check(m.player.vy>18,"Spring pad missed")
	m.teleport(0,743)
	for i in 190:
		m.tick(STEP,NORTH,false,false)
	check(m.player.pos.z<733,"Rookie hurdle rescue failed")
	m.teleport(4,600)
	for i in 60:
		m.tick(STEP,Vector2.RIGHT,false,false)
	check(m.player.pos.x <= 6.0,"Rookie bridge edge protection")
	m.easy=false
	for i in 80:
		m.tick(STEP,Vector2.RIGHT,false,false)
	check(m.player.safe>0,"Jetpack rescue failed")

func _support() -> void:
	var m := Match.new(Track.new("flag"))
	var other := Match.new(m.track)
	m.boosts = {"jump":1.0,"speed":1.0,"shield":1.0}
	for i in 20:
		m.tick(STEP,NORTH,i==0,false)
		other.tick(STEP,NORTH,i==0,false)
	check(m.player.pos.y>other.player.pos.y+1,"Super jump not active")
	for a in m.runners:
		check(m.shield(a)==(a.side==1),"Shield applied to wrong team")
		var b := other.runners[a.id]
		var ahead := a.pos.distance_to(a.spawn)-b.pos.distance_to(b.spawn)
		check(ahead>0.1 if a.side==1 else absf(ahead)<0.001,"Running boost applied to wrong team")
	for i in 45:
		m.tick(STEP,NORTH,false,false)
	check(m.boosts.jump==0 and m.boosts.shield==0 and m.boosts.speed==0,"Timers failed to expire")

func _game(mode: String, rookie: bool, run: bool, layout: int) -> void:
	var m := Match.new(Track.new(mode,layout),rookie)
	var took_flag := 0.0
	for i in range(600*60):
		var direction := IDLE
		if run:
			direction = Vector2.DOWN if m.player.carry else NORTH
		m.tick(STEP,direction,run and i%48==0,false)
		if not m.active_encounter.is_empty():
			while not m.active_encounter.is_empty():
				m.encounter_correct()
		if took_flag == 0 and m.player.carry:
			took_flag = m.elapsed
		if m.done:
			break
	check(m.done, "Autonomous round failed to finish")
	if mode == "flag":
		if run:
			check(m.player.score >= 1 and took_flag <= 120,"Rookie unable to contribute")
		else:
			check(m.blue > 0 and m.red > 0,"Both teams should show autonomous scoring")
	else:
		check(m.checkpoint == 17,"Incomplete course")
	print("Route %d %s rookie=%s active=%s ended after %.1f s. First pickup %.1f s, Blue %d, Red %d, coins %d." % [layout,mode,rookie,run,m.elapsed,took_flag,m.blue,m.red,m.coins])
