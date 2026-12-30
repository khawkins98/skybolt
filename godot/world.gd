## Streams chunked scenery around the player and delegates biome art to the
## world style configured in mode.gd ("arcade_islands" or "dungeons").
extends Node3D

const Mode = preload("mode.gd")
const Pal = preload("res://world/biome_palette.gd")
const Bld = preload("res://world/builder.gd")
const Props = preload("res://world/props.gd")
const ArcadeStyle = preload("res://world/style_arcade.gd")
const DungeonsStyle = preload("res://world/style_dungeons.gd")

const Layer = Bld.Layer

var sun: DirectionalLight3D

var _track: RefCounted
var _mode_spec: Dictionary = {}
var _style: RefCounted
var _builder := Bld.new()
var _meshes: Array = []
var _spin: Array[Node3D] = []
var _hover: Array[Node3D] = []
var _water: Array[Node3D] = []
var _ceilings: Array[Dictionary] = []
var _breakable_nodes: Dictionary = {}
var _smashed_ids: Dictionary = {}
var _chunks: Array[Dictionary] = []
var _active: Dictionary = {}
var _work: Array[Callable] = []
var _zone: Node3D
var _canopy: ShaderMaterial
var _sky_mat: ShaderMaterial
var _env: Environment
var _nether_mix: float = 0.0
var _end_mix: float = 0.0
var _time: float = 0.0
var _last_focus: float = INF
var _last_runner := Vector3.INF

func style_id() -> String:
	return _style.style_id() if _style != null else ""

func build(track: RefCounted) -> void:
	_track = track
	_mode_spec = Mode.of(track.mode)
	var style_name: String = str(_mode_spec.get("world_style", "arcade_islands"))
	match style_name:
		"dungeons":
			_style = DungeonsStyle.new()
		"arcade_islands":
			_style = ArcadeStyle.new()
		_:
			push_error("Unknown world_style: " + style_name)
			_style = ArcadeStyle.new()
	_lighting()
	_make_meshes()
	_builder.configure(_meshes, _spin, _hover, _water, _ceilings, _breakable_nodes, _smashed_ids)
	for z in track.zones:
		_chunks.append({
			"z": z.z, "kind": z.kind,
			"surfaces": [], "blocks": [], "pads": [], "bushes": [],
			"sky_blocks": [], "chests": [], "npcs": [], "oil_puddles": [],
		})
	# Zones run towards negative Z. Search their midpoints once per prop,
	# assigning an exact boundary to the nearer-to-start zone as before.
	var boundaries: Array[float] = []
	for i in range(1, _chunks.size()):
		boundaries.append(-0.5 * (float(_chunks[i - 1].z) + float(_chunks[i].z)))
	for key in ["surfaces", "blocks", "pads", "bushes", "sky_blocks", "chests", "npcs", "oil_puddles"]:
		for item in track.get(key):
			var iz: float = float(item.pos.z) if item.has("pos") else float(item.z)
			var slot := boundaries.bsearch(-iz)
			_chunks[slot][key].append(item)
	var start_focus := Vector3.ZERO if track.mode in ["run", "adventure"] else Vector3(0.0, 0.0, float(_track.base_z) - 8.0)
	focus_on(start_focus)

func focus_on(point: Vector3) -> void:
	if _canopy and point != _last_runner:
		_last_runner = point
		_canopy.set_shader_parameter("runner", point + Vector3.UP)
	if absf(point.z - _last_focus) < 9.0:
		return
	# The downward Adventure camera sees a much shorter stretch than a
	# chase or first-person view. Give its larger districts more build time.
	var ready_distance := 280.0 if _track.mode == "adventure" else 350.0
	var immediate := absf(point.z - _last_focus) > 28.0
	_last_focus = point.z
	for chunk in _chunks:
		var cz: float = float(chunk.z)
		var distance := absf(point.z - cz)
		if _active.has(cz):
			var previous: Node3D = _active[cz]
			if previous == _zone and (distance < ready_distance or immediate) and distance <= 466.0:
				_drain()
			if distance > 466.0:
				if previous == _zone:
					_work.clear()
					_builder.clear_batches()
					_zone = null
				for i in range(_ceilings.size() - 1, -1, -1):
					if float(_ceilings[i].origin) == cz:
						_ceilings.remove_at(i)
				for list in [_hover, _water, _spin]:
					for i in range(list.size() - 1, -1, -1):
						if list[i].get_parent() == previous:
							list.remove_at(i)
				for bid in _breakable_nodes.keys():
					var node: Node3D = _breakable_nodes[bid]
					if not is_instance_valid(node) or node.get_parent() == previous:
						_breakable_nodes.erase(bid)
				previous.queue_free()
				_active.erase(cz)
		elif distance <= 396.0:
			_build_zone(chunk, immediate or distance < ready_distance)

func _drain(deadline: int = 0) -> void:
	while not _work.is_empty():
		var step: Callable = _work.pop_back()
		step.call()
		if deadline > 0 and Time.get_ticks_usec() >= deadline:
			break

func _build_zone(chunk: Dictionary, immediate: bool) -> void:
	_drain()
	var origin: float = float(chunk.z)
	var kind: String = str(chunk.kind)
	_zone = Node3D.new()
	_zone.name = "District_%d" % int(origin)
	add_child(_zone)
	_active[origin] = _zone
	_builder.begin_zone(_track, _zone, origin, kind, _mode_spec, int(_track.zone_index(origin)))
	var pal := Pal.of(kind)
	for surface in chunk.surfaces:
		_work.append(_style.render_surface.bind(_builder, surface))
		var density := 0 if str(surface.kind) == "bridge" else int(float(surface.w) * float(surface.d) * 0.022)
		if surface.kind == "country":
			density = int(float(surface.w) * float(surface.d) * 0.007)
		for j in range(0, density, 18):
			_work.append(_style.render_ground_details.bind(_builder, surface, mini(18, density - j)))
	for block in chunk.blocks:
		_work.append(_render_block.bind(block))
	for pad in chunk.pads:
		_work.append(Props.pad.bind(_builder, pad))
	for bush in chunk.bushes:
		_work.append(Props.stealth_bush.bind(_builder, bush))
	for sb in chunk.sky_blocks:
		_work.append(_style.render_sky_block.bind(_builder, sb))
	for puddle in chunk.oil_puddles:
		_work.append(Props.oil_puddle.bind(_builder, puddle))
	for chest in chunk.chests:
		_work.append(Props.chest_pad.bind(_builder, chest, pal))
	_style.queue_features(_builder, chunk, _work)
	_work.append(_queue_uploads)
	_work.reverse()
	if immediate:
		_drain()

# Wait until all the style jobs have generated geometry before scheduling
# individual uploads. A teleport still drains the whole queue immediately.
func _queue_uploads() -> void:
	_builder.queue_uploads(_work)

func _render_block(b: Dictionary) -> void:
	var x: float = float(b.x)
	var z: float = float(b.z)
	var d: float = float(b.d)
	var bk: String = str(b.kind)
	if bk == "fixture":
		return  # Collision for a decorative landmark drawn by the landscape.
	var breakable: bool = b.has("id") and (
		(_track.mode == "run" and bk in ["crate", "hedge", "hurdle"] and absf(x) <= 13.0)
		or (_track.mode == "adventure" and (bk == "cracked_wall" or (bk in ["crate", "hedge"] and absf(x) <= 34.0)))
	)
	var bid: int = int(b.get("id", -1))
	if breakable and not _builder.begin_breakable(bid):
		return
	var slope: float = _builder.slope_at(z)
	var drop := absf(slope) * d * 0.5 + 0.25 if absf(slope) > 0.001 else 0.0
	_style.render_solid(_builder, b, drop)
	if breakable:
		_builder.end_breakable()

func sync_smashed(smashed: Dictionary) -> void:
	for bid in smashed:
		var id := int(bid)
		_smashed_ids[id] = true
		if _breakable_nodes.has(id):
			var node: Node3D = _breakable_nodes[id]
			if is_instance_valid(node):
				node.queue_free()
			_breakable_nodes.erase(id)

func camera_limit(x: float, z: float) -> float:
	var limit := INF
	for entry in _ceilings:
		if x >= float(entry.min_x) and x <= float(entry.max_x) and z >= float(entry.min_z) and z <= float(entry.max_z):
			var h: float = float(_track.height_at(0.0, z)) + float(entry.y) if bool(entry.relative) else float(entry.y)
			limit = minf(limit, h)
	return limit

func _process(delta: float) -> void:
	if not _work.is_empty():
		_drain(Time.get_ticks_usec() + 2400)
	_time += delta
	for node in _spin:
		node.rotation.z += delta * 0.49
	for node in _hover:
		node.position.y = float(node.get_meta("base_y")) + 0.24 * sin(_time * 2.35 + node.position.x)
		node.rotation.y = 0.3 * sin(_time * 1.7)
	for node in _water:
		node.position.y = -fmod(_time * 9.3, 4.0)

func _lighting() -> void:
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = preload("res://world/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var ow := Pal.of("village")
	_env = Environment.new()
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = _builder.color(int(ow.ambient_col))
	_env.ambient_light_energy = float(ow.ambient_energy)
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.fog_enabled = true
	_env.fog_light_color = _builder.color(int(ow.fog_col))
	_env.fog_density = float(ow.fog_density)
	_env.fog_sky_affect = 0.0
	_env.fog_aerial_perspective = 0.35
	var environment := WorldEnvironment.new()
	environment.environment = _env
	add_child(environment)
	sun = DirectionalLight3D.new()
	sun.light_energy = float(ow.sun_energy)
	sun.light_color = _builder.color(int(ow.sun_col))
	sun.shadow_enabled = true
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_max_distance = 96.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.34
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	sun.look_at_from_position(Vector3(-37.0, 47.5, 20.0), Vector3.ZERO)

func update_atmosphere(dt: float, zone_kind: String) -> void:
	if _sky_mat == null or _env == null or sun == null:
		return
	var target_n := 1.0 if zone_kind == "nether" else 0.0
	var target_e := 1.0 if zone_kind == "end" else 0.0
	# Rewriting sky uniforms can invalidate the sky radiance map. Leave
	# stable skies, environment properties and lights untouched between biomes.
	if _nether_mix == target_n and _end_mix == target_e:
		return
	var k := 1.0 if dt >= 5.0 else (1.0 - exp(-dt * 2.2))
	_nether_mix = lerpf(_nether_mix, target_n, k)
	_end_mix = lerpf(_end_mix, target_e, k)
	if absf(_nether_mix - target_n) < 0.0001 and absf(_end_mix - target_e) < 0.0001:
		_nether_mix = target_n
		_end_mix = target_e
	_sky_mat.set_shader_parameter("nether_mix", _nether_mix)
	_sky_mat.set_shader_parameter("end_mix", _end_mix)
	var ow := Pal.of("village")
	var np := Pal.of("nether")
	var ep := Pal.of("end")
	_env.fog_light_color = _builder.color(int(ow.fog_col)).lerp(_builder.color(int(np.fog_col)), _nether_mix).lerp(_builder.color(int(ep.fog_col)), _end_mix)
	_env.fog_density = lerpf(lerpf(float(ow.fog_density), float(np.fog_density), _nether_mix), float(ep.fog_density), _end_mix)
	_env.ambient_light_color = _builder.color(int(ow.ambient_col)).lerp(_builder.color(int(np.ambient_col)), _nether_mix).lerp(_builder.color(int(ep.ambient_col)), _end_mix)
	_env.ambient_light_energy = lerpf(lerpf(float(ow.ambient_energy), float(np.ambient_energy), _nether_mix), float(ep.ambient_energy), _end_mix)
	sun.light_color = _builder.color(int(ow.sun_col)).lerp(_builder.color(int(np.sun_col)), _nether_mix).lerp(_builder.color(int(ep.sun_col)), _end_mix)
	sun.light_energy = lerpf(lerpf(float(ow.sun_energy), float(np.sun_energy), _nether_mix), float(ep.sun_energy), _end_mix)

func _make_meshes() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/islands.gdshader")
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	var flat := StandardMaterial3D.new()
	flat.vertex_color_use_as_albedo = true
	flat.roughness = 1.0
	var contact := ShaderMaterial.new()
	var contact_shader := Shader.new()
	contact_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment() {
	vec2 d = abs(UV-0.5)*2.;
	ALBEDO = vec3(.06,.05,.22);
	ALPHA = 0.47 * (1.-smoothstep(.15,1.,mix(length(d),max(d.x,d.y),.6)));
}
"""
	contact.shader = contact_shader
	var road := ShaderMaterial.new()
	road.shader = preload("res://world/paving.gdshader")
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://world/pennant.gdshader")
	if _track.mode == "adventure":
		_canopy = ShaderMaterial.new()
		_canopy.shader = preload("res://world/canopy.gdshader")
	var solid: Material = _canopy if _canopy else material
	var leaves: Material = _canopy if _canopy else flat
	for mat in [solid, material, glow, flat, contact, leaves, road, cloth]:
		var cube := BoxMesh.new()
		cube.material = mat
		if mat == cloth:
			cube.subdivide_width = 15
		_meshes.append(cube)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = contact
	_meshes[Layer.CONTACT] = plane
