extends SceneTree

## skybolt-godot --headless --path godot --script tests/match_test.gd
## Add -- --full to play both large courses all the way through at 60 Hz.
const AdventureMobs = preload("res://adventure_mobs.gd")
const Track = preload("res://track.gd")
const Mode = preload("res://mode.gd")
const Scenario = preload("res://scenario.gd")
const Match = preload("res://match.gd")
const FlagRound = preload("res://flag_round.gd")
const FlagCombat = preload("res://flag_combat.gd")
const FlagBots = preload("res://flag_bots.gd")
const Runner = preload("res://runner.gd")
const Sidekick = preload("res://sidekick.gd")
const Builder = preload("res://world/builder.gd")
const Terrain = preload("res://world/terrain_kit.gd")
const STEP := 1.0 / 60.0
const IDLE := Vector2.ZERO
const NORTH := Vector2.UP

var errors := 0
var checks := 0
var events: Array[String] = []

func _init() -> void:
	for mode: String in Mode.SPECS:
		_scenario(mode)
		# Turning Halls has no overworld or Free roam. halls_plan_test
		# covers its changing grid and halls_test walks it end to end.
		if mode == "halls":
			continue
		for layout in [0,1,7,1248,8127,9999]:
			var track := Track.new(mode,layout)
			_geometry(track)
			_scenery(track)
			if mode=="run":
				_maze_entry(track)
		_explore(mode)
	var nights := 0
	for layout in 40:
		nights += int(Track.new("adventure",layout).is_night(0))
	check(nights > 8 and nights < 32,"Villages should mix day and night")
	_flags()
	_ctf_combat_and_stealth()
	_race()
	_encounters_and_revives()
	_adventure()
	_duels(Track.new("adventure", 1248))
	_sidekicks(Track.new("adventure", 1248))
	_archery(Track.new("adventure", 1248))
	_squad_routes()
	_pursuit_and_cover()
	_spatial_queries()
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
	var adv := t.mode == "adventure"
	check(t.zones.size() == Mode.of(t.mode).districts, "Unexpected district count for " + t.mode)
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
	if flag:
		check(kinds.has("castle") and kinds.size() == 2,"CTF has castle bases and 1 varied middle district")
		check(t.bushes.size() >= 30,"CTF spawns glowing stealth bushes across 3 islands")
		check(t.items.size() >= 10,"CTF spawns tactical gadgets across islands and bridges")
		for bush in t.bushes:
			var bx: float = bush.x
			var bz: float = bush.z
			check(t.height_at(bx, bz) > -20,"Stealth bush over void")
			for b in t.around(bz):
				check(absf(bx - float(b.x)) > float(b.w) * 0.5 + 0.5 or absf(bz - float(b.z)) > float(b.d) * 0.5 + 0.5,"Stealth bush overlaps solid block")
	elif adv:
		check(t.camp_index(t.zones[0].z) == 0 and t.camp_index(t.zones[3].z) == 1 and t.camp_index(t.zones[6].z) == 2,"Adventure camps at zones 0, 3, 6")
		check(t.is_safe_camp(-30.0) and t.is_safe_camp(-700.0) and t.is_safe_camp(-1300.0) and not t.is_safe_camp(-300.0),"Safe camp bounds match camp zones")
		check(t.npcs.size() == 9,"Adventure spawns 9 camp NPCs")
		check(t.chests.size() >= 12,"Adventure spawns at least 12 treasure chests")
		check(t.oil_puddles.size() >= 6,"Adventure spawns environmental oil puddles")
		var cracked_count := 0
		for b in t.blocks:
			if b.kind == "cracked_wall":
				cracked_count += 1
		check(cracked_count >= 12,"Adventure spawns breakable cracked walls on treasure trails")
		for c in t.chests:
			check(c.pos.y > -20.0,"Adventure chest above void")
		for npc in t.npcs:
			check(npc.pos.y > -20.0,"Adventure NPC above void")
		for idx in range(3, 6):
			check(t.zones[idx].kind == "nether","Adventure zone %d is Nether" % idx)
		for idx in range(6, 9):
			check(t.zones[idx].kind == "end","Adventure zone %d is The End" % idx)
	elif t.mode == "run":
		for kind in ["castle","village","canyon","maze","cave"]:
			check(kinds.has(kind),"Missing district "+kind)
		for idx in range(9, 14):
			check(t.zones[idx].kind == "nether", "District %d should be Nether" % (idx + 1))
		for idx in range(14, 18):
			check(t.zones[idx].kind == "end", "District %d should be The End" % (idx + 1))
		check(t.sky_blocks.size() >= 90, "Zombie Run spawns floating side sky-blocks")
		for sb in t.sky_blocks:
			check(is_equal_approx(t.height_at(sb.x, sb.z), float(sb.y)) and float(sb.y) > -20.0, "Floating sky-block top matches height_at")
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
	if t.mode == "run":
		var book_count := 0
		for pad in t.pads:
			if pad.kind == "classroom":
				book_count += 1
		check(book_count >= 19, "Mid-district Classroom Books present on run")
		var item_kinds := {}
		for entry in t.items:
			item_kinds[entry.kind] = true
		for req in ["sword", "pickaxe", "forge"]:
			check(item_kinds.has(req), "Zombie Run spawns " + req + " pickups")
	var max_z: int = 260 if flag else (1800 if adv else 3600)
	for z in range(-max_z, 261 if flag else 1):
		for x in ([-38,0,38] if flag else [-10,-5,0,5,10]):
			check(t.height_at(x,z) > -20, "Missing lane over void")
			for b in t.around(z):
				if absf(b.x-x) < b.w*0.5+0.45 and absf(b.z-z) < b.d*0.5+0.45:
					check(b.h <= 1.5, "Unjumpable object across main route")

## Brooks, bridges, lava crossings and night villages shape the scenery. None of
## them may block the road, move the floor sharply or differ on a replayed route.
func _scenery(t: Track) -> void:
	var replay := Track.new(t.mode,t.variant)
	for zi in t.zones.size():
		var kind: String = t.zones[zi].kind
		check(t.is_night(zi) == replay.is_night(zi),"Village time of day changed on replay")
		if t.mode == "flag" or kind != "village":
			check(not t.is_night(zi),"Night outside a Dungeons-style village")
		check(t.has_brook(zi) == (t.mode == "adventure" and kind not in ["nether","end"]),"Brook in the wrong district")
		if not t.has_brook(zi):
			continue
		var road: float = t.adventure_road_x(t.brook_z(zi,0.0))
		for step in range(-8,9):
			var x := road + float(step) * 0.5
			var z: float = t.brook_z(zi,x)
			var lift: float = t.height_at(x,z) - t.base_height_at(x,z)
			if absf(x - road) < 3.0:
				check(lift > 0.0 and lift <= Track.BRIDGE_HUMP + 0.001,"Road bridge misses its brook")
		for x: float in [road - 8.0,road + 8.0]:
			var z: float = t.brook_z(zi,x)
			check(is_equal_approx(t.height_at(x,z) - t.base_height_at(x,z),-Track.BROOK_DEPTH),"Brook is not wadeable beside the road")
		for x in [-10,-5,0,5,10]:
			var middle: float = t.brook_z(zi,x)
			for i in 40:
				var z := middle - 5.0 + float(i) * 0.25
				check(absf(t.height_at(x,z) - t.height_at(x,z + 0.25)) < 0.25,"Brook bank is too steep")
	if t.mode != "adventure":
		return
	for zi in [4,5]:
		var b := Builder.new()
		b.track = t
		b.mode = t.mode
		b.zone_index = zi
		b.origin = t.zones[zi].z
		b.kind = t.zones[zi].kind
		var lines := Terrain.magma_lines(b)
		check(lines.size() > 0,"Nether district has no lava crossing")
		for z in lines:
			check(absf(z - b.origin) < 60.0,"Lava crossing outside its district")
			for x in [-10,-5,0,5,10]:
				check(is_equal_approx(t.height_at(x,z),t.base_height_at(x,z)),"Lava crossing moved the floor")
				for block in t.around(z):
					check(absf(block.x-x) >= block.w*0.5 or absf(block.z-z) >= block.d*0.5 + Terrain.MAGMA_HALF,"Block stands in a lava crossing")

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
			for i in 140:
				m.tick(STEP,Vector2(side,0),false,false)
				if absf(m.player.pos.x) >= 28:
					break
			check(side*m.player.pos.x >= 28,"Maze entrance blocked in %s" % zone.name)
			for i in 150:
				m.tick(STEP,Vector2(-side,0),false,false)
				if absf(m.player.pos.x)<1: break
			check(absf(m.player.pos.x)<1,"Cannot return from %s" % zone.name)

func _scenario(mode: String) -> void:
	var course := Track.new(mode, 1248)
	var request := Scenario.new(mode, false)
	var sim := request.start(course, true)
	check(sim.mode == mode and sim.spec.id == mode and not sim.boss_rush and not sim.explore, mode + " starts with its own rules")
	sim.coins = 7
	sim.tags = 9 # Hits have already paid. The finish must not pay them again.
	sim.player.score = 1
	var payout := request.score(sim)
	match mode:
		"halls":
			var solo := Scenario.new(mode, true)
			check(not solo.free_roam and sim.squad == 1 and sim.runners.size() == 1, "The maze is always solo")
			check(payout.tokens == 2 and payout.record_key == "", "The maze has no time record")
		"flag":
			check(payout.coins == 22 and payout.tokens == 2 and payout.record_key == "", "Flag scoring has no time record")
		"run":
			check(payout.coins == 32 and payout.tokens == 2 and payout.record_key == "1248", "Race keeps its clean-run bonus and save key")
			var rush := Scenario.new(Scenario.BOSS_BATTLE, true)
			var boss := rush.start(course, true)
			var boss_result := rush.score(boss)
			check(boss.boss_rush and not boss.explore and boss.runners.size() == sim.runners.size(), "Boss Battle overrides Free roam on the same course")
			check(boss_result.coins == 10 and boss_result.tokens == 2 and boss_result.record_key == "", "A shortcut earns no race bonus or record")
		"adventure":
			check(payout.coins == 32 and payout.tokens == 3 and payout.record_key == "adv_1248", "Adventure keeps its own payout and record")
	if not payout.record_key.is_empty():
		sim.caught = 1
		check(request.score(sim).coins == 22, "A catch removes the clean-run bonus in " + mode)

func _explore(mode: String) -> void:
	var request := Scenario.new(mode, true)
	var m := request.start(Track.new(mode,741), true)
	check(m.explore and m.runners.size() == 1, mode + " starts Free roam solo")
	m.coins = 3
	var result := request.score(m)
	check(result.coins == 3 and result.tokens == 0 and result.record_key == "", "Free roam banks earnings without round rewards in " + mode)
	m.teleport(0,-260 if mode == "flag" else (-1801 if mode == "adventure" else -3601))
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
	m.teleport(0, -m.track.flag_z + 1.0)
	m.tick(STEP,IDLE,false,false)
	check(m.carrier(1)==m.player and "grab" in events,"First flag pickup")
	m.teleport(0,-180)
	m.player.safe = 0
	var rival := m.runners[6]
	rival.reset_to(m.player.pos)
	m.tick(STEP,IDLE,false,false)
	check(not m.player.carry and rival.held_flag == -1 and m.flags[-1].state == "carried" and m.flags[-1].owner == rival and m.player.stun > 0.0 and m.player.safe > 0.0 and m.player.pos.z < -170.0,"Rookie flag carrier can be caught and rival snatches flag")
	FlagRound.return_flag_home(m, -1)
	m.player.stun = 0.0
	m.player.safe = 0.0
	# Active shield bubble bumps oncoming rival back cleanly.
	m.teleport(0, 0.0)
	m.boosts.shield = 5.0
	rival.reset_to(m.player.pos + Vector3(0.0, 0.0, -1.5))
	rival.stun = 0.0
	rival.safe = 0.0
	m.tick(STEP, IDLE, false, false)
	check(rival.flat().distance_to(m.player.flat()) >= 3.0 and rival.stun > 0.3 and rival.vy > 4.0, "Shield bubble bumps oncoming rival back")
	m.boosts.shield = 0.0
	# CTF runners separate cleanly instead of standing on top of one another.
	m.runners[1].reset_to(m.player.pos + Vector3(0.1, 0.0, 0.0))
	m._separate_runners()
	check(m.runners[1].flat().distance_to(m.player.flat()) >= 1.25, "CTF runners separate instead of overlapping")
	FlagRound.give_flag(m, -1, m.player)
	m.teleport(0, m.track.flag_z)
	m.tick(STEP,IDLE,false,false)
	check(m.blue==1 and not m.done and "score" in events,"First score")
	m.teleport(0,-135)
	var pip := m.runners[1]
	pip.reset_to(m.player.pos+Vector3.BACK*2)
	FlagRound.give_flag(m, -1, pip)
	m.tick(STEP,IDLE,false,false)
	check(m.carrier(1)==m.player and not pip.carry,"Team relay")
	var replay := Match.new(m.track)
	check(replay.carrier(1) == null and replay.flags[-1].state == "home" and replay.blue == 0,
		"A replay on the same field starts with fresh flags and score")
	var red_carrier := replay.runners[4]
	FlagRound.give_flag(replay, 1, red_carrier)
	FlagRound.give_flag(replay, -1, replay.player)
	FlagRound.drop_flag(replay, red_carrier, replay.player)
	check(replay.carrier(1) == replay.player and replay.player.held_flag == -1,
		"A runner holding the enemy flag keeps it when offered a second flag")
	check(not red_carrier.carry and replay.flags[1].owner == null and replay.flags[1].state == "dropped",
		"The second flag drops for another runner to recover")
	m.teleport(0, m.track.flag_z)
	rival.reset_to(m.player.pos)
	rival.safe = 0.0
	rival.stun = 0.0
	rival.cooldown = 1.0
	var rival_hp := rival.hp
	m.tick(STEP,IDLE,false,false)
	check(rival.hp == rival_hp, "The winning score ends play before a contact tag")
	check(m.done and m.blue==2 and events.count("finish")==1,"Second score did not finish")
	m.tick(1.0,NORTH,true,true)
	check(events.count("finish")==1,"Repeated finish on frozen round")
	m = Match.new(Track.new("flag"),false)
	rival = m.runners[4]
	rival.reset_to(m.player.pos)
	FlagRound.give_flag(m, 1, rival)
	rival.cooldown = 1.0
	m.tick(STEP,IDLE,false,false)
	check(not rival.carry and m.tags==1 and m.coins==2 and rival.stun>0 and m.player.held_flag == 1,"Tagging snatched the flag back")
	FlagRound.return_flag_home(m, 1)
	m.teleport(0,-180)
	rival.reset_to(m.player.pos)
	rival.stun=0.0
	rival.safe=0.0
	m.player.safe=0.0
	FlagRound.give_flag(m, -1, m.player)
	m.tick(STEP,IDLE,false,true)
	check(m.player.carry,"Dash should stop tag")
	m.player.dash=0.0
	rival.reset_to(m.player.pos)
	rival.stun=0.0
	rival.safe=0.0
	m.tick(STEP,IDLE,false,false)
	check(not m.player.carry and rival.held_flag == -1 and m.player.pos.z < -120 and m.player.stun>0 and m.active_encounter.is_empty(),"Standard quick tag snatches flag without Sky Jail modal")
	# 1. Empty-handed Rookie player on Red turf gets tagged by Ruby.
	var rm := Match.new(Track.new("flag", 1248), true)
	rm.cue.connect(_on_cue)
	for i in range(1, 4):
		rm.runners[i].reset_to(rm.track.ground(38.0, 250.0))
	events.clear()
	rm.teleport(0.0, -100.0)
	rm.player.safe = 0.0
	rm.player.stun = 0.0
	var ruby := rm.runners[6]
	ruby.reset_to(rm.player.pos + Vector3(0.0, 0.0, -1.5))
	ruby.stun = 0.0
	ruby.safe = 0.0
	rm.tick(STEP, IDLE, false, false)
	check(rm.player.stun > 0.4 and "hit_player" in events and rm.player.pos.z > -98.0, "Empty-handed Rookie player on Red turf gets tagged by Ruby")
	check(rm.player.safe - rm.player.stun >= 1.5, "Rookie has time to move after a tag")
	# 2. Empty-handed Rookie player gets zapped & frozen by a Red Bolt Blaster hit.
	events.clear()
	rm.teleport(0.0, -100.0)
	rm.player.safe = 0.0
	rm.player.stun = 0.0
	rm.player.zapped = 0.0
	rm.bolts.clear()
	ruby.reset_to(rm.player.pos + Vector3(0.0, 0.0, -8.0))
	ruby.stun = 0.0
	ruby.safe = 0.0
	ruby.fire_cd = 0.0
	FlagCombat.fire_bolt(rm, ruby, Vector2.DOWN)
	for step_i in 30:
		rm.tick(STEP, IDLE, false, false)
		if rm.player.stun > 0.0:
			break
	check(rm.player.stun >= 1.0 and rm.player.zapped >= 1.0 and "hit_player" in events, "Empty-handed Rookie player gets zapped and frozen by Red Bolt Blaster hit")
	rm.player.advance_timers(rm.player.stun)
	check(rm.player.stun == 0.0 and rm.player.safe >= 1.5, "Rookie can steer and fire for at least 1.5 seconds before another zap")
	rm.player.advance_timers(2.0)
	check(not rm.shield(rm.player), "Rookie hit protection expires within two seconds of the zap stun ending")
	# 3. Rookie flag carrier on Blue half gets caught and rival snatches flag without counter-tagging.
	rm.bolts.clear()
	rm.teleport(0.0, 140.0)
	rm.player.hp = Match.LIVES
	FlagRound.give_flag(rm, -1, rm.player)
	rm.player.safe = 0.0
	rm.player.stun = 0.0
	ruby.reset_to(rm.player.pos + Vector3(0.0, 0.0, -1.5))
	ruby.stun = 0.0
	ruby.safe = 0.0
	rm.tick(STEP, IDLE, false, false)
	check(not rm.player.carry and ruby.held_flag == -1 and rm.flags[-1].state == "carried" and rm.flags[-1].owner == ruby and rm.player.stun > 0.4 and ruby.stun == 0.0, "Rookie flag carrier on Blue half loses flag to rival without counter-tagging")
	# 4. Post-grab grace (safe > 0, no Classroom Shield) does not shield-bump rivals.
	FlagRound.return_flag_home(rm, -1)
	rm.boosts.shield = 0.0
	rm.teleport(0.0, 140.0)
	FlagRound.give_flag(rm, -1, rm.player)
	rm.player.safe = 0.65
	rm.player.stun = 0.0
	ruby.reset_to(rm.player.pos + Vector3(0.0, 0.0, -1.5))
	ruby.stun = 0.0
	ruby.safe = 0.0
	rm.tick(STEP, IDLE, false, false)
	check(ruby.stun == 0.0, "Post-grab grace does not shield-bump rivals")
	rm.player.safe = 0.0
	rm.player.hp = rm.player.max_hp
	FlagCombat.tackle(rm, ruby, rm.player)
	check(rm.player.safe - rm.player.stun >= 1.5, "Rookie has time to move after a dash tackle")
	# From the third hit since their last capture, a Rookie gets a longer run.
	for kind in ["tag", "zap", "tackle"]:
		for carrying in [false, true]:
			var breaks: Array[float] = []
			rm.player.resets = 0
			for hit in 4:
				if hit == 3:
					# A capture starts the count again.
					FlagRound.return_flag_home(rm, -1)
					FlagRound.give_flag(rm, -1, rm.player)
					rm.player.stun = 0.0
					rm.player.reset_to(rm.track.ground(0.0, rm.track.flag_z))
					FlagRound._check_bases(rm)
					rm.blue = 0
				FlagRound.return_flag_home(rm, -1)
				rm.player.reset_to(rm.track.ground(0.0, 60.0))
				ruby.reset_to(rm.track.ground(0.0, 58.5))
				rm.player.hp = Match.LIVES
				rm.player.safe = 0.0
				if carrying:
					FlagRound.give_flag(rm, -1, rm.player)
				match kind:
					"tag": FlagCombat._tag(rm, ruby, rm.player)
					"zap": FlagCombat.bolt_hit(rm, ruby, rm.player, Vector2.DOWN)
					"tackle": FlagCombat.tackle(rm, ruby, rm.player)
				breaks.append(rm.player.safe)
			check(breaks == [3.0, 3.0, 6.0, 3.0], "Rookie %s protection grows on the third hit and resets on a capture, carrying=%s: %s" % [kind, carrying, breaks])
	# 5. Live Rookie chase: Ace catches or zaps a straight-running un-dashing carrier within 5 s.
	var cm := Match.new(Track.new("flag", 1248), true)
	for i in range(1, 4):
		cm.runners[i].reset_to(cm.track.ground(38.0, 250.0))
	cm.teleport(0.0, -cm.track.flag_z + 1.0)
	cm.tick(STEP, IDLE, false, false)
	cm.player.safe = 0.0
	var ace := cm.runners[7]
	ace.reset_to(cm.track.ground(0.0, -cm.track.flag_z + 8.0))
	ace.stun = 0.0
	ace.safe = 0.0
	ace.cooldown = 0.0
	ace.fire_cd = 0.0
	for step_i in 300:
		cm.tick(STEP, Vector2.DOWN, false, false)
		if not cm.player.carry:
			break
	check(not cm.player.carry, "Ace catches or zaps straight-running un-dashing Rookie carrier within 5 s")
	# 6. Long-range Bolt Blaster drops flag on field, player picks it up and returns own flag for +5 coins.
	var dm := Match.new(Track.new("flag", 1248), false)
	for i in range(1, 4):
		dm.runners[i].reset_to(dm.track.ground(38.0, 250.0))
	dm.teleport(0.0, 50.0)
	dm.player.safe = 0.0
	dm.player.fire_cd = 0.0
	var carrier_red := dm.runners[5]
	carrier_red.reset_to(dm.track.ground(0.0, -10.0))
	carrier_red.stun = 0.0
	carrier_red.safe = 0.0
	FlagRound.give_flag(dm, 1, carrier_red)
	dm.tick(STEP, IDLE, false, false, true, false, Vector2.UP)
	for step_i in 95:
		dm.tick(STEP, IDLE, false, false)
		if carrier_red.zapped > 0.0:
			break
	check(carrier_red.zapped >= 1.5 and carrier_red.stun >= 1.5 and dm.flags[1].state == "dropped", "Long-range Bolt Blaster zaps rival 60 m away and drops flag on field")
	var pre_ret_coins := dm.coins
	dm.player.stun = 0.0
	dm.teleport(dm.flags[1].pos.x, dm.flags[1].pos.z)
	dm.tick(STEP, IDLE, false, false)
	check(dm.player.held_flag == 1 and dm.flags[1].state == "carried", "Player picks up dropped Blue flag")
	dm.teleport(0.0, dm.track.flag_z - 1.0)
	dm.tick(STEP, IDLE, false, false)
	check(dm.flags[1].state == "home" and dm.player.held_flag == 0 and dm.coins == pre_ret_coins + 5, "Returning own Blue flag to base restores it home and awards +5 coins")
	dm.player.safe = 0.0
	FlagCombat.bolt_hit(dm, carrier_red, dm.player, Vector2.DOWN)
	check(is_equal_approx(dm.player.safe, 2.0), "Standard players keep normal bolt recovery")

func _ctf_combat_and_stealth() -> void:
	var t := Track.new("flag", 1248)
	var m := Match.new(t, false)
	m.cue.connect(_on_cue)
	events.clear()
	# Bolt Blaster stuns rival on Red half, drops stolen flag and awards +2 coins.
	var rival := m.runners[5]
	m.teleport(0, -100.0)
	rival.reset_to(t.ground(0, -116.0))
	FlagRound.give_flag(m, 1, rival)
	rival.safe = 0.0
	rival.stun = 0.0
	m.player.safe = 0.0
	m.player.fire_cd = 0.0
	var pre_coins := m.coins
	m.tick(STEP, IDLE, false, false, true, false, Vector2.UP)
	check("bolt" in events and m.bolts.size() >= 1, "Bolt Blaster fires projectile")
	for step_i in 35:
		m.tick(STEP, IDLE, false, false)
		if rival.stun > 0.0:
			break
	check(rival.stun > 0.0 and not rival.carry and m.tags >= 1 and m.coins == pre_coins + 2, "Bolt Blaster hits rival, drops flag and awards coins")
	# Solid tall wall blocks Bolt Blaster and line-of-sight.
	var wall_blk: Dictionary
	for b in t.blocks:
		if float(b.h) >= 4.0 and float(b.w) >= 4.0 and absf(float(b.z)) < 250.0:
			wall_blk = b
			break
	check(not wall_blk.is_empty(), "Found tall wall for LOS test")
	var wz: float = float(wall_blk.z)
	var wx: float = float(wall_blk.x)
	var wd: float = float(wall_blk.d) * 0.5 + 3.0
	check(not m._has_los(Vector2(wx, wz + wd), Vector2(wx, wz - wd)), "Tall wall breaks line-of-sight")
	m.teleport(wx, wz + wd)
	m.player.fire_cd = 0.0
	m.bolts.clear()
	m.tick(STEP, IDLE, false, false, true, false, Vector2.UP)
	for step_i in 20:
		m.tick(STEP, IDLE, false, false)
	check(m.bolts.is_empty(), "Solid wall blocks Bolt Blaster projectile")
	# Dash-tackle stuns rivals anywhere on map (even on Red half).
	m = Match.new(t, false)
	rival = m.runners[5]
	m.teleport(0, -70.0)
	rival.reset_to(t.ground(0, -71.5))
	FlagRound.give_flag(m, 1, rival)
	rival.stun = 0.0
	rival.safe = 0.0
	m.player.cooldown = 0.0
	m.player.dash = 0.0
	m.player.stun = 0.0
	pre_coins = m.coins
	m.tick(STEP, NORTH, false, true)
	check(rival.stun > 0.0 and not rival.carry and m.coins == pre_coins + 2, "Dash-tackle knocks back rival and drops flag on Red half")
	# Stealth Bush hides player from guard beyond close range and crouch shrinks detection.
	m = Match.new(t, false)
	var bush: Dictionary = t.bushes[0]
	var bx: float = float(bush.x)
	var bz: float = float(bush.z)
	m.teleport(bx, bz)
	m.player.cloak = 0.0
	m.player.dash = 0.0
	m.player.reveal_timer = 0.0
	m.player.crouch = false
	FlagBots.update_stealth(m)
	check(m.player.hidden, "Stepping into glowing stealth bush hides runner")
	var guard := m.runners[7]
	guard.reset_to(t.ground(bx, bz + 15.0))
	check(not FlagBots.can_see(m, guard, m.player), "Guard cannot see hidden runner in bush from 15 m")
	# Move Blue teammates away so guard only evaluates the hidden player.
	for i in range(1, 4):
		m.runners[i].reset_to(t.ground(38.0, 250.0))
	# LOS break moves guard into searching state (? alert).
	guard.alert = 1.0
	guard.last_seen = m.player.flat()
	guard.search_timer = 3.0
	FlagBots.step(m, guard, STEP)
	check(is_equal_approx(guard.alert, 0.5) and guard.search_timer > 0.0, "Guard searches last-seen spot when target hides")
	# Crouch reduces detection distance in open ground.
	m.teleport(0, 0.0)
	guard.reset_to(t.ground(0, 40.0))
	m.player.hidden = false
	m.player.cloak = 0.0
	m.player.crouch = false
	check(FlagBots.can_see(m, guard, m.player), "Guard spots standing runner at 40 m")
	m.player.crouch = true
	check(not FlagBots.can_see(m, guard, m.player), "Crouching reduces guard sight range below 40 m")
	# Cloak & Shockwave CTF gadgets work and respawn after 24 s.
	var cloak_item: Dictionary
	var shock_item: Dictionary
	for entry in m.items:
		if entry.kind == "cloak" and cloak_item.is_empty():
			cloak_item = entry
		elif entry.kind == "shockwave" and shock_item.is_empty():
			shock_item = entry
	check(not cloak_item.is_empty() and not shock_item.is_empty(), "Cloak and Shockwave gadgets spawn on CTF")
	m.teleport(cloak_item.pos.x, cloak_item.pos.z)
	m.tick(STEP, IDLE, false, false)
	check(m.player.cloak > 7.5 and m.items[cloak_item.id].taken, "Stealth Cloak pickup activates invisibility")
	FlagRound.give_flag(m, -1, m.player)
	check(not FlagBots.can_see(m, guard, m.player), "Cloak hides player even while carrying flag")
	FlagRound.return_flag_home(m, -1)
	m.teleport(shock_item.pos.x, shock_item.pos.z)
	rival = m.runners[5]
	rival.reset_to(m.player.pos + Vector3(4.0, 0, 2.0))
	FlagRound.give_flag(m, 1, rival)
	rival.stun = 0.0
	rival.safe = 0.0
	m.tick(STEP, IDLE, false, false)
	check(rival.stun > 1.0 and not rival.carry, "Shockwave blasts nearby rival and drops flag")
	# Blast Wave smooth airborne launch, CTF HP & KO respawn, bot KO +4 coins, and home base healing.
	var hm := Match.new(t, true)
	hm.cue.connect(_on_cue)
	for i in range(1, 4):
		hm.runners[i].reset_to(t.ground(38.0, 250.0))
	hm.teleport(0.0, 0.0)
	var b_rival := hm.runners[5]
	b_rival.reset_to(t.ground(0.0, -4.0))
	b_rival.stun = 0.0
	b_rival.safe = 0.0
	FlagRound.give_flag(hm, 1, b_rival)
	var pre_launch := b_rival.flat()
	FlagCombat.shockwave(hm, hm.player.pos, 18.0, hm.player.side, hm.player)
	check(b_rival.blast_time > 0.2 and b_rival.vy > 8.0 and b_rival.hp == 2 and hm.flags[1].state == "dropped", "Blast Wave launches rival smoothly, deals 1 HP and drops flag")
	for step_i in 25:
		hm.tick(STEP, IDLE, false, false)
	check(b_rival.flat().distance_to(pre_launch) > 6.0, "Blast Wave carries rival smoothly outward over multiple ticks")
	# Rookie player 3 lives -> KO respawn at Blue base + dropped flag.
	events.clear()
	hm.teleport(0.0, 0.0)
	hm.player.hp = hm.player.max_hp
	check(hm.player.max_hp == 3, "Rookie player starts CTF with 3 lives")
	FlagRound.give_flag(hm, -1, hm.player)
	for hit_i in 3:
		hm.player.safe = 0.0
		hm.player.stun = 0.0
		FlagCombat.bolt_hit(hm, hm.runners[6], hm.player, Vector2.DOWN)
		if hit_i < 2:
			check(hm.player.hp == 2 - hit_i, "Player loses one life per hit")
	check("ko_player" in events and hm.player.hp == hm.player.max_hp and hm.player.pos.distance_to(hm.player.respawn) < 0.5 and hm.player.pos.z >= hm.track.flag_z + 20.0 and hm.flags[-1].state == "dropped", "Player KO at 0 HP drops flag and respawns at Blue castle behind flag with full HP")
	check(is_equal_approx(hm.player.safe, 6.0), "The third hit gives a Rookie the longer protection, even as a knockout")
	# Red bot 3 HP -> KO respawn at Red castle +4 coins (+2 per hit on first 2 hits = 8 total).
	events.clear()
	hm.coins = 0
	var target_bot := hm.runners[6]
	target_bot.reset_to(t.ground(0.0, -40.0))
	target_bot.hp = target_bot.max_hp
	check(target_bot.max_hp == 3, "CTF bot starts with 3 HP")
	for hit_i in 3:
		target_bot.safe = 0.0
		target_bot.stun = 0.0
		FlagCombat.bolt_hit(hm, hm.player, target_bot, Vector2.UP)
		if hit_i == 0:
			check(is_equal_approx(target_bot.safe, 2.0), "Rookie bots keep normal bolt recovery")
	check("ko_rival" in events and target_bot.hp == target_bot.max_hp and target_bot.pos.distance_to(target_bot.respawn) < 0.5 and target_bot.pos.z <= -(hm.track.flag_z + 20.0) and hm.coins == 8, "Bot KO at 0 HP respawns at Red castle behind flag and awards +4 KO bonus")
	# The castle heals computer teammates. The player's lives come from food.
	var home_mate := hm.runners[1]
	home_mate.hp = 1
	home_mate.reset_to(t.ground(3.0, hm.track.respawn_z))
	hm.player.hp = 1
	hm.teleport(0.0, hm.track.respawn_z)
	hm.tick(STEP, IDLE, false, false)
	check(home_mate.hp == home_mate.max_hp and hm.player.hp == 1, "Home base heals teammates and leaves the player's lives to food")
	hm.player.hp = Match.LIVES
	# Item respawns after 24 s (1450 ticks at 60 Hz).
	m.teleport(0, 240.0)
	for step_i in 1460:
		m.tick(STEP, IDLE, false, false)
	check(not m.items[cloak_item.id].taken, "CTF gadget respawns after cooldown")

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
	m.player.safe = 0.0
	m.player.armor_plates = 0
	m.player.hp = 3
	m.runners[4].reset_to(m.player.pos)
	m.tick(STEP, IDLE, false, false)
	check(m.player.hp == 2 and not m.player.knocked_out and "heart_lost" in events, "First unarmored hit costs 1 heart instead of instant Sky Jail")
	m.player.safe = 0.0
	m.player.hp = 1
	m.runners[4].reset_to(m.player.pos)
	m.tick(STEP, IDLE, false, false)
	check(m.caught == 1 and m.player.hp == 0 and m.player.knocked_out, "Last heart lost sends player to Sky Jail")
	check(m.active_encounter.get("kind","") == "jailbreak" and "jailbreak" in events,"Sky Jailbreak encounter emitted")
	m.encounter_correct()
	check(m.player.hp == m.player.max_hp, "Sky Jailbreak restores full hearts")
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
	for entry in m.items:
		if entry.kind == "turbo" and turbo.is_empty():
			turbo = entry
		elif entry.kind == "aegis" and aegis.is_empty():
			aegis = entry
		elif entry.kind == "magnet" and magnet.is_empty():
			magnet = entry
	m.teleport(turbo.pos.x, turbo.pos.z)
	m.runners[4].reset_to(m.player.pos + Vector3(3.0, 0, 2.0))
	m.tick(STEP, IDLE, false, false)
	check(m.player.rush > 4.0 and m.items_collected == 1 and not other.items[turbo.id].taken, "Turbo item isolated per replay")
	check(m.runners[4].flung > 0.0 and absf(m.runners[4].knock_vel.x) > 15.0, "Turbo Cell blasts nearby zombies sideways")
	m.teleport(aegis.pos.x, aegis.pos.z)
	m.runners[5].reset_to(m.player.pos + Vector3(-5.0, 0, 2.0))
	m.tick(STEP, IDLE, false, false)
	check(m.player.safe > 5.0 and m.runners[5].flung > 0.0 and absf(m.runners[5].knock_vel.x) > 15.0, "Blast Shield flings zombies sideways")
	m.teleport(magnet.pos.x, magnet.pos.z)
	m.runners[6].reset_to(m.player.pos + Vector3(4.0, 0, -2.0))
	m.tick(STEP, IDLE, false, false)
	check(m.player.magnet > 9.0 and m.runners[6].flung > 0.0, "Coin Magnet enables the magnet and blasts zombies")
	# Dashing into a zombie blasts it sideways off the edge.
	m.player.safe = 0.0
	m.player.cooldown = 0.0
	m.runners[7].reset_to(m.player.pos + Vector3(0.8, 0, -0.8))
	m.tick(STEP, NORTH, false, true)
	check(m.runners[7].flung > 0.0 and absf(m.runners[7].knock_vel.x) > 15.0, "Dash blasts nearby zombie sideways")
	# A zombie costs a rival one heart. Nobody has to rescue them.
	m.teleport(0, -120.0)
	m.runners[2].reset_to(t.safe_point(-100.0))
	m.runners[2].safe = 0.0
	m.runners[4].reset_to(m.runners[2].pos + Vector3(0.4, 0, 0.4))
	m.tick(STEP, IDLE, false, false)
	check(m.runners[2].hp == 2 and not m.runners[2].knocked_out and m.jailed_names().is_empty(), "Zombie takes one heart from a rival")
	# Player capture opens Sky Jailbreak after last heart; other zombies keep shambling forward instead of stalling.
	m.teleport(0, -200.0)
	m.player.safe = 0.0
	m.player.hp = 1
	m.runners[4].reset_to(m.player.pos + Vector3(0.3, 0, 0.3))
	m.runners[5].reset_to(m.player.pos + Vector3(-2.0, 0, 4.0))
	m.tick(STEP, IDLE, false, false)
	check(m.player.knocked_out and m.player.hp == 0 and m.active_encounter.get("kind", "") == "jailbreak", "Player catch on last heart triggers Sky Jailbreak")
	var z5_before := m.runners[5].pos.z
	m.tick(STEP * 12.0, IDLE, false, false)
	check(m.runners[5].pos.z < z5_before - 1.0, "Other zombies keep shambling past jailed player")
	m.runners[4].reset_to(m.player.pos + Vector3(3.0, 0, 2.0))
	m.encounter_correct()
	check(not m.player.knocked_out and m.player.hp == m.player.max_hp and m.runners[4].flung > 0.0, "Sky Jailbreak restores hearts and blasts nearby zombies")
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
	# Sword, Pickaxe, Armor progression (up to Netherite) and hit-absorbing plates.
	var gm := Match.new(t, true)
	var gm_other := Match.new(t, true)
	var sword_item: Dictionary
	var pick_item: Dictionary
	var forge_item: Dictionary
	for entry in gm.items:
		if entry.kind == "sword" and sword_item.is_empty():
			sword_item = entry
		elif entry.kind == "pickaxe" and pick_item.is_empty():
			pick_item = entry
		elif entry.kind == "forge" and forge_item.is_empty():
			forge_item = entry
	for zi in [4, 5, 6, 7, 9, 10, 11, 12]:
		gm.runners[zi].reset_to(t.ground(12.0, -500.0))
	gm.teleport(sword_item.pos.x, sword_item.pos.z)
	gm.tick(STEP, IDLE, false, false)
	check(gm.player.sword > 15.0 and gm.player.swing == 0.0, "Sword pickup grants 16s sword without random empty swing")
	var pre_slash_coins := gm.coins
	gm.runners[4].reset_to(gm.player.pos + Vector3(2.2, 0, -1.8))
	gm.runners[4].flung = 0.0
	gm.tick(STEP, IDLE, false, false)
	check(gm.runners[4].flung > 0.0 and gm.player.swing > 0.0 and gm.coins == pre_slash_coins + 2, "Sword auto-slashes nearby zombies for +2 coins")
	# Manual swing (Left-click / F) reaches further than auto-slash (up to 6.8 m).
	gm.player.swing = 0.0
	gm.runners[5].reset_to(gm.player.pos + Vector3(0.0, 0, -6.0))
	gm.runners[5].flung = 0.0
	pre_slash_coins = gm.coins
	gm.tick(STEP, IDLE, false, false, true)
	check(gm.runners[5].flung > 0.0 and gm.player.swing > 0.0 and gm.coins >= pre_slash_coins + 2, "Manual Sword swing reaches 6m zombie and animates swing")
	gm.player.sword = 0.0
	gm.player.swing = 0.0
	# Pickaxe smashes low road obstacles cleanly without leaking to other replays.
	var target_obs: Dictionary
	for b in t.blocks:
		if b.kind in ["crate", "hedge", "hurdle"] and absf(float(b.x)) <= 12.0 and float(b.z) < -15.0:
			target_obs = b
			break
	check(not target_obs.is_empty(), "Found road obstacle for Pickaxe test")
	for zi in [4, 5, 6, 7, 9, 10, 11, 12]:
		gm.runners[zi].reset_to(t.ground(12.0, pick_item.pos.z - 60.0))
	gm.teleport(pick_item.pos.x, pick_item.pos.z)
	gm.tick(STEP, IDLE, false, false)
	check(gm.player.pickaxe > 15.0 and gm.player.swing == 0.0, "Pickaxe pickup grants 16s pickaxe without random empty swing")
	var pre_smash_coins := gm.coins
	gm.teleport(float(target_obs.x), float(target_obs.z) + 1.8)
	gm.tick(STEP, NORTH, false, false)
	check(gm.smashed_blocks.has(int(target_obs.id)) and gm.smashed_count >= 1 and gm.coins >= pre_smash_coins + 2, "Pickaxe smashes road obstacle for +2 coins")
	check(gm._can_enter(gm.player, float(target_obs.x), float(target_obs.z)), "Smashed obstacle clears collision")
	check(not gm_other._can_enter(gm_other.player, float(target_obs.x), float(target_obs.z)), "Smashed obstacle stays intact in separate replay")
	gm.player.pickaxe = 0.0
	# Armor progression: Recruit (0) -> Iron (1) -> Gold (2) -> Diamond (3) -> Netherite (4).
	check(gm.player.armor_tier == 0 and gm.player.armor_plates == 0, "Zombie Run starts at Recruit tier")
	gm.teleport(forge_item.pos.x, forge_item.pos.z)
	gm.tick(STEP, IDLE, false, false)
	check(gm.player.armor_tier == 1 and gm.player.armor_plates == 1 and gm.player.armor_clad > 1.0, "Armor Forge upgrades Recruit to Iron Armor and triggers cladding animation")
	check(gm.upgrade_armor().name == "Gold Armor" and gm.player.armor_plates == 2, "Upgrade reaches Gold Armor")
	check(gm.upgrade_armor().name == "Diamond Armor" and gm.player.armor_plates == 3, "Upgrade reaches Diamond Armor")
	var neth := gm.upgrade_armor()
	check(neth.name == "Netherite Armor" and neth.maxed and gm.player.armor_plates == 4, "Upgrade reaches Netherite Armor with 4 plates")
	var pre_recharge_coins := gm.coins
	gm.player.armor_plates = 2
	var recharged := gm.upgrade_armor()
	check(not recharged.upgraded and gm.player.armor_plates == 4 and gm.coins == pre_recharge_coins + 5, "Forging at max Netherite recharges plates and gives +5 coins")
	# Armor plate absorbs zombie catch and blasts zombies before hearts or Sky Jail can trigger.
	gm.player.armor_plates = 1
	gm.player.hp = 3
	gm.player.safe = 0.0
	gm.runners[5].reset_to(gm.player.pos + Vector3(0.4, 0, 0.4))
	gm.runners[5].flung = 0.0
	gm.tick(STEP, IDLE, false, false)
	check(gm.player.armor_plates == 0 and gm.player.hp == 3 and not gm.player.knocked_out and gm.runners[5].flung > 0.0, "Armor plate absorbs zombie hit before hearts and blasts pack back")
	gm.player.safe = 0.0
	gm.runners[5].reset_to(gm.player.pos + Vector3(0.4, 0, 0.4))
	gm.runners[5].flung = 0.0
	gm.tick(STEP, IDLE, false, false)
	check(gm.player.hp == 2 and not gm.player.knocked_out, "Unarmored hit after plates break costs 1 heart before Sky Jail")
	gm.player.safe = 0.0
	gm.player.hp = 1
	gm.runners[5].reset_to(gm.player.pos + Vector3(0.4, 0, 0.4))
	gm.runners[5].flung = 0.0
	gm.tick(STEP, IDLE, false, false)
	check(gm.player.knocked_out and gm.player.hp == 0 and gm.active_encounter.get("kind", "") == "jailbreak", "Unarmored hit on last heart opens Sky Jailbreak")
	# Big Zombie (Goliath), teammate pickup exclusivity, and independent teammate AI.
	var bm := Match.new(t, true)
	check(bm.runners.size() == 13, "Zombie Run spawns 13 runners (4 squad + 8 road/flank zombies + Goliath)")
	var giant := bm.giant_zombie()
	check(giant != null and giant.giant and giant.pos.y > Track.VOID and giant.pos.z > bm.player.pos.z, "Goliath Big Zombie spawns behind player in Zombie Run")
	var g_start_z := giant.pos.z
	bm.tick(STEP * 30.0, IDLE, false, false)
	check(giant.pos.z < g_start_z - 3.0, "Big Zombie advances steadily while player stands still")
	bm.teleport(0.0, -40.0)
	giant.reset_to(t.ground(0.0, -24.0))
	var g_pre_blast_z := giant.pos.z
	bm.blast_zombies(giant.pos, 6.0)
	check(giant.flung == 0.0 and giant.stun > 0.5 and giant.pos.y > Track.VOID and giant.pos.z >= g_pre_blast_z + 9.0, "Blasting Big Zombie staggers and shoves it back instead of flinging off map")
	bm.teleport(0.0, -300.0)
	bm.tick(STEP, IDLE, false, false)
	check(giant.pos.z > bm.player.pos.z and giant.pos.z - bm.player.pos.z <= 40.0, "Big Zombie relocates behind player after big distance jump")
	# Teammate picks up Sword & Armor Forge; item is gone for player afterward.
	var mate := bm.runners[1]
	var t_sword: Dictionary
	var t_forge: Dictionary
	for entry in bm.items:
		if entry.kind == "sword" and t_sword.is_empty():
			t_sword = entry
		elif entry.kind == "forge" and t_forge.is_empty():
			t_forge = entry
	bm.teleport(0.0, -10.0)
	mate.reset_to(t_sword.pos)
	mate.safe = 1.0
	bm.tick(STEP, IDLE, false, false)
	check(t_sword.taken and mate.sword > 15.0, "Teammate can pick up Sword and mark it taken")
	bm.teleport(t_sword.pos.x, t_sword.pos.z)
	bm.tick(STEP, IDLE, false, false)
	check(bm.player.sword == 0.0, "Player cannot pick up Sword already taken by teammate")
	mate.reset_to(t_forge.pos)
	bm.tick(STEP, IDLE, false, false)
	check(t_forge.taken and mate.armor_tier >= 1 and mate.armor_plates >= 1, "Teammate can pick up Armor Forge and upgrade armor")
	# Independent teammate AI: all 3 teammates keep moving forward even when player stops completely.
	var im := Match.new(t, true)
	im.teleport(0.0, -80.0)
	var before_z := [im.runners[1].pos.z, im.runners[2].pos.z, im.runners[3].pos.z]
	for zi in [4, 5, 6, 7, 9, 10, 11, 12]:
		im.runners[zi].reset_to(t.ground(-12.0 if zi % 2 == 0 else 12.0, 20.0))
	for step_i in 120:
		im.tick(STEP, IDLE, false, false)
	for m_idx in range(1, 4):
		var dz: float = float(before_z[m_idx - 1]) - im.runners[m_idx].pos.z
		check(dz > 12.0, "%s keeps racing forward independently when Lucian stops" % im.runners[m_idx].name)
	# Giant pursuer era transitions: Big Zombie -> Big Piglin (Nether) -> Ender Dragon (The End).
	var em := Match.new(t, true)
	em.cue.connect(_on_cue)
	events.clear()
	em.teleport(0.0, -200.0)
	em.tick(STEP, IDLE, false, false)
	check(em.giant_era() == 0 and em.giant_name() == "Big Zombie", "Overworld giant pursuer is Big Zombie")
	em.player.hp = 1
	em.teleport(0.0, -2000.0)
	em.tick(STEP, IDLE, false, false)
	check(em.giant_era() == 1 and em.giant_name() == "Big Piglin" and em.player.hp == em.player.max_hp and "stage_shift" in events, "Nether stage shifts pursuer to Big Piglin and restores hearts")
	events.clear()
	em.teleport(0.0, -3050.0)
	em.tick(STEP, IDLE, false, false)
	check(em.giant_era() == 2 and em.giant_name() == "Ender Dragon" and "stage_shift" in events, "The End stage shifts pursuer to Ender Dragon")
	# Creepers hiss, defuse if player dashes away, pop and cost 1 heart if close, and sword/dash clears fuse.
	var cm := Match.new(t, true)
	cm.cue.connect(_on_cue)
	events.clear()
	check(cm.runners[6].creeper and cm.runners[10].creeper and cm.runners[12].creeper, "Zombie Run spawns 3 Creepers")
	cm.teleport(0.0, -200.0)
	for zi in [4, 5, 7, 8, 9, 10, 11, 12]:
		cm.runners[zi].reset_to(t.ground(12.0 if zi % 2 == 0 else -12.0, -100.0))
	cm.player.safe = 0.0
	cm.player.hp = 3
	var cr := cm.runners[6]
	cr.reset_to(cm.player.pos + Vector3(3.0, 0.0, 0.0))
	cm.tick(STEP, IDLE, false, false)
	check(cr.creeper_fuse > 0.5 and "creeper_hiss" in events, "Creeper starts fuse and hisses when close")
	cm.blast_zombies(cr.pos, 3.0)
	check(cr.flung > 0.0 and cr.creeper_fuse == 0.0, "Blasting Creeper flings it and clears fuse")
	cr.reset_to(cm.player.pos + Vector3(3.0, 0.0, 0.0))
	cm.tick(STEP, IDLE, false, false)
	check(cr.creeper_fuse > 0.5, "Creeper re-arms after respawn near player")
	cm.teleport(0.0, -214.0)
	cm.tick(STEP, IDLE, false, false)
	check(cr.creeper_fuse == 0.0, "Creeper defuses when player gets far away")
	events.clear()
	cm.player.safe = 0.0
	cm.player.hp = 3
	cr.reset_to(cm.player.pos + Vector3(2.2, 0.0, 0.0))
	for step_i in 65:
		cm.tick(STEP, IDLE, false, false)
		if "creeper_boom" in events:
			break
	check("creeper_boom" in events and cm.player.hp == 2 and not cm.player.knocked_out, "Creeper explosion deals 1 heart damage")
	# Floating side sky-blocks: Rookie jumping reaches them, Rookie walking stays protected, Giant chases onto them.
	var sm := Match.new(t, true)
	var first_sb: Dictionary = t.sky_blocks[0]
	var sb_side: float = float(first_sb.side)
	sm.teleport(sb_side * 12.6, float(first_sb.z))
	for step_i in 35:
		sm.tick(STEP, Vector2(sb_side, 0.0), false, false)
	check(absf(sm.player.pos.x) <= 14.0, "Rookie walking sideways stays protected on the road edge")
	for step_i in 50:
		sm.tick(STEP, Vector2(sb_side, 0.0) if step_i < 18 else IDLE, step_i == 0, false)
	check(absf(sm.player.pos.x) > 15.0 and sm.player.pos.y >= float(first_sb.y) - 0.1, "Rookie jumping sideways reaches floating sky-block")
	var sg := sm.giant_zombie()
	sg.reset_to(t.ground(sb_side * 11.5, float(first_sb.z) + 2.0))
	for step_i in 45:
		sm.tick(STEP, IDLE, false, false)
	check(absf(sg.pos.x) > 12.5, "Giant pursuer steers toward floating sky-block to chase Lucian")

# Straight steering used to pin both actors against these existing obstacles.
func _squad_routes() -> void:
	var t := Track.new("adventure", 1248)
	var m := Match.new(t, true)
	var pip := m.runners[1]
	var mob := m.runners[4]
	m.player.reset_to(t.ground(-15.3, -30.5))
	pip.reset_to(t.ground(-19.5, -21.5))
	var went_around := false
	for i in 150:
		m.elapsed += STEP
		m._adventure_bot(pip, STEP)
		if absf(pip.pos.x + 19.5) > 3.1:
			went_around = true
	check(went_around and pip.flat().distance_to(m.player.flat()) < 14.0 and pip.spawn_fade == 0.0, "Pip walks around the Oakhearth cottage without a warp")
	for i in range(1, 4):
		m.runners[i].knocked_out = true
	m.player.reset_to(t.ground(-7.5, -249.0))
	mob.reset_to(t.ground(-7.5, -239.0))
	for i in 180:
		m.elapsed += STEP
		m._adventure_bot(mob, STEP)
		if mob.pos.z < -246.0:
			break
	check(mob.pos.z < -246.0, "A sentry can walk around the ruin hiding its target")
	mob.reset_to(mob.spawn)
	check(mob.route.is_empty() and mob.pursuit_id == -1, "Respawn discards a stale chase")

func _pursuit_and_cover() -> void:
	for mode in ["adventure", "run"]:
		var t := Track.new(mode, 1248)
		var m := Match.new(t, true)
		var mate := m.runners[1]
		var mob := m.runners[4]
		m.player.reset_to(t.ground(0.0, -250.0))
		mate.reset_to(t.ground(4.0, -250.0))
		mob.reset_to(t.ground(1.9, -250.0))
		check(m._pursuit_target(mob) == m.player, mode + " first follows the closest unshielded runner")
		mob.pos.x = 2.1
		check(m._pursuit_target(mob) == m.player, mode + " avoids switching targets at every tiny crossing")
		m.player.hp = 1
		check(m._pursuit_target(mob) == mate, mode + " nearby teammate draws pressure off a Rookie on their last heart")
		m.player.hp = m.player.max_hp
		mob.pursuit_id = m.player.id
		m.player.safe = 1.0
		check(m._pursuit_target(mob) == mate, mode + " immediately releases a shielded target")
		mate.knocked_out = true
		check(m._pursuit_target(mob) == null, mode + " releases jailed runners")
	var track := Track.new("adventure", 1248)
	var sim := Match.new(track, true)
	var pip := sim.runners[1]
	var guard := sim.runners[4]
	var creeper := sim.runners[6]
	for i in range(4, sim.runners.size()):
		sim.runners[i].reset_to(track.ground(0.0, -410.0))
	sim.player.reset_to(track.ground(0.0, -250.0))
	pip.reset_to(track.ground(0.0, -248.0))
	guard.reset_to(track.ground(2.0, -248.0))
	creeper.reset_to(track.ground(-2.8, -248.0))
	creeper.creeper_fuse = 0.2
	sim._adventure_bot(pip, STEP)
	check(guard.hp == guard.max_hp and creeper.creeper_fuse == 0.0, "A helper interrupts the primed creeper first")
	# The divider at x = -18.6 blocks a blast even though both actors are within fuse range.
	creeper.reset_to(track.ground(-20.5, -290.0))
	sim.player.reset_to(track.ground(-16.5, -290.0))
	sim._adventure_bot(creeper, STEP)
	check(creeper.creeper_fuse == 0.0, "Creepers cannot start a fuse through the Treasure Wing wall")
	creeper.creeper_fuse = 0.1
	sim._adventure_bot(creeper, STEP)
	check(creeper.creeper_fuse == 0.0, "Reaching cover cancels an active fuse")
	# Place two opponents in range. The closer one on the left poses less
	# of a threat than the one about to tag the player in the right lane.
	var race := Match.new(Track.new("run", 1248), true)
	race.runners.resize(6)
	race.player.reset_to(race.track.ground(8, -34))
	var escort := race.runners[1]
	escort.reset_to(race.track.ground(0, -30))
	escort.sword = 8.0
	race.runners[4].reset_to(race.track.ground(-4, -31))
	race.runners[5].reset_to(race.player.pos)
	race.race.step(race, escort, STEP)
	check(escort.velocity.y < 0.0, "A rival with a sword races on past nearby zombies")

func _adventure_combat(t: Track) -> void:
	var m := Match.new(t, true)
	var lead := m.runners[1]
	var mob := m.runners[4]
	var guard := m.giant_zombie()
	# A teammate crossing a quiver must not spend the player's pickup.
	var quiver: Dictionary
	for item in m.items:
		if item.kind == "quiver":
			quiver = item
			break
	lead.reset_to(quiver.pos)
	m._collect_items()
	check(not quiver.taken, "Adventure teammates leave the player's arrows on the road")
	m.player.reset_to(quiver.pos)
	m._collect_items()
	check(quiver.taken and m.player.arrows == Match.FULL_START + 8, "The player can still collect the quiver")

	mob.reset_to(m.player.pos + Vector3.RIGHT * 6.0)
	check(m.sword_can_hit(m.player, mob, Vector2.RIGHT) and not m.sword_can_hit(m.player, mob, Vector2.LEFT), "Sword preview changes with aim")
	mob.reset_to(m.player.pos + Vector3.RIGHT * 6.5)
	check(not m.sword_can_hit(m.player, mob, Vector2.RIGHT), "Sword preview respects first tier reach")
	m.player.sword_tier = 2
	check(m.sword_can_hit(m.player, mob, Vector2.RIGHT), "Upgraded sword preview reaches farther")
	m.player.sword_tier = 1

	# Isolate one fight from the rest of the area's patrol.
	m.player.pickaxe_tier = 0  # Gold checks should exclude incidental mining.
	m.player.reset_to(t.ground(0.0, -248.0))
	for i in range(4, m.runners.size()):
		m.runners[i].reset_to(t.ground(0.0, -420.0 - i * 2.0))
	lead.reset_to(m.player.pos + Vector3(3.0, 0.0, 1.0))
	mob.reset_to(m.player.pos + Vector3(3.0, 0.0, -2.0))
	var gold_before := m.run_gold
	m.tick(STEP, IDLE, false, false)
	check(lead.swing_kind == "sword" and mob.hp == 1 and mob.flung == 0.0, "One teammate strike takes one HP, without a second automatic launch")
	check(m.run_gold == gold_before and m.tags == 0, "Partial ally hits award no KO bonus")
	check(m.runners[2].flat().distance_to(m.player.flat()) < 6.0, "A friend left far behind reappears beside the player")
	m.tick(STEP, IDLE, false, false, true, false, Vector2.RIGHT)
	check(mob.hp == 0 and mob.flung > 0.0 and m.run_gold == gold_before + 3 and m.tags == 1, "The player can finish an assisted KO for a single team reward")
	m.push_zombies_back(24.0)
	check(mob.hp == mob.max_hp and mob.flung <= 0.0, "Rallying during a launch cannot revive a defeated enemy with zero HP")

	m.player.reset_to(t.ground(0.0, -345.0))
	mob.reset_to(m.player.pos + Vector3.FORWARD)
	mob.hp = 2
	mob.stun = 0.0
	m.tick(STEP, IDLE, false, false, true, false, NORTH)
	check(mob.stun > 0.0 and m.player.hp == 3, "A successful close-range strike stops contact damage on the same tick")

	m.player.reset_to(t.ground(0.0, -1753.0))
	guard.reset_to(m.player.pos + Vector3.FORWARD * 2.0)
	guard.hp = 1
	m.tick(STEP, IDLE, false, false, true, false, NORTH)
	check(guard.flung > 10.0 and m.player.hp == 3, "Defeated giant is thrown clear near the finish")
	check(m.run_gold == gold_before + 23 and m.tags == 2, "Giant defeat adds 20 gold exactly once")
	m.player.safe = 60.0
	for i in ceili(Match.GIANT_REST / STEP) + 2:
		m.tick(STEP, IDLE, false, false)
	check(guard.hp == guard.max_hp and guard.flung <= 0.0 and guard.flat().distance_to(m.player.flat()) >= 28.0, "Rested giant returns outside striking distance near the finish")

func _chest_rewards(track: Track) -> void:
	var m := Match.new(track, true)
	m.player.arrows = Match.QUIVER
	for index in 2:
		var chest := m.chests[index]
		chest.loot = "heart" if index == 0 else "arrows"
		m.player.reset_to(chest.pos)
		var gold := m.run_gold
		m._collect_chests()
		m._collect_chests()
		check(m.run_gold == gold + int(chest.gold) + 5, "A full %s chest pays extra Gold exactly once" % chest.loot)

func _free_roam_chests(track: Track) -> void:
	var m := Scenario.new("adventure", true).start(track, true)
	var messages: Array[String] = []
	m.cue.connect(func(_key, msg, _actor): messages.append(msg))
	var gold := m.run_gold
	for chest in m.chests:
		m.player.reset_to(chest.pos)
		m._collect_chests()
		m._collect_chests()
	check(m.coins == 5 * m.chests.size() and m.run_gold == gold, "Free roam chests each pay five coins once, never Run Gold")
	check(messages.all(func(msg): return msg.contains("+5 coins") and not msg.contains("Gold for")), "Free roam chests name the coins they pay")
	check(m.player.pickaxe_tier == 4 and m.player.sword_tier == 1 and m.player.armor_tier == 0, "Free roam chests keep only the picks, for mining")

func _mend_armor(track: Track) -> void:
	var m := Match.new(track)
	var p := m.player
	m.run_gold = 20
	check(not m.buy_trader("heart").ok and m.run_gold == 20, "Nothing to mend without armor")
	p.armor_tier = 4
	p.armor_plates = 4
	check(not m.buy_trader("heart").ok and m.run_gold == 20, "Full armor spends no gold")
	p.armor_plates = 0
	check(m.buy_trader("heart").ok and p.armor_plates == 4 and p.armor_tier == 4 and m.run_gold == 5, "The trader mends every plate for 15 Run Gold")
	p.armor_plates = 1
	check(not m.buy_trader("heart").ok and p.armor_plates == 1 and m.run_gold == 5, "A short purse is never charged")

func _arrow_refills(track: Track) -> void:
	var m := Match.new(track)
	var messages: Array[String] = []
	m.cue.connect(func(_key, msg, _actor): messages.append(msg))
	m.player.arrows = Match.QUIVER - 1
	var purchase := m.buy_trader("arrows")
	check(purchase.ok and m.player.arrows == Match.QUIVER and purchase.msg.contains("1 arrow!"), "The trader announces only the arrow that fits")
	m.player.arrows -= 2
	var chest := m.chests[0]
	chest.loot = "arrows"
	m.player.reset_to(chest.pos)
	m._collect_chests()
	check(m.player.arrows == Match.QUIVER and messages.back().contains("2 Arrows!"), "A chest reports the actual refill")
	for item in m.items:
		if item.kind == "quiver":
			m.player.reset_to(item.pos)
			m._collect_items()
			check(not item.taken, "A full quiver leaves a spare pickup on the road")
			m.player.arrows -= 1
			m._collect_items()
			check(item.taken and m.player.arrows == Match.QUIVER and messages.back().contains("+1 arrow."), "A pickup reports the one arrow that fits")
			break

func _adventure() -> void:
	var t := Track.new("adventure", 1248)
	_adventure_combat(t)
	_chest_rewards(t)
	_free_roam_chests(t)
	_mend_armor(t)
	_arrow_refills(t)
	var m := Match.new(t, true)
	m.cue.connect(_on_cue)
	events.clear()
	check(t.is_safe_camp(m.player.pos.z) and m.player.hp == 3 and m.player.max_hp == 3, "Adventure starts inside Safe Camp 1 with 3 hearts")
	check(m.player.sword_tier == 1 and m.player.pickaxe_tier == 1 and m.player.arrows == Match.FULL_START and m.run_gold == 15, "Adventure grants starter sword, pickaxe, arrows and 15 Run Gold")
	# Zombies stay outside Safe Camp 1.
	for i in range(4, m.runners.size()):
		check(not t.is_safe_camp(m.runners[i].pos.z), "Adventure mobs stay outside safe camp 1")
	m.runners[4].reset_to(m.player.pos + Vector3(0.0, 0.0, -2.0))
	m.tick(STEP * 10.0, IDLE, false, false)
	check(m.player.hp == 3 and not t.is_safe_camp(m.runners[4].pos.z), "Safe camp evicts mobs and protects player")
	# NPC stalls open with cooldown on close.
	var bs: Dictionary
	for npc in t.npcs:
		if int(npc.camp) == 0 and npc.kind == "blacksmith":
			bs = npc
			break
	m.teleport(bs.pos.x, bs.pos.z)
	m.tick(STEP, IDLE, false, false)
	check(m.active_stall.get("kind", "") == "blacksmith" and "stall_open" in events, "Walking to Blacksmith opens stall")
	m.close_stall()
	m.tick(STEP, IDLE, false, false)
	check(m.active_stall.is_empty(), "Stall cooldown prevents instant reopen while standing on NPC")
	# Blacksmith upgrades via Run Gold & free puzzle.
	var gold_before := m.run_gold
	var ar_res := m.buy_blacksmith("armor", false)
	check(bool(ar_res.ok) and m.player.armor_tier == 1 and m.run_gold == gold_before - 15 and ar_res.has("msg"), "Blacksmith upgrades armor with Run Gold")
	var sw_res := m.buy_blacksmith("sword", true)
	check(bool(sw_res.ok) and m.player.sword_tier == 2 and sw_res.has("msg"), "Blacksmith free puzzle upgrades sword without spending gold")
	var pk_res := m.buy_blacksmith("pickaxe", true)
	check(bool(pk_res.ok) and m.player.pickaxe_tier == 2, "Blacksmith free puzzle upgrades pickaxe")
	# Trader & Scout riddle.
	var o_res := m.buy_trader("arrows", true)
	check(bool(o_res.ok) and m.player.arrows == Match.FULL_START + 10, "Trader tops up the quiver")
	var r1 := m.complete_scout_riddle(0)
	var r2 := m.complete_scout_riddle(0)
	check(r1 == 25 and r2 == 0 and m.run_gold >= 25, "Scout riddle awards +25 Run Gold once per camp")
	var replay := Match.new(t)
	replay.teleport(bs.pos.x, bs.pos.z)
	replay.tick(STEP, IDLE, false, false)
	check(replay.active_stall.get("kind") == "blacksmith" and m.active_stall.is_empty(), "A replay starts without the previous stall cooldown")
	check(replay.complete_scout_riddle(0) == 25 and m.complete_scout_riddle(0) == 0, "Riddle payouts are local to the current Adventure")
	check(replay.camp.blacksmith_price("armor") == 15 and m.camp.blacksmith_price("armor") == 25, "Each Blacksmith uses the current hero's gear")
	replay.run_gold = 60
	replay.boosts.shield = 10.0
	check(replay.buy_trader("shield").ok and replay.boosts.shield == 35.0 and replay.run_gold == 42, "Trader refreshes a short shield to 35 seconds")
	check(not replay.buy_trader("shield").ok and replay.boosts.shield == 35.0 and replay.run_gold == 42, "A repeat purchase spends no gold")
	replay.boosts.shield = 34.5
	check(not replay.buy_trader("shield").ok and replay.run_gold == 42, "A shield displayed as 35 seconds is already full")
	replay.boosts.shield = 65.0
	check(not replay.buy_trader("shield").ok and replay.boosts.shield == 65.0 and replay.run_gold == 42, "The trader preserves a longer classroom boost and the player's gold")
	# Treasure Trail cracked wall smash and chest open.
	var cw: Dictionary
	for b in t.blocks:
		if b.kind == "cracked_wall":
			cw = b
			break
	check(not cw.is_empty(), "Found cracked wall on treasure trail")
	var cw_gold := m.run_gold
	m.teleport(float(cw.x), float(cw.z) + 2.0)
	m.player.heading = 0.0
	m.tick(STEP, NORTH, false, false, true)
	check(m.smashed_blocks.has(int(cw.id)) and m.run_gold >= cw_gold + 6, "Persistent pickaxe smashes cracked wall for +6 Run Gold")
	check(m._can_enter(m.player, float(cw.x), float(cw.z)), "Smashed cracked wall opens passage")
	check(m.player.swing_kind == "pickaxe" and m.player.held_kind() == "pickaxe", "Breaking a wall shows the pickaxe even with a sword equipped")
	m.player.advance_timers(m.player.swing)
	check(m.player.held_kind() == "sword", "Finishing a pickaxe strike restores the sword")
	var ch: Dictionary = m.chests[0]
	var ch_gold := m.run_gold
	events.clear()
	m.teleport(ch.pos.x, ch.pos.z)
	m.tick(STEP, IDLE, false, false)
	check(m.chests[0].opened and m.run_gold >= ch_gold + int(ch.gold) and "chest_open" in events, "Opening treasure chest awards Run Gold and emits chest_open")
	# A dodge breaks a zombie's grip.
	events.clear()
	m.teleport(0.0, -300.0)
	m.player.slow_timer = 1.5
	m.player.cooldown = 0.0
	m.tick(STEP, NORTH, false, true)
	check(m.player.slow_timer == 0.0 and m.player.dash > 0.0, "Shift breaks free of a grab")
	# Zombie grab-slow & teammate rescue.
	events.clear()
	m.teleport(0.0, -355.0)
	m.player.oiled = 0.0
	m.player.safe = 0.0
	m.boosts.shield = 0.0
	m.player.armor_plates = 0
	m.player.hp = 3
	# Teammates would step in, so face these two blows alone.
	for i in range(1, 4):
		m.runners[i].knocked_out = true
	m.runners[4].reset_to(m.player.pos + Vector3(0.4, 0.0, 0.4))
	m.tick(STEP, IDLE, false, false)
	check(m.player.hp == 3 and m.runners[4].windup > 0.3, "A zombie rears up before it strikes")
	_let_strike(m)
	check(m.player.hp == 2 and m.player.slow_timer > 0.0, "Un-oiled zombie hit costs 1 heart and slows player")
	m.runners[1].reset_to(m.player.pos + Vector3(1.8, 0.0, 0.0))
	m.runners[1].knocked_out = false
	m.tick(STEP * 3.0, IDLE, false, false)
	check(m.player.slow_timer == 0.0 and "mate_save" in events, "Nearby teammate saves slowed player and emits mate_save")
	# Checkpoint Rally setback (~100 m back, keeping all gear & Run Gold).
	events.clear()
	m.teleport(0.0, -480.0)
	m.last_adv_checkpoint_z = -400.0
	var saved_gold := m.run_gold
	var saved_sword := m.player.sword_tier
	var saved_pick := m.player.pickaxe_tier
	var saved_armor := m.player.armor_tier
	var saved_arrows := m.player.arrows
	m.player.hp = 1
	m.player.safe = 0.0
	m.player.armor_plates = 0
	m.runners[1].knocked_out = true
	m.runners[4].reset_to(m.player.pos + Vector3(0.4, 0.0, 0.4))
	_let_strike(m)
	check(m.active_encounter.get("kind", "") == "checkpoint_rally" and "checkpoint_rally" in events, "Last heart in Adventure triggers checkpoint_rally")
	m.encounter_correct()
	check(not m.player.knocked_out and m.player.hp == 3 and m.player.pos.z > -420.0 and m.player.pos.z <= -370.0, "Checkpoint rally restores full hearts and falls back ~100 m")
	check(m.run_gold == saved_gold and m.player.sword_tier == saved_sword and m.player.pickaxe_tier == saved_pick and m.player.armor_tier == saved_armor and m.player.arrows >= saved_arrows, "Checkpoint rally keeps all Run Gold, tools, armor and arrows")
	# Isometric dungeon invariants: zero hurdles, 1-indexed active_stage, multi-hit melee & sword tier scaling.
	var hurdle_count := 0
	for blk in t.blocks:
		if blk.kind == "hurdle":
			hurdle_count += 1
	check(hurdle_count == 0, "Adventure dungeon mode has zero racing hurdle blocks")
	check(m.active_stage == 1, "Adventure starts at 1-indexed active_stage == 1")
	m.teleport(0.0, -900.0)
	m.tick(STEP, IDLE, false, false)
	check(m.active_stage == 2, "Adventure Nether updates active_stage == 2")
	m.teleport(0.0, -1450.0)
	m.tick(STEP, IDLE, false, false)
	check(m.active_stage == 3, "Adventure End updates active_stage == 3")
	var dm := Match.new(t, true)
	dm.teleport(0.0, -248.0)
	dm.player.sword_tier = 1
	var mob: Runner = dm.runners[4]
	mob.reset_to(dm.player.pos + Vector3(3.5, 0.0, 0.0))
	mob.hp = 2
	mob.max_hp = 2
	dm.tick(STEP, NORTH, false, false, true, false, Vector2.RIGHT)
	check(mob.hp == 1 and mob.flung <= 0.0 and mob.hit_flash > 0.0, "T1 sword deals 1 damage and triggers hit_flash on 2-HP zombie")
	check(dm.player.swing_kind == "sword" and is_equal_approx(dm.player.swing_heading, PI / 2.0) and is_zero_approx(dm.player.heading), "Sword aims east while the player moves north")
	dm.tick(STEP, NORTH, false, false, true, false, Vector2.RIGHT)
	check(mob.hp == 1 and dm.player.swing_progress() > 0.0, "A second click during the same swing neither restarts it nor deals another hit")
	dm.player.advance_timers(dm.player.swing)
	mob.blast_time = 0.0
	mob.stun = 0.0
	mob.reset_to(dm.player.pos + Vector3(0.0, 0.0, -3.5))
	dm.tick(STEP, IDLE, false, false, true, false, Vector2(0.0, -1.0))
	check(mob.hp == 0 and mob.flung > 0.0, "Second T1 sword cleave kills and flings zombie")
	dm.player.sword_tier = 2
	dm.player.advance_timers(dm.player.swing)
	var mob2: Runner = dm.runners[5]
	mob2.reset_to(dm.player.pos + Vector3(0.0, 0.0, -3.5))
	mob2.hp = 2
	mob2.max_hp = 2
	dm.tick(STEP, IDLE, false, false, true, false, Vector2(0.0, -1.0))
	check(mob2.hp == 0 and mob2.flung > 0.0, "Upgraded T2 sword one-shots a 2-HP dungeon zombie")
	var ally: Runner = dm.runners[1]
	ally.begin_swing("sword", 0.48, NORTH)
	ally.advance_timers(0.24)
	check(is_equal_approx(ally.swing_progress(), 0.5), "An ally's longer swing reaches its midpoint after half its own duration")
	ally.reset_to(ally.spawn)
	check(ally.swing == 0.0 and ally.swing_kind.is_empty(), "Respawning cancels the ally's swing")
	# Adventure giant era transitions + End bosses at -1600 and -1800.
	m.teleport(0.0, -300.0)
	check(m.giant_era() == 0, "Act 1 Overworld giant is Big Zombie")
	m.teleport(0.0, -900.0)
	check(m.giant_era() == 1, "Act 2 Nether giant is Big Piglin")
	m.teleport(0.0, -1595.0)
	m.tick(STEP, IDLE, false, false)
	check(m.giant_era() == 2 and m.active_encounter.get("boss", "") == "warden", "Deep Warden guards z=-1600 in Act 3 End")
	for hit in range(3):
		m.encounter_correct()
	m.teleport(0.0, -1795.0)
	m.tick(STEP, IDLE, false, false)
	check(m.active_encounter.get("boss", "") == "dragon", "Ender Dragon guards z=-1800 in Adventure")
	for hit in range(4):
		m.encounter_correct()
	check(m.done and m.defeated_bosses.has("dragon"), "Defeating Ender Dragon completes Adventure Mode")

## Two friends who live their own lives around the player.
func _sidekicks(t: Track) -> void:
	var m := Match.new(t, true)
	check(m.squad == 3 and m.sidekicks.size() == 2 and m.runners[3].knocked_out, "Two sidekicks join an adventure and Jet sits it out")
	check(m.runners[1].held_kind() == "sword" and m.runners[2].held_kind() == "bow", "Pip carries a sword and Nova a bow")
	check(m.free_jailed_mate() == "" and m.runners[3].knocked_out, "Jet sitting out is not a rescue")
	# While the player stands still on the open road, both keep busy nearby.
	m.teleport(0.0, -330.0)
	for i in range(4, m.runners.size()):
		m.runners[i].reset_to(t.ground(0.0, -760.0))
		m.runners[i].stun = 999.0
	var roamed: Array[float] = [0.0, 0.0, 0.0]
	var furthest: Array[float] = [0.0, 0.0, 0.0]
	var home := m.player.flat()
	for step_i in 60 * 40:
		var before: Array[Vector2] = [Vector2.ZERO, m.runners[1].flat(), m.runners[2].flat()]
		m.player.safe = 1.0
		m.tick(STEP, IDLE, false, false)
		for i in [1, 2]:
			roamed[i] += minf(1.0, before[i].distance_to(m.runners[i].flat()))
			furthest[i] = maxf(furthest[i], m.runners[i].flat().distance_to(home))
			if m.runners[i].pos.y < t.height_at(m.runners[i].pos.x, m.runners[i].pos.z) - 1.0:
				check(false, "Sidekick %d fell through the ground" % i)
	for i in [1, 2]:
		check(roamed[i] > 60.0 and furthest[i] > 7.0, "%s wanders while the player rests (%.0f m walked, %.0f m out)" % [m.runners[i].name, roamed[i], furthest[i]])
		check(furthest[i] < Sidekick.LOST, "%s stays in the neighbourhood" % m.runners[i].name)
	# Left far behind, a friend pops back in.
	m.cue.connect(_on_cue)
	events.clear()
	m.runners[1].reset_to(t.ground(0.0, m.player.pos.z + Sidekick.LOST + 6.0))
	m.tick(STEP, IDLE, false, false)
	check(m.runners[1].flat().distance_to(m.player.flat()) < 6.0 and "mate_back" in events, "A lost friend respawns beside the player")
	# Coins they pick up belong to everyone.
	var coin: Dictionary
	for star in m.stars:
		if int(star.get("place_id", -1)) < 0 and not star.taken and not t.is_safe_camp(star.pos.z):
			coin = star
			break
	var coins := m.coins
	m.runners[2].reset_to(coin.pos - Vector3.UP)
	m._sidekick_coins(m.runners[2])
	check(coin.taken and m.coins > coins, "A coin collected by a friend counts for the player")

func _archery(t: Track) -> void:
	var m := _duel_match(t, 4, 12.0)
	var mob := m.runners[4]
	mob.stun = 5.0
	var had := m.player.arrows
	check(m.shoot(Vector2.RIGHT.rotated(0.12)) and m.player.arrows == had - 1 and m.shots.size() == 1, "Shooting uses one arrow")
	check(not m.shoot(Vector2.RIGHT) and m.player.arrows == had - 1, "The bow needs a moment between arrows")
	check(m.player.held_kind() == "bow", "The hero holds the bow to shoot")
	for i in 40:
		m.tick(STEP, IDLE, false, false)
		mob.stun = 5.0
	check(mob.hp == mob.max_hp - 1 and "hit_mob" in events, "A roughly aimed arrow finds a zombie across the road")
	check(m.player.held_kind() == "sword", "The sword returns after the shot")
	# Shooting away from the monster misses, and the arrow does not fly forever.
	check(m.shoot(Vector2.LEFT), "The bow is ready again")
	for i in 150:
		m.tick(STEP, IDLE, false, false)
		mob.stun = 5.0
	check(mob.hp == mob.max_hp - 1 and m.shots.is_empty(), "An arrow shot the other way misses and is cleared")
	# A wall stops it.
	m = _duel_match(t, 4, 0.0)
	m.runners[4].reset_to(t.ground(-20.5, -290.0))
	m.runners[4].stun = 9.0
	m.player.reset_to(t.ground(-16.5, -290.0))
	check(m.shoot(Vector2.LEFT), "Shooting at a wall is allowed")
	m.tick(STEP * 30.0, IDLE, false, false)
	check(m.runners[4].hp == m.runners[4].max_hp, "Arrows cannot pass through the Treasure Wing wall")
	# An empty quiver says so and is not an error.
	m = _duel_match(t, 4, 12.0)
	m.player.arrows = 0
	events.clear()
	check(not m.shoot(Vector2.RIGHT) and "bow_empty" in events and m.shots.is_empty(), "An empty quiver asks for arrows")

## Runs until a wound-up blow lands or a second passes.
func _let_strike(m: Match, move := IDLE) -> void:
	var hearts := m.player.hp
	for i in 60:
		m.tick(STEP, move, false, false)
		if m.player.hp < hearts:
			return

## An Adventure match with one zombie beside the player and nobody else near.
func _duel_match(t: Track, foe: int, gap: float) -> Match:
	var m := Match.new(t, true)
	m.cue.connect(_on_cue)
	m.teleport(0.0, -300.0)
	m.player.safe = 0.0
	for i in range(1, m.runners.size()):
		if i < 4:
			m.runners[i].knocked_out = true
		elif i != foe:
			m.runners[i].reset_to(m.player.pos + Vector3(0.0, 0.0, -70.0))
			m.runners[i].stun = 60.0
	m.runners[foe].reset_to(m.player.pos + Vector3(gap, 0.0, 0.0))
	events.clear()
	return m

func _duels(t: Track) -> void:
	# Every blow is announced and can be answered.
	var m := _duel_match(t, 4, 2.2)
	m.tick(STEP * 6.0, IDLE, false, false)
	check(m.runners[4].windup > 0.0, "A zombie in reach winds up")
	m.tick(STEP, IDLE, false, false, true, false, Vector2.RIGHT)
	_let_strike(m)
	check(m.runners[4].windup < AdventureMobs.WINDUP and "hit_mob" in events, "A slash reaches a zombie that is winding up")
	m = _duel_match(t, 4, 2.2)
	m.tick(STEP * 6.0, IDLE, false, false)
	m.tick(STEP * 40.0, Vector2.LEFT, false, false)
	check(m.player.hp == 3, "Walking away from a wind-up avoids the blow")
	m = _duel_match(t, 4, 2.2)
	m.player.oiled = 5.0
	_let_strike(m)
	check(m.player.hp == 3 and m.runners[4].slip_timer > 0.0, "A small zombie slides off an oiled player")
	m = _duel_match(t, 8, 2.6)
	m.player.oiled = 5.0
	_let_strike(m)
	check(m.player.hp == 2, "Oil does not stop a giant")
	# Teammates help, but the player gets the fight.
	m = _duel_match(t, 4, 2.2)
	m.runners[1].knocked_out = false
	m.runners[1].reset_to(m.runners[4].pos + Vector3(2.0, 0.0, 0.0))
	var gold := m.run_gold
	m.tick(STEP * 30.0, IDLE, false, false)
	check(m.runners[4].hp == 1 and m.runners[4].flung <= 0.0 and m.run_gold == gold, "A teammate weakens a zombie without instantly clearing it")
	var mate := m.runners[1]
	for blow in Match.MATE_HEARTS:
		check(not mate.knocked_out, "A teammate is still standing before blow %d" % (blow + 1))
		AdventureMobs._land_blow(m, m.runners[4], mate)
	check(mate.knocked_out and "jailed" in events, "The third blow sends a teammate to Sky Jail")
	# Friends beside a giant can take half its health and no more.
	m = _duel_match(t, 8, 3.0)
	var brute := m.runners[8]
	for second in 12:
		brute.stun = 0.0
		for i in range(1, m.squad):
			m.runners[i].knocked_out = false
			m.runners[i].safe = 9.0
			m.runners[i].reset_to(brute.pos + Vector3(float(i) - 2.0, 0.0, 2.0))
		m.player.safe = 9.0
		m.tick(STEP * 60.0, IDLE, false, false)
	check(brute.hp == brute.max_hp / 2, "Teammates leave half of a giant's health to the player")
	brute.hp = 1
	brute.stun = 0.0
	for i in range(1, m.squad):
		m.runners[i].reset_to(brute.pos + Vector3(float(i) - 2.0, 0.0, 2.0))
	m.tick(STEP * 30.0, IDLE, false, false)
	check(brute.hp == 1, "A teammate's swing never heals a giant")
	# A Creeper counts the warning step towards its 0.9-second fuse.
	m = _duel_match(t, 6, 3.0)
	var creeper := m.runners[6]
	m.tick(STEP * 53.0, IDLE, false, false)
	check("creeper_hiss" in events and is_equal_approx(creeper.creeper_fuse, STEP), "Adventure Creeper warns until the final fuse step")
	check(m.player.hp == m.player.max_hp and "creeper_boom" not in events, "The warning gives the player time to dodge")
	m.tick(STEP, IDLE, false, false)
	check("creeper_boom" in events and m.player.hp == m.player.max_hp - 1, "The explosion costs one heart on step 54")
	check(creeper.spawn_fade == 0.75 and creeper.velocity == Vector2.ZERO, "The Creeper respawns without chasing again on the explosion step")
	# A giant is shoved away from the blow, a little at a time.
	m = _duel_match(t, 8, 0.0)
	var giant := m.runners[8]
	giant.reset_to(m.player.pos + Vector3(0.0, 0.0, -3.0))
	var last := giant.pos
	var leap := 0.0
	m.blast_zombies(m.player.pos, 7.0)
	for i in 30:
		leap = maxf(leap, giant.pos.distance_to(last))
		last = giant.pos
		m.tick(STEP, IDLE, false, false)
	check(leap < 1.0 and giant.pos.z < m.player.pos.z - 5.0, "A blasted giant slides away in front instead of jumping past the player")
	giant.hp = 1
	giant.reset_to(m.player.pos + Vector3(0.0, 0.0, -3.0))
	m.player.swing = 0.0
	m.tick(STEP, IDLE, false, false, true, false, NORTH)
	check("ko_rival" in events and giant.flung > 10.0, "A beaten giant flies off and stays away")
	m.tick(STEP * 300.0, IDLE, false, false)
	check(giant.flung > 0.0, "A beaten giant rests before returning")
	# Near the finish there is no road ahead for returning monsters.
	m.teleport(0.0, -1748.0)
	var mob := m.runners[4]
	AdventureMobs._respawn(m, mob, 28.0)
	check(mob.pos.distance_to(m.player.pos) >= 20.0, "A returning zombie never appears on top of the player")

# Cross cell boundaries on the starting plaza. The tiny block sits fully
# beyond both axes, but a runner's body still overlaps it from this side.
func _spatial_queries() -> void:
	var t := Track.new("adventure", 1248)
	t._block(-0.3, -16.3, 0.2, 0.2, 1.0, "crate")
	var crate := t.blocks.back() as Dictionary
	t._oil_puddle(5.0, -16.3)
	t._chest(7.0, -18.55, 10, "gold")
	var m := Match.new(t)
	m.player.reset_to(t.ground(0.05, -15.95))
	check(not m._can_enter(m.player, 0.05, -15.95), "Nearby block collides across both cell edges")
	check(crate not in t.blocks_at(32.0, -15.95), "A distant runner does not scan the whole row")
	m.smashed_blocks[crate.id] = true
	check(m._can_enter(m.player, 0.05, -15.95), "Shared block index respects per-match smashes")
	m.player.reset_to(t.ground(5.0, -15.9))
	check(m._oil_spot_at(m.player) == t.oil_puddles.back(), "Oil reaches across a row boundary")
	m.player.reset_to(t.ground(7.0, -15.9))
	m._collect_chests()
	check(m.chests.back().opened and not t.chests.back().opened, "Chest collection reaches 2.65 m across rows without sharing state")

func _physics() -> void:
	var t := Track.new("flag",3652)
	var m := Match.new(t)
	m.explore=true
	m.runners.resize(1)
	var other := Match.new(t)
	m.teleport(0,240)
	m.tick(STEP,IDLE,false,false)
	check(m.coins==1 and not other.stars.any(func(item):return item.taken),"Pickups leaked across replay")
	m.teleport(0,218)
	m.tick(STEP,NORTH,false,false)
	check(m.player.rush>2,"Acceleration strip missed")
	m.teleport(38,218)
	m.tick(STEP,NORTH,false,false)
	check(m.player.vy>18,"Spring pad missed")
	m.teleport(0,203)
	for i in 190:
		m.tick(STEP,NORTH,false,false)
	check(m.player.pos.z<193,"Rookie hurdle rescue failed")
	m.teleport(4,85)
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
	# Speed-contrast check: Turbo / Speed Strip and Classroom Speed Boost feel distinctly faster than base pace.
	var rt := Track.new("run", 1248)
	var dists := []
	for mode_idx in 3:
		var sm := Match.new(rt, true)
		sm.explore = true
		sm.runners.resize(1)
		sm.teleport(0.0, 9.0)
		if mode_idx == 1:
			sm.player.rush = 3.0
		elif mode_idx == 2:
			sm.boosts.speed = 10.0
		for i in 10:
			sm.tick(STEP, NORTH, false, false)
		var start_z := sm.player.pos.z
		for i in 15:
			sm.tick(STEP, NORTH, false, false)
		dists.append(start_z - sm.player.pos.z)
	var base_dist: float = float(dists[0])
	var rush_dist: float = float(dists[1])
	var speed_dist: float = float(dists[2])
	check(base_dist > 0.0 and rush_dist >= base_dist * 1.5, "Turbo/Speed Strip must feel at least 50% faster than base pace")
	check(speed_dist >= base_dist * 1.5, "Classroom Speed Boost must feel at least 50% faster than base pace")

func _game(mode: String, rookie: bool, run: bool, layout: int) -> void:
	var m := Match.new(Track.new(mode,layout),rookie)
	var took_flag := 0.0
	for i in range(600*60):
		var direction := IDLE
		if run:
			direction = Vector2.DOWN if m.player.carry else NORTH
		var do_dash := run and mode == "flag" and m.player.cooldown <= 0.0
		var do_fire := run and mode == "flag" and i % 45 == 0
		m.tick(STEP, direction, run and i % 48 == 0, do_dash, do_fire)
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
			check(m.blue >= 1 and took_flag > 0.0 and took_flag <= 120 and m.coins >= 20,"Rookie unable to contribute")
		else:
			check(m.blue > 0 and m.red > 0,"Both teams should show autonomous scoring")
	else:
		check(m.checkpoint == 17,"Incomplete course")
	print("Route %d %s rookie=%s active=%s ended after %.1f s. First pickup %.1f s, Blue %d, Red %d, coins %d." % [layout,mode,rookie,run,m.elapsed,took_flag,m.blue,m.red,m.coins])
