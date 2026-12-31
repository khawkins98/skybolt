extends SceneTree

const Plan = preload("../halls/plan.gd")
const Shifts = preload("../halls/shifts.gd")

var checks := 0
var errors := 0
var _seed := 0
var _surprises := 0
var _shorter := 0

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("%s in hall %d" % [label, _seed])

func _initialize() -> void:
	for world in range(10900, 11028):
		for floor_index in [0, 1, 3]:
			_test_room(Plan.new(world, floor_index, 0, false, ""))
	var finale := Plan.new(1234, 5, 3, true, "")
	_check(not Shifts.new().shortcut({"plan": finale}), "Garden is stable")
	_check(_surprises > 192, "A long walk often reveals a hidden passage")
	_check(_shorter > 64, "The sage offers real shortcuts")
	print("Skybolt maze shifts: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _test_room(plan: Plan) -> void:
	_seed = plan.seed_value
	var shifts := Shifts.new()
	var halls := {"plan": plan, "_player": {"pos": plan.spawn}, "destination": 0,
			"opening": -1, "walking": false, "guiding": false}
	shifts.enter(halls)
	_check(not shifts.tick(halls, null, 0.1), "No changes on arrival")
	_check(not plan.open_passage(Vector2i.ONE + Vector2i.UP), "Keep the perimeter intact")
	_check(not plan.line_clear(plan.spawn, -plan.spawn), "Out of bounds is blocked")
	var old := plan.walls.duplicate()
	var path := PackedVector3Array()
	for i in plan.doors.size():
		var walk := plan.path_to_door(plan.spawn, i)
		if walk.size() > path.size():
			path = walk
	for guided in [true, false]:
		halls.guiding = guided
		shifts.enter(halls)
		for j in range(1, path.size() - 1):
			shifts.forward = (path[j] - path[j - 1]).normalized()
			halls._player.pos = path[j]
			if shifts.tick(halls, null, 0.1):
				_surprises += 1
				_check(not guided and j >= 2, "Only after exploring on foot")
				_check(old.size() == plan.walls.size() + 1, "Only one surprise")
				for tile in old:
					if plan.walls.has(tile):
						continue
					var offset := plan.center(tile) - path[j]
					_check(offset.dot(shifts.forward) < -7.5, "Out of sight behind the chase camera")
		halls._player.pos = plan.spawn
	_check(plan.walls.size() + shifts.revision == old.size(), "A single update per panel")
	var pos := plan.treasures[0]
	halls._player.pos = pos
	var before: Array[int] = []
	for i in plan.doors.size():
		before.append(plan.path_to_door(pos, i).size())
	_check(shifts.shortcut(halls), "A riddle opens a passage")
	_check(not shifts.shortcut(halls), "One riddle per floor")
	for i in plan.doors.size():
		var after := plan.path_to_door(pos, i)
		_check(not after.is_empty() and after.size() <= before[i], "All door routes still work")
		if shifts.shortcut_door == i and after.size() < before[i]:
			_shorter += 1
	for y in range(1, plan.size - 1):
		for x in range(1, plan.size - 1):
			var tile := Vector2i(x, y)
			if not plan.walls.has(tile):
				var point := plan.center(tile)
				_check(not plan.path_to_point(pos, point).is_empty(), "Every floor tile remains reachable")
				_check(plan.line_clear(point, point + Vector3.UP), "Line of sight ignores height")
			else:
				_check(old.has(tile), "No walls close on an actor or a prize")
				var at := plan.center(tile)
				var dx := plan.cell * Vector3.RIGHT
				var dz := plan.cell * Vector3.BACK
				_check(not plan.line_clear(at - 0.97 * dx, at + 0.97 * dz), "No clipping a corner")
				_check(not plan.line_clear(at - dx, at + dx), "No hitting through a wall")
