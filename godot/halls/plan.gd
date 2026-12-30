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
	size = 7 if straight else 9 + 2 * rng.randi_range(0, 1)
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

func center(tile: Vector2i) -> Vector3:
	return Vector3(tile.x * cell, 0.0, tile.y * cell)

func tile_at(point: Vector3) -> Vector2i:
	return Vector2i(roundi(point.x / cell), roundi(point.z / cell))

## Includes the starting tile, each turn and the exact threshold. With no
## door selected, follow the shortest walk, even around a long dividing wall.
func path_to_door(from: Vector3, index := -1) -> PackedVector3Array:
	var start := tile_at(from)
	var path := PackedVector3Array()
	if not _grid.is_in_boundsv(start) or walls.has(start):
		return path
	for i in doors.size():
		if index != -1 and i != index:
			continue
		var door := doors[i]
		var goal := tile_at(door.pos + door.normal * (cell * 0.5))
		var tiles := _grid.get_id_path(start, goal)
		if tiles.is_empty() or (not path.is_empty() and tiles.size() + 1 >= path.size()):
			continue
		path.clear()
		for tile in tiles:
			path.append(center(tile))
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
			if not walls.has(tile) and not trail.has(spot) and not _near_door(spot):
				spots.append(spot)
	treasures.append(spots[rng.randi_range(0, spots.size() - 1)])
	treasures.append(trail[visitor if visitor >= 0 else middle])

func _near_door(point: Vector3) -> bool:
	for door in doors:
		if point.distance_to(door.pos) < cell:
			return true
	return false
