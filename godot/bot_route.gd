extends RefCounted

## Adventure actors steer directly until they stop making progress. A blocked
## actor gets one small, temporary route. The normal mover still resolves
## terrain, damage, knockback and contact with other runners every step.
const Track = preload("track.gd")
const Runner = preload("runner.gd")
const RETRY := 0.65
const CLEARANCE := 0.9

static func steer(track: Track, broken: Dictionary, actor: Runner, now: float, goal: Vector2, desired: Vector2) -> Vector2:
	var here := actor.flat()
	if actor.stalled > 0.12 and now >= actor.route_retry:
		actor.route = _path(track, broken, here, goal)
		actor.route_goal = goal
		actor.route_retry = now + RETRY
		actor.route_step = 0
	if actor.route_goal.distance_squared_to(goal) > 25.0:
		actor.route.clear()
	while actor.route_step < actor.route.size():
		var delta := actor.route[actor.route_step] - here
		if delta.length_squared() > 0.45 * 0.45:
			return delta.normalized()
		actor.route_step += 1
	actor.route.clear()
	return desired

static func _path(track: Track, broken: Dictionary, here: Vector2, target: Vector2) -> PackedVector2Array:
	var start := Vector2i(here.round())
	var goal := Vector2i((here + (target - here).limit_length(28.0)).round())
	var grid := AStarGrid2D.new()
	var edge := int(Track.ROAM_HALF_WIDTH) - 1
	var west := maxi(-edge, mini(start.x, goal.x) - 6)
	var east := mini(edge, maxi(start.x, goal.x) + 6)
	var north := maxi(-int(track.adventure_length) - 14, mini(start.y, goal.y) - 6)
	var south := mini(9, maxi(start.y, goal.y) + 6)
	grid.region = Rect2i(west, north, east - west + 1, south - north + 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.jumping_enabled = true
	grid.update()
	if not grid.is_in_boundsv(start):
		return PackedVector2Array()
	goal = goal.clamp(Vector2i(west, north), Vector2i(east, south))
	for row in range(floori((north - CLEARANCE) / Track.BIN_SIZE), floori((south + CLEARANCE) / Track.BIN_SIZE) + 1):
		for b in track.around(row * Track.BIN_SIZE):
			var half_w := float(b.w) * 0.5 + CLEARANCE
			if b.x + half_w < west or b.x - half_w > east or broken.has(b.id):
				continue
			var half_d := float(b.d) * 0.5 + CLEARANCE
			var low := Vector2i(ceili(b.x - half_w), ceili(b.z - half_d))
			var high := Vector2i(floori(b.x + half_w), floori(b.z + half_d))
			grid.fill_solid_region(Rect2i(low, high - low + Vector2i.ONE))
	# The body can already be within the clearance margin of a wall. A
	# formation slot can also end up inside a cottage, so accept a partial path.
	grid.set_point_solid(start, false)
	return grid.get_point_path(start, goal, true)
