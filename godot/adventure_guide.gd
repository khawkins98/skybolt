extends RefCounted

## Adventure directions are in world X/Z until the HUD projects them into
## the current camera. Negative Z leads to the next gate.
const Track = preload("track.gd")
const Match = preload("match.gd")
const HomePath = preload("home_path.gd")
const LOOK_AHEAD := 5.0

var _path := PackedVector2Array()
var _next := 0
var _retry_at := 0.0
var _marked := -1

func cancel() -> void:
	_path.clear()
	_next = 0
	_retry_at = 0.0
	_marked = -1

func follow_road(sim: Match, marked_place: int = -1) -> Vector2:
	var track := sim.track
	if marked_place < 0 or marked_place >= track.places.size():
		marked_place = -1
	if _marked != marked_place:
		cancel()
		_marked = marked_place
	if _marked >= 0:
		var site: Vector3 = track.places[_marked].pos
		return _follow_path(sim, Vector2(site.x, site.z))

	var pos := sim.player.pos
	var zone := track.zone_index(pos.z)
	var missed_warden := not sim.explore and sim.has_bosses() and zone >= track.warden_gate() and not sim.defeated_bosses.has("warden")
	if absf(pos.x) <= 5.0:
		if not _path.is_empty():
			cancel()
		# Free roam has no finish screen. Coast to a stop on the final
		# approach, leaving room even for a dash already in progress.
		if sim.explore and pos.z <= -track.course_length() + 4.0:
			return Vector2.ZERO
		if missed_warden:
			return Vector2(-pos.x, LOOK_AHEAD).normalized()
		return road_direction(track, pos)
	# Inside the old treasure passage Q still brings the player through its
	# cracked doors. A return from farther out must follow the planned path.
	var local := -pos.z - zone * track.checkpoint_spacing
	var wing_x := pos.x * track.adventure_trail_side(zone)
	var wing := zone not in Track.CAMP_ZONES and wing_x >= 23.0 and wing_x <= 30.0 and local >= 18.0 and local < Track.WING_EXIT - 2.0
	if wing and _path.is_empty() and not missed_warden and sim.player.stalled < 0.15:
		return road_direction(track, pos)
	return _follow_path(sim, Vector2(0, pos.z))

func _follow_path(sim: Match, target: Vector2) -> Vector2:
	# Plan once when Q takes over. Replan after getting stuck, for example
	# when a dash or knockback pushes the runner behind a different wall.
	if (_path.is_empty() or sim.player.stalled > 0.15) and sim.elapsed >= _retry_at:
		_path = HomePath.find(sim, target, _marked >= 0)
		_retry_at = sim.elapsed + 0.45
		_next = 0
	var flat := sim.player.flat()
	while _next < _path.size() and flat.distance_squared_to(_path[_next]) < 1.15 * 1.15:
		_next += 1
	if _next < _path.size():
		return (_path[_next] - flat).normalized()
	return flat.direction_to(target)

# Hold Q to follow the road. It supplies ordinary movement only, so steering,
# collisions, oil, dash, combat, and pausing still use the same simulation.
static func road_direction(track: Track, pos: Vector3) -> Vector2:
	var zone := track.zone_index(pos.z)
	var local := -pos.z - zone * track.checkpoint_spacing
	var side := track.adventure_trail_side(zone)
	if zone not in Track.CAMP_ZONES:
		if pos.x * side > 18.0:
			# Stay on the treasure side of the divider until the far crossing.
			if local >= Track.WING_EXIT - 2.0:
				return Vector2(-side * LOOK_AHEAD, local - Track.WING_EXIT).normalized()
			return Vector2(Track.WING_X * side - pos.x, -LOOK_AHEAD).normalized()
		if absf(pos.x) > 15.0:
			return Vector2(-signf(pos.x), 0.0)
	var next_x := track.adventure_road_x(pos.z - LOOK_AHEAD)
	return Vector2(next_x - pos.x, -LOOK_AHEAD).normalized()

static func objective(sim: Match, marked_place: int = -1) -> Dictionary:
	var track := sim.track
	if marked_place >= 0 and marked_place < track.places.size():
		var pin: Dictionary = track.places[marked_place]
		return {"name": pin.name, "target": pin.pos}
	var pos := sim.player.pos
	var bosses := not sim.explore and sim.has_bosses()
	var zone := track.zone_index(pos.z)
	var gate := zone + 1
	var destination := track.gate_z(gate)
	var name := "Gate %d" % gate
	if zone in Track.CAMP_ZONES:
		name = track.zones[gate].name
	elif bosses and gate >= track.warden_gate() and not sim.defeated_bosses.has("warden"):
		name = "Deep Warden"
		destination = track.gate_z(track.warden_gate()) + Track.WARDEN_FRONT
	elif gate == track.finish_gate():
		name = "Finish"
		if bosses and not sim.defeated_bosses.has("dragon"):
			name = "Ender Dragon"
			destination += Track.DRAGON_FRONT
	elif gate in Track.CAMP_ZONES:
		name = track.zones[gate].name
	return {"name": name, "target": Vector3(0, pos.y, destination)}

# A nearby optional destination, separate from the main route. Guide the
# player through an entrance instead of pointing through the long divider.
static func detour(sim) -> Dictionary:
	var track: Track = sim.track
	var pos: Vector3 = sim.player.pos
	var zone := track.zone_index(pos.z)
	var camp := track.camp_index(pos.z)
	if camp >= 0:
		var nearest := INF
		var place: Dictionary = {}
		for npc in track.npcs:
			if int(npc.camp) != camp or npc.pos.z > pos.z + 7.0:
				continue
			var distance := pos.distance_squared_to(npc.pos)
			if distance < nearest:
				nearest = distance
				place = {"name": npc.name, "target": npc.pos}
		return place
	var side := track.adventure_trail_side(zone)
	var local := -pos.z - zone * track.checkpoint_spacing
	var opened := 0
	var total := 0
	var best := INF
	var return_path: Dictionary = {}
	var destination: Dictionary = {}
	var in_wing := pos.x * side > 18.0
	for chest in sim.chests:
		var point: Vector3 = chest.pos
		if track.zone_index(point.z) != zone:
			continue
		total += 1
		if chest.opened:
			opened += 1
			continue
		var label := "Chest"
		var cost := 0.0
		var wing_chest := point.x * side > 18.0
		if in_wing != wing_chest:
			# Approach the closest end of the divider. Once through, show the
			# chest itself. Prefer treasure on our side of the wall.
			var crossing := Track.WING_ENTRY if local < 100.0 else Track.WING_EXIT
			var bridge := Vector3(side * (15.0 if in_wing else 21.0), pos.y, -zone * track.checkpoint_spacing - crossing)
			cost = bridge.distance_to(point)
			if in_wing:
				return_path = {"name": "Back to road", "target": bridge}
				continue
			point = bridge
			label = "Gold path"
		var distance := pos.distance_to(point) + cost
		if distance < best:
			best = distance
			destination = {"name": label, "target": point}
	if destination.is_empty():
		destination = return_path
	destination["opened"] = opened
	destination["total"] = total
	return destination

static func screen_angle(camera: Camera3D, origin: Vector3, destination: Vector3) -> float:
	var delta := destination - origin
	delta.y = 0.0
	if delta.length_squared() < 0.001:
		return 0.0
	var start := camera.unproject_position(origin)
	var end := camera.unproject_position(origin + delta.normalized())
	return Vector2.UP.angle_to(end - start)
