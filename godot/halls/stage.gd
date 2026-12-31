extends "view.gd"

const Halls = preload("round.gd")
const Curios = preload("curios.gd")

var _halls: Halls
var _curios := Curios.new()
var _floor_plan: Halls.Plan

func setup(halls: Halls) -> void:
	_halls = halls
	_floor_plan = halls.plan
	build(_floor_plan)
	add_child(_curios)
	_curios.sync(halls, _floor_plan.spawn, 0.0)

func sync(game, dt: float) -> void:
	if _floor_plan != _halls.plan:
		_floor_plan = _halls.plan
		rebuild(_floor_plan)
		# The doorway turns while the view is covered. Every arrival looks
		# down a free corridor, even after using a side door.
		game.yaw = 0.0
		game.view = 0.0
		game.pitch = -0.075 if game.prefs.first else -0.22
		game.pitch_view = game.pitch
		game.boom = 4.0
		game.keys.erase(KEY_Q)
	var p = game.sim.player
	if _halls.opening >= 0 or _halls.walking:
		var facing: float = p.heading
		game.yaw = facing
		game.pitch = -0.06 if game.prefs.first else -0.21
		game.view = lerp_angle(game.view, facing, 1.0 - exp(-4.5 * dt))
	animate(game.sim.elapsed, _halls.opening, _halls.amount)
	_curios.sync(_halls, p.pos, game.sim.elapsed, game.prefs.first)

## Both lenses stay inside the current room, including under the low ceiling
## during a jump. Retreat smoothly from a wall after a tight corner.
func follow(game, dt: float) -> void:
	var lens: Camera3D = game.camera
	var eye: Vector3 = game.sim.player.pos + Vector3.UP * 1.6
	var look := Vector3(sin(game.view), 0, -cos(game.view)) * cos(game.pitch_view) + Vector3.UP * sin(game.pitch_view)
	lens.near = 0.06
	if game.prefs.first:
		lens.position = eye
		lens.look_at(eye + look)
		lens.fov = 77.0
		return
	var pivot := eye + Vector3.UP * 0.54
	var distance := 4.0
	for i in range(1, 33):
		var d := i * 0.125
		var point := pivot - look * d
		if point.y > 4.44 or point.y < 0.35 or not _halls.clear_at(point, 0.42):
			distance = maxf(0.0, d - 0.13)
			break
	game.boom = minf(distance, game.boom + dt * 10.0)
	lens.position = pivot - look * game.boom
	lens.look_at(pivot + look * 3.0)
	lens.fov = 70.0
