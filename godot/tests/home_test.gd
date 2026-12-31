extends SceneTree

## Exercise Q through the fixed-step simulation. Leave monsters out so a
## failed crossing means steering, collision or an unwelcome interruption.
const Track = preload("res://track.gd")
const Match = preload("res://match.gd")
const Guide = preload("res://adventure_guide.gd")
const AdventureMap = preload("res://adventure_map.gd")
const STEP := 1.0 / 60.0

var checks := 0
var errors := 0

class BosslessMatch extends Match:
	func has_bosses() -> bool:
		return false

func _init() -> void:
	for seed_id in [1, 1248]:
		var track := Track.new("adventure", seed_id)
		var sim := Match.new(track, true)
		sim.runners.resize(1)
		for place in track.places:
			if place.zone == 0 or "--full" in OS.get_cmdline_user_args():
				_return_from(sim, place.pos)
		# Behind a cottage, across the classroom and traders, then behind
		# the divider halfway down the Treasure Wing.
		for point in [Vector2(24, -26), Vector2(-33, -70), Vector2(34, -112),
				Vector2(track.adventure_trail_side(1) * 20.1, -294)]:
			_return_from(sim, track.ground(point.x, point.y))
		_district_choices(sim)
		_pin_trips(track)
		_skipped_warden(track)
		_bossless_finish(track)
		_free_roam_finish(track)
	print("Skybolt home: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(message)

func _interrupted(sim: Match) -> bool:
	if not sim.active_stall.is_empty():
		sim.close_stall()
		return true
	# Walking near a book is optional. Only a real stop interrupts Q.
	return not sim.active_encounter.is_empty()

func _district_choices(sim: Match) -> void:
	var game := {
		"sim": null, "mode": "adventure", "track": sim.track, "exploring": true,
		"active_zone": 0, "travel_seen": [sim.track.zones[0].name], "map_hint_zone": 2, "marked_place": -1
	}
	check(AdventureMap.district_action(game, 0) == "directions_0", "Even a known district is only a preview before starting")
	check(AdventureMap.directions(game).contains("01"), "Preview explains where play starts")
	game.sim = sim
	check(AdventureMap.district_action(game, 0) == "warp0", "Free roam offers travel to a visited district")
	check(AdventureMap.district_action(game, 2) == "directions_2", "An unknown district offers directions instead of travel")
	check(AdventureMap.directions(game).contains("Q"), "An unvisited district ahead can be reached by holding Q")
	game.marked_place = 1
	check(AdventureMap.directions(game).contains("pin"), "A star pin takes precedence over following the road")
	game.active_zone = 3
	check(AdventureMap.directions(game).contains("back"), "Directions point back to earlier districts")
	game.exploring = false
	check(AdventureMap.district_action(game, 0) == "directions_0", "Regular play never offers fast travel")

func _return_from(sim: Match, point: Vector3) -> void:
	var guide := Guide.new()
	sim.teleport(point.x, point.z)
	check(sim.player.pos.is_equal_approx(point), "Blocked test start at %s" % point)
	for tick in 1260:
		sim.tick(STEP, guide.follow_road(sim), false, false)
		if _interrupted(sim):
			check(false, "Unexpected stop on the road from %s" % point)
			return
		if absf(sim.player.pos.x) <= 4.5:
			break
	check(absf(sim.player.pos.x) <= 4.5 and sim.player.resets == 0,
			"Could not steer home from %s, stopped at %s" % [point, sim.player.pos])

func _pin_trips(track: Track) -> void:
	var sim := Match.new(track, true)
	sim.runners.resize(1)
	var guide := Guide.new()
	var spawn := sim.player.pos
	for id in [0, 2]:
		sim.teleport(spawn.x, spawn.z)
		guide.cancel()
		_visit(sim, guide, id)
	# The same guide must immediately change course when the marker changes.
	_visit(sim, guide, 0)
	_visit(sim, guide, 1)
	# Starting flush with the fountain or a stall puts the runner inside
	# the planner's clearance margin, but outside the actual solid.
	for p in [Vector2(-12.0, -96.5), Vector2(-21.1, -112.0), Vector2(21.1, -112.0)]:
		sim.teleport(p.x, p.y)
		check(sim.player.flat().is_equal_approx(p), "Village fixture obstructs test start at %s" % p)
		guide.cancel()
		_visit(sim, guide, 2 if p.x < 0 else 0)
	if "--full" in OS.get_cmdline_user_args():
		for zone in range(1, track.zones.size()):
			sim.teleport(0.0, -zone * track.checkpoint_spacing - 25.0)
			guide.cancel()
			for offset in [0, 2, 1, 3]:
				_visit(sim, guide, zone * 4 + offset)

func _visit(sim: Match, guide: Guide, id: int) -> void:
	var site: Vector3 = sim.track.places[id].pos
	var point := Vector2(site.x, site.z)
	var start := sim.player.flat()
	for tick in 1800:
		sim.tick(STEP, guide.follow_road(sim, id), false, false)
		if sim.player.flat().distance_to(point) <= Track.SITE_RADIUS:
			break
		if _interrupted(sim):
			check(false, "Unexpected stop on the way to %s" % point)
			return
	check(sim.player.flat().distance_to(point) <= Track.SITE_RADIUS and sim.found_places.has(id),
			"Could not walk from %s to %s, stopped at %s" % [start, point, sim.player.flat()])

func _skipped_warden(track: Track) -> void:
	var sim := Match.new(track, true)
	sim.runners.resize(1)
	var guide := Guide.new()
	sim.teleport(46.0, -1792.0)
	var goal := Guide.objective(sim)
	check(goal.name == "Deep Warden" and goal.target.z == -1590.0, "Objective points back to the skipped boss")
	for tick in 1800:
		sim.tick(STEP, guide.follow_road(sim), false, false)
		if not sim.active_encounter.is_empty() or sim.done:
			break
	check(sim.active_encounter.get("boss") == "warden", "Hold Q brings the player to the skipped boss")
	sim.explore = true
	sim.teleport(0.0, -1730.0)
	guide.cancel()
	check(guide.follow_road(sim).y < 0.0, "Free roam ignores unfinished bosses")

func _bossless_finish(track: Track) -> void:
	var sim := BosslessMatch.new(track, true)
	sim.runners.resize(1)
	var guide := Guide.new()
	var gate := track.gate_z(track.warden_gate())
	sim.teleport(0.0, gate + 30.0)
	check(Guide.objective(sim).target.z == gate, "With no Warden the arrow points at the gate")
	var target := Vector2(0, gate - 30.0)
	var path := Guide.HomePath.find(sim, target, true)
	check(not path.is_empty() and path == Guide.HomePath.find(sim, target, false),
			"Side trips need no detour around an empty gate")
	sim.teleport(0.0, -track.course_length() + 50.0)
	var goal := Guide.objective(sim)
	check(goal.name == "Finish" and goal.target.z == -track.course_length(), "With no Dragon the arrow points at the finish")
	for tick in 360:
		sim.tick(STEP, guide.follow_road(sim), false, false)
		if sim.done or _interrupted(sim):
			break
	check(sim.done and sim.active_encounter.is_empty(), "Hold Q crosses the finish without turning back to an absent Warden")

func _free_roam_finish(track: Track) -> void:
	var sim := Match.new(track, false)
	sim.explore = true
	sim.runners.resize(1)
	sim.teleport(0.0, -track.course_length() + 50.0)
	var guide := Guide.new()
	sim.boosts.speed = 35.0
	for tick in 360:
		sim.tick(STEP, guide.follow_road(sim), false, false)
	check(sim.player.velocity.is_zero_approx() and sim.player.resets == 0 and
			absf(sim.player.pos.z + track.course_length()) < 6.0,
			"Free roam Q coasts to a safe stop before the far edge")
