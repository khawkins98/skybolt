extends RefCounted

## One floor, shared by collision, wayfinding and the renderer. The same world
## and door choices reproduce a journey without touching the quiz RNG.
const STEPS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const SUBJECTS := ["speed", "shield", "jump"]

var size: int
var cell := 5.0
var walls: Dictionary[Vector2i, bool] = {}
var doors: Array[Dictionary] = []
var theme: int
var seed_value: int
var finale: bool
var spawn: Vector3
var treasures := PackedVector3Array()
var _grid := AStarGrid2D.new()

func _init(world: int, visit: int, theme_index: int, final_room: bool, entrance_subject: String) -> void:
	theme = theme_index
	finale = final_room
	seed_value = hash("%d halls %d %s" % [world, visit, entrance_subject])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var straight := visit == 0 or finale
	# Keep the original four-digit entrances reproducible. New mazes also
	# get wider entrances with different lanes, still facing a clear door.
	size = 7
	if visit == 0 and not finale and world >= 10000:
		size = 7 + 2 * rng.randi_range(0, 1)
	elif not straight:
		size = 9 + 2 * rng.randi_range(0, 1)
	var lane := _lane(rng)
	var start := Vector2i(lane, size - 3)
	spawn = center(start)
	_carve(rng)
	# A little room to turn around, with a clear view as you arrive.
	for step: Vector2i in STEPS:
		walls.erase(start + step)
	walls.erase(start)
	if straight:
		for y in range(1, start.y):
			walls.erase(Vector2i(lane, y))
	var subjects := SUBJECTS.duplicate()
	_add_door(Vector2i(lane if straight else _lane(rng), 1), Vector3.BACK, subjects, rng)
	if not finale:
		_add_door(Vector2i(1, _lane(rng)), Vector3.RIGHT, subjects, rng)
		_add_door(Vector2i(size - 2, _lane(rng)), Vector3.LEFT, subjects, rng)
	_grid.region = Rect2i(0, 0, size, size)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_grid.update()
	for tile in walls:
		_grid.set_point_solid(tile)
	_place_treasures(rng)

func echo_pos() -> Vector3:
	return spawn + Vector3.BACK * (1.5 * cell)

func center(tile: Vector2i) -> Vector3:
	return Vector3(tile.x * cell, 0.0, tile.y * cell)

func tile_at(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x / cell), roundi(point.z / cell))

## Use the same rule for the framed marble and its secret trail.
func has_picture(tile: Vector2i, side: int) -> bool:
	return posmod(hash([tile, side, seed_value]), 11) == 0

func by_picture(at: Vector3) -> bool:
	var tile := tile_at(at)
	var offset := at - center(tile)
	for i in STEPS.size():
		var side: Vector2i = STEPS[i]
		if not walls.has(tile + side) or not has_picture(tile, i):
			continue
		var normal := Vector3(side.x, 0, side.y)
		# Doorways always replace artwork, even when the tile hash matches.
		var wall := center(tile) + normal * (cell * 0.5)
		if offset.dot(normal) >= 0.0 and absf(offset.dot(Vector3.UP.cross(normal))) <= 1.95:
			for door in doors:
				if door.pos == wall:
					return false
			return true
	return false

## Actual wall intersections prevent trading or hitting through a corner,
## even if the ray clips only a sliver of the wall.
func line_clear(a: Vector3, b: Vector3) -> bool:
	var start := tile_at(a)
	var end := tile_at(b)
	if not _grid.is_in_boundsv(start) or not _grid.is_in_boundsv(end):
		return false
	a.y = 0.0
	b.y = 0.0
	var half := Vector3(cell * 0.5, 1, cell * 0.5)
	for y in range(mini(start.y, end.y), maxi(start.y, end.y) + 1):
		for x in range(mini(start.x, end.x), maxi(start.x, end.x) + 1):
			var tile := Vector2i(x, y)
			if walls.has(tile) and AABB(center(tile) - half, 2.0 * half).intersects_segment(a, b) != null:
				return false
	return true

## Retract an interior panel. The paths, room mesh and collision all
## read this same layout, including immediately after a riddle.
func open_passage(tile: Vector2i) -> bool:
	if not Rect2i(1, 1, size - 2, size - 2).has_point(tile) or not walls.has(tile):
		return false
	for step in STEPS:
		if not walls.has(tile + step):
			walls.erase(tile)
			_grid.set_point_solid(tile, false)
			return true
	return false

## Return tile centres only. Doors append the exact threshold separately.
func path_to_point(from: Vector3, goal: Vector3) -> PackedVector3Array:
	var start := tile_at(from)
	var end := tile_at(goal)
	var path := PackedVector3Array()
	if _grid.is_in_boundsv(start) and _grid.is_in_boundsv(end) and not walls.has(start):
		for tile in _grid.get_id_path(start, end):
			path.append(center(tile))
	return path

func path_to_treasure(from: Vector3) -> PackedVector3Array:
	return path_to_point(from, treasures[0])

func nearest_door(from: Vector3) -> int:
	var start := tile_at(from)
	if not _grid.is_in_boundsv(start) or walls.has(start):
		return 0
	var nearest := 0
	var fewest := size * size + 1
	for i in doors.size():
		var door := doors[i]
		var count := _grid.get_id_path(start, tile_at(door.pos + door.normal)).size()
		if count > 0 and count < fewest:
			nearest = i
			fewest = count
	return nearest

func path_to_door(from: Vector3, index := -1) -> PackedVector3Array:
	var door := doors[nearest_door(from) if index == -1 else index]
	var path := path_to_point(from, door.pos + door.normal)
	if not path.is_empty():
		path.append(door.pos)
	return path

## The odd lanes are always connected. Keep doors out of the corners.
func _lane(rng: RandomNumberGenerator) -> int:
	return 3 + 2 * rng.randi_range(0, (size - 7) >> 1)

func _carve(rng: RandomNumberGenerator) -> void:
	for y in size:
		for x in size:
			walls[Vector2i(x, y)] = true
	# A depth-first walk connects every odd/odd cell. Only remove walls
	# afterwards, so no alcove, pickup or door can become unreachable.
	var stack: Array[Vector2i] = [Vector2i.ONE]
	walls.erase(Vector2i.ONE)
	while not stack.is_empty():
		var here := stack[-1]
		var choices: Array[Vector2i] = []
		for step: Vector2i in STEPS:
			if walls.has(here + 2 * step):
				choices.append(step)
		if choices.is_empty():
			stack.pop_back()
			continue
		var direction := choices[rng.randi_range(0, choices.size() - 1)]
		walls.erase(here + direction)
		stack.append(here + 2 * direction)
		walls.erase(stack[-1])
	# Open cross-passages between parallel halls to make loops.
	var bridges: Array[Vector2i] = []
	var interior := Rect2i(1, 1, size - 2, size - 2)
	for tile in walls:
		if interior.has_point(tile) and (tile.x + tile.y) % 2 == 1:
			bridges.append(tile)
	for i in mini(size - 5, bridges.size()):
		walls.erase(bridges.pop_at(rng.randi_range(0, bridges.size() - 1)))

func _add_door(tile: Vector2i, normal: Vector3, subjects: Array, rng: RandomNumberGenerator) -> void:
	doors.append({
		"pos": center(tile) - normal * (cell * 0.5),
		"normal": normal,
		"subject": subjects.pop_at(rng.randi_range(0, subjects.size() - 1)),
	})

func _place_treasures(rng: RandomNumberGenerator) -> void:
	# Even when following the shortest trail, a visitor can meet you near
	# a junction. The coin rewards exploring away from that trail.
	var trail := path_to_door(spawn)
	var middle := trail.size() >> 1
	var visitor := -1
	for i in range(2, trail.size() - 2):
		var tile := tile_at(trail[i])
		var branches := 0
		for step: Vector2i in STEPS:
			if not walls.has(tile + step):
				branches += 1
		if branches > 2 and (visitor < 0 or absi(i - middle) < absi(visitor - middle)):
			visitor = i
	# At least three of the four open tiles around spawn are off the
	# shortest trail, so even the smallest layout always has a choice.
	var spots := PackedVector3Array()
	for y in range(1, size - 1):
		for x in range(1, size - 1):
			var tile := Vector2i(x, y)
			var spot := center(tile)
			if not walls.has(tile) and not trail.has(spot) and not near_door(spot):
				spots.append(spot)
	treasures.append(spots[rng.randi_range(0, spots.size() - 1)])
	treasures.append(trail[visitor if visitor >= 0 else middle])

func near_door(point: Vector3, margin := 0.0) -> bool:
	for door in doors:
		if point.distance_to(door.pos) < cell + margin:
			return true
	return false
