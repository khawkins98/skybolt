extends RefCounted

## Door-local +Z faces the room. Keep all four looks on the same pair of
## materials, and reuse each baked model across every room in the maze.
const Geometry = preload("../actors/geometry.gd")
const Journal = preload("../journal.gd")
const HALF_WIDTH := 1.17
const TOP := 3.34
const DARK := Color("123347")
const TEAL := Color("158b8e")
const GOLD := Color("ffbf51")
const LIGHT := Color("fff3b7")
const WHITE := Color("fffbed")
# Deeper shades of the preview colours keep the brass trim visible in the light.
const ENAMEL := {
	"speed": Color("e8780a"),
	"shield": Color("128adf"),
	"echo": Color("7955bb"),
	"jump": Color("19af53"),
}

var _paint := ShaderMaterial.new()
var _lettering := StandardMaterial3D.new()
var _titles: Dictionary[String, TextMesh] = {}
var _frame: ArrayMesh
var _panels: Dictionary[String, ArrayMesh] = {}
var _passage: ArrayMesh
var _garden: ArrayMesh
var _stairs: ArrayMesh
var _marble: ArrayMesh

func _init() -> void:
	_paint.shader = preload("../actors/paint.gdshader")
	_lettering.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lettering.albedo_color = WHITE

func portal(parent: Node3D, door: Dictionary, finale: bool) -> Node3D:
	if not _frame:
		_frame = _make_frame()
		_passage = _make_passage()
		_garden = _make_garden()
	var frame := _place(parent, _frame, door.pos)
	frame.basis = Basis(Vector3.UP.cross(door.normal), Vector3.UP, door.normal)
	_place(frame, _garden if finale else _passage, Vector3.ZERO)
	var title: String = "BACK" if door.subject == "echo" else Journal.SUBJECTS[door.subject]
	_sign(frame, "EXIT" if finale else title, Vector3(0, 3.93, 0.21), 0.58)
	if finale:
		return null
	var subject: String = door.subject
	if not _panels.has(subject):
		_panels[subject] = _make_panel(ENAMEL[subject])
	var panel := _place(frame, _panels[subject], Vector3(-HALF_WIDTH, 0, 0.04))
	_sign(panel, "..." if subject == "echo" else "?", Vector3(HALF_WIDTH, 2.15, 0.178), 1.20)
	return panel

func stairs(parent: Node3D, pos: Vector3, normal: Vector3) -> Node3D:
	if not _stairs:
		_stairs = _make_stairs()
		var charm := Geometry.new()
		charm.disc(Vector3.ZERO, 0.122, 0.086, GOLD, Vector3.ZERO, 0.2, 0.31)
		charm.disc(Vector3(-0.035, 0.045, 0.045), 0.038, 0.018, WHITE)
		_marble = charm.bake()
	var art := _place(parent, _stairs, pos)
	art.basis = Basis(Vector3.UP.cross(normal), Vector3.UP, normal)
	return _place(art, _marble, Vector3(0, 2.72, 0.29))

func _place(parent: Node3D, mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _paint
	piece.position = pos
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

func _sign(parent: Node3D, title: String, pos: Vector3, height: float) -> void:
	if not _titles.has(title):
		var letters := TextMesh.new()
		letters.font = preload("res://assets/lilita-one.ttf")
		letters.font_size = 100
		letters.pixel_size = height / 100.0
		letters.depth = 0.01
		letters.text = title
		_titles[title] = letters
	_place(parent, _titles[title], pos).material_override = _lettering

static func _make_frame() -> ArrayMesh:
	var g := Geometry.new()
	for side in [-1.0, 1.0]:
		var post := Vector3(side * (HALF_WIDTH + 0.13), 0, 0.085)
		g.box(post + Vector3.UP * 1.76, Vector3(0.30, 3.52, 0.16), DARK)
		g.box(post + Vector3(0, 1.76, 0.09), Vector3(0.11, 3.5, 0.06), GOLD)
		for y in [0.20, TOP]:
			g.box(post + Vector3.UP * y, Vector3(0.47, 0.34, 0.26), TEAL)
			g.box(post + Vector3.UP * y, Vector3(0.50, 0.09, 0.28), GOLD)
		var lamp := Vector3(side * 1.87, 2.4, 0.14)
		g.disc(lamp - Vector3.BACK * 0.11, 0.23, 0.07, DARK)
		g.box(lamp, Vector3(0.24, 0.58, 0.24), LIGHT, 0.075, 0.4, 1.0)
		for end in [-0.31, 0.31]:
			g.box(lamp + Vector3.UP * end, Vector3(0.29, 0.10, 0.29), GOLD)
	# Crown and enamel subject plaque.
	g.box(Vector3(0, TOP + 0.10, 0.08), Vector3(3.0, 0.22, 0.18), DARK)
	g.box(Vector3(0, TOP + 0.18, 0.08), Vector3(3.18, 0.10, 0.25), GOLD)
	g.box(Vector3(0, 3.91, 0.095), Vector3(2.68, 0.94, 0.14), GOLD, 0.12)
	g.box(Vector3(0, 3.91, 0.145), Vector3(2.56, 0.80, 0.10), DARK, 0.09)
	_star(g, Vector3(0, 4.43, 0.15), 0.28)
	return g.bake()

static func _make_panel(enamel: Color) -> ArrayMesh:
	var g := Geometry.new()
	# Origin at the left hinge, so the door swings into the light.
	var mid := Vector3(HALF_WIDTH, TOP * 0.5, -0.07)
	g.box(mid, Vector3(HALF_WIDTH * 2, TOP, 0.14), enamel, 0.035, 0.30, 0.08)
	for side in [-1.0, 1.0]:
		g.box(mid + Vector3(0.99 * side, 0, 0.08), Vector3(0.05, 2.98, 0.04), GOLD)
		g.box(mid + Vector3(0, 1.49 * side, 0.08), Vector3(2.03, 0.05, 0.04), GOLD)
		for y in [0.39, 2.95]:
			_star(g, Vector3(HALF_WIDTH + 0.78 * side, y, 0.03), 0.17)
	g.box(Vector3(HALF_WIDTH, 0.74, 0.02), Vector3(0.42, 0.42, 0.07), GOLD, 0.02, 0.29, 0.21, Vector3(0, 0, PI * 0.25))
	g.disc(Vector3(HALF_WIDTH, 0.79, 0.07), 0.071, 0.032, DARK)
	g.box(Vector3(HALF_WIDTH, 0.69, 0.07), Vector3(0.075, 0.115, 0.035), DARK)
	g.disc(Vector3(HALF_WIDTH, 2.15, 0.065), 0.72, 0.12, GOLD, Vector3.ZERO, 0.22, 0.12, 32)
	g.disc(Vector3(HALF_WIDTH, 2.15, 0.13), 0.63, 0.065, DARK, Vector3.ZERO, 0.26, 0.0, 32)
	g.disc(Vector3(HALF_WIDTH + 0.77, 1.22, 0.07), 0.14, 0.16, GOLD)
	return g.bake()

static func _star(g: Geometry, pos: Vector3, size: float) -> void:
	var shape := PackedVector2Array()
	for i in 8:
		shape.append(Vector2.UP.rotated(i * PI / 4.0) * (size if i % 2 == 0 else size * 0.36))
	g.badge(pos, shape, LIGHT, 0.024, Vector3.ZERO, 0.32)

# Only the final room reveals the garden. Other rooms open into a pocket
# of golden sky filled with floating stars, on every answer.
static func _make_passage() -> ArrayMesh:
	var g := Geometry.new()
	for side in [-1, 1]:
		g.box(Vector3(1.23 * side, 1.74, -1.32), Vector3(0.12, 3.6, 2.8), GOLD, 0.03, 0.8, 0.48)
	for y in [-0.10, 3.44]:
		g.box(Vector3(0, y, -1.32), Vector3(2.6, 0.2, 2.8), LIGHT, 0.03, 0.8, 0.65)
	g.box(Vector3(0, 1.74, -2.74), Vector3(2.6, 3.6, 0.2), Color("ff9c34"), 0.03, 0.8, 0.36)
	for i in 4:
		g.disc(Vector3(0, 1.7, -2.58 + 0.04 * i), 1.27 - 0.22 * i, 0.025, GOLD.lerp(WHITE, i * 0.3), Vector3.ZERO, 0.9, 0.38, 40)
	for side in [-1, 1]:
		_star(g, Vector3(0.72 * side, 1.60 - 0.63 * side, -1.13), 0.33)
		_star(g, Vector3(0.86 * side, 1.60 + 1.19 * side, -1.74), 0.18)
		_star(g, Vector3(0.40 * side, 1.60 - 1.18 * side, -1.21), 0.11)
	return g.bake()

static func _make_garden() -> ArrayMesh:
	var g := Geometry.new()
	var sky := Color("6dcfff")
	for side in [-1, 1]:
		g.box(Vector3(1.23 * side, 1.74, -1.32), Vector3(0.12, 3.6, 2.8), LIGHT, 0.03, 0.8, 0.6)
	g.box(Vector3(0, 3.45, -1.32), Vector3(2.6, 0.20, 2.8), sky, 0.03, 0.8, 0.7)
	g.box(Vector3(0, -0.09, -1.32), Vector3(2.6, 0.2, 2.78), LIGHT, 0.03, 0.8, 0.45)
	g.box(Vector3(0, 1.74, -2.74), Vector3(2.6, 3.6, 0.2), sky, 0.03, 0.8, 0.42)
	g.disc(Vector3(0.21, 2.33, -2.56), 0.38, 0.08, Color("fff695"), Vector3.ZERO, 0.4, 0.7, 32)
	for side in [-1, 1]:
		var arch := PackedVector2Array()
		for step in 10:
			var angle := step * PI / 18.0
			arch.append(Vector2(side * cos(angle) * HALF_WIDTH, TOP - 0.82 + sin(angle) * 0.82))
		arch.append(Vector2(side * HALF_WIDTH, TOP))
		g.badge(Vector3(0, 0, 0.035), arch, TEAL)
		var cloud := Vector3(1.1 * side, 2.32 + side * 0.47, -2.54)
		g.box(cloud, Vector3(1.21, 0.22, 0.20), WHITE, 0.1, 0.66, 0.45)
		g.disc(cloud + Vector3.UP * 0.12, 0.23, 0.20, WHITE, Vector3.ZERO, 0.5, 0.55)
		g.disc(Vector3(1.3 * side, -0.20, -2.49 + side * 0.075), 1.55, 0.12, Color("9de56b"), Vector3.ZERO, 0.7, 0.21, 32)
		for i in 3:
			var tree := Vector3(side * (1.12 - 0.27 * i), 1.35 - 0.10 * i, -2.24 + i * 0.13)
			g.box(tree, Vector3(0.41, 0.91 - 0.19 * i, 0.32), Color("27be82"), 0.14, 0.6, 0.19)
		for i in 5:
			var bush := Vector3(side * 1.10, 0.12, -0.35 - i * 0.47)
			g.box(bush, Vector3(0.65, 0.5 + i * 0.14, 0.73), Color("61db70"), 0.24, 0.7, 0.24)
			g.disc(bush + Vector3(-side * 0.14, 0.30 + i * 0.06, 0.20), 0.085, 0.12, GOLD if i % 2 else WHITE)
	return g.bake()

# A shallow shadow box with stairs growing up from the floor and down
# from the ceiling. The two flights meet impossibly in midair.
static func _make_stairs() -> ArrayMesh:
	var g := Geometry.new()
	var center := Vector3(0, 2.72, 0.06)
	g.box(center, Vector3(3.10, 2.17, 0.11), GOLD)
	g.box(center + Vector3.BACK * 0.06, Vector3(2.93, 2.00, 0.07), Color("3c4389"))
	for side in [-1, 1]:
		for i in 5:
			var step := center + Vector3(side * (1.19 - i * 0.27), side * (0.90 - i * 0.20), 0.15)
			g.box(step, Vector3(0.36, 0.22, 0.13), LIGHT if side > 0 else Color("58f5ff"), 0.012)
		# Two lamp posts show which way is up on each staircase.
		var pole := center + Vector3(side * 1.15, side * 0.42, 0.15)
		g.box(pole, Vector3(0.055, 0.81, 0.06), GOLD)
		g.box(pole - Vector3.UP * side * 0.40, Vector3(0.20, 0.27, 0.12), LIGHT, 0.04, 0.40, 0.53)
		g.box(pole - Vector3.UP * side * 0.56, Vector3(0.29, 0.065, 0.14), GOLD)
		_star(g, center + Vector3(side * 0.81, side * -0.42, 0.16), 0.19)
		_star(g, center + Vector3(side * 0.46, side * -0.68, 0.16), 0.08)
	return g.bake()
