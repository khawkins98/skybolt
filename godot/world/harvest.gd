extends RefCounted

## Static ore uses the terrain batches. One reusable marker and a handful of
## flying chips are the only extra geometry needed while a player is mining.
const Bld = preload("res://world/builder.gd")
const TINT := {"wood": 0xffc258, "stone": 0xd5e4fa, "copper": 0xff853c, "iron": 0x7ceaff}
const CHIPS := 9
const DURATION := 0.43

var _corners: MultiMesh
var _chips: MultiMesh
var _target := -1
var _age := DURATION
var _impact := Vector3.ZERO
var _normal := Vector3.ZERO

## Orange nuggets for copper and long blue-white seams for iron. Expose both
## the crown and two faces so the vein is readable from the road or the map.
static func deposit(b: Bld, block: Dictionary, drop: float) -> void:
	var copper: bool = block.resource == "copper"
	var ore := 0xda5b24 if copper else 0x4b8baa
	var glint: int = TINT[block.resource]
	var w: float = block.w
	var h: float = block.h
	var d: float = block.d
	b.enter(block.x, block.y, block.z)
	b.shade(0, 0, 0, w + 1.4, d + 1.4)
	b.vox(Bld.Mat.ROCK, 0, -drop - 0.12, 0, w, h * 0.49 + drop, d, 0x494959)
	b.vox(Bld.Mat.ROCK, -0.07, 0, -0.09, w * 0.83, h * 0.8, d * 0.78, 0x646277)
	b.vox(Bld.Mat.ROCK, -0.32, 0, -0.26, w * 0.52, h, d * 0.48, 0x777781)
	for s: float in [-1.0, 1.0]:
		b.vox(Bld.Mat.METAL, s * 0.44, h * 0.35, s * d * 0.39 - 0.09, 0.42, 0.46, 0.22, ore)
		b.glow(s * 0.44, h * 0.50, s * d * 0.39 - 0.09, 0.30, 0.22, 0.25, glint, 1.2)
		b.glow(s * w * 0.42 - 0.07, h * 0.39, 0.32, 0.16, 0.35, 0.24, glint, 1.2)
	for i in 3:
		var x := -0.68 + i * 0.38
		var y := h - 0.12 + (0.12 if i == 1 else 0.0)
		var z := -0.58 + i * 0.28
		var length := 0.38 if copper else 0.82
		b.vox(Bld.Mat.METAL, x, y - 0.17, z, 0.37, 0.42, length, ore)
		b.glow(x, y + 0.22, z, 0.33, 0.12, length * 0.9, glint, 1.45, Bld.Shine.PULSE)
	b.leave()

func _init(parent: Node3D) -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	var cube := BoxMesh.new()
	cube.material = paint
	_corners = _batch(parent, cube, 12)
	_chips = _batch(parent, cube, CHIPS)

func _batch(parent: Node3D, cube: BoxMesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = cube
	batch.use_colors = true
	batch.instance_count = count
	batch.visible_instance_count = 0
	var view := MultiMeshInstance3D.new()
	view.multimesh = batch
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)
	return batch

func focus(block: Dictionary, track: RefCounted) -> void:
	var bid := int(block.get("id", -1))
	if bid == _target:
		return
	_target = bid
	_corners.visible_instance_count = 0
	if bid == -1:
		return
	var tint := Color.hex((int(TINT[block.resource]) << 8) | 255)
	var i := 0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x: float = block.x + sx * (block.w * 0.5 + 0.24)
			var z: float = block.z + sz * (block.d * 0.5 + 0.24)
			var corner := Vector3(x, track.height_at(x, z) + 0.19, z)
			for line: Vector3 in [Vector3(-sx, 0, 0), Vector3(0, 0, -sz), Vector3.UP]:
				var size := Vector3.ONE * 0.12 + line.abs() * 0.48
				_corners.set_instance_transform(i, Transform3D(Basis.from_scale(size), corner + line * 0.24))
				_corners.set_instance_color(i, tint if line == Vector3.UP else Color.WHITE)
				i += 1
	_corners.visible_instance_count = i

func hit(block: Dictionary, player: Vector3) -> void:
	var at := Vector3(block.x, block.y, block.z)
	var dx: float = block.w * 0.5
	var dz: float = block.d * 0.5
	var nearest := at + Vector3(clampf(player.x - at.x, -dx, dx), 0, clampf(player.z - at.z, -dz, dz))
	_normal = Vector3(player.x - nearest.x, 0, player.z - nearest.z).normalized()
	_impact = nearest + Vector3.UP * minf(block.h, 1.1) + _normal * 0.15
	_age = 0.0
	var tint := Color.hex((int(TINT[block.resource]) << 8) | 255)
	for i in CHIPS:
		_chips.set_instance_color(i, Color.WHITE if i % 4 == 0 else tint.darkened(0.13 * (i % 3)))
	update(0.0)

func update(delta: float) -> void:
	if _age >= DURATION:
		return
	_age += delta
	if _age >= DURATION:
		_chips.visible_instance_count = 0
		return
	var fade := 1.0 - _age / DURATION
	for i in CHIPS:
		var angle := i * TAU / CHIPS
		var velocity := _normal * 2.7 + Vector3(cos(angle) * 2.8, 2.7 + (i % 4), sin(angle) * 2.8)
		var pos := _impact + velocity * _age - Vector3.UP * (10.0 * _age * _age)
		var spin := Basis(Vector3(0.6, 0.8, 0), angle + _age * 12.0)
		_chips.set_instance_transform(i, Transform3D(spin.scaled(Vector3.ONE * (0.15 + 0.06 * (i % 3)) * fade), pos))
	_chips.visible_instance_count = CHIPS
