extends SceneTree

## Travel both mirrored layouts with the real movement, pickups and boss gates.
## Leave out other runners to separate a blocked route from a combat setback.
const Track = preload("res://track.gd")
const Match = preload("res://match.gd")
const Guide = preload("res://adventure_guide.gd")
const STEP := 1.0 / 60.0

var checks := 0
var errors := 0

func _init() -> void:
	for layout in [1, 1248]:
		var track := Track.new("adventure", layout)
		_safe_road(track)
		_detours(track)
		_treasure_arrows(track)
		_open_valley(track)
		_discoveries(track)
		_coin_trails(track)
		if layout == 1248:
			_boss_gates(track)
			_boss_gates(Track.new("run", layout))
		if "--full" in OS.get_cmdline_user_args():
			_squad_run(track)
	print("Skybolt routes: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors < 25:
			push_error(message)

func _safe_road(track: Track) -> void:
	for block in track.blocks:
		check(absf(block.x) - block.w * 0.5 >= 5.0 + Match.BODY_RADIUS,
				"%s obstructs the road at z=%s" % [block.kind, block.z])
	for npc in track.npcs:
		check(absf(npc.pos.x) > 5.0 + 3.2, "%s interrupts the village road" % npc.name)
	var sim := Match.new(track, true)
	sim.runners.resize(1)
	var answers := 0
	for tick in 10000:
		sim.tick(STEP, Guide.road_direction(track, sim.player.pos), false, false)
		if sim.done or sim.player.stalled > 0.5 or not sim.active_stall.is_empty():
			break
		if not sim.active_encounter.is_empty():
			answers += 1
			sim.encounter_correct()
	check(sim.done and sim.player.resets == 0,
			"Road stopped on layout %d at %s" % [track.variant, sim.player.pos])
	check(answers == 7 and sim.defeated_bosses.has("warden") and sim.defeated_bosses.has("dragon"),
			"The route should reach both bosses before the finish")

# Keep the original positions as independent expectations for both courses.
func _boss_gates(track: Track) -> void:
	var adventure := track.mode == "adventure"
	var warden_z := -1600.0 if adventure else -3000.0
	var finish_z := -1800.0 if adventure else -3600.0
	var sim := Match.new(track, true)
	sim.runners.resize(1)
	if not adventure:
		check(sim._next_locked_gate_z() == -800.0, "Rivals stop at the first barrier before the bosses")
		for gate in Track.BARRIER_GATES:
			sim.unlocked_gates[gate] = true
	check(sim._next_locked_gate_z() == warden_z and sim._near_encounter_gate(warden_z), "Warden gate in " + track.mode)
	sim.player.pos = track.ground(0, warden_z + 10.1)
	sim.course_events.advance(sim)
	check(sim.active_encounter.is_empty(), "Warden stays idle until the approach in " + track.mode)
	if adventure:
		sim.player.pos = track.ground(12.1, warden_z)
		sim.course_events.advance(sim)
		check(sim.active_encounter.is_empty(), "Walk around the Warden through the woods")
	sim.player.pos = track.ground(0, warden_z - 10.0)
	sim.course_events.advance(sim)
	check(sim.active_encounter.get("gate") == (8 if adventure else 15) and sim.player.pos.z == (-1615.0 if adventure else -2990.0),
			"Approaching from behind stops on the right side in " + track.mode)
	for hit in 3:
		sim.encounter_correct()
	check(sim._next_locked_gate_z() == finish_z and sim._near_encounter_gate(finish_z), "Dragon gate in " + track.mode)
	sim.player.pos = track.ground(0, finish_z + 12.0)
	sim.course_events.advance(sim)
	check(sim.active_encounter.get("gate") == (9 if adventure else 18) and sim.active_encounter.get("boss") == "dragon",
			"The last gate starts the Dragon fight in " + track.mode)

func _detours(track: Track) -> void:
	var sim := Match.new(track, true)
	sim.runners.resize(1)
	for zone in track.zones.size():
		if zone in Track.CAMP_ZONES:
			continue
		var start := -zone * track.checkpoint_spacing
		var side := track.adventure_trail_side(zone)
		# Steer onto the gold bridge, then hold Q through both doors and back.
		sim.teleport(0.0, start - Track.WING_ENTRY)
		_walk_across(sim, side * Track.WING_X)
		for tick in 1200:
			sim.tick(STEP, Guide.road_direction(track, sim.player.pos), false, false)
			if sim.player.pos.z <= start - 187.0:
				break
		check(sim.player.pos.z <= start - 187.0 and absf(sim.player.pos.x) < 4.0,
				"Treasure Wing did not rejoin the road at gate %d, stopped at %s" % [zone + 1, sim.player.pos])
		sim.teleport(0.0, start - 100.0)
		_walk_across(sim, -side * 22.5)
		_walk_across(sim, 0.0)
	check(sim.player.resets == 0, "Fell off a detour")
	for block in track.blocks:
		if block.kind == "cracked_wall":
			check(sim.smashed_blocks.has(block.id), "Missed a door at z=%s" % block.z)
	check(sim.chests.size() == 18, "Expected three chests per dungeon")
	for chest in sim.chests:
		check(chest.opened, "Unreachable chest at %s" % chest.pos)

func _walk_across(sim: Match, x: float) -> void:
	var target := Vector2(x, sim.player.pos.z)
	for tick in 250:
		var delta := target - sim.player.flat()
		if delta.length() < 0.35:
			return
		sim.tick(STEP, delta.normalized(), false, false)
	check(false, "Crossing to %s blocked at %s" % [target, sim.player.pos])

# Follow just the optional objective from each entrance, with no preselected turns.
func _treasure_arrows(track: Track) -> void:
	for zone in track.zones.size():
		if zone in Track.CAMP_ZONES:
			continue
		var sim := Match.new(track, true)
		sim.runners.resize(1)
		sim.teleport(0.0, -zone * track.checkpoint_spacing - 1.0)
		if zone == 8:
			sim.defeated_bosses["warden"] = true
		for tick in 2000:
			var option := Guide.detour(sim)
			if not option.has("target"):
				break
			var target: Vector3 = option.target
			var delta := Vector2(target.x, target.z) - sim.player.flat()
			sim.tick(STEP, delta.normalized(), false, false)
		var result := Guide.detour(sim)
		check(result.get("opened") == 3 and not result.has("target") and sim.player.resets == 0,
				"Chest directions stopped at %s in district %d" % [sim.player.pos, zone + 1])

# A complete Rookie simulation with enemies. Classroom answers here are
# automatic. The integration suite exercises the actual question controls.
func _squad_run(track: Track) -> void:
	var sim := Match.new(track, true)
	for tick in 60 * 260:
		var direction := Guide.road_direction(track, sim.player.pos)
		sim.tick(STEP, direction, false, false, tick % 25 == 0, false, direction)
		if not sim.active_encounter.is_empty():
			sim.encounter_correct()
		if sim.done or not sim.active_stall.is_empty():
			break
	check(sim.done and sim.defeated_bosses.has("warden") and sim.defeated_bosses.has("dragon"),
			"Squad stopped at %s in world %d" % [sim.player.pos, track.variant])
	print("Adventure world %d in %.1f s, %d tags, %d Run Gold" % [track.variant, sim.elapsed, sim.tags, sim.run_gold])

# No guide, teleports, jumps or assists on this loop. Walk west out of town,
# travel north through the woods, cross a dungeon, then come back on the east.
func _open_valley(track: Track) -> void:
	var sim := Match.new(track, true)
	sim.explore = true
	sim.runners.resize(1)
	for target: Vector2 in [Vector2(0, -38), Vector2(-60, -38), Vector2(-46, -38),
			Vector2(-46, -238), Vector2(46, -238), Vector2(46, -38), Vector2(60, -38)]:
		for tick in 1150:
			var delta := target - sim.player.flat()
			if delta.length_squared() < 0.3:
				break
			sim.tick(STEP, delta.normalized(), false, false)
		check(sim.player.flat().distance_to(target) < 0.6,
				"Walking to %s stopped at %s on world %d" % [target, sim.player.pos, track.variant])
	check(sim.found_places.has(0) and sim.found_places.has(2) and sim.player.resets == 0,
			"The woods and village can be found on foot without a reset")
	check(not sim.done and sim.checkpoint == 0 and sim.active_encounter.is_empty(),
			"Crossing the valley in Free roam must not start a match")
	var names := {}
	for site in track.places:
		names[site.name] = true
		check(site.pos.y > Track.VOID and absf(site.pos.x) >= 55.0, "Destination missing beyond the old road")
	check(names.size() == 36, "All 36 landmarks have distinct names")
	for z in range(-1800, 1, 10):
		for x in [-127, -80, -45, 45, 80, 127]:
			check(track.height_at(x, z) > Track.VOID, "Missing ground at %d, %d" % [x, z])

func _discoveries(track: Track) -> void:
	var sim := Match.new(track, true)
	var place: Dictionary = track.places[0]
	sim.teleport(place.pos.x, place.pos.z)
	var previous := sim.run_gold
	for tick in 3:
		sim.tick(STEP, Vector2.ZERO, false, false)
	check(sim.found_places.has(place.id) and sim.run_gold == previous + 10, "A landmark pays once per trip")
	var another := Match.new(track, false)
	check(another.found_places.is_empty(), "A second adventure has fresh stars")
	sim.teleport(46, -1801)
	sim.tick(STEP, Vector2.ZERO, false, false)
	check(sim.active_encounter.is_empty() and not sim.done, "Exploring off road cannot trigger a remote boss or finish")
	sim.teleport(0, -1792)
	sim.tick(STEP, Vector2.ZERO, false, false)
	check(sim.active_encounter.is_empty() and not sim.done, "The dragon waits for the Warden")

# Walk out past the mapped stop and turn into the woods or cottage alley.
func _coin_trails(track: Track) -> void:
	var sim := Match.new(track, true)
	sim.explore = true
	sim.runners.resize(1)
	for place in track.places:
		if place.kind not in ["grove", "hamlet"]:
			continue
		sim.teleport(place.pos.x, place.pos.z)
		var treasure: Dictionary = sim.stars[place.stash]
		var point := Vector2(treasure.pos.x, treasure.pos.z)
		_walk_across(sim, point.x)
		for tick in 200:
			var delta := point - sim.player.flat()
			if delta.length_squared() < 0.25:
				break
			sim.tick(STEP, delta.normalized(), false, false)
		check(treasure.bonus and treasure.taken and sim.player.flat().distance_to(point) < 0.6,
				"Blocked coin trail at %s, stopped at %s" % [place.name, sim.player.pos])
