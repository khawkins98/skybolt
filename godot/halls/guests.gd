extends Node3D
## Rigid toys share the runner paint and are built before shader warm-up.
## Simulation owns encounters. These poses only use its position and clocks.
const Models = preload("guest_models.gd")
const Shape = preload("../actors/geometry.gd")
const PAINT = preload("../actors/paint.gdshader")
const SHADOW = preload("../actors/shadow.gdshader")

var _paint := ShaderMaterial.new()
var _monster := ShaderMaterial.new()
var _shade := ShaderMaterial.new()
var _chest := Node3D.new()
var _lid: Node3D
var _prize: Node3D
var _opened_at := -1.0
var _chest_stars: Array[Node3D] = []
var _trader := Villager.new()
var _sage := Villager.new()
var _zombie := Node3D.new()
var _coat: Node3D
var _head: Node3D
var _arms: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _bramble := Node3D.new()
var _bud: Node3D
var _shoot: Node3D
var _legs: Array[Node3D] = []
var _stars: Array[Node3D] = []
var _last_windup := 0.0
var _swipe_at := -5.0
var _cupboard := preload("cupboard.gd").new()

func _init() -> void:
	_paint.shader = PAINT
	_monster.shader = PAINT
	_shade.shader = SHADOW
	_paint.set_shader_parameter("lens_gap", 1.52)
	_monster.set_shader_parameter("lens_gap", 1.04)
	add_child(_cupboard)
	_build_chest()
	_build_villager(_trader, false)
	_build_villager(_sage, true)
	_build_foes()

func _piece(parent: Node3D, form: Shape, at := Vector3.ZERO, foe := false) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = form.bake()
	piece.material_override = _monster if foe else _paint
	piece.position = at
	parent.add_child(piece)
	return piece

func _stand(root: Node3D, width: float) -> void:
	add_child(root)
	root.visible = false
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(width, width * 0.78)
	shadow.mesh = plane
	shadow.position.y = 0.028
	shadow.material_override = _shade
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shadow)

func _build_chest() -> void:
	_stand(_chest, 3.13)
	_piece(_chest, Models.chest())
	_prize = _piece(_chest, Models.prize())
	_lid = _piece(_chest, Models.lid(), Vector3(0, 0.933, -0.55))
	for i in 5:
		_chest_stars.append(_piece(_chest, Models.sparkle(Models.SUN if i % 2 else Models.SKY)))

class Villager extends Node3D:
	var head: Node3D
	var hand: Node3D
	var left: Node3D
	var shoes: Array[Node3D] = []
	var sign: Node3D

func _build_villager(puppet: Villager, sage: bool) -> void:
	_stand(puppet, 2.12)
	_piece(puppet, Models.villager(sage))
	puppet.head = _piece(puppet, Models.villager_head(sage), Vector3(0, 1.57, 0))
	for x in [-0.2, 0.2]:
		puppet.shoes.append(_piece(puppet, Models.shoe(), Vector3(x, 0, 0)))
	puppet.left = _piece(puppet, Models.sleeve(false, sage), Vector3(-0.49, 1.01, 0))
	puppet.hand = _piece(puppet, Models.sleeve(false, sage), Vector3(0.49, 1.01, 0))
	puppet.sign = _piece(puppet, Models.sign(sage), Vector3.UP * 2.91)

func _build_foes() -> void:
	_stand(_zombie, 1.86)
	_coat = _piece(_zombie, Models.zombie(), Vector3.UP * 0.917, true)
	_head = _piece(_coat, Models.zombie_head(), Vector3.UP * 0.842, true)
	_stand(_bramble, 2.98)
	_bud = _piece(_bramble, Models.bramble(), Vector3.UP * 0.796, true)
	_shoot = _piece(_bud, Models.tendrils(), Vector3.UP * 0.389, true)
	for x in [-1, 1]:
		_arms.append(_piece(_coat, Models.sleeve(true), Vector3(x * 0.469, 0.199, 0), true))
		_feet.append(_piece(_zombie, Models.boot(), Vector3(x * 0.2, 0.531, 0), true))
		_legs.append(_piece(_bramble, Models.tripod(x), Vector3.ZERO, true))
	for i in 9:
		var star := _piece(self, Models.sparkle(Models.SUN if i % 2 else Models.CREAM))
		star.visible = false
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_stars.append(star)

func sync(halls, pos: Vector3, time: float, first: bool) -> void:
	var finds = halls.finds
	_chest.visible = finds.chest
	if _chest.visible:
		_chest.position = finds.chest_pos
		_animate_chest(pos - _chest.position, finds.lid, time, first)
	_trader.visible = finds.villager == "trader"
	_sage.visible = finds.villager == "sage"
	if _sage.visible or _trader.visible:
		_animate_villager(_sage if _sage.visible else _trader, finds, pos, time)
	_cupboard.sync(halls.battle, time)
	_fight(halls.battle, time)

func _animate_villager(puppet: Villager, finds, pos: Vector3, time: float) -> void:
	var cheer: bool = _sage.visible and finds.solved
	var strolling := puppet.position.distance_squared_to(finds.villager_pos) > 0.000001
	puppet.position = finds.villager_pos
	var toward := pos - puppet.position
	puppet.rotation.y = atan2(toward.x, toward.z)
	for i in 2:
		var stride := time * 8.0 + i * PI
		puppet.shoes[i].position.y = 0.093 * maxf(0.0, sin(stride)) if strolling else 0.0
		puppet.shoes[i].position.z = cos(stride) * 0.114 if strolling else 0.0
	puppet.head.rotation.z = sin(time * 2.5) * 0.1
	puppet.head.rotation.x = sin(time * 3.5) * 0.05
	puppet.hand.rotation = Vector3(-0.63, 0, 2.17 + sin(time * 6.5) * 0.35)
	puppet.left.rotation.z = -puppet.hand.rotation.z if cheer else -0.47
	puppet.sign.position.y = 2.91 + sin(time * 3.0) * 0.09
	puppet.sign.rotation.y = sin(time * 3.5) * 0.46
	puppet.sign.visible = not cheer

func _animate_chest(toward: Vector3, lid: float, time: float, first: bool) -> void:
	if lid <= 0.0:
		_chest.rotation.y = atan2(toward.x, toward.z)
		_opened_at = -1.0
	elif _opened_at < 0.0:
		_opened_at = time
	# Each chest always awards a gem, even when its other contents differ.
	var rise := clampf((time - _opened_at - 0.15) * 1.48, 0.0, 1.0)
	_prize.visible = lid > 0.0 and rise > 0.0 and rise < 1.0
	if _prize.visible:
		_prize.position = Vector3(0, 0.93 + 1.43 * ease(rise, 0.41), 0.34)
		_prize.rotation.y = (rise - 0.55) * PI
		_prize.scale = Vector3.ONE * maxf(0.01, sin(PI * rise))
	_lid.rotation.x = -1.905 * smoothstep(0.0, 1.0, lid)
	for i in _chest_stars.size():
		var star := _chest_stars[i]
		var phase := fposmod(time * 0.7 + i * 0.2, 1.0)
		var lift := 0.71 if first else 1.56
		star.position = Vector3(0.69 * cos(2.4 * i), 1.48 + phase * lift, 0.35 * sin(2.4 * i))
		star.rotation.z = 2.0 * phase
		star.scale = Vector3.ONE * (0.01 + sin(PI * phase) * (1.0 + 1.45 * sin(PI * lid)))
		star.visible = lid < 1.0

func _fight(b, time: float) -> void:
	var visible_foe: bool = b.active or b.vanish > 0.0
	_zombie.visible = visible_foe and b.kind == "zombie"
	_bramble.visible = visible_foe and b.kind == "bramble"
	if not visible_foe:
		_last_windup = 0.0
		_swipe_at = -5.0
		for star in _stars:
			star.visible = false
		return
	var root := _zombie if _zombie.visible else _bramble
	var anticipation: float = b.windup
	var recoil: float = b.hurt
	var fade: float = 1.0 if b.active else b.vanish
	if anticipation < _last_windup and anticipation <= 0 and recoil <= 0.0 and b.active:
		_swipe_at = time
	_last_windup = anticipation
	var strike := clampf((time - _swipe_at) * 3.0, 0.0, 1.0)
	# Carry the pose into the swing when the simulation resets windup.
	anticipation = maxf(anticipation, 1.0 - smoothstep(0.0, 0.44, strike))
	var swipe := sin(strike * PI)
	var grow := smoothstep(0.15, 0.94, b.emergence)
	root.position = b.pos + Vector3.UP * (sin(PI * fade) * 0.38 + sin(PI * grow) * 0.31)
	root.rotation.y = b.facing + (1.0 - fade) * TAU
	root.scale = Vector3.ONE * maxf(0.015, grow * fade)
	_monster.set_shader_parameter("opacity", fade)
	_monster.set_shader_parameter("charge", Vector3(1.0, 0.21, 0.03) * anticipation + Vector3.ONE * recoil)
	var stride: float = b.stride
	if _zombie.visible:
		_coat.rotation = Vector3(0.09 - recoil * 0.45 + swipe * 0.33, swipe * 0.51, 0.093 * sin(stride))
		_head.rotation = Vector3(-0.12 + anticipation * 0.18, 0.0, -0.14 + 0.072 * sin(time * 3.2))
		for i in 2:
			var step := sin(stride + PI * i)
			_feet[i].rotation.x = step * 0.57
			_feet[i].position.y = 0.531 + 0.068 * maxf(0.0, cos(stride + PI * i))
			_arms[i].rotation = Vector3(-1.3 + 0.2 * step - anticipation * 1.1 + swipe * 0.63, 0.0, (-0.19 if i == 0 else 0.19) - 0.39 * swipe)
	else:
		var squeeze := 1.0 - anticipation * 0.41 + swipe * 0.33
		_bud.position.y = 0.796 + 0.047 * sin(stride * 2.0) + (squeeze - 1.0) * 0.51
		_bud.scale = Vector3(1.0 / sqrt(squeeze), squeeze, 1.0)
		_bud.rotation.x = swipe * 0.36 - recoil * 0.59
		_shoot.rotation.z = 0.24 * sin(time * 3.6)
		for i in 2:
			var phase := stride + i * PI
			_legs[i].position = Vector3(0, 0.18 * maxf(0.0, sin(phase)), cos(phase) * 0.243)
	_burst(b.pos, 1.0 - fade if fade < 1.0 else strike, fade < 1.0 or _bramble.visible)

func _burst(at: Vector3, progress: float, sparkling: bool) -> void:
	for i in _stars.size():
		var star := _stars[i]
		star.visible = sparkling and progress < 1.0
		if star.visible:
			var a := i * TAU / _stars.size()
			star.position = at + Vector3(cos(a), 0.0, sin(a)) * (0.6 + progress * 1.42)
			star.position.y += 0.48 + (0.8 + (i % 3) * 0.4) * sin(PI * progress)
			star.rotation = Vector3(0, a, progress * PI)
			star.scale = Vector3.ONE * (1.0 - progress * progress)
