extends RefCounted

## A short-lived search between the player and a road or map pin. Each cell is
## one metre in world X/Z. Only explicit steering assistance uses this grid.
const Match = preload("match.gd")
const Track = preload("track.gd")
const SEARCH_DEPTH := 72
const MARGIN := 1.65

static func find(sim: Match, target: Vector2, side_trip: bool) -> PackedVector2Array:
	var track := sim.track
	var pos := sim.player.flat()
	var edge := int(Track.ROAM_HALF_WIDTH) - 1
	var x := clampi(roundi(pos.x), -edge, edge)
	var z := clampi(roundi(pos.y), -int(track.adventure_length), 0)
	var goal := Vector2i(roundi(target.x), clampi(roundi(target.y), -int(track.adventure_length), 0))
	var north := maxi(mini(z, goal.y) - SEARCH_DEPTH, -int(track.adventure_length))
	var south := mini(maxi(z, goal.y) + SEARCH_DEPTH, 7)
	var west := maxi(-edge, mini(goal.x, x) - 12)
	var east := mini(edge, maxi(goal.x, x) + 12)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(west, north, east - west + 1, south - north + 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.jumping_enabled = true
	grid.update()
	# A block can sit in several rows. Marking it again changes nothing.
	for row in range(floori((north - 12) / Track.BIN_SIZE), floori((south + 12) / Track.BIN_SIZE) + 1):
		for b in track.around(row * Track.BIN_SIZE):
			if b.kind == "cracked_wall" or b.z < north - 12 or b.z > south + 12 or sim.smashed_blocks.has(b.id):
				continue
			_mark(grid, b.x, b.z, b.w * 0.5 + MARGIN, b.d * 0.5 + MARGIN)
	# Traders open on approach. Books are safe to cross.
	for npc in track.npcs:
		_mark(grid, npc.pos.x, npc.pos.z, 4.6, 4.6)
	# A shortcut to a landmark must not start a mandatory boss quiz.
	if side_trip and not sim.explore and sim.has_bosses():
		var half_w := Track.BOSS_HALF_WIDTH + 2.0
		if not sim.defeated_bosses.has("warden"):
			var middle := track.gate_z(track.warden_gate()) + (Track.WARDEN_FRONT - Track.WARDEN_BACK) * 0.5
			_mark(grid, 0.0, middle, half_w, (Track.WARDEN_FRONT + Track.WARDEN_BACK) * 0.5 + 1.5)
		if not sim.defeated_bosses.has("dragon"):
			var half_d := Track.DRAGON_FRONT * 0.5
			_mark(grid, 0.0, track.gate_z(track.finish_gate()) + half_d, half_w, half_d + 2.0)
	var origin := _nearest_open(grid, Vector2i(x, z), pos)
	return grid.get_point_path(origin, goal)

static func _mark(grid: AStarGrid2D, x: float, z: float, half_w: float, half_d: float) -> void:
	var start := Vector2i(ceili(x - half_w), ceili(z - half_d))
	var end := Vector2i(floori(x + half_w), floori(z + half_d))
	grid.fill_solid_region(Rect2i(start, end - start + Vector2i.ONE))

# The player may already be inside the safety margin at the foot of a tree.
static func _nearest_open(grid: AStarGrid2D, cell: Vector2i, pos: Vector2) -> Vector2i:
	if not grid.is_point_solid(cell):
		return cell
	var nearest := cell
	var best := INF
	for x in range(cell.x - 6, cell.x + 7):
		for z in range(cell.y - 6, cell.y + 7):
			var candidate := Vector2i(x, z)
			if not grid.is_in_boundsv(candidate) or grid.is_point_solid(candidate):
				continue
			var distance := pos.distance_squared_to(Vector2(candidate))
			if distance < best:
				best = distance
				nearest = candidate
	return nearest
