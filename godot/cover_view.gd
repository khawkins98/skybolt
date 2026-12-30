extends Node3D

## Three prewarmed shells share a mesh. The arrows point up from every side
## because anyone can jump onto cover, including a runner on the other team.
const Cover = preload("res://field_cover.gd")
const Shape = preload("res://actors/geometry.gd")
const Kit = preload("res://actors/kit.gd")
const PAINT = preload("res://actors/paint.gdshader")

var _shells: Array[MeshInstance3D] = []

func _init() -> void:
	var shape := _mesh()
	for slot in Cover.CAPACITY:
		var shell := MeshInstance3D.new()
		var paint := ShaderMaterial.new()
		paint.shader = PAINT
		shell.mesh = shape
		shell.material_override = paint
		shell.visible = false
		add_child(shell)
		_shells.append(shell)

func sync(blocks: Array[Dictionary]) -> void:
	for i in _shells.size():
		var shell := _shells[i]
		var active := i < blocks.size()
		shell.visible = active
		if not active:
			continue
		var b := blocks[i]
		shell.position = Vector3(b.x, b.y, b.z)
		# A quick blue flash on placement. An amber pulse in the last 3 s
		# warns anyone using the top as a shooting platform.
		var age := Cover.DURATION - float(b.left)
		var pulse := Vector3(0.1, 0.9, 1.8) * maxf(0.0, 1.0 - age * 3.0)
		if b.left < 3.0:
			pulse = Vector3(2.0, 0.62, 0.06) * (0.5 + 0.5 * cos(b.left * TAU * 2.0))
		shell.material_override.set_shader_parameter("charge", pulse)

func _mesh() -> ArrayMesh:
	var g := Shape.new()
	var w := Cover.WIDTH
	var h := Cover.HEIGHT
	# A short plinth reaches down under either slope of an island bridge.
	g.box(Vector3(0, 0.62, 0), Vector3(w - 0.12, 1.84, w - 0.12), Kit.NAVY, 0.07)
	for band in 3:
		g.box(Vector3(0, 0.44 + 0.37 * band, 0), Vector3(w - 0.07, 0.34, w - 0.07), Kit.BLUE if band != 1 else Color("144dcc"))
	g.box(Vector3(0, 0.15, 0), Vector3(w, 0.22, w), Kit.NAVY, 0.05)
	g.box(Vector3(0, h - 0.18, 0), Vector3(w, 0.12, w), Kit.GOLD, 0.035, 0.19, 0.12)
	g.box(Vector3(0, h - 0.06, 0), Vector3(w - 0.08, 0.12, w - 0.08), Kit.BLUE)
	g.box(Vector3(0, h, 0), Vector3(1.3, 0.03, 1.3), Kit.NAVY, 0.01, 0.28, 0.0, Vector3(0, PI * 0.25, 0))
	g.bolt(Vector3(0, h + 0.02, 0), 1.1, Kit.LEMON, Vector3(-PI * 0.5, 0, 0))
	var up := PackedVector2Array([Vector2(-0.49, -0.07), Vector2(0, 0.24), Vector2(0.49, -0.07),
		Vector2(0.49, -0.26), Vector2(0, 0.05), Vector2(-0.49, -0.26)])
	for i in 4:
		var turn := Vector3(0, PI * 0.5 * i, 0)
		var frame := Basis.from_euler(turn)
		g.box(frame * Vector3(1.09, 0.8, 1.09), Vector3(0.22, 1.36, 0.22), Kit.NAVY)
		g.box(frame * Vector3(1.09, h - 0.09, 1.09), Vector3(0.22, 0.18, 0.22), Kit.GOLD)
		g.badge(frame * Vector3(0, 1.02, w * 0.5 - 0.03), up, Kit.ICE, 0.025, turn)
		g.badge(frame * Vector3(0, 0.68, w * 0.5 - 0.03), up, Kit.CYAN, 0.025, turn)
	return g.bake()
