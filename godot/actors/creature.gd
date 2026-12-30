extends Node3D

## Piglins, Blazes and Endermen for Zombie Run, plus the food and gear models
## that arrived with them. A creature stands in for a small zombie's own body
## and is posed from the same stride, so its feet still match the road.
const ShapeBuilder = preload("geometry.gd")
const Kit = preload("kit.gd")

const FIRE := Color("ffb02e")
const EMBER := Color("ff6b1a")
const INK := Color("1d1629")
const VIOLET := Color("f07bff")

static var _meshes: Dictionary[String, ArrayMesh] = {}

var look := ""
var _torso: MeshInstance3D
var _head: MeshInstance3D
var _arms: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []
var _feet: Array[MeshInstance3D] = []
var _rings: Array[Node3D] = []

func build(kind: String, paint: Material) -> void:
	look = kind
	match kind:
		"piglin":
			_torso = _part(self, "piglin_body", Vector3(0, 1.0, 0), paint)
			_head = _part(_torso, "piglin_helmet", Vector3(0, 0.78, -0.04), paint)
			for hand: int in [-1, 1]:
				_arms.append(_part(_torso, "piglin_upper_arm", Vector3(0.50 * hand, 0.14, 0), paint))
				# Only the right hand carries the axe.
				_hands.append(_part(_arms[-1], "piglin_glove%d" % hand, Vector3(0, -0.30, 0), paint))
				_legs.append(_part(_torso, "piglin_thigh", Vector3(0.20 * hand, -0.30, 0), paint))
				_feet.append(_part(_legs[-1], "piglin_boot", Vector3(0, -0.28, 0), paint))
		"enderman":
			_torso = _part(self, "ender_body", Vector3(0, 1.92, 0), paint)
			_head = _part(_torso, "ender_head", Vector3(0, 0.66, -0.02), paint)
			for hand: int in [-1, 1]:
				_arms.append(_part(_torso, "ender_arm", Vector3(0.38 * hand, 0.30, 0), paint))
				_legs.append(_part(_torso, "ender_leg", Vector3(0.15 * hand, -0.36, 0), paint))
		"blaze":
			_torso = _part(self, "blaze_head", Vector3(0, 2.05, 0), paint)
			for tier in 3:
				var ring := Node3D.new()
				_torso.add_child(ring)
				_rings.append(ring)
				for i in 4:
					var angle := TAU * i / 4.0 + tier * 0.5
					var radius := 0.72 - tier * 0.13
					var rod := _part(ring, "blaze_rod", Vector3(cos(angle) * radius, 0, sin(angle) * radius), paint)
					rod.rotation.z = 0.10 * cos(angle)
					rod.rotation.x = -0.10 * sin(angle)
	visible = false

func _part(parent: Node3D, kind: String, at: Vector3, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = part_mesh(kind)
	node.material_override = paint
	node.position = at
	parent.add_child(node)
	return node

func pose(t: float, runner, sway: float, bounce: float, tilt: float, breath: float) -> void:
	var who: int = runner.id
	match look:
		"piglin":
			_torso.position.y = 1.0 + bounce
			_torso.rotation = Vector3(-0.16, -0.09 * sway, -0.06 * sway - 0.18 * tilt)
			_head.rotation = Vector3(0.12 + 0.05 * breath, 0.10 * sway + 0.24 * tilt, 0.08 * sin(t * 4.1 + who))
			for i in 2:
				var s := float(i * 2 - 1)
				_legs[i].rotation.x = 0.05 + 0.95 * s * sway
				_feet[i].rotation.x = -0.08 - maxf(0.0, -s * sway) * 0.85
				# The axe is held high while the piglin charges.
				_arms[i].rotation = Vector3(1.55 + 0.35 * sin(t * 8.0 + who) if i == 1 else 0.55 - 0.7 * sway, 0.0, 0.14 * s)
				_hands[i].rotation.x = 0.45
		"enderman":
			_torso.position.y = 1.92 + bounce * 0.7
			_torso.rotation = Vector3(-0.10, -0.05 * sway, -0.12 * tilt + 0.03 * sin(t * 13.0 + who))
			_head.rotation = Vector3(0.10 + 0.05 * breath, 0.16 * tilt, 0.05 * sin(t * 17.0 + who))
			for i in 2:
				var s := float(i * 2 - 1)
				_legs[i].rotation.x = 0.75 * s * sway
				_arms[i].rotation = Vector3(1.05 + 0.22 * sin(t * 3.4 + s + who), 0.0, 0.10 * s)
		"blaze":
			var glow: float = 1.0 if runner.windup > 0.0 else 0.0
			_torso.position.y = 2.05 + 0.24 * sin(t * 2.7 + who) + 0.25 * glow
			_torso.rotation = Vector3(-0.22 * glow, 0.0, -0.15 * tilt)
			for tier in 3:
				_rings[tier].position.y = -0.58 - tier * 0.42 + 0.10 * sin(t * 3.0 + tier * 1.4)
				_rings[tier].rotation.y = t * (2.4 + 3.6 * glow) * (1.0 if tier % 2 == 0 else -1.0) + tier

static func part_mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		_meshes[kind] = _model(kind)
	return _meshes[kind]

static func _model(kind: String) -> ArrayMesh:
	if kind.begins_with("piglin_"):
		var part := kind.trim_prefix("piglin_")
		return Kit.piglin_part(StringName(part.trim_suffix("1").trim_suffix("-")), 1 if part.ends_with("e1") else -1)
	var g := ShapeBuilder.new()
	match kind:
		"ender_body":
			g.box(Vector3.ZERO, Vector3(.56, .86, .34), INK, .04, .5)
			g.box(Vector3(0, .02, -.18), Vector3(.20, .30, .03), Color("4b2f73"), .01, .4, .25, Vector3(0, 0, PI * .25))
		"ender_head":
			g.box(Vector3.ZERO, Vector3(.62, .60, .60), INK, .05, .5)
			g.box(Vector3(0, -.23, -.27), Vector3(.40, .07, .10), Color("0c0714"), .01, .4)
			for s: float in [-1.0, 1.0]:
				g.box(Vector3(s * .17, .02, -.305), Vector3(.23, .10, .03), VIOLET, .01, .15, .95)
				g.box(Vector3(s * .17, .02, -.32), Vector3(.08, .10, .02), Color("fff0ff"), .01, .10, .95)
		"ender_arm":
			g.box(Vector3(0, -.64, 0), Vector3(.17, 1.42, .17), INK, .03, .5)
			g.box(Vector3(0, -1.32, -.02), Vector3(.19, .20, .22), Color("35264d"), .03, .4)
		"ender_leg":
			g.box(Vector3(0, -.76, 0), Vector3(.18, 1.56, .18), INK, .03, .5)
		"blaze_head":
			g.box(Vector3.ZERO, Vector3(.84, .78, .78), FIRE, .05, .3, .62)
			g.box(Vector3(0, .26, 0), Vector3(.88, .18, .82), Color("ffd84a"), .04, .3, .72)
			g.box(Vector3(0, -.31, -.02), Vector3(.86, .14, .80), Color("c9610f"), .03, .35, .35)
			for s: float in [-1.0, 1.0]:
				g.box(Vector3(s * .21, .02, -.40), Vector3(.24, .17, .04), Color("2a0f05"), .01, .3)
				g.box(Vector3(s * .18, .02, -.42), Vector3(.10, .11, .03), Color("fff6c8"), .01, .1, .95)
				g.box(Vector3(s * .21, .15, -.41), Vector3(.30, .07, .05), Color("8a3a0a"), .01, .3, .1, Vector3(0, 0, -s * .32))
		"blaze_rod":
			g.box(Vector3.ZERO, Vector3(.16, .74, .16), FIRE, .03, .25, .72)
			g.box(Vector3(0, .24, 0), Vector3(.18, .10, .18), Color("fff0a0"), .02, .2, .9)
			g.box(Vector3(0, -.28, 0), Vector3(.18, .12, .18), EMBER, .02, .2, .6)
		"held_rod":
			# Handle at the origin and tip along -Z and up, like the sword.
			var lean := Vector3(-.35, 0, 0)
			g.box(Vector3(0, .50, -.16), Vector3(.13, 1.26, .13), FIRE, .03, .22, .80, lean)
			for i in 3:
				g.box(Vector3(0, .20 + .34 * i, -.05 - .125 * i), Vector3(.18, .09, .18), Color("fff0a0"), .02, .2, .9, lean)
			g.box(Vector3(0, 1.12, -.39), Vector3(.24, .24, .24), EMBER, .04, .15, .95, Vector3(.5, .6, .3))
		"held_shield":
			_shield(g, 1.0)
		"dragon_face":
			# Laid over Kit.dragon_body_mesh when the head fills the screen.
			g.box(Vector3(0, 1.45, -9.30), Vector3(1.90, .72, 1.62), Color("5a3a8c"), .10, .36, .10)
			g.box(Vector3(0, 2.38, -9.30), Vector3(2.20, 1.24, 1.30), Color("4a2d78"), .12, .36, .08)
			g.box(Vector3(0, .98, -9.98), Vector3(1.46, .56, .24), Color("8a1fc4"), .04, .2, .75)
			for i in 6:
				var x := (i - 2.5) * .25
				g.box(Vector3(x, 1.21, -10.10), Vector3(.15, .22, .13), Color("fff6ff"), .02, .2, .35)
				g.box(Vector3(x + .06, .78, -10.10), Vector3(.13, .17, .13), Color("fff6ff"), .02, .2, .35)
			for s: float in [-1.0, 1.0]:
				g.box(Vector3(s * .42, 1.60, -10.05), Vector3(.20, .13, .08), VIOLET, .02, .2, .8)
				g.box(Vector3(s * .60, 2.36, -9.94), Vector3(.66, .46, .16), Color("ff5cf6"), .03, .1, .98)
				g.box(Vector3(s * .52, 2.36, -10.04), Vector3(.16, .42, .06), Color("2a0838"), .02, .2)
				g.box(Vector3(s * .62, 2.74, -9.98), Vector3(.92, .20, .34), Color("8f66cc"), .04, .4, .12, Vector3(0, 0, s * .30))
				g.box(Vector3(s * .95, 3.30, -8.90), Vector3(.34, 1.30, .40), Color("8f66cc"), .05, .4, .1, Vector3(.35, 0, -s * .22))
	return g.bake()

static func _shield(g: ShapeBuilder, s: float) -> void:
	g.box(Vector3.ZERO, Vector3(.86, 1.10, .10) * s, Color("8f5b34"), .04, .5)
	for x: float in [-1.0, 1.0]:
		g.box(Vector3(.41 * x, 0, -.01) * s, Vector3(.10, 1.16, .15) * s, Kit.SILVER, .03, .2, .1)
	for y: float in [-1.0, 1.0]:
		g.box(Vector3(0, .54 * y, -.01) * s, Vector3(.92, .10, .15) * s, Kit.SILVER, .03, .2, .1)
	g.box(Vector3(0, 0, -.07) * s, Vector3(.30, .30, .10) * s, Kit.GOLD, .03, .18, .45, Vector3(0, 0, PI * .25))

## Models for food and gear on the road. Returns null for anything Kit draws.
static func item_mesh(kind: String) -> ArrayMesh:
	if kind not in ["apple", "bread", "chicken", "rod", "bow", "guard"]:
		return null
	if _meshes.has("item_" + kind):
		return _meshes["item_" + kind]
	var g := ShapeBuilder.new()
	match kind:
		"apple":
			g.box(Vector3(0, -.02, 0), Vector3(.72, .66, .72), Color("ea2f33"), .17, .22, .22)
			g.box(Vector3(-.17, .10, -.33), Vector3(.14, .20, .08), Color("ffb3ab"), .03, .15, .5)
			g.box(Vector3(.02, .42, 0), Vector3(.09, .28, .09), Color("7a4a2a"), .02, .5, 0, Vector3(0, 0, -.25))
			g.box(Vector3(.20, .46, 0), Vector3(.32, .09, .20), Color("5fd84a"), .03, .3, .3, Vector3(0, 0, .35))
		"bread":
			var turn := Vector3(0, 0, .42)
			g.box(Vector3.ZERO, Vector3(1.10, .46, .48), Color("d98f3c"), .16, .5, .14, turn)
			for i in 3:
				var at := Basis.from_euler(turn) * Vector3(-.30 + .30 * i, .19, 0)
				g.box(at, Vector3(.10, .14, .40), Color("ffe0a0"), .03, .5, .28, turn + Vector3(0, .5, 0))
		"chicken":
			var turn := Vector3(0, 0, -.62)
			g.box(Vector3(.13, .16, 0), Vector3(.66, .62, .56), Color("d9782a"), .17, .34, .18, turn)
			g.box(Vector3(.24, .30, -.18), Vector3(.24, .22, .20), Color("ffb45c"), .06, .3, .3, turn)
			g.box(Vector3(-.28, -.34, 0), Vector3(.16, .52, .16), Color("fff3dc"), .04, .4, .2, turn)
			for s: float in [-1.0, 1.0]:
				g.box(Vector3(-.41, -.52, 0) + Basis.from_euler(turn) * Vector3(.09 * s, 0, 0), Vector3(.17, .17, .17), Color("fffaf0"), .05, .4, .25, turn)
		"rod":
			var turn := Vector3(0, 0, .6)
			g.box(Vector3.ZERO, Vector3(.20, 1.30, .20), FIRE, .04, .22, .85, turn)
			for i in 3:
				g.box(Basis.from_euler(turn) * Vector3(0, -.42 + .42 * i, 0), Vector3(.27, .11, .27), Color("fff0a0"), .02, .2, .95, turn)
		"bow":
			for s: float in [-1.0, 1.0]:
				g.box(Vector3(-.10, .20 * s, 0), Vector3(.14, .42, .14), Color("9a5f34"), .03, .46, .10, Vector3(0, 0, .26 * s))
				g.box(Vector3(.05, .52 * s, 0), Vector3(.12, .38, .12), Color("b9783f"), .03, .46, .10, Vector3(0, 0, .58 * s))
				g.box(Vector3(.20, .70 * s, 0), Vector3(.15, .15, .15), Kit.CYAN, .02, .12, .72, Vector3(0, 0, .8 * s))
			g.box(Vector3(.20, 0, 0), Vector3(.035, 1.38, .035), Kit.ICE, .005, .3, .6)
			g.box(Vector3(.10, 0, 0), Vector3(.98, .08, .08), Color("ffe08a"), .01, .4, .3)
			g.box(Vector3(-.46, 0, 0), Vector3(.24, .22, .20), Kit.CYAN, .02, .12, .8, Vector3(0, 0, PI * .25))
		"guard":
			_shield(g, .95)
	_meshes["item_" + kind] = g.bake()
	return _meshes["item_" + kind]

## One running piglin in a single mesh, caught mid-stride. The patrols on the
## floating fortresses flick between the two strides.
static func patrol_mesh(stride: float) -> ArrayMesh:
	var key := "patrol%d" % int(signf(stride))
	if _meshes.has(key):
		return _meshes[key]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var torso := Transform3D(Basis.from_euler(Vector3(-.14, 0, 0)), Vector3(0, 1.0, 0))
	tool.append_from(part_mesh("piglin_body"), 0, torso)
	tool.append_from(part_mesh("piglin_helmet"), 0, torso * Transform3D(Basis.IDENTITY, Vector3(0, .78, -.04)))
	for hand: int in [-1, 1]:
		var arm := torso * Transform3D(Basis.from_euler(Vector3(1.5 if hand == 1 else .6 * stride, 0, .14 * hand)), Vector3(.50 * hand, .14, 0))
		tool.append_from(part_mesh("piglin_upper_arm"), 0, arm)
		tool.append_from(part_mesh("piglin_glove%d" % hand), 0, arm * Transform3D(Basis.from_euler(Vector3(.45, 0, 0)), Vector3(0, -.30, 0)))
		var leg := torso * Transform3D(Basis.from_euler(Vector3(.85 * hand * stride, 0, 0)), Vector3(.20 * hand, -.30, 0))
		tool.append_from(part_mesh("piglin_thigh"), 0, leg)
		tool.append_from(part_mesh("piglin_boot"), 0, leg * Transform3D(Basis.from_euler(Vector3(-.3, 0, 0)), Vector3(0, -.28, 0)))
	_meshes[key] = tool.commit()
	return _meshes[key]
