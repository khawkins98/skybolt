extends Node3D

## Small clockwork visitors and a trail of brass chevrons. Build these once
## (including hidden visitors) so all materials warm up under the loading card.
const Shape = preload("../actors/geometry.gd")
const Halls = preload("round.gd")
const BRASS := Color("f49e18")
const SUN := Color("fff28c")
const TEAL := Color("12bea8")
const INK := Color("212447")
const PINK := Color("fa6585")
const WHITE := Color("fffce0")

var _paint := ShaderMaterial.new()
var _coin: MeshInstance3D
var _shield: MeshInstance3D
var _gum: MeshInstance3D
var _jump_sign: MeshInstance3D
var _moth: MeshInstance3D
var _wings: Array[MeshInstance3D] = []
var _flock: Array[MeshInstance3D] = []
var _steps := MultiMesh.new()

func _init() -> void:
	_paint.shader = preload("../actors/paint.gdshader")
	_coin = _make(_sun_coin())
	_shield = _make(_gum_shield())
	_gum = _make(_critter(false))
	_jump_sign = _make_jump_sign()
	_moth = _make(_critter(true))
	for side in [-1, 1]:
		var wing := _make(_wing(side), _moth)
		wing.position.x = side * 0.3
		_wings.append(wing)
	for i in 3:
		var little := _moth.duplicate() as MeshInstance3D
		little.scale = Vector3.ONE * 0.39
		add_child(little)
		_flock.append(little)
	var shape := Shape.new()
	for side in [-1, 1]:
		var turn := Vector3(0, -side * 0.77, 0)
		shape.box(Vector3(side * 0.155, 0, 0), Vector3(0.53, 0.043, 0.2), INK, 0.02, 0.4, 0.0, turn)
		shape.box(Vector3(side * 0.155, 0.021, 0), Vector3(0.48, 0.045, 0.13), Color("ffbf16"), 0.02, 0.25, 0.82, turn)
	_steps.mesh = shape.bake()
	_steps.transform_format = MultiMesh.TRANSFORM_3D
	_steps.instance_count = 64
	_steps.visible_instance_count = 0
	var signs := MultiMeshInstance3D.new()
	signs.multimesh = _steps
	signs.material_override = _paint
	signs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(signs)

func _make(shape: Shape, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape.bake()
	part.material_override = _paint
	parent.add_child(part)
	return part

func _sun_coin() -> Shape:
	var shape := Shape.new()
	shape.disc(Vector3.ZERO, 0.58, 0.16, BRASS, Vector3.ZERO, 0.17, 0.32)
	shape.disc(Vector3.ZERO, 0.5, 0.18, Color("c76411"), Vector3.ZERO, 0.2, 0.26)
	shape.disc(Vector3.ZERO, 0.21, 0.23, SUN, Vector3.ZERO, 0.18, 0.46)
	for i in 8:
		var angle := i * TAU / 8.0
		shape.box(Vector3(cos(angle), sin(angle), 0) * 0.355, Vector3(0.17, 0.075, 0.22), SUN,
			0.035, 0.25, 0.36, Vector3(0, 0, angle))
	return shape

func _gum_shield() -> Shape:
	var shape := Shape.new()
	var outline := PackedVector2Array([Vector2(0, 0.62), Vector2(0.52, 0.42), Vector2(0.42, -0.3),
		Vector2(0, -0.64), Vector2(-0.42, -0.3), Vector2(-0.52, 0.42)])
	shape.badge(Vector3(0, 0, -0.07), outline, BRASS, 0.14)
	for i in outline.size():
		outline[i] *= 0.84
	for turn in [0.0, PI]:
		var rot := Vector3(0, turn, 0)
		var front := Vector3.BACK.rotated(Vector3.UP, turn)
		shape.badge(front * 0.065, outline, Color("237ee8"), 0.04, rot)
		shape.bolt(front * 0.11, 0.66, WHITE, rot)
	return shape

func _make_jump_sign() -> MeshInstance3D:
	var shape := Shape.new()
	shape.box(Vector3.ZERO, Vector3(2.86, 0.66, 0.15), PINK, 0.08)
	shape.box(Vector3(0, 0, 0.06), Vector3(2.74, 0.54, 0.09), INK, 0.05)
	shape.badge(Vector3.ZERO, PackedVector2Array([
		Vector2(-0.15, -0.3), Vector2(0, -0.47), Vector2(0.15, -0.3)]), PINK)
	shape.badge(Vector3(-1.10, 0, 0.105), PackedVector2Array([
		Vector2(0, 0.18), Vector2(0.17, 0), Vector2(0.06, 0), Vector2(0.06, -0.16),
		Vector2(-0.06, -0.16), Vector2(-0.06, 0), Vector2(-0.17, 0)]), SUN)
	var plaque := _make(shape)
	plaque.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var letters := TextMesh.new()
	letters.font = preload("res://assets/lilita-one.ttf")
	letters.font_size = 100
	letters.pixel_size = 0.0035
	letters.depth = 0.01
	letters.text = "Space to jump"
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = WHITE
	var title := MeshInstance3D.new()
	title.mesh = letters
	title.material_override = ink
	title.position = Vector3(0.19, 0, 0.12)
	title.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plaque.add_child(title)
	return plaque

func _critter(moth: bool) -> Shape:
	var shape := Shape.new()
	var coat := TEAL if moth else PINK
	shape.box(Vector3.ZERO, Vector3(0.94, 0.81, 0.76), coat, 0.3)
	shape.box(Vector3(0, -0.07, 0.26), Vector3(0.85, 0.55, 0.39), WHITE, 0.18)
	for side in [-1, 1]:
		var x := float(side)
		var tilt := Vector3(0, 0, -0.5 * x)
		shape.box(Vector3(x * 0.18, -0.035, 0.46), Vector3(0.1, 0.16, 0.045), INK, 0.025)
		shape.box(Vector3(x * 0.18, 0.007, 0.484), Vector3(0.05, 0.043, 0.012), WHITE)
		shape.box(Vector3(x * 0.28, -0.118, 0.45), Vector3(0.112, 0.048, 0.025), PINK)
		shape.box(Vector3(x * 0.24, -0.36, 0.12), Vector3(0.27, 0.16, 0.37), BRASS if moth else INK, 0.08)
		if moth:
			shape.box(Vector3(x * 0.25, 0.47, 0), Vector3(0.06, 0.47, 0.06), INK, 0.025, 0.3, 0, tilt)
			shape.disc(Vector3(x * 0.36, 0.67, 0), 0.105, 0.14, SUN, Vector3.ZERO, 0.28, 0.42)
		else:
			shape.box(Vector3(x * 0.18, 0.11, 0.45), Vector3(0.2, 0.056, 0.045), INK, 0.02, 0.3, 0, -tilt)
			shape.box(Vector3(x * 0.46, 0.05, 0), Vector3(0.24, 0.32, 0.34), PINK, 0.11)
	shape.box(Vector3(0, -0.125, 0.465), Vector3(0.13, 0.045, 0.032), INK)
	if moth:
		shape.disc(Vector3(0, 0.3, 0.366), 0.146, 0.084, BRASS)
		shape.bolt(Vector3(0, 0.3, 0.41), 0.194, SUN)
	else:
		shape.disc(Vector3(0.07, 0.42, 0.0), 0.19, 0.32, PINK)
		shape.box(Vector3(0.05, -0.17, 0.476), Vector3(0.08, 0.09, 0.045), PINK)
	return shape

func _wing(side: int) -> Shape:
	var shape := Shape.new()
	for i in [1, -1]:
		var tilt := Vector3(0, 0, 0.58 * side * i)
		var at := Vector3(side * 0.36, i * 0.22, -0.1)
		shape.box(at, Vector3(0.94, 0.48, 0.1), BRASS, 0.05, 0.25, 0, tilt)
		shape.box(at, Vector3(0.82, 0.36, 0.14), SUN, 0.07, 0.25, 0.25, tilt)
		shape.disc(at + Vector3(side * 0.17, i * 0.12, 0), 0.114, 0.17, TEAL)
	return shape

func sync(halls: Halls, pos: Vector3, time: float, first := false) -> void:
	_coin.visible = halls.treasure == "coin"
	_shield.visible = halls.treasure == "shield"
	if not halls.treasure.is_empty():
		var prize := _coin if _coin.visible else _shield
		# Keep the prize above the helmet, facing the approaching player.
		var height := 1.45 if first else 2.5
		prize.position = halls.plan.treasures[0] + Vector3.UP * (height + sin(time * 3.2) * 0.16)
		var toward := pos - prize.position
		prize.rotation.y = atan2(toward.x, toward.z) + 0.6 * sin(time * 1.8)
	_moth.visible = halls.visitor == "moth"
	_gum.visible = halls.visitor == "gum"
	var direction := pos - halls.visitor_pos
	if _moth.visible:
		_moth.position = halls.visitor_pos + Vector3.UP * (1.4 + sin(time * 4.4) * 0.18)
		_moth.rotation.y = atan2(direction.x, direction.z)
		_wings[0].rotation.y = -0.42 + sin(time * 14) * 0.61
		_wings[1].rotation.y = -_wings[0].rotation.y
	if _gum.visible:
		var bounce := absf(sin(time * 5.0))
		_gum.position = halls.visitor_pos + Vector3.UP * (0.36 + bounce * 0.32)
		_gum.rotation.y = atan2(direction.x, direction.z)
		var squash := 1.23 - bounce * 0.27
		_gum.scale = Vector3(squash, 1.0 / squash, squash)
	# Clear the helmet in chase view. Shrink the sign at close range and
	# keep it out of the way once the runner has jumped past the gum.
	var lens := get_viewport().get_camera_3d() if _gum.visible and is_inside_tree() else null
	_jump_sign.visible = lens != null and halls.opening < 0 and direction.dot(lens.global_basis.z) > 0.0
	if _jump_sign.visible:
		var eye := halls.visitor_pos + Vector3.UP * 1.6
		var depth := (lens.global_position - eye).dot(lens.global_basis.z)
		var size := clampf(depth / 5.0, 0.2, 1.0)
		_jump_sign.position = halls.visitor_pos + Vector3.UP * (1.4 + size * 1.24)
		_jump_sign.global_basis = lens.global_basis.scaled(Vector3.ONE * size)
	# At the final arch, the moths wait for the player, then fly out.
	for i in _flock.size():
		var little := _flock[i]
		little.visible = halls.plan.finale
		if little.visible:
			var beat := time * 3.5 + i * 2.3
			var approach := smoothstep(0.0, 0.88, halls.amount)
			var at := Vector3((i - 1) * 1.53 + 0.13 * cos(beat), 1.8 + 0.22 * sin(beat), 1.1 + i * 0.42)
			var through := Vector3((i - 1) * 0.46, 2.56 - 0.26 * i, -1.86)
			little.position = halls.plan.doors[0].pos + at.lerp(through, approach)
			little.rotation.y = 0.35 * sin(beat) + PI * smoothstep(0.0, 0.29, halls.amount)
			little.get_child(0).rotation.y = -0.5 + 0.58 * sin(4.0 * beat)
			little.get_child(1).rotation.y = -little.get_child(0).rotation.y
	_light_path(halls.trail, time, pos)

func _light_path(path: PackedVector3Array, time: float, pos: Vector3) -> void:
	var count := 0
	var start := Vector3(pos.x, 0, pos.z)
	for target in path:
		var offset := target - start
		if offset.length_squared() < 0.25:
			start = target
			continue
		var turn := atan2(-offset.x, -offset.z)
		var n := maxi(1, roundi(offset.length() / 1.65))
		for step in n:
			if count >= _steps.instance_count:
				break
			var point := start + offset * ((step + 0.5) / n)
			point.y = 0.08 + 0.046 * sin(time * 6.0 - count * 1.2)
			_steps.set_instance_transform(count, Transform3D(Basis(Vector3.UP, turn), point))
			count += 1
		start = target
	_steps.visible_instance_count = count
