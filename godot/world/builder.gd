extends RefCounted

## Low-level MultiMesh batching and scene-query facade passed into PropKit
## and WorldStyle renderers. Keeps all node lifetimes inside the active zone.

enum Layer { SOLID, GROUND, GLOW, FAR, CONTACT, LEAVES, PAVE, PENNANT }

const MAX_ZONE_LIGHTS := 6
const NAVY := 0x27365e

var track: RefCounted
var origin: float = 0.0
var kind: String = "castle"
var mode: String = "flag"
var mode_spec: Dictionary = {}
var zone_index: int = 0
var zone: Node3D
var root: Node3D
var rng := RandomNumberGenerator.new()

class Batch:
	var root: Node3D
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []

	func _init(parent: Node3D) -> void:
		root = parent

var _batches: Dictionary[Vector3i, Batch] = {}
var _colors: Dictionary[int, Color] = {}
var _meshes: Array = []
var _spin: Array[Node3D] = []
var _hover: Array[Node3D] = []
var _water: Array[Node3D] = []
var _ceilings: Array[Dictionary] = []
var _breakable_nodes: Dictionary = {}
var _smashed_ids: Dictionary = {}
var _zone_lights: int = 0
var _group_stack: Array[Node3D] = []

func configure(meshes: Array, spin: Array[Node3D], hover: Array[Node3D], water: Array[Node3D],
		ceilings: Array[Dictionary], breakable_nodes: Dictionary, smashed_ids: Dictionary) -> void:
	_meshes = meshes
	_spin = spin
	_hover = hover
	_water = water
	_ceilings = ceilings
	_breakable_nodes = breakable_nodes
	_smashed_ids = smashed_ids

func begin_zone(p_track: RefCounted, p_zone: Node3D, p_origin: float, p_kind: String,
		p_mode_spec: Dictionary, p_zone_index: int) -> void:
	track = p_track
	zone = p_zone
	root = p_zone
	origin = p_origin
	kind = p_kind
	mode = str(p_track.mode)
	mode_spec = p_mode_spec
	zone_index = p_zone_index
	_zone_lights = 0
	_group_stack.clear()
	rng.seed = int(p_track.variant) * 397 + int(p_origin) * 421 + 4902

func color(rgb: int) -> Color:
	return Color.hex((rgb << 8) | 255)

func box(x: float, y: float, z: float, w: float, h: float, d: float, rgb: int,
		layer: int = Layer.SOLID, roll: float = 0.0, slope: float = 0.0) -> void:
	var base := Basis.from_scale(Vector3(w, h, d))
	base.z.y = d * slope
	if roll != 0.0:
		base = base.rotated(Vector3.BACK, roll)
	var tr := Transform3D(base, Vector3(x, y + h * 0.5, z))
	_push_instance(z, layer, tr, rgb)

func box_yaw(x: float, y: float, z: float, w: float, h: float, d: float, rgb: int,
		yaw: float, layer: int = Layer.SOLID) -> void:
	var base := Basis.from_scale(Vector3(w, h, d))
	if yaw != 0.0:
		base = base.rotated(Vector3.UP, yaw)
	var tr := Transform3D(base, Vector3(x, y + h * 0.5, z))
	_push_instance(z, layer, tr, rgb)

func _push_instance(z: float, layer: int, tr: Transform3D, rgb: int) -> void:
	var segment := 0
	if root == zone:
		if mode == "adventure":
			# The canopy material and shadow settings are identical for both.
			# Share them and use finer cells for dense forest and buildings.
			if layer == Layer.LEAVES:
				layer = Layer.SOLID
			var width := 46.0 if layer == Layer.SOLID else 64.0
			segment = floori(z / width + 0.5) * 16 + floori(tr.origin.x / width + 0.5)
		else:
			segment = floori((z + 32.0) / 64.0)
	var key := Vector3i(segment, layer, root.get_instance_id())
	if not _batches.has(key):
		_batches[key] = Batch.new(root)
	if not _colors.has(rgb):
		_colors[rgb] = color(rgb).srgb_to_linear()
	var batch := _batches[key]
	batch.transforms.append(tr)
	batch.colors.append(_colors[rgb])

func shade(x: float, y: float, z: float, w: float, d: float, slope: float = 0.0) -> void:
	box(x, y - 0.43, z, w, 1.0, d, NAVY, Layer.CONTACT, 0.0, slope)

func add_light(pos: Vector3, rgb: int, energy: float, radius: float) -> void:
	if _zone_lights >= MAX_ZONE_LIGHTS or zone == null:
		return
	_zone_lights += 1
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color(rgb)
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 0.72
	light.distance_fade_enabled = true
	light.distance_fade_begin = 54.0
	light.distance_fade_length = 28.0
	zone.add_child(light)

func begin_group(x: float, y: float, z: float, anim_kind: String) -> void:
	_group_stack.append(root)
	var node := Node3D.new()
	node.position = Vector3(x, y, z)
	node.set_meta("base_y", y)
	zone.add_child(node)
	match anim_kind:
		"spin":
			_spin.append(node)
		"hover":
			_hover.append(node)
		"water":
			_water.append(node)
	root = node

func end_group() -> void:
	if _group_stack.is_empty():
		root = zone
	else:
		root = _group_stack.pop_back()

func begin_breakable(bid: int) -> bool:
	if _smashed_ids.has(bid):
		return false
	_group_stack.append(root)
	var holder := Node3D.new()
	holder.name = "Obs_%d" % bid
	zone.add_child(holder)
	_breakable_nodes[bid] = holder
	root = holder
	return true

func end_breakable() -> void:
	end_group()

func add_ceiling(min_x: float, max_x: float, min_z: float, max_z: float, y: float, relative: bool = false) -> void:
	_ceilings.append({"origin": origin, "min_x": min_x, "max_x": max_x, "min_z": min_z, "max_z": max_z, "y": y, "relative": relative})

func queue_uploads(work: Array[Callable]) -> void:
	# World pops jobs from the back, so preserve the original draw order.
	var keys := _batches.keys()
	keys.reverse()
	for key in keys:
		work.append(_upload.bind(key.y, _batches[key]))
	_batches.clear()

func _upload(layer: int, b: Batch) -> void:
	# A wall can be broken between generating its geometry and uploading it.
	if not is_instance_valid(b.root) or b.root.is_queued_for_deletion():
		return
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = _meshes[layer]
	mesh.instance_count = b.transforms.size()
	for i in mesh.instance_count:
		mesh.set_instance_transform(i, b.transforms[i])
		mesh.set_instance_color(i, b.colors[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mesh
	if layer not in [Layer.SOLID, Layer.LEAVES]:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 340.0 if layer == Layer.FAR else 224.0
	b.root.add_child(node)

func clear_batches() -> void:
	_batches.clear()

func pick(palette: Array) -> int:
	return int(palette[rng.randi_range(0, palette.size() - 1)])

func randf() -> float:
	return rng.randf()

func randf_range(a: float, b: float) -> float:
	return rng.randf_range(a, b)

func randi_range(a: int, b: int) -> int:
	return rng.randi_range(a, b)

func height_at(x: float, z: float) -> float:
	return float(track.height_at(x, z))

func is_void(x: float, z: float) -> bool:
	return height_at(x, z) <= float(track.VOID)

func slope_at(z: float) -> float:
	return (height_at(0.0, z + 0.2) - height_at(0.0, z - 0.2)) * 2.5

func sky_block_clear(x: float, z: float, margin: float = 6.5) -> bool:
	if mode != "run":
		return true
	for sb in track.sky_blocks_near(z):
		if absf(x - float(sb.x)) <= float(sb.w) * 0.5 + margin and absf(z - float(sb.z)) <= float(sb.d) * 0.5 + margin:
			return false
	return true
