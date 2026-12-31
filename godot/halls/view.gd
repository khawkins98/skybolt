extends Node3D
## One continuous mesh for the room. Cut actual apertures in it so a hinged
## door can swing inwards and the view through the arch has depth.

const Plan = preload("plan.gd")
const Joinery = preload("joinery.gd")
const Geometry = preload("../actors/geometry.gd")
const HEIGHT := 4.8
const CHANNELS := [3, 1, 2, 0]
const PALETTES := [
	# wallpaper, carpet, lower panels, brass
	["ffd674", "b67a46", "a96140", "ffd581"],
	["ffb596", "9e5770", "783d56", "ffd393"],
	["b0c1ff", "66559e", "46517a", "ffdc97"],
	["aff2dc", "509593", "326b6f", "fff2aa"],
]

var sun: DirectionalLight3D
var _room: Node3D
var _panels: Array[Node3D] = []
var _marbles: Array[Node3D] = []
var _interior := ShaderMaterial.new()
var _joinery := Joinery.new()

func build(plan: Plan) -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3e1")
	env.ambient_light_sky_contribution = 0.0
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color("ffeaca")
	env.fog_density = 0.006
	var lighting := WorldEnvironment.new()
	lighting.environment = env
	add_child(lighting)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -28, 0)
	sun.light_energy = 0.64
	sun.directional_shadow_max_distance = 36.0
	add_child(sun)
	_interior.shader = preload("interior.gdshader")
	rebuild(plan)

func rebuild(plan: Plan, echo := false) -> void:
	_panels.clear()
	_marbles.clear()
	if _room:
		_room.free()
	_room = Node3D.new()
	add_child(_room)
	var palette: Array = PALETTES[plan.theme]
	for i in palette.size():
		var ink := Color(palette[i])
		_interior.set_shader_parameter(["paper", "carpet", "wood", "trim"][i], Vector3(ink.r, ink.g, ink.b))
	var portals: Dictionary[Vector3, bool] = {}
	for door in plan.doors:
		portals[door.pos] = true
		_panels.append(_joinery.portal(_room, door, plan.finale))
	if echo:
		portals[plan.echo_pos()] = true
		_joinery.portal(_room, {"pos": plan.echo_pos(), "normal": Vector3.FORWARD, "subject": "echo"}, false)
	var shell := Geometry.new()
	for y in range(1, plan.size - 1):
		for x in range(1, plan.size - 1):
			var tile := Vector2i(x, y)
			if not plan.walls.has(tile):
				_cell(shell, tile, plan, portals)
	var walls := MeshInstance3D.new()
	walls.mesh = shell.bake()
	walls.material_override = _interior
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_room.add_child(walls)

func animate(time: float, opening_index: int, amount: float) -> void:
	# In the pictures a brass marble bounces up the steps, changes
	# gravity at the landing and continues along the ceiling.
	for i in _marbles.size():
		var step := 4.5 - 4.5 * cos(time * 1.1 + i)
		var lift := (0.22 + 0.16 * sin(PI * fmod(step, 1.0))) * clampf((4.5 - step) * 2.0, -1.0, 1.0)
		_marbles[i].position = Vector3((step - 4.5) * 0.264, 1.82 + step * 0.20 + lift, 0.29)
	for i in _panels.size():
		if _panels[i]:
			_panels[i].rotation.y = 1.50 * smoothstep(0.0, 1.0, amount) if opening_index == i else 0.0

func _cell(shell: Geometry, tile: Vector2i, plan: Plan, portals: Dictionary[Vector3, bool]) -> void:
	var center := plan.center(tile)
	var size := plan.cell
	var edges := Color(0, 0, 0, 0)
	for i in Plan.STEPS.size():
		var step: Vector2i = Plan.STEPS[i]
		var channel: int = CHANNELS[i]
		var side := Vector2i(-step.y, step.x)
		if not plan.walls.has(tile + step):
			# A wall diagonally across an open corner still casts a
			# shadow. A small flag continues the brass braid around it.
			if plan.walls.has(tile + step - side):
				edges[channel] = 0.125
			continue
		var normal := -Vector3(step.x, 0, step.y)
		var pos := center - normal * (size * 0.5)
		var portal := portals.has(pos)
		# Pack the four adjoining walls in the colour channels. The floor
		# and ceiling share the same UVs, with +V running towards -Z.
		edges[channel] = 1.0 if portal else 0.5
		var ends := Color(float(plan.walls.has(tile - side)), float(plan.walls.has(tile + side)), float(portal), 1.0)
		var origin := pos + Vector3.UP * HEIGHT * 0.5
		var across := Vector3.UP.cross(normal) * size
		var rise := Vector3.UP * HEIGHT
		if portal:
			var left := 0.5 - Joinery.HALF_WIDTH / size
			var lintel := Joinery.TOP / HEIGHT
			_face(shell, origin, across, rise, ends, Rect2(0, 0, left, 1))
			_face(shell, origin, across, rise, ends, Rect2(1 - left, 0, left, 1))
			_face(shell, origin, across, rise, ends, Rect2(left, lintel, 1 - 2 * left, 1 - lintel))
		else:
			_face(shell, origin, across, rise, ends)
			if plan.has_picture(tile, i):
				_marbles.append(_joinery.stairs(_room, pos, normal))
	_face(shell, center, Vector3.RIGHT * size, Vector3.FORWARD * size, edges)
	_face(shell, center + Vector3.UP * HEIGHT, Vector3.RIGHT * size, Vector3.FORWARD * size, edges, Rect2(0, 1, 1, -1))

static func _face(shell: Geometry, center: Vector3, u: Vector3, v: Vector3, flags: Color, uv := Rect2(0, 0, 1, 1)) -> void:
	var start := shell.vertices.size()
	var normal := u.cross(v).normalized() * signf(uv.size.y)
	for corner: Vector2 in [uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y)]:
		shell.vertex(center + u * (corner.x - 0.5) + v * (corner.y - 0.5), normal, flags, corner)
	shell.indices.append_array(PackedInt32Array([start, start+3, start+1, start+3, start+2, start+1]))
