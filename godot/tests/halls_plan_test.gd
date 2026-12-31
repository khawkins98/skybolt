extends SceneTree

const Plan = preload("res://halls/plan.gd")

var checks := 0
var errors := 0
var _seed := 0

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("%s in hall %d" % [label, _seed])

func _initialize() -> void:
	# Cover both classic entrances and new, wider starts.
	var sizes := {}
	for world in range(10000, 10128):
		var entrance := Plan.new(world, 0, 0, false, "")
		_seed = entrance.seed_value
		sizes[entrance.size] = true
		_layout(entrance, true)
	_check(sizes.has(7) and sizes.has(9), "The first room varies in size")
	for world in range(1230, 1262):
		var route := SkyboltHalls.new()
		var subject := ""
		for i in 12:
			var plan := Plan.new(world, route.visit(), route.theme(), route.finale(), subject)
			_seed = plan.seed_value
			var replay := Plan.new(world, route.visit(), route.theme(), route.finale(), subject)
			_check(plan.spawn == replay.spawn and plan.walls == replay.walls and plan.doors == replay.doors
					and plan.treasures == replay.treasures, "Replay keeps the floor")
			_layout(plan, i == 0 or route.finale())
			if route.finale():
				break
			subject = plan.doors[(world + i) % 3].subject
			route.answer(i % 4 != 0)
		_check(route.finale(), "Mixed play reaches the sun door")
	print("Skybolt hall plans: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _layout(plan: Plan, straight: bool) -> void:
	var distances := _distances(plan)
	_check(plan.doors.size() == (1 if plan.finale else 3), "Exit or three doors")
	var subjects := {}
	var nearest := 1000
	for i in plan.doors.size():
		var door := plan.doors[i]
		var inside := plan.tile_at(door.pos + door.normal)
		var behind := plan.tile_at(door.pos - door.normal)
		_check(distances.has(inside) and plan.walls.has(behind), "Door fits on a reachable wall")
		_check(Plan.SUBJECTS.has(door.subject) and not subjects.has(door.subject), "Different door subjects")
		subjects[door.subject] = true
		var path := plan.path_to_door(plan.spawn, i)
		_check(path.size() == distances[inside] + 2 and path[0] == plan.spawn and path[-1] == door.pos,
				"Shortest path reaches threshold")
		nearest = mini(nearest, path.size())
		for j in range(1, path.size() - 1):
			_check(path[j].distance_to(path[j - 1]) == plan.cell and distances.has(plan.tile_at(path[j])),
					"Trail steps through open tiles")
			if i == 0 and straight:
				_check(path[j] - path[j - 1] == Vector3.FORWARD * plan.cell, "Door in sight on arrival")
	var guide := plan.path_to_door(plan.spawn)
	_check(guide.size() == nearest, "Guide finds the nearest door")
	_check(not guide.has(plan.treasures[0]) and guide.has(plan.treasures[1]), "Side prize and visitor on path")
	for point in plan.treasures:
		_check(point.distance_to(plan.spawn) >= plan.cell and distances.has(plan.tile_at(point)),
				"Treasure reachable and clear of spawn")
		for door in plan.doors:
			_check(point.distance_to(door.pos) >= plan.cell, "Treasure clear of door")

## Independent flood fill checks the A* hints and catches isolated alcoves.
func _distances(plan: Plan) -> Dictionary[Vector2i, int]:
	var pending: Array[Vector2i] = [plan.tile_at(plan.spawn)]
	var distance: Dictionary[Vector2i, int] = {pending[0]: 0}
	var links := 0
	var bounds := Rect2i(1, 1, plan.size - 2, plan.size - 2)
	while not pending.is_empty():
		var tile: Vector2i = pending.pop_front()
		for step: Vector2i in Plan.STEPS:
			var next := tile + step
			if plan.walls.has(next):
				continue
			if not bounds.has_point(next):
				_check(false, "Gap in perimeter")
				continue
			links += 1
			if not distance.has(next):
				distance[next] = distance[tile] + 1
				pending.append(next)
	_check(distance.size() + plan.walls.size() == plan.size * plan.size, "No isolated rooms")
	_check(links >= 2 * distance.size(), "At least one loop")
	return distance
