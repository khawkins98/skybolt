## Renders both arenas directly from the simulation's walkable surfaces.
## Coordinates below use the base of each block, with world Y pointing up.
extends Node3D

const Mode = preload("mode.gd")
const SIDES: Array[float] = [-1.0, 1.0]
const BLUE = 0x1265ee
const RED = 0xf02243
const AQUA = 0x0ae7ff
const HONEY = 0xffb019
const LEMON = 0xffec6a
const WHITE = 0xfffcf4
const NAVY = 0x27365e
const TIMBER = 0x875238
const STONE = [0x9aacca, 0xbbcde4, 0xd8e3f0, 0xe9eff5, 0xc5d6e8]
const ROCK = [0x535375, 0x6a7194, 0x545e80, 0x47496b]
const OAK = [0xd68744, 0xf19f4f, 0xeea355, 0xe0934c, 0xf6ab5a]
const PINES = [0x279c52, 0x289656, 0x2aae60, 0x5fce59, 0x8cdf54]
const LEAVES = [0x24994d, 0x3eaf25, 0x61cb27, 0x8ee536, 0xb7ec35]
const MAPLE = [0xc62460, 0xff5249, 0xff8334, 0xffad33, 0xffce42]
const BLOSSOM = [0xb23691, 0xe359a8, 0xff7cc4, 0xffa5dd, 0xffdfe9]

enum Layer { SOLID, GROUND, GLOW, FAR, CONTACT, LEAVES, PAVE, PENNANT }

var _rng := RandomNumberGenerator.new()
var _batches := {}
var _meshes := []
var _spin: Array[Node3D] = []
var _hover: Array[Node3D] = []
var _water: Array[Node3D] = []
var _time := 0.0
var _root: Node3D
var _track: RefCounted
var sun: DirectionalLight3D

const LAND = {
	"castle": [0x81d32d,0xffdc92,0x2365dc],
	"forest": [0x6ac336,0xffc778,0x00b386],
	"canyon": [0xe7864c,0xffde9d,0xf34a2d],
	"village": [0x8dd246,0xffdb9c,0xff6952],
	"maze": [0x76ce3d,0xd7e9ae,0x139480],
	"cave": [0x586299,0x9ca5e5,0x684cdc],
	"crystal": [0x62c2bc,0xc0eae4,0xa45cee],
	"snow": [0xc8e4f6,0x93d4ff,0x0981df],
	"nether": [0x781d26,0x44222c,0xff5a1f],
	"end": [0xd8d294,0x2a1f3d,0xd84cff],
}
var _sky_mat: ShaderMaterial
var _env: Environment
var _nether_mix := 0.0
var _end_mix := 0.0
var _chunks: Array[Dictionary] = []
var _active := {}
var _zone: Node3D
var _kind: String
var _origin: float
var _race: bool
var _adventure := false
var _last_focus := INF
var _work: Array[Callable] = []
var _ceilings: Array[Dictionary] = []
var _breakable_nodes: Dictionary = {}
var _smashed_ids: Dictionary = {}

func build(track: RefCounted) -> void:
	_track = track
	Mode.of(track.mode)
	_race = track.mode == "run"
	_adventure = track.mode == "adventure"
	_lighting()
	_make_meshes()
	for z in track.zones:
		_chunks.append({"z": z.z, "kind": z.kind, "surfaces": [], "blocks": [], "pads": [], "bushes": [], "sky_blocks": [], "chests": [], "npcs": [], "oil_puddles": []})
	for key in ["surfaces","blocks","pads","bushes","sky_blocks","chests","npcs","oil_puddles"]:
		for item in track.get(key):
			var iz: float = float(item.pos.z) if item.has("pos") else float(item.z)
			var slot: int = 0
			for i in range(1,_chunks.size()):
				if absf(iz-_chunks[i].z)<absf(iz-_chunks[slot].z):
					slot = i
			_chunks[slot][key].append(item)
	focus_on(Vector3.ZERO if (_race or _adventure) else Vector3(0,0,float(_track.base_z) - 8.0))

# Each district regenerates from the same seed. No geometry or motion state
# outside the live window is retained, even after long return journeys.
func focus_on(point: Vector3) -> void:
	if absf(point.z-_last_focus)<9.0:
		return
	# Arrival via a warp or an initial spawn must present a complete scene
	# immediately. Normal travel builds the far district before it enters view.
	var immediate := absf(point.z-_last_focus)>28.0
	_last_focus = point.z
	for chunk in _chunks:
		var distance := absf(point.z-chunk.z)
		if _active.has(chunk.z):
			var previous: Node3D = _active[chunk.z]
			if previous==_zone and (distance<350.0 or immediate) and distance<=466.0:
				_drain()
			if distance>466.0:
				if previous==_zone:
					_work.clear()
					_batches.clear()
					_zone = null
				for i in range(_ceilings.size()-1,-1,-1):
					if _ceilings[i].origin == chunk.z:
						_ceilings.remove_at(i)
				for list in [_hover, _water, _spin]:
					for i in range(list.size()-1,-1,-1):
						if list[i].get_parent() == previous:
							list.remove_at(i)
				for bid in _breakable_nodes.keys():
					var node: Node3D = _breakable_nodes[bid]
					if not is_instance_valid(node) or node.get_parent() == previous:
						_breakable_nodes.erase(bid)
				previous.queue_free()
				_active.erase(chunk.z)
		elif distance<=396.0:
			_build_zone(chunk,immediate or distance<350.0)

func _drain(deadline: int = 0) -> void:
	while not _work.is_empty():
		var step: Callable = _work.pop_back()
		step.call()
		if deadline>0 and Time.get_ticks_usec()>=deadline:
			break

func _build_zone(chunk: Dictionary,immediate: bool) -> void:
	_drain()
	_origin = chunk.z
	_kind = chunk.kind
	_zone = Node3D.new()
	_zone.name = "District_%d" % int(_origin)
	add_child(_zone)
	_active[_origin] = _zone
	_root = _zone
	_rng.seed = _track.variant * 397 + int(_origin)*421 + 4902
	for surface in chunk.surfaces:
		_work.append(_surface.bind(surface))
		var density := 0 if surface.kind=="bridge" else int(surface.w*surface.d*0.022)
		for j in range(0,density,38):
			_work.append(_ground_details.bind(surface,mini(38,density-j)))
	for block in chunk.blocks:
		_work.append(_solid.bind(block))
	for pad in chunk.pads:
		_work.append(_pad.bind(pad))
	for bush in chunk.bushes:
		_work.append(_stealth_bush.bind(bush))
	for sb in chunk.sky_blocks:
		_work.append(_sky_block.bind(sb))
	for puddle in chunk.oil_puddles:
		_work.append(_oil_puddle.bind(puddle))
	for chest in chunk.chests:
		_work.append(_chest_pad.bind(chest))
	if _race:
		_work.append(_gate.bind(_origin-100, _origin == -3500.0))
	elif _adventure:
		var zi: int = _track.zone_index(_origin)
		if zi in [0, 3, 6]:
			_work.append(_village_plaza.bind(zi / 3, chunk.npcs))
		else:
			_work.append(_fork_signpost.bind(zi))
			_work.append(_gate.bind(_origin - 100.0, false))
			if zi == 8:
				_work.append(_adventure_finish.bind(_origin - 100.0))
	elif is_equal_approx(absf(_origin), absf(float(_track.zones[0].z))):
		_work.append(_base.bind(signf(_origin)))
	_work.append(_landmarks)
	_work.append(_flush)
	_work.reverse()
	if immediate: _drain()

func _add_ceiling(min_x: float, max_x: float, min_z: float, max_z: float, y: float, relative := false) -> void:
	_ceilings.append({"origin": _origin, "min_x": min_x, "max_x": max_x, "min_z": min_z, "max_z": max_z, "y": y, "relative": relative})

# The camera boom samples overhead limits recorded alongside elevated props.
# Returning infinity leaves the full boom available in open air.
func camera_limit(x: float, z: float) -> float:
	var limit := INF
	for entry in _ceilings:
		if x >= entry.min_x and x <= entry.max_x and z >= entry.min_z and z <= entry.max_z:
			var h: float = _track.height_at(0, z) + entry.y if entry.relative else entry.y
			limit = minf(limit, h)
	return limit

func _process(delta: float) -> void:
	if not _work.is_empty(): _drain(Time.get_ticks_usec()+2400)
	_time += delta
	for node in _spin:
		node.rotation.z += delta * 0.49
	for node in _hover:
		node.position.y = float(node.get_meta("base_y")) + 0.24 * sin(_time*2.35 + node.position.x)
		node.rotation.y = 0.3 * sin(_time * 1.7)
	for node in _water:
		node.position.y = -fmod(_time * 9.3, 4.0)

func _lighting() -> void:
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = preload("res://world/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	_env = Environment.new()
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = _color(0xcddfff)
	_env.ambient_light_energy = 0.61
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.fog_enabled = true
	_env.fog_light_color = _color(0xc4e7ff)
	_env.fog_density = 0.0040
	_env.fog_sky_affect = 0.0
	_env.fog_aerial_perspective = 0.40
	var environment := WorldEnvironment.new()
	environment.environment = _env
	add_child(environment)
	sun = DirectionalLight3D.new()
	sun.light_energy = 0.69
	sun.light_color = _color(0xfff0d7)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 1.0
	sun.directional_shadow_max_distance = 66.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.36
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	sun.look_at_from_position(Vector3(-37, 47.5, 20), Vector3.ZERO)

func update_atmosphere(dt: float, zone_kind: String) -> void:
	if _sky_mat == null or _env == null or sun == null:
		return
	var target_n := 1.0 if zone_kind == "nether" else 0.0
	var target_e := 1.0 if zone_kind == "end" else 0.0
	var k := 1.0 if dt >= 5.0 else (1.0 - exp(-dt * 2.2))
	_nether_mix = lerpf(_nether_mix, target_n, k)
	_end_mix = lerpf(_end_mix, target_e, k)
	_sky_mat.set_shader_parameter("nether_mix", _nether_mix)
	_sky_mat.set_shader_parameter("end_mix", _end_mix)
	var ow_fog := _color(0xc4e7ff)
	var ow_amb := _color(0xcddfff)
	var ow_sun := _color(0xfff0d7)
	var fog_c := ow_fog.lerp(_color(0x6d2318), _nether_mix).lerp(_color(0x28133d), _end_mix)
	var amb_c := ow_amb.lerp(_color(0xffaa80), _nether_mix).lerp(_color(0xc49eff), _end_mix)
	var sun_c := ow_sun.lerp(_color(0xff9b5e), _nether_mix).lerp(_color(0xe2b8ff), _end_mix)
	_env.fog_light_color = fog_c
	_env.fog_density = lerpf(lerpf(0.0040, 0.0052, _nether_mix), 0.0038, _end_mix)
	_env.ambient_light_color = amb_c
	_env.ambient_light_energy = lerpf(lerpf(0.61, 0.68, _nether_mix), 0.66, _end_mix)
	sun.light_color = sun_c
	sun.light_energy = lerpf(lerpf(0.69, 0.72, _nether_mix), 0.62, _end_mix)

func _color(rgb: int) -> Color:
	return Color.hex((rgb << 8) | 255)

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
	for mat in [material, material, glow, flat, contact, flat, road, cloth]:
		var cube := BoxMesh.new()
		cube.material = mat
		if mat==cloth: cube.subdivide_width = 15
		_meshes.append(cube)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = contact
	_meshes[Layer.CONTACT] = plane

func _box(x: float, y: float, z: float, w: float, h: float, d: float, rgb: int,
		layer: int = Layer.SOLID, roll: float = 0.0, slope: float = 0.0) -> void:
	var base := Basis.from_scale(Vector3(w, h, d))
	base.z.y = d*slope
	if roll != 0.0:
		base = base.rotated(Vector3.BACK, roll)
	var tr := Transform3D(base, Vector3(x,y+h/2,z))
	var segment := floori((z + 32.0) / 64.0) if _root == _zone else 0
	var key := Vector3i(segment, layer, _root.get_instance_id())
	if not _batches.has(key):
		_batches[key] = {"root": _root, "transforms": [], "colors": []}
	var batch: Dictionary = _batches[key]
	batch.transforms.append(tr)
	batch.colors.append(_color(rgb).srgb_to_linear())

func _flush() -> void:
	for key in _batches:
		var b: Dictionary = _batches[key]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.mesh = _meshes[key.y]
		mesh.instance_count = b.transforms.size()
		for i in mesh.instance_count:
			mesh.set_instance_transform(i, b.transforms[i])
			mesh.set_instance_color(i, b.colors[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mesh
		if key.y not in [Layer.SOLID, Layer.LEAVES]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 330.0 if key.y == Layer.FAR else 218.0
		b.root.add_child(node)
	_batches.clear()

func _group(x: float, y: float, z: float, collection: Array[Node3D]) -> void:
	_root = Node3D.new()
	_root.position = Vector3(x,y,z)
	_root.set_meta("base_y", y)
	_zone.add_child(_root)
	collection.append(_root)

func _pick(palette: Array) -> int:
	return palette[_rng.randi_range(0,palette.size()-1)]

func _shade(x: float, y: float, z: float, w: float, d: float, slope := 0.0) -> void:
	_box(x,y-0.43,z,w,1.0,d,NAVY,Layer.CONTACT,0.0,slope)

func _surface(s: Dictionary) -> void:
	var x: float = s.x
	var z: float = s.z
	var w: float = s.w
	var d: float = s.d
	var y := (float(s.y0) + float(s.y1)) / 2.0
	var slope := (float(s.y1) - float(s.y0)) / d
	if s.kind == "bridge":
		_bridge(x,y,z,w,d,slope)
		return
	var linear := _race or _adventure
	var land: Array = LAND[_kind]
	var path_width: float = minf(w,25.0) if linear and x==0.0 else 9.0
	# More distant layers are visible beneath side routes and bridge abutments.
	_box(x,y-1.0,z,w,1.0,d,land[0],Layer.GROUND,0,slope)
	for j in 3:
		var under_col: int
		if _kind == "nether":
			under_col = 0x45141c if j == 0 else _pick([0x2d1016, 0x3b181f, 0x220c14])
		elif _kind == "end":
			under_col = 0x5c4f75 if j == 0 else _pick([0x2d1e42, 0x3d2856, 0x1d122d])
		else:
			under_col = 0xbf6745 if j == 0 else _pick(ROCK)
		_box(x,y-5.0-4.0*j,z,w*pow(0.75,j+1),4.3,d,under_col,Layer.FAR,0,slope)
	if s.kind == "plaza":
		_road(x, y, z, 44.0, d, slope, land[1])
		var rim_col: int = 0x45141c if _kind == "nether" else (0x2d1e42 if _kind == "end" else STONE[2])
		var trim_col: int = HONEY if _kind == "village" else land[2]
		for side in SIDES:
			_box(side * 23.4, y - 0.02, z, 1.2, 0.36, d, rim_col, Layer.SOLID, 0, slope)
			_box(side * 22.7, y + 0.02, z, 0.25, 0.06, d, trim_col, Layer.GLOW, 0, slope)
		return
	if s.kind == "trail":
		_road(x, y, z, 11.0, d, slope, land[1])
		var edge_col: int = 0x261217 if _kind == "nether" else (0x241638 if _kind == "end" else STONE[1])
		_box(signf(x) * 32.3, y - 0.02, z, 1.3, 0.32, d, edge_col, Layer.SOLID, 0, slope)
		return
	if linear:
		_road(x,y,z,path_width,d,slope,land[1])
		if x==0:
			_course(y,z,d,slope)
	else:
		for lane in [-38.0, 0.0, 38.0]:
			_road(lane,y,z,10.3 if lane==0.0 else 7.3,d,slope,land[1])
	if absf(z-_origin)<d*0.5+0.02 and (linear==false or w>=28):
		var length := clampf(d*0.5+z-_origin+2.7,0.0,5.4)
		if length > 0.0:
			var new_z := clampf(_origin,z-d*0.5+length*0.5,z+d*0.5-length*0.5)
			_box(x,y+0.028+slope*(new_z-z),new_z,w if linear else 84.0,0.016,length,
				land[1],Layer.PAVE,0,slope)

func _ground_details(s: Dictionary,count: int) -> void:
	if s.kind == "plaza":
		return
	var linear := _race or _adventure
	var x: float = s.x
	var z: float = s.z
	var w: float = s.w
	var d: float = s.d
	var y := (float(s.y0) + float(s.y1)) / 2.0
	var slope := (float(s.y1) - float(s.y0)) / d
	var land: Array = LAND[_kind]
	var path_width: float = 25.0 if linear and x==0.0 else 9.0
	for j in count:
		var dx := _rng.randf_range(-w/2+0.6,w/2-0.6)
		var dz := _rng.randf_range(-d/2+0.6,d/2-0.6)
		var py: float = y+slope*dz
		var px: float = x+dx
		var width := _rng.randf_range(0.4,2.4)
		var tint := _color(land[0]).darkened(_rng.randf_range(0.015,0.08)).to_rgba32()
		_box(px,py-0.06,z+dz,width,0.065+_rng.randf()*0.008,0.66*width,tint>>8,Layer.GROUND,0,slope)
		if absf(dx)>path_width*0.5+0.45 and absf(absf(px)-38.0)>6.0 and absf(z+dz-_origin)>3.4:
			_meadow(px,py,z+dz)

func _road(x: float,y: float,z: float,w: float,d: float,slope: float,col: int) -> void:
	_box(x,y-0.12,z,w,0.15,d,col,Layer.PAVE,0,slope)
	for i in int(d/2):
		var p := -d*0.5 + 2.0*i + 1.0
		for side in SIDES:
			_box(x+side*(w*0.5+0.28),y-0.1+p*slope,z+p,_rng.randf_range(0.55,1.35),0.122,1.5,
				col,Layer.PAVE,0,slope)

func _course(y: float,z: float,d: float,slope: float) -> void:
	var land: Array = LAND[_kind]
	for side in SIDES:
		_box(12.5*side,y+0.016,z,0.33,0.04,d,WHITE,Layer.GLOW,0,slope)
		_box(12.96*side,y+0.016,z,0.58,0.04,d,land[2],Layer.GROUND,0,slope)
		for j in int(d/5):
			var p := -d/2+2.5+j*5.0
			for i in [2.5,7.5]:
				_box(i*side,y+0.016+slope*p,z+p,0.14,0.042,2.1,WHITE,Layer.GLOW,0,slope)
			var px := side*14.4
			var launch_open := false
			for sb in _track.sky_blocks_near(z + p):
				if bool(sb.launch) and signf(float(sb.side)) == side and absf((z + p) - float(sb.z)) < 4.8:
					launch_open = true
					break
			if launch_open:
				_box(13.05 * side, y + slope * p + 0.04, z + p, 1.05, 0.06, 2.2, 0xffd646, Layer.GLOW, 0.0, slope)
				_box(13.65 * side, y + slope * p + 0.06, z + p, 0.44, 0.06, 1.25, WHITE, Layer.GLOW, 0.0, slope)
			elif _track.height_at(px,z+p)<-50:
				_lamp(px,y+slope*p,z+p,land[2],0.63)
				_box(px,y+slope*p,z+p,0.93,0.3,5.1,NAVY,Layer.GROUND,0,slope)

func _sky_block(sb: Dictionary) -> void:
	var x: float = sb.x
	var y: float = sb.y
	var z: float = sb.z
	var w: float = sb.w
	var d: float = sb.d
	var top_col: int = LAND[_kind][0]
	var trim_col: int = 0xff7a24 if _kind == "nether" else (0xf05cff if _kind == "end" else 0xffd646)
	var rock_a: int = 0x45121a if _kind == "nether" else (0x221638 if _kind == "end" else 0x8d5738)
	var rock_b: int = 0x260c12 if _kind == "nether" else (0x160d26 if _kind == "end" else 0x545e80)
	_box(x, y - 0.85, z, w, 0.85, d, top_col, Layer.GROUND)
	for s in SIDES:
		_box(x, y - 0.06, z + s * (d * 0.5 - 0.14), w + 0.10, 0.14, 0.28, trim_col, Layer.GLOW)
		_box(x + s * (w * 0.5 - 0.14), y - 0.06, z, 0.28, 0.14, d + 0.10, trim_col, Layer.GLOW)
	for j in 3:
		var scale_f := 1.0 - float(j + 1) * 0.22
		_box(x, y - 1.75 - float(j) * 0.92, z, w * scale_f, 0.96, d * scale_f, rock_a if j == 0 else rock_b, Layer.SOLID)
	_box(x, y - 4.15, z, w * 0.26, 0.65, d * 0.26, trim_col, Layer.GLOW)

func _island(x: float,y: float,z: float,w: float,d: float,grass: int,far := false) -> void:
	var layer := Layer.FAR if far else Layer.GROUND
	var radius := minf(w,d)
	var sub_col := 0x45121a if _kind == "nether" else (0x5a4c78 if _kind == "end" else 0xa6603f)
	var skirt_cols := [0x8f221b, 0x3b1218, 0xff621a] if _kind == "nether" else ([0x9c8cd1, 0x422a63, 0xd84cff] if _kind == "end" else [0x72bc2d, 0x499839, 0x72b932])
	var deep_pool: Array = [0x3b1318, 0x2a0e14, 0x4e1a21] if _kind == "nether" else ([0x291a3d, 0x1c1229, 0x362052] if _kind == "end" else ROCK)
	_box(x,y-1.0,z,w,1.0,d,grass,layer)
	_box(x,y-radius*0.22-0.95,z,w-0.06,radius*0.22,d-0.06,sub_col,layer)
	for i in 4:
		var sy := radius * (i+1) * 0.18
		_box(x,y-radius*0.2-0.9-sy,z,w*(1.0-i*0.2),0.215*radius,d*(1.0-i*0.21),_pick(deep_pool),layer)
	for i in int((w+d)*(0.4 if far else 1.1)):
		var h := _rng.randf_range(0.3,3.5)
		var px := _rng.randf_range(-0.5,0.5)
		var pz := _rng.randf_range(-0.5,0.5)
		if i%2 == 0:
			px = 0.5 if i%4==0 else -0.5
		else:
			pz = 0.5 if i%4==1 else -0.5
		_box(x+w*px*0.985,y-0.28-h,z+d*pz*0.985,1.2,h,1.2,
			grass if i%4==1 else _pick(skirt_cols),layer)

func _bridge(x: float,y: float,z: float,w: float,d: float,slope: float) -> void:
	var n := ceili(d / 0.86)
	var delta := d/n
	var color := BLUE if z>0.0 else RED
	_box(x,y-0.77,z,w,0.68,d,0x6f3a29,Layer.GROUND,0,slope)
	for j in n:
		var p := (j+0.5)*delta-d*0.5
		_box(x,y+slope*p-0.27,z+p,w,0.27,delta-0.037,
			_pick(OAK),Layer.GROUND,0,slope)
		for side in SIDES:
			_box(x+side*(w*0.5-0.86),y+slope*p,z+p,0.16,0.025,0.16,TIMBER,Layer.GROUND,0,slope)
	for side in SIDES:
		var edge := x+side*(w*0.5+0.14)
		_box(edge,y-0.92,z,0.54,1.06,d,TIMBER,Layer.GROUND,0,slope)
		_box(edge,y+0.14,z,0.55,0.16,d,color,Layer.SOLID,0,slope)
		_box(edge,y+0.30,z,0.39,0.03,d,WHITE,Layer.GLOW,0,slope)
		for j in 5:
			var t := j*d*0.25-d*0.5
			_lamp(edge,y+slope*t,z+t,color,0.79 if j in [0,4] else 0.48)

func _lamp(x: float,y: float,z: float,color: int,s: float) -> void:
	_box(x,y-0.51*s,z,s,2.1*s,s,NAVY)
	_box(x,y+s*1.25,z,s*1.14,s*0.27,s*1.14,color)
	_box(x,y+s*1.54,z,s*1.15,s*0.24,s*1.15,HONEY)
	_box(x,y+s*1.78,z,s*0.88,s*0.8,s*0.88,0xffef9c,Layer.GLOW)
	_box(x,y+s*2.57,z,s*1.05,s*0.26,s*1.05,NAVY)

func _meadow(x: float,y: float,z: float) -> void:
	if _kind in ["cave","snow","canyon","crystal","nether","end"]:
		var size := _rng.randf_range(0.17,0.5)
		var c: int = {"cave":0x64eefa,"snow":WHITE,"canyon":0xc4582f,"crystal":0xa687ff,"nether":0xff6b24,"end":0xe666ff}[_kind]
		var lyr: int = Layer.GLOW if _kind in ["nether", "end"] else Layer.LEAVES
		_box(x,y-0.08,z,size,size*0.6,size,c,lyr)
		_box(x+size*0.6,y-0.05,z+size*0.4,size*0.4,size*0.5,size*0.53,c,lyr)
		return
	var h := _rng.randf_range(0.17,0.44)
	for s in SIDES:
		_box(x+s*0.12,y-0.06,z,0.15,h*0.91,0.14,0x44a525,Layer.LEAVES,-s*0.54)
	_box(x,y-0.04,z,0.11,h,0.12,0x5aba25,Layer.LEAVES)
	if _rng.randf()>0.44:
		_box(x,y+h-0.04,z,0.3,0.134,0.3,_pick([0xff3962,0xff8e1c,0xff68ef,WHITE]),Layer.LEAVES)
		_box(x,y+h+0.094,z,0.14,0.057,0.14,LEMON,Layer.GLOW)

func _tree(x: float,y: float,z: float,w: float,h: float,palette: Array,far := false) -> void:
	var layer := Layer.FAR if far else Layer.LEAVES
	if not far: _shade(x,y,z,w*4.4,w*4.4,_slope_at(z))
	_box(x,y-0.5,z,w*0.9,h*0.77,w*0.9,0x854733,layer)
	_box(x,y-0.44,z,w,h*0.17,w,0x653a2e,layer)
	if palette==PINES:
		for j in 5:
			var width := h*(0.50-j*0.091)
			_box(x,y+h*(0.32+j*0.138),z,width,h*0.147,width,palette[j],layer)
			if _kind=="snow":
				_box(x,y+h*(0.454+j*0.138),z,width*1.04,h*0.026,width*1.04,WHITE,layer)
		return
	var r := h*0.29
	_box(x,y+h*0.42,z,r*1.91,h*0.25,r*1.63,palette[0],layer)
	_box(x,y+h*0.61,z,r*1.76,h*0.28,r*1.85,palette[2],layer)
	_box(x-r*0.22,y+h*0.84,z,r*1.34,h*0.16,r*1.31,palette[4],layer)
	for i in 6:
		var angle := i*TAU/6.0
		var k := _rng.randi_range(1,3)
		var dx := cos(angle)*r*0.98
		var dz := sin(angle)*r*0.98
		var py := h*(k*0.112+0.254)+y
		_box(x+dx,py,z+dz,r*0.85,r,r*0.83,palette[k],layer)
		if not far and _rng.randf()>0.61:
			_box(x+dx,py-0.27,z+dz,0.32,0.39,0.32,0xff4934,layer)

func sync_smashed(smashed: Dictionary) -> void:
	for bid in smashed:
		var id := int(bid)
		_smashed_ids[id] = true
		if _breakable_nodes.has(id):
			var node: Node3D = _breakable_nodes[id]
			if is_instance_valid(node):
				node.queue_free()
			_breakable_nodes.erase(id)

func _solid(b: Dictionary) -> void:
	var x: float = b.x
	var z: float = b.z
	var y: float = b.y
	var w: float = b.w
	var d: float = b.d
	var h: float = b.h
	var breakable: bool = b.has("id") and (
		(_race and b.kind in ["crate", "hedge", "hurdle"] and absf(x) <= 13.0)
		or (_adventure and (b.kind == "cracked_wall" or (b.kind in ["crate", "hedge", "hurdle"] and absf(x) <= 13.0)))
	)
	var bid: int = int(b.get("id", -1))
	if breakable and _smashed_ids.has(bid):
		return
	var saved_root: Node3D = _root
	if breakable:
		var holder := Node3D.new()
		holder.name = "Obs_%d" % bid
		_zone.add_child(holder)
		_breakable_nodes[bid] = holder
		_root = holder
	var slope := _slope_at(z)
	var drop := absf(slope) * d * 0.5 + 0.25 if absf(slope) > 0.001 else 0.0
	if b.kind!="tree":
		var pad := 1.4 if (_race or _adventure) else 2.3
		_shade(x,y,z,w+pad,d+pad,slope)
	match b.kind:
		"tree": _tree(x,y,z,w,h,_forest_palette())
		"tower": _tower(x,y,z,w,h,BLUE if z>0 else RED,drop)
		"bastion": _bastion(x,y,z,w,h,d)
		"house": _house(x,y,z,w,h,d,drop)
		"wall": _wall(x,y,z,w,h,d,drop)
		"cracked_wall": _cracked_wall(x,y,z,w,h,d,drop)
		"crate":
			if drop > 0.0:
				_box(x,y-drop,z,w,drop,d,0x7d4528)
			var count := maxi(1,roundi(w/1.82))
			var length := w/count
			_box(x,y,z,w,h,d,0x985732)
			for i in count:
				var px := x+(i+0.5)*length-w/2
				_box(px,y+0.074,z,length-0.16,h-0.16,d+0.02,0xc78145)
				for s in SIDES:
					_box(px+s*(length-0.2)/2,y,z,0.14,h+0.034,d+0.04,OAK[1])
					_box(px,y+h/2-0.07,z,length-0.18,0.14,d+0.062,
						0xffc785,Layer.SOLID,atan2(h*0.80,length)*s)
			for height in [0.0,h-0.16]:
				_box(x,y+height,z,w,0.16,d+0.08,0xffb255)
		"hedge":
			_box(x,y-0.08-drop,z,w,h+drop,d,LEAVES[0])
			_box(x,y+0.42*h,z,w+0.024,h*0.55,d+0.04,LEAVES[2])
			_box(x,y+h-0.13,z,w+0.05,0.13,d+0.08,LEAVES[4])
			for j in int(w*1.8):
				_box(x+_rng.randf_range(-w*0.47,w*0.47),y+h-0.021,z+_rng.randf_range(-d*0.4,d*0.4),
					0.2,0.082,0.21,_pick([0xff6682,WHITE,0xffbf22]))
		_:
			_box(x,y-0.1-drop,z,w,h+drop,d,NAVY)
			_box(x,y+h-0.135,z,w+0.06,0.135,d+0.06,HONEY)
			var count := maxi(1,int(w/1.3))
			for j in count:
				var px := x+(j+0.5)*w/count-w/2
				for s in SIDES:
					_box(px+0.17*s,y+h*0.5-0.33,z,0.22,0.66,d+0.048,LEMON,Layer.GLOW,s*0.7)
	_root = saved_root

func _forest_palette() -> Array:
	if _kind=="snow" or _kind=="forest" and _rng.randf()>0.4: return PINES
	if _kind in ["crystal","village"] and _rng.randf()>0.28: return BLOSSOM
	if _kind=="canyon" or _rng.randf()>0.81: return MAPLE
	return LEAVES

func _pad(pad: Dictionary) -> void:
	var x: float = pad.x
	var y: float = pad.y
	var z: float = pad.z
	var slope: float = (float(_track.height_at(x,z+0.1))-_track.height_at(x,z-0.1))*5.0
	if absf(slope)>0.6: slope = 0
	var color: int = {"speed":0xffb40c,"jump":0x52ff72,"classroom":0x51efff}.get(pad.kind,AQUA)
	_box(x,y-0.084,z,4.52,0.19,4.52,NAVY,Layer.GROUND,0,slope)
	_box(x,y+0.102,z,4.22,0.023,4.22,color,Layer.GLOW,0,slope)
	_box(x,y+0.124,z,3.98,0.022,3.98,0x18306c,Layer.GROUND,0,slope)
	_group(x,y+2.23,z,_hover)
	if pad.kind=="classroom":
		for s in SIDES:
			_box(s*0.78,-0.94,0,1.67,1.97,0.34,NAVY,Layer.SOLID,s*0.18)
			_box(s*0.76,-0.86,0,1.56,1.8,0.4,AQUA,Layer.GLOW,s*0.18)
			_box(s*0.75,-0.76,0,1.44,1.61,0.45,WHITE,Layer.GLOW,s*0.18)
			for j in 3:
				_box(s*0.71,0.39-j*0.38,0,0.95,0.12,0.49,BLUE,Layer.GLOW,s*0.18)
	else:
		for s in SIDES:
			if pad.kind=="jump":
				for h in [-0.39,0.21]:
					_box(0.32*s,h,0,0.28,1.11,0.24,color,Layer.GLOW,s*0.77)
			else:
				_box(-0.1*s,-0.42+0.29*s,0,0.42,0.93,0.27,color,Layer.GLOW,-0.49)
				_box(0,-0.11,0,0.88,0.26,0.29,color,Layer.GLOW)
	for j in 8:
		_box(1.72*cos(j*TAU/8),-1.47+sin(j),1.72*sin(j*TAU/8),0.096,0.19,0.096,color,Layer.GLOW)
	_root = _zone

func _stealth_bush(bush: Dictionary) -> void:
	var x: float = bush.x
	var y: float = bush.y
	var z: float = bush.z
	var r: float = bush.r
	var slope := _slope_at(z)
	_shade(x, y, z, r * 2.1, r * 2.1, slope)
	# Crisp glowing ground stealth ring marks the exact hiding radius from afar.
	for i in 12:
		var ang := float(i) * TAU / 12.0
		var rx := x + cos(ang) * r * 0.92
		var rz := z + sin(ang) * r * 0.92
		_box(rx, y + 0.04, rz, 0.55, 0.08, 0.22, 0x45ffbe, Layer.GLOW, 0.0, slope)
	# Low center moss tufts keep the player's crouched silhouette clearly visible in 3rd person.
	for i in 4:
		var ang := float(i) * TAU * 0.25 + 0.4
		_box(x + cos(ang) * r * 0.28, y - 0.02, z + sin(ang) * r * 0.28,
			0.62, 0.24, 0.62, 0x0f8f6b if i % 2 == 0 else 0x16ba82, Layer.LEAVES, 0.0, slope)
	# 8 sculpted 3-tier waist-high fern tufts around the open interior.
	for i in 8:
		var ang := float(i) * TAU / 8.0 + _rng.randf_range(-0.08, 0.08)
		var rad := r * _rng.randf_range(0.74, 0.82)
		var px := x + cos(ang) * rad
		var pz := z + sin(ang) * rad
		var s := _rng.randf_range(0.86, 1.15)
		_box(px, y - 0.04, pz, 0.86, 0.38 * s, 0.86, 0x0f8f6b, Layer.LEAVES, 0.0, slope)
		_box(px, y + 0.34 * s, pz, 0.60, 0.32 * s, 0.60, 0x16ba82, Layer.LEAVES)
		_box(px, y + 0.66 * s, pz, 0.36, 0.22 * s, 0.36, 0x32eb9d, Layer.LEAVES)
		_box(px, y + 0.88 * s, pz, 0.16, 0.14, 0.16, 0x66ffd8, Layer.GLOW)
	# 8 bright hovering fireflies read unmistakably above the fern ring.
	for i in 8:
		var ang := float(i) * TAU / 8.0 + _rng.randf_range(-0.22, 0.22)
		var rad := r * _rng.randf_range(0.35, 0.82)
		var fy := y + _rng.randf_range(1.15, 2.05)
		_box(x + cos(ang) * rad, fy, z + sin(ang) * rad, 0.20, 0.20, 0.20, 0x78ffe0 if i % 2 == 0 else 0xc6fff0, Layer.GLOW)

func _slope_at(z: float) -> float:
	return (_track.height_at(0,z+0.2)-_track.height_at(0,z-0.2))*2.5

func _pennant(x: float, y: float, z: float, s: float, color: int) -> void:
	_box(x,y,z,s*0.1,s*2.7,s*0.1,NAVY)
	_box(x,y+s*2.62,z,s*0.32,s*0.32,s*0.32,HONEY)
	_box(x+s*1.29,y+s*1.1,z,s*2.58,s*1.4,s*0.17,color,Layer.PENNANT)

func _bolt(x: float,y: float,z: float,s: float) -> void:
	_box(x+s*0.08,y-0.73*s,z,s*0.48,s*0.93,0.18,LEMON,Layer.GLOW,-0.48)
	_box(x,y-0.13*s,z,s,s*0.26,0.19,LEMON,Layer.GLOW)
	_box(x-s*0.08,y-0.2*s,z,s*0.48,s*0.93,0.18,LEMON,Layer.GLOW,-0.48)

func _bastion(x: float,y: float,z: float,w: float,h: float,d: float) -> void:
	var color := BLUE if z>0.0 else RED
	_box(x,y,z,w,h,d,STONE[0])
	for j in 5:
		for i in 4:
			_box(x+(i-1.5)*w*0.25,y+j*h/5.0,z,w*0.25-0.045,h/5.0-0.064,d+0.07,_pick(STONE))
	_box(x,y+h-0.55,z,w,0.28,d+0.29,color)
	_box(x,y+h-0.34,z,w,0.34,d+0.39,STONE[3])
	for j in 6:
		_box(x+(j-2.5)*w/6.0,y+h,z,w*0.1,0.72,d*0.89,STONE[2])
	for s in SIDES:
		for j in 7:
			var size := _rng.randf_range(0.52,1.08)
			_box(x+(j-3)*1.6,y-0.03,z+s*(d/2-0.05),1.85,size,0.83,LEAVES[j%4])
		var pos_x := x+s*3.2
		for f in SIDES:
			_box(pos_x,y+3.0,z+f*d*0.5,0.52,1.76,0.19,NAVY)
			_box(pos_x,y+3.09,z+f*(d*0.5+0.11),0.23,1.56,0.18,LEMON,Layer.GLOW)
	_box(x,y+1.91,z,2.1,4.32,d+0.24,color)
	_box(x,y+6.14,z,2.6,0.26,d+0.34,HONEY)
	for side in SIDES:
		_bolt(x,y+4.0,z+side*(d*0.5+0.19),1.5)

func _tower(x: float,y: float,z: float,w: float,h: float,color: int,drop := 0.0) -> void:
	var shade := 0x9e2751 if color==RED else 0x183785
	var n := maxi(2,floori(w*0.64))
	var top := 0.87*h
	# Randomised alternating courses of cut stone, a deep sill and two banner hooks.
	_box(x,y-1.6-drop,z,w,top+1.6+drop,w,STONE[0])
	_box(x,y-1.6-drop,z,w+0.2,2.4+drop,w+0.2,0x697fa8)
	for i in n:
		var step := top/n
		_box(x,y+step*i,z,w*1.01,step-0.05,w*1.01,_pick(STONE))
	_box(x,y+top-0.52,z,w*1.09,0.5,w*1.09,0x7188b9)
	_box(x,y+top,z,w*1.16,0.54,w*1.16,WHITE)
	_box(x,y+top+0.52,z,w*1.12,0.25,w*1.12,HONEY)
	for s in SIDES:
		for face_side in SIDES:
			_box(x+w*0.31*s,y+top*0.67,z+w*0.506*face_side,0.44,h*0.13,0.11,NAVY)
			_box(x+w*0.31*s,y+top*0.686,z+w*0.514*face_side,0.19,h*0.095,0.15,LEMON,Layer.GLOW)
		_box(x+w*0.48*s,y,z,w*0.079,top-0.45,w*1.025,STONE[3])
	var roof_y := y+top+0.74
	for j in 6:
		var width := w*(1.21-j*0.185)
		var dy := minf(1.0,w*0.163)
		_box(x,roof_y,z,width,dy,width,color)
		_box(x,roof_y-0.06,z,width+0.08,dy*0.23,width+0.08,shade)
		roof_y += dy
	_box(x,roof_y,z,0.65,0.52,0.65,HONEY)
	if w>4.5 and absf(x)>22: _pennant(x,roof_y,z,1.15,color)
	if w>4.0 and absf(x)<22.0:
		_box(x,y+0.94,z,w*1.04,0.56,w*1.04,color)
		for s in SIDES:
			_box(x,y+2.6,z+s*w*0.51,1.37,2.15,0.26,NAVY)
			_box(x,y+2.72,z+s*w*0.529,1.09,1.86,0.23,LEMON,Layer.GLOW)
			_box(x,y+2.68,z+s*w*0.551,0.12,1.91,0.15,TIMBER)
		return
	var s := minf(1.7,w*0.28)
	var cloth_y := y+top*0.68
	for side in SIDES:
		var face := z+w*0.5*side
		_box(x,cloth_y-1.75*s,face+0.18*side,s*1.55,2.88*s,0.2,color)
		_box(x,cloth_y+1.09*s,face+0.28*side,s*1.86,0.2,0.28,HONEY)
		_bolt(x,cloth_y-0.4*s,face+0.32*side,s)

func _arch(z: float,y: float,w: float,h: float,c: int,stone: bool) -> void:
	_box(0,y+h,z,w,1.8,2.3,STONE[2] if stone else NAVY)
	_box(0,y+h+0.28,z,w,1.23,2.42,c)
	_box(0,y+h+1.42,z,w+0.46,0.25,2.67,HONEY)
	_box(0,y+h,z,w,0.2,2.65,WHITE,Layer.GLOW)
	for s in SIDES:
		_box(s*(w*0.5-1.04),y+h-2.38,z,0.85,3.54,1.81,c,Layer.SOLID,s*0.79)
	for j in range(1,int(w/1.82)):
		_box(-w/2+j*1.82,y+h+1.8,z,1.04,0.82,1.14,STONE[3] if stone else c)
	_box(0,y+h-1.09,z,3.8,3.8,2.88,NAVY,Layer.SOLID,PI*0.25)
	_box(0,y+h-0.87,z,3.36,3.36,2.99,HONEY,Layer.SOLID,PI*0.25)
	_box(0,y+h-0.64,z,2.9,2.9,3.09,c,Layer.SOLID,PI*0.25)
	for side in SIDES: _bolt(0,y+h+0.83,z+1.58*side,1.8)

func _base(side: float) -> void:
	var color := BLUE if side>0.0 else RED
	var bz: float = _track.base_z
	var fz: float = _track.flag_z * side
	var rz: float = _track.respawn_z * side
	_arch((bz + 12.0)*side,0,14.4,11.1,color,true)
	_arch((bz - 38.0)*side,0,12.3,13.2,color,true)
	_add_ceiling(-8.0, 8.0, side*(bz + 12.0)-2.2, side*(bz + 12.0)+2.2, 8.0)
	_add_ceiling(-55.0, -8.0, side*(bz + 12.0)-2.2, side*(bz + 12.0)+2.2, 7.0)
	_add_ceiling(8.0, 55.0, side*(bz + 12.0)-2.2, side*(bz + 12.0)+2.2, 7.0)
	_add_ceiling(-8.0, 8.0, side*(bz - 38.0)-2.1, side*(bz - 38.0)+2.1, 10.0)
	# Forward flag pedestal in the castle courtyard.
	for j in 4:
		var size := 7.5-j*0.85
		_box(0,0.03+0.04*j,fz,size,0.05,size,[NAVY,color,WHITE,color][j],Layer.GROUND)
	# Castle respawn pad tucked back inside the keep arch (30 m behind the flag).
	_box(0,0.02,rz,9.2,0.05,6.8,NAVY,Layer.GROUND)
	_box(0,0.06,rz,8.4,0.03,6.0,STONE[2],Layer.GROUND)
	for sx in SIDES:
		_box(sx * 4.3, 0.08, rz, 0.36, 0.04, 6.2, color, Layer.GLOW)
	for sz in SIDES:
		_box(0, 0.08, rz + sz * 3.1, 8.9, 0.04, 0.36, color, Layer.GLOW)
	for j in 3:
		_box((j - 1) * 1.6, 0.09, rz - side * 1.9, 0.85, 0.03, 0.65, WHITE, Layer.GLOW)
	_box(0,0.007,(bz - 4.0)*side,84.0,0.031,5.2,0xffdb94,Layer.PAVE)
	# Out beyond the playable terrace, the skyline rises like a theatre backdrop.
	for s in SIDES:
		for i in 8:
			var x := s*(12+6.6*i)
			_box(x,-16,(bz + 32.0)*side,7,23,4.0,STONE[1])
			_box(x,6.8,(bz + 32.0)*side,7,0.9,4.45,STONE[3])
			for j in 3:
				_box(x+j*2.2-2.2,7.63,(bz + 32.0)*side,1.1,1.4,3.5,STONE[4])
		for i in 2:
			_tower(s*(19+30*i),-7,(bz + 40.0)*side,10,37-5*i,color)

func _house(x: float,y: float,z: float,w: float,h: float,d: float,drop := 0.0) -> void:
	var roof := _pick([0x0aaea3,0xda315c,0x249cf1,0xc24132])
	var wall := _pick([0xffc777,0xffdcc5,0xfff0da,0xffd684])
	var eaves := y+h*0.81
	_box(x,y-1.5-drop,z,w,1.72+drop,d,STONE[0])
	_box(x,y+0.19,z,w,h*0.81,d,wall)
	for s in SIDES:
		_box(x+s*(w*0.5-0.2),y,z,0.4,h*0.84,d+0.14,TIMBER)
	for side in SIDES:
		var p := z+d*0.5*side
		_box(x,y,p,1.48,2.41,0.18,TIMBER)
		_box(x,y,p+side*0.11,1.17,2.18,0.2,roof)
		_box(x+0.32,y+1.06,p+side*0.25,0.14,0.14,0.13,LEMON)
		for s in SIDES:
			var dx := x+s*w*0.31
			var levels := 2 if h>7.5 else 1
			for i in levels:
				_box(dx,y+1.2+i*2.72,p,1.29,1.62,0.19,NAVY)
				_box(dx,y+1.31+i*2.72,p+0.10*side,1.06,1.4,0.18,LEMON,Layer.GLOW)
				_box(dx,y+1.31+i*2.72,p+0.18*side,0.13,1.4,0.07,TIMBER)
				_box(dx,y+1.07+i*2.72,p,1.51,0.16,0.64,TIMBER)
		_box(x,y+2.64,p,3.33,0.21,1.65,TIMBER)
		for i in 7:
			_box(x+(i-3)*0.48,y+2.36,p+0.56*side,0.48,0.41,0.77,WHITE if i%2 else roof)
	for i in 6:
		var step := w*0.095
		_box(x,eaves+i*step,z,w*(1.17-0.18*i),step,d+0.82,roof)
		if i<4:
			_box(x,eaves+i*step,z,w*(1.03-0.18*i),step,d+0.89,wall)
	_box(x,eaves+6*w*0.095,z,w*0.34,0.31,d+0.95,TIMBER)
	_box(x-w*0.23,eaves+0.81,z-1.2,0.95,2.9,0.95,0xb8553c)
	_box(x-w*0.23,eaves+3.68,z-1.2,1.24,0.44,1.24,STONE[0])

func _wall(x: float,y: float,z: float,w: float,h: float,d: float,drop := 0.0) -> void:
	var slope := _slope_at(z)
	if _kind=="maze":
		_box(x,y-1.9-drop,z,w,h+1.9+drop,d,0x107564,Layer.SOLID,0,slope)
		_box(x,y+0.31,z,w+0.02,h-0.67,d+0.02,0x179456,Layer.SOLID,0,slope)
		_box(x,y+h-0.47,z,w+0.12,0.48,d+0.12,0x87d838,Layer.SOLID,0,slope)
		for s in SIDES:
			var px := x+s*(w-1.0)*0.5
			var pz := z+s*(d-1.0)*0.5
			_box(px,y+h-0.65+slope*(pz-z),pz,1.1,0.81,1.1,STONE[3])
			_box(px,y+h+0.12+slope*(pz-z),pz,0.44,0.51,0.44,0xffde55,Layer.GLOW)
		return
	var palette := [0x292a5c,0x444374,0x50477c,0x514c8b,0x514985,0x393d72,0x6a63ac,0x494386]
	if _kind=="canyon":
		palette = [0x9f4335,0xb94831,0xc45c38,0xe37535,0xdb6339,0xac412f,0xe87b3a,0xffa753]
	elif _kind=="crystal":
		palette = [0x1b6383,0x197788,0x2d8195,0x3e92a1,0x49b6a2,0x37a9a9,0x308395,0x55c5c1]
	elif _kind=="nether":
		palette = [0x3b0f16,0x54151e,0x6e1a24,0x45121a,0x2e141a,0x7d1e28,0x5a1720,0x94242b]
	elif _kind=="end":
		palette = [0x181026,0x221536,0x2d1b47,0x1e132e,0x352052,0x241638,0x160e24,0x422666]
	# An inset core keeps the cliff solid. The visible faces are varyingly
	# eroded layers dotted with bright sandstone or veins of crystal.
	_box(x,y-3.8,z,w-0.32,h+3.8,d-0.32,palette[0])
	for j in 7:
		var width := w-_rng.randf_range(-0.09,0.24)
		var depth := d-_rng.randf_range(-0.14,0.21)
		_box(x,y+j*h/7,z,width,h*0.149,depth,palette[j+1])
		if j in [1,4,6]:
			var band_col: int = 0xffb76a if _kind=="canyon" else (0xff5c1a if _kind=="nether" else (0xd84cff if _kind=="end" else palette[0]))
			_box(x,y+(j+0.91)*h/7,z,width+0.045,0.13,depth+0.035,
				band_col,Layer.GLOW if _kind in ["nether","end"] and j==4 else Layer.SOLID)
	for j in 5:
		var dx := x+_rng.randf_range(-w*0.31,w*0.31)
		var dz := z+_rng.randf_range(-d*0.41,d*0.41)
		if _kind=="crystal" or _kind=="cave":
			_gem(dx,y+h-0.46,dz,_rng.randf_range(1.4,6.0))
		elif _kind=="end":
			if j == 0:
				_end_crystal(dx, y + h, dz, _rng.randf_range(2.0, 3.8))
			else:
				_box(dx, y + h - 0.2, dz, 1.8, _rng.randf_range(0.6, 2.8), 1.8, _pick(palette))
		elif _kind=="nether":
			_box(dx, y + h - 0.2, dz, 1.9, _rng.randf_range(0.7, 3.0), 1.9, 0xff6b24 if j == 0 else _pick(palette), Layer.GLOW if j == 0 else Layer.SOLID)
		elif j==0 and _rng.randf()<0.72:
			_cactus(dx,y+h,dz,_rng.randf_range(0.65,1.42))
		else:
			_box(dx,y+h-0.2,dz,2.33,_rng.randf_range(0.3,2.77),d*0.21,_pick(palette))
	if _kind in ["cave","crystal","nether","end"]:
		for side in SIDES:
			for j in 3:
				var pz := z+(j-1)*3.54
				var scale := _rng.randf_range(0.6,1.5)
				var tint := _pick([0xff5c1a,0xffb019,0xff3a1f] if _kind=="nether" else ([0xe866ff,0xff3af2,0xa855f7] if _kind=="end" else [AQUA,0x9a81ff,0x26e9cb]))
				_box(x+0.48*side*w,y+2.7+(pz-z)*slope,pz,0.51,scale,scale,tint,Layer.GLOW)

func _cactus(x: float,y: float,z: float,s: float) -> void:
	_box(x,y-0.24,z,0.64*s,3.8*s,0.68*s,0x1eb976,Layer.LEAVES)
	for side in SIDES:
		var py := y+(1.4+0.51*side)*s
		_box(x+side*0.55*s,py,z,1.13*s,0.48*s,0.48*s,0x179768,Layer.LEAVES)
		_box(x+side*0.94*s,py,z,0.46*s,1.12*s,0.47*s,0x10a76b,Layer.LEAVES)
	_box(x,y-0.24+3.8*s,z,0.49*s,0.35*s,0.48*s,0xff4269,Layer.LEAVES)

func _gem(x: float,y: float,z: float,scale: float) -> void:
	var col := _pick([0x64fcff,0xa84eff,0x40b8fc,0x40ffca])
	var width := scale * 0.27
	var roll := _rng.randf_range(-0.2,0.2)
	_box(x,y,z,width,scale,width,_color(col).darkened(0.18).to_rgba32()>>8,Layer.SOLID,roll)
	_box(x-width*0.22,y+0.1*scale,z,width*0.47,scale*0.82,width*1.04,col,Layer.GLOW,roll)

func _lavafall(x: float, y: float, z: float, width: float) -> void:
	var depth := 53.0
	_box(x, y - depth, z, width, depth, 2.7, 0xd93a12, Layer.GLOW)
	for i in 5:
		var px := x + (i - 2) * 0.20 * width
		_box(px, y - depth, z, width * 0.245, depth, 2.78 + sin(2.4 * i) * 0.3,
			_pick([0xff4f14, 0xff7b1a, 0xffb019, 0xff621a]), Layer.GLOW)
	_box(x, y, z, width + 0.04, 0.30, 3.8, 0xffd24c, Layer.GLOW)

func _nether_pillar(x: float, y: float, z: float, w: float, h: float) -> void:
	_box(x, y - 2.0, z, w, h + 2.0, w, 0x261217, Layer.FAR)
	_box(x, y + h - 1.2, z, w * 1.18, 1.2, w * 1.18, 0x45121a, Layer.FAR)
	_box(x, y + h, z, w * 0.82, 1.5, w * 0.82, 0xff8c1a, Layer.GLOW)
	for j in 3:
		_box(x, y + h * (0.28 + j * 0.24), z, w * 1.06, 0.45, w * 1.06, 0xff5a1f, Layer.GLOW)

func _end_crystal(x: float, y: float, z: float, s: float) -> void:
	_box(x, y, z, s * 0.9, s * 0.35, s * 0.9, 0x201032, Layer.FAR)
	_box(x, y + s * 0.55, z, s * 0.65, s * 0.65, s * 0.65, 0xff3af2, Layer.GLOW, PI * 0.25)
	_box(x, y + s * 0.65, z, s * 0.38, s * 0.38, s * 0.38, WHITE, Layer.GLOW, -PI * 0.25)

func _chorus_tree(x: float, y: float, z: float, h: float) -> void:
	_box(x, y, z, 1.1, h, 1.1, 0x6b2f8c, Layer.FAR)
	_box(x, y + h, z, 1.6, 1.6, 1.6, 0xf2e3ff, Layer.GLOW)
	for s in SIDES:
		var bh := h * _rng.randf_range(0.35, 0.65)
		_box(x + s * 2.2, y + bh, z, 3.2, 0.95, 0.95, 0x5c247a, Layer.FAR)
		_box(x + s * 3.6, y + bh, z, 1.0, 3.2, 1.0, 0x7b32a3, Layer.FAR)
		_box(x + s * 3.6, y + bh + 3.0, z, 1.4, 1.4, 1.4, 0xf08cff, Layer.GLOW)

func _gate(z: float, end: bool) -> void:
	var col: int = LAND[_kind][2]
	_arch(z,0,29.3,13.5,col,false)
	if z < -100.0:
		_add_ceiling(-16.5, 16.5, z-1.9, z+1.9, 10.1)
	for s in SIDES:
		var x := s*15.3
		_box(x,-3.0,z,2.18,18.3,2.49,NAVY)
		_box(x,0,z,2.33,1.59,2.71,col)
		_box(x,2.1,z,2.25,10,2.6,col)
		_box(x,2.14,z+1.29,0.69,9.96,0.14,WHITE,Layer.GLOW)
		_box(x,15.2,z,2.58,0.49,2.96,HONEY)
		_pennant(x,15.6,z,1.4,col)
	for i in 28:
		for j in 2:
			var checker_y: float = _track.height_at(0,z+j-0.5)+0.060
			_box(i-13.5,checker_y,z+j-0.5,1.0,0.027,1.0,
				WHITE if (j+i)%2==0 else NAVY,Layer.GROUND,0,_slope_at(z+j-0.5))
	if end:
		_trophy(z-22.0)
		for side in SIDES:
			_grandstand(side,z+10.0)
			_balloon(side*18.0,12.5,z-38,1.26,RED if side>0.0 else BLUE)
			_island(side*24.0,-0.6,z-25,17.0,23.0,LAND["castle"][0],true)
			_tower(side*24.0,-0.6,z-25,7.1,18.0,RED if side>0.0 else BLUE)
			_waterfall(side*22.0,-0.6,z-13.6,4.0)

func _grandstand(side: float, z: float) -> void:
	# Leave the entire finish straight clear, including the camera boom.
	var team := BLUE if side<0.0 else RED
	_box(side*22,-8,z,13,9,36,NAVY,Layer.FAR)
	_box(side*22,0,z,13.2,0.87,36.1,team,Layer.FAR)
	for row in 4:
		var x := side*(17.0+row*2.7)
		var y := 2.2+1.6*row
		_box(x,0.78,z,2.7,y-0.8,35,STONE[0],Layer.FAR)
		_box(x,y-0.09,z,2.75,0.24,35.04,WHITE,Layer.FAR)
		for j in 17:
			if j%6==2: continue
			var pz := z+(j-8)*2.0
			var h := _rng.randf_range(0.55,0.93)
			var suit := _pick([team,team,WHITE,0xef57a8,HONEY,0x04c497])
			_box(x,y+0.15,pz,0.75,h,0.71,suit,Layer.FAR)
			_box(x,y+0.15+h,pz,0.82,0.79,0.89,suit,Layer.FAR)
			_box(x-side*0.4,y+0.43+h,pz,0.08,0.33,0.75,NAVY,Layer.FAR)
			_box(x-side*0.44,y+0.61+h,pz,0.07,0.08,0.64,AQUA,Layer.GLOW)
			for arm in SIDES:
				_box(x-side*0.14,y+0.15+h*0.92,pz+arm*0.61,0.25,h,0.26,suit,Layer.FAR)
	for i in 4:
		_pennant(26.0*side,7.0,z-15+10*i,1.38,team)

func _trophy(z: float) -> void:
	_island(0,-0.3,z,16.0,11.0,0x81d32d)
	_box(0,-0.3,z,9.0,1.1,9.0,NAVY)
	_box(0,0.8,z,7.0,2.6,7.0,BLUE)
	_box(0,3.4,z,8.0,0.65,8.0,NAVY)
	_box(0,4.0,z,4.4,1.1,4.4,HONEY)
	_box(0,5.1,z,2.9,2.9,2.9,HONEY)
	_box(0,8.0,z,6.7,1.6,5.6,0xff8a0a)
	_box(0,9.6,z,9.4,4.54,6.4,HONEY)
	_box(0,14.11,z,10.1,0.93,7.29,LEMON)
	_box(0,9.81,z+3.31,4.0,4.0,0.21,0xff7a07,Layer.SOLID,PI*0.25)
	_bolt(0,11.81,z+3.49,2.1)
	for s in SIDES:
		_box(s*6.4,12.88,z,3.4,0.99,1.15,HONEY)
		_box(s*7.61,10.19,z,0.99,3.23,1.15,HONEY)
		_box(s*5.61,9.4,z,4.82,0.89,1.15,HONEY)



func _waterfall(x: float, y: float, z: float, width: float) -> void:
	var depth := 53.0
	_box(x,y-depth,z,width,depth,2.7,0x048bde,Layer.FAR)
	for i in 5:
		var px := x+(i-2)*0.20*width
		_box(px,y-depth,z,width*0.245,depth,2.76+sin(2.4*i)*0.3,
			_pick([0x0cacfa,0x0696f6,0x42caff,0x26c7ff]),Layer.FAR)
	_box(x,y,z,width+0.03,0.28,3.8,0x5cd9ff,Layer.FAR)
	_box(x,y-0.68,z,width+0.05,0.91,3.01,0x97e9ff,Layer.FAR)
	_group(0,0,0,_water)
	for i in 12:
		var t := float(i)
		for s in SIDES:
			_box(x+sin(i*0.7)*width*0.28,y-t*4.0-1.81,z+s*1.51,
				width*_rng.randf_range(0.13,0.40),1.27,0.28,0x9deaff,Layer.FAR)
	_root = _zone

func _windmill(x: float,y: float,z: float,s: float) -> void:
	_box(x,y,z,s*4.6,s*8.6,s*4.6,0xffe6bc,Layer.FAR)
	_box(x,y+8.6*s,z,5.6*s,0.6*s,5.6*s,TIMBER,Layer.FAR)
	for j in 4:
		var w := (5.62-j*1.2)*s
		_box(x,y+(9.2+j*0.81)*s,z,w,s*0.81,w,0xe3342d,Layer.FAR)
	_group(x,y+7.61*s,z+2.55*s,_spin)
	for j in 4:
		var t := j*PI/2
		_box(cos(t)*s*3.6,s*(sin(t)*3.6-0.12),0,s*7.2,s*0.24,s*0.35,TIMBER,Layer.FAR,t)
		_box(cos(t)*s*4.84,s*(sin(t)*4.84-0.75),0,s*4.58,s*1.55,s*0.21,WHITE,Layer.FAR,t)
	_box(0,-0.83*s,0,1.66*s,1.66*s,s,NAVY,Layer.FAR)
	_box(0,-0.56*s,0,1.12*s,1.12*s,s*1.35,HONEY,Layer.FAR)
	_root = _zone

func _balloon(x: float,y: float,z: float,s: float,c: int) -> void:
	_group(x,y,z,_hover)
	for i in 8:
		var r := sqrt(16.0 - pow(i-3.5,2))*s
		_box(0,i*s,0,r*2,s,r*1.6,c,Layer.FAR)
		_box(0,i*s,0,r*0.55,s,r*1.67,WHITE,Layer.FAR)
		_box(0,i*s,0,r*1.21,s,r*1.99,c,Layer.FAR)
		_box(0,i*s,0,r*1.25,s,r*2.01,WHITE if i in [3,4] else c,Layer.FAR)
	for side in SIDES:
		for f in SIDES:
			_box(side*0.71*s,-2.61*s,f*0.73*s,0.12*s,2.91*s,0.12*s,TIMBER,Layer.FAR,-side*0.061)
	_box(0,-3.45*s,0,1.82*s,s,1.82*s,TIMBER,Layer.FAR)
	_box(0,-2.66*s,0,1.94*s,0.29*s,1.94*s,HONEY,Layer.FAR)
	_root = _zone

func _mesa(x: float,y: float,z: float,r: float,h: float) -> void:
	var tones := [0x924436,0xcc4934,0xe94227,0xff7339,0xc45c43,0xfb902f,0xfab657]
	for i in 7:
		var w := r*(1.0-i*0.08)
		_box(x,y+h*i/7.0,z,w,0.15*h,w,tones[i],Layer.FAR)
	for j in 3:
		_box(x+r*(j-1)*0.16,y+h-0.4,z,r*0.155,h*_rng.randf_range(0.06,0.27),
			r*0.18,_pick(tones),Layer.FAR)

func _canyon_bridge() -> void:
	# Two buttresses in the collision map support a natural sandstone arch.
	var z := _origin+14.0
	var supports := []
	for block in _track.around(z):
		if block.kind=="wall" and block.h>=23.0 and absf(block.z-z)<3.0:
			supports.append(block)
	if supports.size()!=2: return
	var y: float = _track.height_at(0,z)
	_add_ceiling(-23.0, 23.0, z-5.0, z+5.0, y+16.0)
	var left: float = minf(supports[0].x,supports[1].x)
	var right: float = maxf(supports[0].x,supports[1].x)
	var step := (right-left)/16.0
	for i in 17:
		var x := left+step*i
		var t := (i-8.0)/8.0
		var under := y+_rng.randf_range(21.9,22.7)-4.5*t*t
		var cap := y+_rng.randf_range(25.0,27.0)
		var d := _rng.randf_range(5.5,7.8)
		_box(x,under,z,step+0.12,cap-under,d,0xcb5e33)
		_box(x,cap-0.8,z,step+0.14,0.87,d+0.08,0xff963e)
		_box(x,under+0.22,z,step+0.13,0.24,d+0.15,0x972737)
		if i%6==1:
			_cactus(x,cap,z,0.91)

func _cavern() -> void:
	# Leave the bridge entrances sunlit. The vault leaves room for the highest
	# launch jump and spans the central approach and both gem galleries.
	var linear := _race or _adventure
	var radius := 44.0 if linear else 56.0
	_add_ceiling(-INF, INF, _origin-61.0, _origin+61.0, 19.2, true)
	for i in 14:
		var z := _origin-52+8*i
		var y: float = _track.height_at(0,z)
		var roof := y+_rng.randf_range(29,34)
		var rock := _pick([0x262658,0x3d367a,0x252044])
		_box(0,roof,z,radius*2,9.0,8.5,rock)
		for s in SIDES:
			_box(s*(radius+2),y-6,z,6.0,46.0,8.54,rock)
			_box(s*radius*0.42,roof-4.1,z,radius*0.44,6.9,8.36,0x3f3471)
		for j in 10:
			var x := _rng.randf_range(-radius+2,radius-2)
			var height := _rng.randf_range(1.0,6.0)
			_box(x,roof-height,z,height*0.77,height+0.55,height*0.77,0x302962)
			_box(x,roof-height-0.6,z,height*0.36,0.86,height*0.36,
				_pick([0x9c93ff,0x39f7fc,0xd358f9]),Layer.GLOW)
		for j in 18:
			var x := _rng.randf_range(-radius+2,radius-2)
			var offset := _rng.randf_range(-4.0,4.0)
			var h := _rng.randf_range(3.0,16.0)
			_box(x,y+h,z+offset,0.12,0.12,0.12,_pick([0x54faff,0x8cfcff,WHITE]),Layer.GLOW)
	# A broken silhouette at each mouth disguises the structural vault.
	for side in SIDES:
		var z := _origin+55*side
		var y: float = _track.height_at(0,z)
		var step := radius/12.0
		for i in 24:
			var x := step*(i-11.5)
			var bottom := y+_rng.randf_range(26.0,28.0)-5.0*x*x/(radius*radius)
			var height := y+_rng.randf_range(41.0,47.0)-bottom
			var depth := _rng.randf_range(5.0,9.0)
			_box(x,bottom,z,step+0.18,height,depth,_pick([0x373367,0x44387f,0x252044]))
			if i%2==0:
				_gem(x,bottom+height-0.5,z,_rng.randf_range(6.6,12.1))
		for s in SIDES:
			for j in 5:
				_box(s*(radius+6+2.5*j),y-6,z+side*2.7*j,13,
					_rng.randf_range(40,47)-6.4*j,11,_pick([0x3a3568,0x383066,0x292051]))
	for lane in [-1,0,1]:
		var x: float = lane * (28 if (_race or _adventure) else 38)
		for s in SIDES:
			var z := _origin+s*37
			if _track.height_at(x,z) < -50: continue
			var light := OmniLight3D.new()
			light.position = Vector3(x,_track.height_at(x,z)+6,z)
			light.light_color = _color(0x55ceff if lane==0 else 0xce6aff)
			light.light_energy = 1.3
			light.omni_range = 22
			light.omni_attenuation = 0.6
			light.distance_fade_enabled = true
			light.distance_fade_begin = 64
			light.distance_fade_length = 36
			_zone.add_child(light)

func _landmarks() -> void:
	var linear := _race or _adventure
	var land: Array = LAND[_kind]
	var y: float = _track.height_at(0,_origin)
	var edge := 42 if linear else 54
	if _race and _origin==-100.0:
		for side in SIDES:
			var start_color := BLUE if side<0 else RED
			var base_y: float = _track.height_at(0,-24)
			_island(35*side,base_y,-24,13,16,land[0],true)
			_tower(35*side,base_y,-24,6.4,15.2,start_color)
			_waterfall(33*side,base_y,-16.0,4.6)
			_balloon(36*side,15,-58,1.4,start_color)
	if _kind == "nether":
		for side in SIDES:
			for zi: float in [-56.0, 0.0, 56.0]:
				var pz: float = _origin + zi
				var py: float = _track.height_at(0, pz)
				var light := OmniLight3D.new()
				light.position = Vector3(side * 15.0, py + 7.5, pz)
				light.light_color = _color(0xff7d2b)
				light.light_energy = 1.6
				light.omni_range = 24
				light.distance_fade_enabled = true
				light.distance_fade_begin = 64
				light.distance_fade_length = 36
				_zone.add_child(light)
	elif _kind == "end":
		for side in SIDES:
			for zi: float in [-52.0, 0.0, 52.0]:
				var pz: float = _origin + zi
				var py: float = _track.height_at(0, pz)
				var light := OmniLight3D.new()
				light.position = Vector3(side * 15.5, py + 8.0, pz)
				light.light_color = _color(0xe066ff)
				light.light_energy = 1.4
				light.omni_range = 24
				light.distance_fade_enabled = true
				light.distance_fade_begin = 64
				light.distance_fade_length = 36
				_zone.add_child(light)
	if _kind=="cave":
		_cavern()
	elif _kind=="canyon":
		_canyon_bridge()
	elif _kind=="village":
		# Two rows of lanterns draped across the street.
		for s in SIDES:
			var lane := 14.0*s
			var z := _origin+lane
			var gate_y: float = _track.height_at(0,z)+15.6
			_add_ceiling(-25.0, 25.0, z-0.6, z+0.6, _track.height_at(0,z)+13.4)
			for i in 21:
				var arc := i*0.1-1.0
				var lamp_y := gate_y+arc*arc*2.6
				_box(arc*23.0,lamp_y,z,2.35,0.11,0.12,TIMBER,Layer.SOLID,arc*0.24)
				if i%2==0:
					_box(arc*23.0,lamp_y-1.54,z,0.54,1.54,0.64,NAVY)
					_box(arc*23.0,lamp_y-1.41,z,0.97,1.11,0.95,
						0xff8844 if i%4==0 else 0xffdd64,Layer.GLOW)
	if not linear and _kind=="castle":
		var color := BLUE if _origin>0.0 else RED
		var side := signf(_origin)
		var bz: float = _track.base_z
		for s in SIDES:
			# Paint the home stretch and mark the start with golden arrows.
			_box(s*4.68,0.032,(bz - 22.0)*side,0.42,0.023,35.0,color,Layer.GROUND)
			_box(s*4.29,0.032,(bz - 22.0)*side,0.23,0.024,35.0,WHITE,Layer.GLOW)
			for i in 9:
				var px := s*(6.38+_rng.randf_range(0.1,1.8))
				var pz := side*((bz - 5.0)-3.3*i)
				_meadow(px,0,pz)
				_meadow(px+0.52,0,pz+0.4)
				_meadow(px+0.12,0,pz-0.4)
			for i in 3:
				for j in 8:
					_box((j+0.5)*0.28*s,0.034,side*((bz - 15.0)+1.32*i+0.13*j),
						0.28,0.032,0.52,color,Layer.GROUND)
		# High ribbons link the four corner keeps; leave broad open approaches.
		for s in SIDES:
			_box(s*28.0,12.5,(bz + 12.0)*side,32.0,1.1,3.6,STONE[3])
			_box(s*28.0,12.18,(bz + 12.0)*side,32.0,0.46,3.9,color)
			for i in 12:
				_box((13.0+i*2.6)*s,13.58,(bz + 12.0)*side,1.29,1.07,2.5,STONE[1])
			for i in 4:
				_box(s*(17.0+i*7.2),7.52,(bz + 12.0)*side,2.37,5.16,0.37,color)
				for face in SIDES:
					_bolt(s*(17.0+i*7.2),10.18,(bz + 12.0)*side+face*0.23,1.65)
	for s in SIDES:
		for j in 7:
			var z := _origin+(j-3)*26.0 + _rng.randf_range(-6,6)
			var px := (edge+_rng.randf_range(23,51))*s
			var py := y+_rng.randf_range(-15,10)
			var w := _rng.randf_range(12,26)
			var d := _rng.randf_range(11,23)
			_island(px,py,z,w,d,land[0],true)
			match _kind:
				"canyon":
					_mesa(px,py,z,w, _rng.randf_range(14,48))
					_mesa(px+s*52,py-22,z,w*2.3,_rng.randf_range(30,75))
				"snow":
					if j%2==0:
						for k in 6:
							_box(px,py+k*4,z,w*(1.0-k*0.15),4,w*(1.0-k*0.15),
								0xb7d8f6 if k<4 else WHITE,Layer.FAR)
					else: _tree(px,py,z,2.17,13.2,PINES,true)
				"crystal":
					for k in 6:
						_gem(px+_rng.randf_range(-4.0,4.0),py,z,_rng.randf_range(7,28))
				"castle":
					if j%3==0: _tower(px,py,z,7.4,18,BLUE if z>0 else RED)
					else: _tree(px,py,z,1.81,10.5,_forest_palette(),true)
				"village":
					if j%3==1: _windmill(px,py,z,2.25)
					else: _house(px,py,z,8,7.4,7)
				"nether":
					if j%2==0: _nether_pillar(px,py,z,6.5,_rng.randf_range(16.0,32.0))
					else: _mesa(px,py,z,w*0.85,_rng.randf_range(14.0,30.0))
				"end":
					if j%2==0:
						var ph := _rng.randf_range(18.0, 38.0)
						_box(px, py, z, 6.2, ph, 6.2, 0x1e132e, Layer.FAR)
						_end_crystal(px, py + ph, z, 2.8)
					else:
						_chorus_tree(px, py, z, _rng.randf_range(7.0, 14.0))
				_:
					for k in range(-1,2):
						_tree(px+k*4.6,py,z+0.3*k,1.7,_rng.randf_range(7,13),_forest_palette(),true)
			if j%3==2:
				if _kind == "nether":
					_lavafall(px,py,z+d*0.5,w*0.36)
				elif _kind != "end":
					_waterfall(px,py,z+d*0.5,w*0.36)
		for j in 9:
			var x := s*_rng.randf_range(30.0,138.0)
			var z := _origin+_rng.randf_range(-96,96)
			var py := -_rng.randf_range(37,76)
			if _kind == "nether":
				_box(x,py,z,46,3.2,24,0x45121a,Layer.FAR)
				for i in 3:
					_box(x+(i-1)*9.0,py+3.2,z,11,_rng.randf_range(0.8,6.5),14,0xff5a1f if i==1 else 0x2a0f14,Layer.GLOW if i==1 else Layer.FAR)
			elif _kind == "end":
				_box(x,py+28,z,4.5,_rng.randf_range(5.0,18.0),4.5,0x2a1842,Layer.FAR)
				_box(x,py+28,z,1.8,1.8,1.8,0xd84cff,Layer.GLOW,PI*0.25)
			else:
				_box(x,py,z,48,3.6,26,0xcfe8ff,Layer.FAR)
				for i in 4:
					_box(x+(i-1.5)*7.0,py+3.3,z,14,_rng.randf_range(0.6,9),19,WHITE,Layer.FAR)
		if _kind in ["castle","village","forest"]:
			_balloon(s*34,_rng.randf_range(19,31),_origin+_rng.randf_range(-55,20),1.9,
				RED if s<0 else BLUE)
		# Mid-altitude islands beside bridges, clear of the actual crossing.
		var gap := _origin - (100.0 if linear else 85.0)
		var gx := (38.0 if _adventure else (31.0 if _race else 19.0)) * s
		if (linear and gap > -float(_track.course_length())) or (not linear and gap > -float(_track.base_z) + 100.0):
			var py := y+_rng.randf_range(-3,6)
			_island(gx,py,gap,16 if linear else 11,19 if linear else 14,land[0],true)
			if _kind == "nether":
				_nether_pillar(gx+2.6,py,gap,5.2,14.0)
				_lavafall(gx-0.7,py,gap+(9.4 if linear else 7.0),4.2 if linear else 3.2)
			elif _kind == "end":
				_box(gx+2.4,py,gap,4.8,18.0,4.8,0x1f1430,Layer.FAR)
				_end_crystal(gx+2.4,py+18.0,gap,2.4)
				_chorus_tree(gx-3.0,py,gap-1.8,9.0)
			else:
				_tree(gx+3.4,py,gap,1.7,8.9,_forest_palette(),true)
				_tree(gx-2.4,py,gap-2.1,1.9,10.9,_forest_palette(),true)
				_waterfall(gx-0.7,py,gap+(9.4 if linear else 7.0),4.2 if linear else 3.2)

func _cracked_wall(x: float, y: float, z: float, w: float, h: float, d: float, drop: float = 0.0) -> void:
	var stone_cols := [0x6e7b94, 0x8692ab, 0x566078]
	var crack_col := 0xffaa22
	var core_col := 0xffe484
	if _kind == "nether":
		stone_cols = [0x2d1a22, 0x3e222b, 0x1e1017]
	elif _kind == "end":
		stone_cols = [0x201433, 0x311e4d, 0x150c24]
		crack_col = 0xff44ff
		core_col = 0xffb8ff
	_box(x, y - drop, z, w, h + drop, d, stone_cols[0], Layer.SOLID)
	for row in range(4):
		var by := y + float(row) * (h / 4.0)
		var bh := h / 4.0 - 0.05
		var offset := 0.55 if row % 2 == 1 else 0.0
		for col in range(4):
			var bx := x + (float(col) - 1.5) * (w * 0.24) + offset * 0.45
			var bw := w * 0.22
			if absf(bx - x) + bw * 0.5 <= w * 0.52:
				_box(bx, by, z, bw, bh, d + 0.06, stone_cols[(row + col) % 3], Layer.SOLID)
	_box(x, y + h - 0.22, z, w + 0.14, 0.24, d + 0.14, crack_col, Layer.GLOW)
	# Bold diagonal glowing fissures on both faces telegraph breakability from afar.
	for face in SIDES:
		var fz := z + face * (d * 0.5 + 0.08)
		for seg in [
			Vector4(-2.2, 0.85, 0.62, 1.9),
			Vector4(-0.7, 1.30, -0.58, 2.2),
			Vector4(0.8, 0.90, 0.66, 2.0),
			Vector4(2.1, 1.25, -0.54, 1.8),
		]:
			_box(x + seg.x, y + seg.y - seg.w * 0.5, fz, 0.28, seg.w, 0.10, crack_col, Layer.GLOW, seg.z)
			_box(x + seg.x, y + seg.y - seg.w * 0.36, fz + face * 0.03, 0.12, seg.w * 0.72, 0.08, core_col, Layer.GLOW, seg.z)

func _glow_ring(x: float, y: float, z: float, r: float, col: int, segments: int = 16) -> void:
	for i in range(segments):
		var ang := float(i) * TAU / float(segments)
		var rx := x + cos(ang) * r
		var rz := z + sin(ang) * r
		var seg_w := (TAU * r / float(segments)) * 0.82
		var dir := Vector2(-sin(ang), cos(ang))
		_box(rx, y + 0.06, rz, maxf(0.28, seg_w * absf(dir.x) + 0.20), 0.07, maxf(0.28, seg_w * absf(dir.y) + 0.20), col, Layer.GLOW)

func _village_plaza(camp_idx: int, camp_npcs: Array) -> void:
	var accent: int = [0xff9f15, 0xff5a1f, 0xd84cff][clampi(camp_idx, 0, 2)]
	var banner: int = [0x1b9c6e, 0xd93a12, 0x7b2cd1][clampi(camp_idx, 0, 2)]
	var stone_col: int = [STONE[2], 0x3b181f, 0x2a1842][clampi(camp_idx, 0, 2)]
	var trim_col: int = [HONEY, 0xffb019, 0xf08cff][clampi(camp_idx, 0, 2)]
	# Courtyard centerpiece medallion and warm border lamps.
	for j in range(3):
		var sz := 11.5 - float(j) * 2.4
		_box(0.0, 0.02 + float(j) * 0.025, _origin, sz, 0.04, sz, [NAVY, banner, trim_col][j], Layer.GROUND)
	for side in SIDES:
		for lz in [-76.0, -44.0, -12.0, 20.0, 52.0, 80.0]:
			_lamp(side * 22.8, 0.0, _origin + lz, accent, 0.92)
	# Blacksmith Smithy stall behind (-12, _origin - 12), facing +X.
	var sx := -17.2
	var sz := _origin - 12.0
	_box(sx, 0.0, sz, 6.2, 0.22, 9.0, stone_col, Layer.GROUND)
	for px in [sx - 2.6, sx + 2.6]:
		for pz in [sz - 4.0, sz + 4.0]:
			_box(px, 0.2, pz, 0.48, 4.4, 0.48, TIMBER)
	for step in range(4):
		var rw := 7.6 - float(step) * 1.15
		_box(sx, 4.5 + float(step) * 0.55, sz, rw, 0.58, 9.8, 0x5d2e1e if camp_idx == 1 else (0x2d1b47 if camp_idx == 2 else 0x8f3f26))
	# Stone forge hearth and glowing furnace embers.
	_box(sx - 1.2, 0.2, sz + 1.0, 3.0, 2.8, 4.2, STONE[0] if camp_idx == 0 else stone_col)
	_box(sx - 1.4, 3.0, sz + 1.0, 1.8, 4.0, 1.8, STONE[1] if camp_idx == 0 else 0x261217)
	_box(sx + 0.35, 0.75, sz + 1.0, 0.45, 1.3, 2.2, 0xff5a1f, Layer.GLOW)
	_box(sx + 0.50, 0.95, sz + 1.0, 0.28, 0.72, 1.4, 0xffcc44, Layer.GLOW)
	# Iron anvil right beside the forge entrance.
	_box(-14.8, 0.0, sz - 2.6, 1.4, 0.35, 0.95, 0x2b344a)
	_box(-14.8, 0.35, sz - 2.6, 0.85, 0.42, 0.65, 0x3f4c66)
	_box(-14.8, 0.77, sz - 2.6, 1.85, 0.42, 0.92, 0x596682)
	var forge_light := OmniLight3D.new()
	forge_light.position = Vector3(sx + 2.4, 2.6, sz + 1.0)
	forge_light.light_color = _color(0xff9a3c)
	forge_light.light_energy = 2.0
	forge_light.omni_range = 16.0
	_zone.add_child(forge_light)
	# Oil Trader Alchemy Cart behind (+12, _origin - 12), facing -X.
	var tx := 17.2
	var tz := _origin - 12.0
	_box(tx, 0.65, tz, 4.8, 0.42, 8.8, TIMBER)
	for wx in [tx - 2.2, tx + 2.2]:
		for wz in [tz - 3.2, tz + 3.2]:
			_box(wx, 0.0, wz, 0.55, 1.15, 1.15, 0x2c1b12)
	for px in [tx - 2.1, tx + 2.1]:
		for pz in [tz - 3.9, tz + 3.9]:
			_box(px, 1.05, pz, 0.34, 3.2, 0.34, TIMBER)
	for ai in range(7):
		var az := tz - 3.9 + float(ai) * 1.3
		_box(tx, 4.15, az, 5.8, 0.38, 1.28, 0x7b2cd1 if ai % 2 == 0 else HONEY)
	# Glowing iridescent oil barrels beside the cart.
	for bi in range(3):
		var bz := tz - 2.6 + float(bi) * 2.5
		_box(tx - 1.0, 1.05, bz, 1.35, 1.65, 1.35, 0x1e1633)
		_box(tx - 1.0, 1.65, bz, 1.44, 0.24, 1.44, 0x42ffd6 if bi % 2 == 0 else 0xd84cff, Layer.GLOW)
		_box(tx - 1.0, 2.70, bz, 0.55, 0.35, 0.55, HONEY)
	var trader_light := OmniLight3D.new()
	trader_light.position = Vector3(tx - 2.5, 2.8, tz)
	trader_light.light_color = _color(0xd866ff)
	trader_light.light_energy = 1.9
	trader_light.omni_range = 16.0
	_zone.add_child(trader_light)
	# Scout Stone Fountain near (0, _origin + 3.5), right behind Scout NPC at (0, _origin + 10.0).
	var fx := 0.0
	var fz := _origin + 3.5
	_box(fx, 0.0, fz, 5.4, 0.45, 5.4, stone_col)
	_box(fx, 0.45, fz, 4.6, 0.22, 4.6, 0x26c7ff if camp_idx == 0 else (0xff6b24 if camp_idx == 1 else 0xd84cff), Layer.GLOW)
	for side in SIDES:
		_box(fx + side * 2.4, 0.45, fz, 0.65, 0.55, 5.4, STONE[2] if camp_idx == 0 else stone_col)
		_box(fx, 0.45, fz + side * 2.4, 4.1, 0.55, 0.65, STONE[2] if camp_idx == 0 else stone_col)
	_box(fx, 0.65, fz, 1.35, 2.35, 1.35, STONE[3] if camp_idx == 0 else stone_col)
	_box(fx, 2.95, fz, 2.1, 0.36, 2.1, STONE[2] if camp_idx == 0 else stone_col)
	_box(fx, 3.31, fz, 0.85, 0.85, 0.85, 0x57faff if camp_idx == 0 else trim_col, Layer.GLOW, PI * 0.25)
	# Glowing ground interaction rings around all 3 camp NPCs.
	var ring_cols := {"blacksmith": 0xff9f15, "trader": 0xd84cff, "scout": 0x57faff}
	for npc in camp_npcs:
		var np: Vector3 = npc.pos
		var rcol: int = int(ring_cols.get(npc.kind, 0x57faff))
		_glow_ring(np.x, np.y, np.z, 2.6, rcol, 16)
	# Grand Next Stage Gate arch at the north exit of the camp.
	var gz := _origin - 96.0
	_arch(gz, 0.0, 29.0, 13.6, banner, camp_idx == 0)
	_add_ceiling(-16.5, 16.5, gz - 2.0, gz + 2.0, 10.2)
	for side in SIDES:
		var gx := side * 15.6
		_box(gx, -2.0, gz, 2.3, 19.0, 2.6, NAVY)
		_box(gx, 0.0, gz, 2.5, 1.8, 2.8, banner)
		_box(gx, 2.0, gz + 1.36, 0.72, 13.0, 0.18, trim_col, Layer.GLOW)
		_box(gx, 16.8, gz, 1.35, 6.0, 1.35, trim_col, Layer.GLOW)
		_pennant(gx, 17.0, gz, 1.5, banner)
	for ci in range(3):
		var cz := gz + 16.0 - float(ci) * 5.0
		for side in SIDES:
			_box(side * 1.6, 0.06, cz, 2.8, 0.05, 0.65, trim_col, Layer.GLOW, side * 0.45)

func _fork_signpost(zi: int) -> void:
	var side: float = _track.adventure_trail_side(zi)
	var sz: float = -float(zi) * float(_track.checkpoint_spacing) - 20.0
	var sx := side * 12.8
	var y: float = _track.height_at(sx, sz)
	var post_col := 0x261217 if _kind == "nether" else (0x241638 if _kind == "end" else TIMBER)
	_box(sx, y - 0.2, sz, 0.55, 5.2, 0.55, post_col)
	_box(sx, y + 4.9, sz, 0.95, 0.55, 0.95, HONEY)
	# Straight Safe Road sign arm (blue/green beacon arrow).
	_box(sx - side * 1.5, y + 3.4, sz, 2.8, 0.78, 0.28, 0x163859)
	_box(sx - side * 1.6, y + 3.55, sz + 0.16, 2.2, 0.48, 0.12, 0x2ee88a, Layer.GLOW)
	_box(sx - side * 2.9, y + 3.35, sz + 0.12, 0.65, 0.85, 0.32, 0x38d9ff, Layer.GLOW)
	# Side Treasure Trail sign arm (golden chest beacon arrow).
	_box(sx + side * 1.8, y + 2.35, sz, 3.2, 0.82, 0.28, 0x5c3610)
	_box(sx + side * 1.9, y + 2.50, sz + 0.16, 2.5, 0.52, 0.12, 0xffcf33, Layer.GLOW)
	_box(sx + side * 3.4, y + 2.30, sz + 0.12, 0.72, 0.92, 0.34, 0xff9f15, Layer.GLOW)
	# Mini chest topper above the signpost.
	_box(sx + side * 1.8, y + 3.22, sz, 0.95, 0.55, 0.65, 0x8f562b)
	_box(sx + side * 1.8, y + 3.42, sz + 0.34, 0.28, 0.24, 0.12, HONEY, Layer.GLOW)
	# Golden turn-in chevrons at the Treasure Trail fork entry.
	for i in range(3):
		var cz: float = sz - 6.0 - float(i) * 4.5
		var cx := side * (15.2 + float(i) * 1.8)
		var cy: float = _track.height_at(cx, cz)
		if cy > _track.VOID:
			_box(cx, cy + 0.05, cz, 2.1, 0.06, 0.75, 0xffcf33, Layer.GLOW, 0.0, _slope_at(cz))

func _oil_puddle(puddle: Dictionary) -> void:
	var x: float = puddle.x
	var y: float = puddle.y
	var z: float = puddle.z
	var r: float = float(puddle.get("r", 3.6))
	var slope := _slope_at(z)
	# Overlapping octagonal dark base slick + subtle teal/magenta iridescent sheen strips.
	_box(x, y + 0.02, z, r * 1.45, 0.04, r * 1.45, 0x181428, Layer.GROUND, 0.0, slope)
	_box(x + r * 0.22, y + 0.025, z - r * 0.18, r * 1.15, 0.04, r * 1.1, 0x100c1e, Layer.GROUND, 0.0, slope)
	_box(x - r * 0.24, y + 0.025, z + r * 0.16, r * 1.05, 0.04, r * 0.95, 0x181428, Layer.GROUND, 0.0, slope)
	_box(x - r * 0.20, y + 0.045, z - r * 0.12, r * 0.78, 0.03, r * 0.16, 0x42ffd6, Layer.GLOW, 0.0, slope)
	_box(x + r * 0.18, y + 0.045, z + r * 0.14, r * 0.72, 0.03, r * 0.14, 0xc04aff, Layer.GLOW, 0.0, slope)
	_box(x + r * 0.05, y + 0.045, z - r * 0.34, r * 0.42, 0.03, r * 0.12, 0xc04aff, Layer.GLOW, 0.0, slope)
	for i in range(4):
		var ang := float(i) * TAU * 0.25 + 0.5
		_box(x + cos(ang) * r * 0.92, y + 0.02, z + sin(ang) * r * 0.88, 0.55, 0.04, 0.48, 0x181428, Layer.GROUND, 0.0, slope)

func _chest_pad(chest: Dictionary) -> void:
	var p: Vector3 = chest.pos
	var slope := _slope_at(p.z)
	_shade(p.x, p.y, p.z, 2.8, 2.4, slope)
	_box(p.x, p.y - 0.02, p.z, 2.35, 0.08, 2.15, NAVY, Layer.GROUND, 0.0, slope)
	_box(p.x, p.y + 0.05, p.z, 2.15, 0.04, 1.95, 0xffbf16, Layer.GLOW, 0.0, slope)
	_box(p.x, p.y + 0.075, p.z, 1.82, 0.03, 1.62, 0x2a1c36 if _kind == "end" else (0x3a181f if _kind == "nether" else STONE[1]), Layer.GROUND, 0.0, slope)

func _adventure_finish(z: float) -> void:
	_trophy(z - 24.0)
	for side in SIDES:
		_box(side * 18.0, 0.0, z - 22.0, 4.4, 12.0, 4.4, 0x1f1430, Layer.FAR)
		_end_crystal(side * 18.0, 12.0, z - 22.0, 2.8)
