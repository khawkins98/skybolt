extends Node3D

## A pop-up cabinet folds back into the carpet as the guest hops out.
## Its doors hinge about their outer edges, with +Z facing the player.
const Shape = preload("../actors/geometry.gd")
const TIMBER := Color("8c3d34")
const MAPLE := Color("c46530")
const BRASS := Color("ffc44c")
const ENAMEL := Color("16878c")

var _paint := ShaderMaterial.new()
var _panels: Array[MeshInstance3D] = []

func _init() -> void:
	visible = false
	_paint.shader = preload("../actors/paint.gdshader")
	var frame := Shape.new()
	frame.box(Vector3(0, 0.93, -0.37), Vector3(1.48, 1.8, 0.1), Color("362440"))
	for y in [0.11, 1.81]:
		frame.box(Vector3(0, y, 0), Vector3(1.61, 0.19, 0.92), TIMBER, 0.04)
		frame.box(Vector3(0, y, 0), Vector3(1.65, 0.04, 0.94), BRASS)
	for side in [-1.0, 1.0]:
		frame.box(Vector3(side * 0.7, 0.95, 0), Vector3(0.12, 1.64, 0.78), MAPLE)
		var door := Shape.new()
		var mid := Vector3(-side * 0.33, 0.95, 0)
		door.box(mid, Vector3(0.65, 1.48, 0.08), MAPLE, 0.03)
		door.box(mid, Vector3(0.51, 1.29, 0.11), BRASS, 0.03)
		door.box(mid, Vector3(0.46, 1.23, 0.12), ENAMEL, 0.04)
		door.disc(mid + Vector3(-side * 0.19, 0, 0.1), 0.079, 0.12, BRASS)
		for y in [-0.41, 0.41]:
			door.box(mid + Vector3(0, y, 0.07), Vector3(0.18, 0.18, 0.03), BRASS,
				0.02, 0.35, 0.1, Vector3(0, 0, PI / 4))
		var panel := _piece(door)
		panel.position = Vector3(0.66 * side, 0, 0.39)
		_panels.append(panel)
	_piece(frame)

func _piece(shape: Shape) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape.bake()
	mesh.material_override = _paint
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh

func sync(battle, _time: float) -> void:
	var t: float = battle.emergence
	visible = battle.active and t > 0.0 and t < 1.0
	if not visible:
		return
	position = battle.origin
	rotation.y = battle.origin_facing
	scale.y = maxf(0.001, smoothstep(0.0, 0.18, t) - smoothstep(0.63, 1.0, t))
	var angle := 1.56 * smoothstep(0.15, 0.53, t)
	_panels[0].rotation.y = -angle
	_panels[1].rotation.y = angle
