extends Node3D

## Renders Zombie Run's glowing checkpoint barriers plus the Deep Warden
## and Ender Dragon bosses using the same procedural material pipeline.
const ShapeBuilder = preload("actors/geometry.gd")
const Track = preload("track.gd")
const PAINT = preload("actors/paint.gdshader")

var _time := 0.0
var _barriers: Dictionary = {}
var _warden: Node3D
var _warden_arms: Array[Node3D] = []
var _dragon: Node3D
var _wings: Array[Node3D] = []
var _armour := ShaderMaterial.new()


func build(track: RefCounted) -> void:
	_armour.shader = PAINT
	if track.mode == "adventure":
		# Keep both bosses in view from the isometric approach to their gates.
		var finish: float = -track.adventure_length
		var gate: float = finish + track.checkpoint_spacing
		_build_warden(Vector3(0, track.height_at(0, gate), gate))
		_build_dragon(Vector3(0, track.height_at(0, finish) + 6.5, finish))
		return
	for gate in Track.BARRIER_GATES:
		var z: float = -float(gate) * track.checkpoint_spacing
		var wall := Node3D.new()
		wall.position = Vector3(0, track.height_at(0, z), z)
		var field := MeshInstance3D.new()
		var plane := BoxMesh.new()
		plane.size = Vector3(26.5, 11.2, 0.45)
		field.mesh = plane
		field.position = Vector3(0, 5.6, 0)
		var mat := ShaderMaterial.new()
		var barrier_shader := Shader.new()
		barrier_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform float time = 0.0;
void fragment() {
	float bands = smoothstep(0.55, 0.92, sin(UV.y * 34.0 - time * 5.0));
	float grid_x = smoothstep(0.86, 0.98, abs(sin(UV.x * 32.0)));
	float edge = smoothstep(0.40, 0.50, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	ALBEDO = mix(vec3(0.08, 0.72, 1.0), vec3(0.85, 1.0, 1.0), bands * 0.55 + edge * 0.8 + grid_x * 0.35);
	ALPHA = clamp(0.28 + bands * 0.22 + grid_x * 0.16 + edge * 0.42, 0.0, 0.85);
}
"""
		mat.shader = barrier_shader
		field.material_override = mat
		field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.add_child(field)
		var frame := ShapeBuilder.new()
		frame.box(Vector3(0, 5.6, 0), Vector3(3.2, 3.2, 0.72), Color("ffcf33"), 0.16, 0.25, 0.65, Vector3(0, 0, PI * 0.25))
		frame.box(Vector3(0, 11.2, 0), Vector3(27.0, 0.7, 0.9), Color("112858"), 0.08, 0.35, 0.08)
		frame.box(Vector3(0, 1.3, 0), Vector3(26.8, 0.35, 0.6), Color("57faff"), 0.05, 0.2, 0.55)
		var emblem := MeshInstance3D.new()
		emblem.mesh = frame.bake()
		emblem.material_override = _armour
		emblem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.add_child(emblem)
		add_child(wall)
		_barriers[gate] = {"node": wall, "mat": mat}
	_build_warden(Vector3(0, track.height_at(0, -3008.0), -3008.0))
	_build_dragon(Vector3(0, track.height_at(0, -3596.0) + 17.2, -3596.0))


func _build_warden(origin: Vector3) -> void:
	_warden = Node3D.new()
	_warden.position = origin
	_warden.scale = Vector3.ONE * 1.18
	add_child(_warden)
	var slate := Color("144454")
	var dark := Color("0a232d")
	var bone := Color("e2eee6")
	var sculk := Color("20f5ec")
	var g := ShapeBuilder.new()
	# Heavy legs and imposing torso with glowing sculk ribcage.
	for s in [-1.0, 1.0]:
		g.box(Vector3(s * 1.15, 1.35, 0), Vector3(1.5, 2.7, 1.5), slate, 0.12, 0.55, 0.02)
	g.box(Vector3(0, 4.3, 0), Vector3(4.2, 3.6, 2.5), dark, 0.18, 0.45, 0.06)
	for i in 3:
		g.box(Vector3(0, 3.45 + i * 0.85, 1.24), Vector3(3.1, 0.28, 0.34), bone, 0.04, 0.35, 0.08)
	g.box(Vector3(0, 4.3, 1.18), Vector3(1.65, 1.7, 0.24), sculk, 0.08, 0.2, 0.92)
	# Wide head and sensory antler horns.
	g.box(Vector3(0, 6.85, 0.2), Vector3(3.2, 2.4, 2.3), slate, 0.16, 0.48, 0.04)
	g.box(Vector3(0, 6.8, 1.35), Vector3(2.1, 0.65, 0.22), sculk, 0.06, 0.18, 0.88)
	for s in [-1.0, 1.0]:
		g.box(Vector3(s * 2.0, 7.6, 0.2), Vector3(0.95, 1.2, 0.55), sculk, 0.06, 0.25, 0.72, Vector3(0, 0, -s * 0.35))
		g.box(Vector3(s * 2.4, 8.35, 0.2), Vector3(0.45, 0.9, 0.45), sculk, 0.05, 0.25, 0.85)
	var body := MeshInstance3D.new()
	body.mesh = g.bake()
	body.material_override = _armour
	_warden.add_child(body)
	for s in [-1.0, 1.0]:
		var ag := ShapeBuilder.new()
		ag.box(Vector3(0, -1.85, 0), Vector3(1.35, 4.1, 1.45), slate, 0.12, 0.5, 0.02)
		ag.box(Vector3(0, -3.5, 0.15), Vector3(1.5, 0.85, 1.55), sculk, 0.08, 0.28, 0.45)
		var arm := MeshInstance3D.new()
		arm.mesh = ag.bake()
		arm.material_override = _armour
		arm.position = Vector3(s * 2.85, 5.55, 0.2)
		_warden.add_child(arm)
		_warden_arms.append(arm)


func _build_dragon(origin: Vector3) -> void:
	_dragon = Node3D.new()
	_dragon.position = origin
	_dragon.rotation.x = 0.22
	_dragon.set_meta("base_y", origin.y)
	add_child(_dragon)
	var obsidian := Color("26173b")
	var scale := Color("3e2561")
	var horn := Color("6e4a9c")
	var neon := Color("ff3af2")
	var g := ShapeBuilder.new()
	# Body, neck, horned head, glowing eyes and segmented tail facing +Z toward the player.
	g.box(Vector3(0, 0, 0), Vector3(3.4, 2.5, 7.6), obsidian, 0.22, 0.35, 0.04)
	for i in 4:
		g.box(Vector3(0, 1.55, -2.5 + i * 1.65), Vector3(0.55, 0.85, 0.95), horn, 0.06, 0.4, 0.12)
	g.box(Vector3(0, 0.9, 5.1), Vector3(1.65, 1.45, 3.3), scale, 0.14, 0.36, 0.05, Vector3(-0.22, 0, 0))
	g.box(Vector3(0, 1.65, 7.45), Vector3(2.35, 1.9, 2.9), obsidian, 0.18, 0.32, 0.06)
	g.box(Vector3(0, 1.25, 9.2), Vector3(1.75, 1.05, 1.7), scale, 0.10, 0.36, 0.05)
	for s in [-1.0, 1.0]:
		g.box(Vector3(s * 0.72, 1.95, 8.95), Vector3(0.52, 0.36, 0.2), neon, 0.03, 0.15, 0.95)
		g.box(Vector3(s * 0.85, 2.85, 6.7), Vector3(0.38, 1.25, 0.42), horn, 0.05, 0.4, 0.1, Vector3(-0.45, 0, -s * 0.2))
	for i in 5:
		var t := float(i)
		g.box(Vector3(0, -0.35 - t * 0.22, -4.8 - t * 1.9), Vector3(1.5 - t * 0.2, 1.25 - t * 0.16, 1.95), scale if i % 2 == 0 else obsidian, 0.1, 0.38, 0.05)
	var core := MeshInstance3D.new()
	core.mesh = g.bake()
	core.material_override = _armour
	_dragon.add_child(core)
	# Animated flapping wings.
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(s * 1.65, 0.95, 0.8)
		var wg := ShapeBuilder.new()
		wg.box(Vector3(s * 4.5, 0.1, 0), Vector3(9.2, 0.56, 0.72), horn, 0.06, 0.38, 0.12)
		wg.box(Vector3(s * 4.4, -0.05, -2.0), Vector3(8.6, 0.24, 3.8), obsidian, 0.05, 0.42, 0.18)
		wg.box(Vector3(s * 7.8, -0.02, -1.7), Vector3(3.2, 0.28, 2.9), Color("7b2cd1"), 0.05, 0.30, 0.45)
		wg.box(Vector3(s * 4.4, 0.02, -3.95), Vector3(8.2, 0.30, 0.46), neon, 0.04, 0.2, 0.85)
		var wing := MeshInstance3D.new()
		wing.mesh = wg.bake()
		wing.material_override = _armour
		pivot.add_child(wing)
		_dragon.add_child(pivot)
		_wings.append(pivot)


func update(dt: float, sim: RefCounted) -> void:
	_time += dt
	for gate in _barriers:
		var entry: Dictionary = _barriers[gate]
		var node: Node3D = entry.node
		node.visible = not sim.unlocked_gates.has(gate)
		if node.visible:
			entry.mat.set_shader_parameter("time", _time * 1.7)
	if _warden:
		_warden.visible = not sim.defeated_bosses.has("warden")
		if _warden.visible:
			_warden.rotation.y = 0.08 * sin(_time * 1.2)
			for i in _warden_arms.size():
				var s := -1.0 if i == 0 else 1.0
				_warden_arms[i].rotation.x = 0.22 * sin(_time * 1.9 + s * 0.8) - 0.18
	if _dragon:
		_dragon.visible = not sim.defeated_bosses.has("dragon")
		if _dragon.visible:
			var base_y: float = _dragon.get_meta("base_y")
			_dragon.position.y = base_y + 1.1 * sin(_time * 1.6)
			_dragon.position.x = 1.9 * sin(_time * 0.65)
			var flap := 0.42 * sin(_time * 3.8)
			_wings[0].rotation.z = flap
			_wings[1].rotation.z = -flap
