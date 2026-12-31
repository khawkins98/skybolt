extends SceneTree

## Rules for the Zombie Run race and for the gear in Capture the Flag.
const Track = preload("res://track.gd")
const Match = preload("res://match.gd")
const FlagRound = preload("res://flag_round.gd")
const FlagCombat = preload("res://flag_combat.gd")
const Runner = preload("res://runner.gd")
const Race = preload("res://race.gd")
const STEP := 1.0 / 60.0
const IDLE := Vector2.ZERO
const NORTH := Vector2.UP

var checks := 0
var errors := 0
var cues: Array[String] = []

func _init() -> void:
	var run := Track.new("run", 1248)
	var flag := Track.new("flag", 1248)
	_looks(run)
	_hearts(run)
	_rivals_hit_back(run)
	_food(run)
	_places(run)
	_borders(run)
	_cell_cues(run, flag)
	_blazes(run)
	_endermen(run)
	_giant_moment(run)
	_autopilot()
	_fortresses()
	_boss_battle(run)
	_lives(flag)
	_flag_gear(flag)
	_archery(flag)
	_mountains()
	print("Skybolt race: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _on_cue(key: String, _message: String, _actor: Runner) -> void:
	cues.append(key)

## A race with every gate open and nobody else near the player.
func _match_at(t: Track, z: float, easy := true) -> Match:
	var m := Match.new(t, easy)
	for gate in range(1, 19):
		m.unlocked_gates[gate] = true
	m.defeated_bosses["warden"] = true
	m.checkpoint = int(-z / 200.0)
	m.teleport(0.0, z)
	# Arriving in a new dimension sends in new monsters, so let that happen first.
	m.tick(STEP, IDLE, false, false)
	m.teleport(0.0, z)
	for a in m.runners:
		if a.zombie:
			a.reset_to(t.ground(0.0, z + 40.0))
			a.stun = 30.0
			m.race.dress(m, a)
		elif a.id > 0:
			a.reset_to(t.ground(-10.0 + 6.0 * a.id, z + 20.0))
	m.player.safe = 0.0
	m.race._next_moment = 1000.0
	cues.clear()
	m.cue.connect(_on_cue)
	return m

func _looks(t: Track) -> void:
	# A different roster can choose the monsters without changing slot IDs.
	var custom := _match_at(t, -500.0)
	var mob := custom.runners[7]
	custom.giant_zombie().giant = false
	mob.giant = true
	check(custom.giant_zombie() == mob, "Find the active giant by role in a changed roster")
	mob.giant = false
	custom.race._start_moment(custom)
	check(custom.giant_zombie() == null and custom.race.moment == 0.0, "Skip giant chases when the roster has none")
	mob.starts_as_creeper = true
	for phase in [[-500.0, "creeper"], [-2300.0, "blaze"], [-3100.0, "enderman"], [-500.0, "creeper"]]:
		mob.pos.z = phase[0]
		custom.race.dress(custom, mob)
		check(mob.look == phase[1], "Monster changes use the roster across dimensions")
	for spot: Array in [[-500.0, ["zombie", "creeper"]], [-2300.0, ["piglin", "blaze"]], [-3100.0, ["enderman"]]]:
		var m := _match_at(t, spot[0])
		var seen := {}
		for a in m.runners:
			if a.zombie and not a.giant:
				seen[a.look] = a.name
		var expected: Array = spot[1]
		check(seen.size() == expected.size() and expected.all(func(look): return seen.has(look)), "Monsters at %d m should be %s, not %s" % [-spot[0], expected, seen.keys()])
		check(m.runners.all(func(a): return not a.creeper or spot[0] == -500.0), "Creepers stay in the Overworld")

func _hearts(t: Track) -> void:
	var m := _match_at(t, -300.0)
	for i in m.squad:
		check(m.runners[i].hp == 3 and m.runners[i].max_hp == 3, "%s starts with three hearts" % m.runners[i].name)
	# A zombie takes one heart and the player keeps running.
	var zombie := m.runners[4]
	for i in 30:
		m.tick(STEP, NORTH, false, false)
	zombie.reset_to(m.player.pos + Vector3(0.3, 0, -0.6))
	m.tick(STEP, NORTH, false, false)
	check(m.player.hp == 2 and not m.player.knocked_out, "A zombie takes exactly one heart")
	var before := m.player.pos.z
	for i in 60:
		m.tick(STEP, NORTH, false, false)
	check(before - m.player.pos.z > 8.0 and m.player.hp == 2, "The player keeps running after a hit, with time to get clear")
	# A Creeper's blast takes one heart from everyone close by.
	m = _match_at(t, -300.0)
	var creeper := m.runners[6]
	var pip := m.runners[1]
	creeper.reset_to(m.player.pos + Vector3(2.0, 0, 0))
	pip.reset_to(m.player.pos + Vector3(-2.0, 0, 0))
	pip.stun = 5.0
	creeper.creeper_fuse = STEP
	m.race.step(m, creeper, STEP)
	check(m.player.hp == 2 and pip.hp == 2 and "creeper_boom" in cues, "A Creeper blast costs each nearby racer one heart")
	# The player can hit a rival three times. Then the rival waits for a gate.
	m = _match_at(t, -300.0)
	pip = m.runners[1]
	var purse := m.coins
	for hit in 3:
		pip.reset_to(m.player.pos + Vector3(0.0, 0, -2.0))
		pip.safe = 0.0
		pip.strike_cd = 100.0
		m.player.swing = 0.0
		m.tick(STEP, IDLE, false, false, true, false, NORTH)
		check(pip.hp == 2 - hit, "Hit %d leaves Pip with %d hearts" % [hit + 1, 2 - hit])
	check(pip.knocked_out and "rival_out" in cues and m.coins == purse + 6 and m.jailed_names().is_empty(), "A rival with no hearts is out until the next gate and needs no rescue")
	m.teleport(0.0, -402.0)
	m.tick(STEP, NORTH, false, false)
	check(not pip.knocked_out and pip.hp == 3 and pip.pos.z < -340.0, "The rival is back at the next gate with three hearts")
	# Armour soaks up a hit first, for rivals too.
	pip.armor_plates = 1
	pip.safe = 0.0
	m.race.hurt(m, pip, m.player, "Lucian")
	check(pip.hp == 3 and pip.armor_plates == 0, "A rival's armour blocks one hit")

func _rivals_hit_back(t: Track) -> void:
	for easy in [true, false]:
		var m := _match_at(t, -300.0, easy)
		var nova := m.runners[2]
		nova.reset_to(m.player.pos + Vector3(1.8, 0, -0.6))
		nova.strike_cd = 0.0
		var warned := false
		for i in 120:
			m.tick(STEP, NORTH, false, false)
			warned = warned or (nova.windup > 0.0 and m.player.hp == 3)
			if m.player.hp < 3:
				break
		check(warned and m.player.hp == 2, "A rival warns before a swing that takes one heart (rookie=%s)" % easy)
		check(m.player.safe > 3.0, "Nobody can chain hits on the player")
	var m := _match_at(t, -300.0)
	m.player.hp = 1
	var jet := m.runners[3]
	jet.reset_to(m.player.pos + Vector3(1.8, 0, -0.6))
	jet.strike_cd = 0.0
	check(m.race._rival_foe(m, jet) != m.player, "Rivals leave a Rookie's last heart alone")
	jet.strike_cd = 0.0
	m.race._start_moment(m)
	check(m.race._rival_foe(m, jet) == null, "Rivals stop fighting while the giant fills the screen")

func _food(t: Track) -> void:
	var kinds := {}
	for item in t.items:
		if Match.FOOD.has(item.kind):
			kinds[item.kind] = kinds.get(item.kind, 0) + 1
	check(kinds.size() == 3 and kinds.values().all(func(n): return n >= 5), "Apples, bread and chicken are all along the road: %s" % kinds)
	for kind: String in Match.FOOD:
		var m := _match_at(t, -300.0)
		m.player.hp = 1
		m._eat(m.player, kind)
		check(m.player.hp == 1 + int(Match.FOOD[kind]), "%s heals %d" % [kind, Match.FOOD[kind]])
		m.player.hp = 3
		var purse := m.coins
		m._eat(m.player, kind)
		check(m.player.hp == 3 and m.coins == purse + 3, "%s is worth coins when hearts are full" % kind)
	# Walking over it is enough.
	var m := _match_at(t, -300.0)
	for item in m.items:
		if item.kind == "bread":
			m.teleport(item.pos.x, item.pos.z + 2.0)
			m.player.hp = 1
			for i in 30:
				m.tick(STEP, NORTH, false, false)
			check(item.taken and m.player.hp >= 2 and "eat" in cues, "Running over bread heals a heart")
			break

func _places(t: Track) -> void:
	var m := _match_at(t, -300.0)
	for i in range(1, 4):
		m.runners[i].reset_to(t.ground(-8.0 + 4.0 * i, -300.0 - 5.0 * i))
	check(m.race.standings(m).map(func(a): return a.id) == [3, 2, 1, 0] and m.race.place(m) == 4, "Places follow distance along the course")
	m.runners[3].knocked_out = true
	check(m.race.place(m) == 3, "A rival who is out drops behind the player")
	m.teleport(0.0, -340.0)
	check(m.race.finish(m) == Race.PRIZES[0] and m.race.finish_place == 1, "First place earns the biggest prize")
	# Crossing the line with no pending boss must still award the placement once.
	m = _match_at(t, -3400.0)
	m.defeated_bosses["dragon"] = true
	m.player.reset_to(t.ground(0.0, t.gate_z(t.finish_gate())))
	var before := m.coins
	m.course_events.advance(m)
	m.course_events.advance(m)
	check(m.done and m.race.finish_place == 1 and m.coins == before + Race.PRIZES[0], "A finish without a quiz pays once")
	# Rivals keep up with a steady runner, and nobody disappears.
	m = _match_at(t, -20.0)
	var close := 0
	for i in 1500:
		m.tick(STEP, NORTH, false, false)
		m.player.hp = 3
		if not m.active_encounter.is_empty():
			m.encounter_correct()
		if i > 600 and i % 60 == 0:
			for k in range(1, 4):
				close += int(absf(m.runners[k].pos.z - m.player.pos.z) < 45.0)
	check(close >= 36, "Rivals stay near the player for a real race (%d of 45)" % close)

## Step over a border with one heart left and the giant far off.
func _cross(m: Match, z: float) -> void:
	m.player.hp = 1
	m.race._next_moment = 1000.0
	m.teleport(0.0, z)
	m.tick(STEP, IDLE, false, false)

func _borders(t: Track) -> void:
	var nether := -20.0
	while t.giant_era(nether) == 0:
		nether -= 1.0
	var end := nether
	while t.giant_era(end) == 1:
		end -= 1.0
	# A replay on the same course has to welcome the runner again.
	for launch in 2:
		var m := _match_at(t, nether + 8.0)
		var mob := m.runners[4]
		_cross(m, nether - 4.0)
		check(m.giant_era() == 1 and cues.count("stage_shift") == 1 and m.player.hp == 3 and m.race._next_moment <= 6.0 and mob.spawn_fade > 0.0,
			"Reaching the Nether heals, warns, sends new monsters and hurries the giant (launch %d)" % launch)
		for trip in 3:
			_cross(m, nether + 8.0)
			check(m.giant_era() == 0 and m.giant_zombie().giant_era == 0, "Walking back meets the Overworld giant")
			mob.spawn_fade = 0.0
			_cross(m, nether - 4.0)
			check(m.giant_era() == 1 and m.giant_zombie().giant_era == 1, "Walking on meets the Nether giant")
			check(cues.count("stage_shift") == 1 and m.player.hp == 1 and m.race._next_moment > 900.0 and mob.spawn_fade == 0.0,
				"Crossing a known border again changes nothing (trip %d)" % trip)
		_cross(m, end - 4.0)
		check(m.giant_era() == 2 and cues.count("stage_shift") == 2 and m.player.hp == 3, "The End still gets its own welcome")

func _cell_cues(run: Track, flag: Track) -> void:
	for entry in [[run, "turbo"], [run, "aegis"], [flag, "turbo"]]:
		var m := Match.new(entry[0], true)
		m.cue.connect(_on_cue)
		cues.clear()
		m._collect_item_for(m.player, {"kind": entry[1], "taken": false})
		check(cues.count(entry[1]) == 1 and "pad" not in cues, "%s has its own cue in %s" % [entry[1], m.mode])

func _blazes(t: Track) -> void:
	var m := _match_at(t, -2300.0)
	var blaze := m.runners[6]
	blaze.stun = 0.0
	blaze.reset_to(m.player.pos + Vector3(0, 0, -18.0))
	m.race.dress(m, blaze)
	blaze.fire_cd = 0.0
	for i in 400:
		m.tick(STEP, IDLE, false, false)
		if m.player.hp < 3:
			break
	check("fireball" in cues and "fire_hit" in cues and m.player.hp == 2, "A Blaze's fireball takes one heart")
	# A jump clears the next one.
	m = _match_at(t, -2300.0)
	m.race.fireballs.append({"pos": m.player.pos + Vector3(0, 0.9, -7.0), "vel": Vector3(0, 0, 11.0), "owner": 6, "left": 3.0})
	for i in 70:
		m.tick(STEP, IDLE, m.race.fireballs.size() > 0 and m.race.fireballs[0].pos.z > m.player.pos.z - 4.2, false)
	check(m.player.hp == 3 and "jumpFX" in cues, "A well-timed jump clears a fireball")
	# Beat a Blaze up close, pick up its rod and throw fire.
	m = _match_at(t, -2300.0)
	blaze = m.runners[6]
	blaze.reset_to(m.player.pos + Vector3(0, 0, -2.2))
	m.tick(STEP, IDLE, false, false, true, false, NORTH)
	check(blaze.flung > 0.0 and m.race.drops.size() == 1, "A beaten Blaze drops its rod")
	for i in 60:
		m.tick(STEP, NORTH, false, false)
	check(m.player.rod == Race.ROD_SHOTS and "rod_get" in cues and m.player.held_kind() == "rod", "The rod flies to the player's hand")
	var piglin := m.runners[4]
	piglin.reset_to(m.player.pos + Vector3(1.0, 0, -16.0))
	piglin.stun = 5.0
	m.player.swing = 0.0
	m.tick(STEP, IDLE, false, false, true, false, NORTH)
	check(m.player.rod == Race.ROD_SHOTS - 1, "Throwing fire uses one shot")
	for i in 40:
		m.tick(STEP, IDLE, false, false)
	check(piglin.flung > 0.0 or piglin.pos.y < 0.0 or "fire_hit" in cues, "Thrown fire finds a piglin 16 m away")

func _endermen(t: Track) -> void:
	var m := _match_at(t, -3050.0)
	var walker := m.runners[4]
	walker.stun = 0.0
	walker.reset_to(m.player.pos + Vector3(6.0, 0, 12.0))
	var jumps := 0
	var nearest := INF
	for i in 1200:
		var was := walker.flat()
		m.player.safe = 5.0
		m.race._teleport(m, walker, STEP)
		if walker.flat().distance_to(was) > 2.0:
			jumps += 1
			nearest = minf(nearest, walker.flat().distance_to(m.player.flat()))
			check(t.height_at(walker.pos.x, walker.pos.z) > Track.VOID and walker.spawn_fade > 0.0, "An Enderman lands on the road and fades in first")
	check(jumps >= 3 and nearest > 4.0, "Endermen teleport but never onto the player (%d times, nearest %.1f m)" % [jumps, nearest])

func _giant_moment(t: Track) -> void:
	for z: float in [-240.0, -2230.0, -3030.0]:
		var m := _match_at(t, z)
		m.player.armor_plates = 0
		m.race._next_moment = 0.0
		for i in 120:
			m.tick(STEP, NORTH, false, false)
			if m.giant_moment():
				break
		check(m.giant_moment() and "giant_moment" in cues, "The giant catches up on a clear road at %d m" % -z)
		var start := m.player.pos.z
		var full := 0
		while m.giant_moment() and m.elapsed < 60.0:
			# Even with no keys held the runner keeps going.
			m.tick(STEP, Vector2.DOWN, false, false)
			full += int(m.giant_turn() > 0.99)
			if not m.giant_moment():
				break
			check(m.player.hp == 3 and m.runners.all(func(a): return a.giant or not a.zombie or a.pos.y < -40.0), "Nothing can hurt the player while the camera faces them")
			if errors > 10:
				return
		check(full * STEP > 2.5 and m.giant_turn() == 0.0, "The giant fills the picture for a few seconds, then the camera comes back")
		check(start - m.player.pos.z > 40.0, "The runner keeps running through the giant moment")
		check(m.giant_zombie().pos.z - m.player.pos.z > 20.0 and m.player.safe > 1.0 and "giant_lost" in cues, "Afterwards the giant is well behind and the player has a head start")
	# No moment starts with a locked gate ahead, in a maze or in a cave.
	var m := Match.new(t, true)
	m.teleport(0.0, -740.0)
	m.player.velocity = Vector2(0.0, -15.0)
	check(not m.race._runway(m), "No giant moment right before a locked gate")
	for zone in t.zones:
		if zone.kind in ["maze", "cave"]:
			var inside := _match_at(t, zone.z)
			inside.player.velocity = Vector2(0.0, -15.0)
			check(not inside.race._runway(inside), "No giant moment inside a %s" % zone.kind)

## Start giant moments all along several courses. Nobody may fall or get stuck.
func _autopilot() -> void:
	for layout in [7, 1248]:
		var t := Track.new("run", layout)
		var stuck: Array[int] = []
		var tried := 0
		for z in range(-220, -3400, -170):
			for x: float in [-10.0, 0.0, 10.0]:
				var m := _match_at(t, z)
				m.teleport(x, z)
				m.player.velocity = Vector2(0.0, -15.0)
				if not m.race._runway(m) or t.blocks_at(x, z).any(func(b): return m._inside(x, z, b)):
					continue
				tried += 1
				m.race._start_moment(m)
				var from := m.player.pos.z
				while m.giant_moment():
					m.tick(STEP, IDLE, false, false)
				if from - m.player.pos.z < 38.0 or "splash" in cues or m.player.hp < 3:
					stuck.append(roundi(-z))
		check(tried > 12 and stuck.is_empty(), "The runner finds the way on layout %d (tried %d, stuck at %s)" % [layout, tried, stuck])

func _fortresses() -> void:
	for layout in [0, 7, 1248]:
		var t := Track.new("run", layout)
		check(t.fortresses.size() == 15, "Every Nether district has floating fortresses")
		for fort in t.fortresses:
			check(t.zones[fort.zone].kind == "nether" and fort.y - t.height_at(0.0, fort.z) > 15.0, "Fortresses float high above the Nether road")
			check(absf(fort.z - t.zones[fort.zone].z) + fort.d * 0.5 <= 100.0, "A fortress stays inside its own district")
	check(Track.new("adventure", 7).fortresses.is_empty() and Track.new("flag", 7).fortresses.is_empty(), "Only Zombie Run has the floating fortresses")

func _boss_battle(t: Track) -> void:
	# The runners are already teammates on the way to the boss.
	var m := _match_at(t, -2954.0)
	m.boss_rush = true
	var pip := m.runners[1]
	pip.reset_to(m.player.pos + Vector3(0, 0, -2))
	pip.strike_cd = 0.0
	var purse := m.coins
	check(m.race._rival_foe(m, pip) == null, "Pip leaves the player alone in Boss Battle")
	m.player.armor_plates = 3
	check(not m.race.hurt(m, m.player, pip, pip.name) and m.player.armor_plates == 3, "Friendly hits cannot use up the player's armor")
	m.race.attack(m, m.player, NORTH)
	check(pip.hp == 3 and m.coins == purse and m.tags == 0, "Swinging at Pip costs no hearts and earns no rewards")
	var monster := m.runners[4]
	monster.reset_to(pip.pos + Vector3(0, 0, -2))
	check(m.race._rival_foe(m, pip) == monster, "Pip still attacks nearby monsters")
	check(m.race.hurt(m, m.player, monster, monster.name) and m.player.armor_plates == 2, "Monsters can still hit the player")
	monster.reset_to(m.player.pos + Vector3(2, 0, -8))
	m.player.rod = 1
	m.race.attack(m, m.player, NORTH)
	for i in 16:
		m.race._update_fireballs(m, STEP)
	check(pip.hp == 3 and monster.flung > 0.0, "A rod shot passes through Pip to hit the monster")

	m = Match.new(t, true)
	m.boss_rush = true
	m.teleport(0.0, -2995.0)
	m.tick(STEP, IDLE, false, false)
	check(m.active_encounter.get("kind", "") == "boss", "The Deep Warden still guards Gate 15")
	var taken := m.encounter_wrong()
	check(taken != "" and m.jailed_names() == [taken], "A wrong answer still sends a teammate to Sky Jail")
	check(m.encounter_correct().revived_name == taken and m.jailed_names().is_empty(), "A right answer still frees them")

func _lives(t: Track) -> void:
	for easy in [true, false]:
		var m := Match.new(t, easy)
		m.cue.connect(_on_cue)
		cues.clear()
		check(m.player.hp == 3 and m.player.max_hp == 3, "The player has three lives in Capture the Flag")
		m.teleport(0.0, 0.0)
		m.player.sword_tier = 2
		m.player.arrows = 6
		FlagRound.give_flag(m, -1, m.player)
		m.blue = 1
		for hit in 3:
			m.player.safe = 0.0
			m.player.stun = 0.0
			FlagCombat.bolt_hit(m, m.runners[6], m.player, Vector2.DOWN)
			if hit < 2:
				check(m.player.hp == 2 - hit and m.player.sword_tier == 2, "Each hit costs one life and keeps the gear")
		check("ko_player" in cues and m.player.hp == 3 and m.player.pos.distance_to(m.player.respawn) < 0.5, "Losing all three lives starts the player again at the castle")
		check(m.player.sword_tier < 2 and m.player.arrows == 0 and m.player.guard == 0.0 and not m.player.carry, "The collected gear is lost")
		check(m.blue == 1, "The score stays the same")
		m.player.hp = 1
		m.teleport(0.0, 0.0)
		for i in 1800:
			m.player.safe = 1.0
			m.player.advance_timers(0.0)
		check(m.player.hp == 1, "Lives do not grow back by themselves")
		m._eat(m.player, "apple")
		check(m.player.hp == 2, "An apple gives a life back")

func _flag_gear(t: Track) -> void:
	var m := Match.new(t, true)
	m.cue.connect(_on_cue)
	cues.clear()
	for i in range(1, 4):
		m.runners[i].reset_to(t.ground(38.0, 250.0))
	for i in [5, 6, 7]:
		m.runners[i].reset_to(t.ground(-38.0, -250.0))
	var foe := m.runners[4]
	# Shield.
	m.teleport(0.0, 0.0)
	m.player.safe = 0.0
	m.player.guard = Match.GUARD_TIME
	for guarded in [true, false]:
		m.player.guard = Match.GUARD_TIME if guarded else 0.0
		m.player.safe = 0.0
		m.bolts.append({"pos": m.player.pos + Vector3(0.0, 1.1, -3.0), "vel": Vector2.DOWN * 40.0, "rise": 0.0, "side": foe.side, "owner_id": foe.id, "life": 0.5})
		for i in 12:
			FlagCombat.update_bolts(m, STEP)
		check(m.player.hp == (3 if guarded else 2), "A bolt costs a life only without the shield (guarded=%s)" % guarded)
	m.player.guard = Match.GUARD_TIME
	m.player.stun = 0.0
	m.player.advance_timers(Match.GUARD_TIME + 0.1)
	check(m.player.guard == 0.0, "The shield runs out")
	# Sword: two hearts and a long flight.
	m.player.sword_tier = 2
	foe.reset_to(m.player.pos + Vector3(0, 0, -2.4))
	foe.safe = 0.0
	foe.hp = 3
	var from := foe.flat()
	m.tick(STEP, IDLE, false, false, true, false, NORTH)
	check(foe.hp == 1, "The sword takes two hearts")
	for i in 40:
		m.tick(STEP, IDLE, false, false)
	check(foe.flat().distance_to(from) > 5.0, "The sword sends a rival flying")
	# No arrows, no shot. A bow on the ground brings some.
	m.player.fire_cd = 0.0
	m.player.swing = 0.0
	m.player.stun = 0.0
	check(not m.shoot(NORTH), "The bow needs arrows")
	for item in m.items:
		if item.kind == "bow":
			m.player.reset_to(m._lift_above_blocks(t.ground(item.pos.x, item.pos.z)))
			m.tick(STEP, IDLE, false, false)
			check(m.player.arrows == Match.FLAG_ARROWS and "quiver" in cues, "Picking up the bow brings %d arrows" % Match.FLAG_ARROWS)
			var messages: Array[String] = []
			m.cue.connect(func(_key, msg, _actor): messages.append(msg))
			item.taken = false
			m.player.arrows = Match.QUIVER
			m._collect_items()
			check(not item.taken, "A full quiver leaves the mountain bow for later")
			m.player.arrows -= 1
			m._collect_items()
			check(item.taken and m.player.arrows == Match.QUIVER and messages.back().contains("+1 arrow."), "The mountain bow reports the one arrow that fits")
			break

## Arrows from a mountain top, aimed well at rivals weaving across the grass.
func _archery(t: Track) -> void:
	var shots := 0
	var hits := 0
	for item in t.items:
		if item.kind != "bow":
			continue
		for k in 16:
			var way := Vector2.from_angle(TAU * k / 16.0) * (14.0 if k % 2 else 24.0)
			var spot := t.ground(item.pos.x + way.x, item.pos.z + way.y)
			if spot.y <= Track.VOID:
				continue
			var m := Match.new(t, true)
			for i in range(1, 8):
				m.runners[i].reset_to(t.ground(38.0 if i < 4 else -38.0, 250.0 if i < 4 else -250.0))
			var foe := m.runners[4 + k % 4]
			m.player.reset_to(m._lift_above_blocks(t.ground(item.pos.x, item.pos.z)))
			foe.reset_to(spot)
			for i in 90:
				m.player.safe = 1.0
				if i == 30:
					foe.safe = 0.0
					m.player.arrows = 1
					check(m.shoot(foe.flat() - m.player.flat()), "The bow shoots from the top")
				m.tick(STEP, IDLE, false, false)
			shots += 1
			hits += int(foe.hp < foe.max_hp)
	check(shots > 16 and hits >= shots * 0.85, "Well-aimed arrows from the top hit running rivals (%d of %d)" % [hits, shots])

## Every mountain can be climbed with plain jumps, and its prize is on top.
func _mountains() -> void:
	for layout in [7, 1248]:
		var t := Track.new("flag", layout)
		var peaks := {}
		for b in t.blocks:
			if b.kind == "mound":
				var at := Vector2(b.x, b.z)
				if not peaks.has(at) or peaks[at].h < b.h:
					peaks[at] = b
		check(peaks.size() == 6, "Six little mountains on layout %d" % layout)
		var prizes := {}
		for at: Vector2 in peaks:
			var peak: Dictionary = peaks[at]
			for side in [-1.0, 1.0]:
				var m := Match.new(t, true)
				for i in range(1, m.runners.size()):
					m.runners[i].stun = 1000.0
					m.runners[i].pos.x = 53.0
				m.teleport(at.x, at.y + side * 8.6)
				m.player.safe = 60.0
				var top := false
				for i in 420:
					var toward := Vector2(0.0, -side) if absf(m.player.pos.z - at.y) > 0.6 else IDLE
					m.tick(STEP, toward, m.player.air == 0.0 and i % 6 == 0, false)
					top = top or (m.player.air == 0.0 and absf(m.player.pos.y - peak.y - peak.h) < 0.2)
					if top and m.items_collected > 0:
						break
				check(top, "Mountain at %s can be climbed from side %d on layout %d" % [at, side, layout])
				check(m.items_collected > 0, "The prize at %s is within reach on top" % at)
			for item in t.items:
				if Vector2(item.pos.x, item.pos.z).distance_to(at) < 0.5:
					prizes[item.kind] = true
		check(prizes.has("sword") and prizes.has("bow") and prizes.has("guard"), "Sword, bow and shield wait on the mountains")
