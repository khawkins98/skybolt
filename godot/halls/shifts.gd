extends RefCounted

## Each floor can quietly retract one partition as you explore, plus a
## passage earned from the sage. Every route that worked before still works.
const Plan = preload("plan.gd")

var forward := Vector3.FORWARD
var revision := 0
var shortcut_door := -1

var _last: Vector2i
var _steps := 0
var _shifted := false

func enter(halls) -> void:
	_last = halls.plan.tile_at(halls._player.pos)
	_steps = 0
	_shifted = false
	shortcut_door = -1

func tick(halls, _m, _dt: float) -> bool:
	var plan: Plan = halls.plan
	if _shifted or plan.finale or halls.opening >= 0:
		return false
	var pos: Vector3 = halls._player.pos
	var here := plan.tile_at(pos)
	if here == _last:
		return false
	var crossed := _last
	_last = here
	if halls.walking or halls.guiding:
		return false
	_steps += 1
	if _steps < 2:
		return false
	var direction := Vector3(forward.x, 0, forward.z).normalized()
	if direction == Vector3.ZERO:
		return false
	var panel := _panel(plan, crossed, pos, direction)
	if not plan.open_passage(panel):
		return false
	_shifted = true
	revision += 1
	return true

## Prefer a new turn close to the route you just took. Allow for the
## four-metre camera boom and the full half-diagonal of a wall cell.
func _panel(plan: Plan, near: Vector2i, pos: Vector3, direction: Vector3) -> Vector2i:
	var best := Vector2i.ZERO
	var distance := INF
	var inside := Rect2i(1, 1, plan.size - 2, plan.size - 2)
	for tile in plan.walls:
		if not inside.has_point(tile) or tile.distance_squared_to(near) >= distance:
			continue
		if direction != Vector3.ZERO and (plan.center(tile) - pos).dot(direction) > -4.0 - plan.cell * 0.71:
			continue
		var neighbours := 0
		for step in Plan.STEPS:
			if not plan.walls.has(tile + step):
				neighbours += 1
		if neighbours >= 2:
			best = tile
			distance = tile.distance_squared_to(near)
	return best

## Find a door where a straight or one-bend passage saves the most walking.
## When every door already has a shortest route, reveal another way around.
func shortcut(halls) -> bool:
	var plan: Plan = halls.plan
	if shortcut_door >= 0 or plan.finale or halls.opening >= 0:
		return false
	var pos: Vector3 = halls._player.pos
	var start := plan.tile_at(pos)
	var best: Array[Vector2i] = []
	var saved := -1
	var target: int = halls.destination
	for index in plan.doors.size():
		var door := plan.doors[index]
		var goal := plan.tile_at(door.pos + door.normal)
		var delta := (start - goal).abs()
		var gain := plan.path_to_door(pos, index).size() - 2 - delta.x - delta.y
		for across in [true, false]:
			var panels := _between(plan, start, goal, across)
			if panels.is_empty():
				continue
			if gain > saved or (gain == saved and panels.size() < best.size()):
				best = panels
				saved = gain
				target = index
	if best.is_empty():
		best.append(_panel(plan, start, pos, Vector3.ZERO))
	var changed := false
	for panel in best:
		if plan.open_passage(panel):
			changed = true
	if changed:
		shortcut_door = target
		revision += 1
	return changed

func _between(plan: Plan, start: Vector2i, goal: Vector2i, across: bool) -> Array[Vector2i]:
	var panels: Array[Vector2i] = []
	var at := start
	var step := (goal - start).sign()
	while at != goal:
		if at.y == goal.y or (across and at.x != goal.x):
			at.x += step.x
		else:
			at.y += step.y
		if plan.walls.has(at):
			panels.append(at)
	return panels
