extends RefCounted

## Low-level MultiMesh batching and scene-query facade passed into PropKit
## and WorldStyle renderers. Keeps all node lifetimes inside the active zone.

## Styles describe how each layer draws in layer_specs(). The arcade style uses
## the first eight. The Dungeons style adds sprigs, liquids and additive light.
enum Layer { SOLID, GROUND, GLOW, FAR, CONTACT, LEAVES, PAVE, PENNANT, SPRIG, LIQUID, POOL, BEAM, MOTE }

## Material ids read by voxel.gdshader. The first sixteen match voxel_atlas.gd tiles.
enum Mat {
	PLAIN, GRASS, DIRT, ROCK, BRICK, COBBLE, WOOD, LEAF,
	SHINGLE, NETHERRACK, COLUMN, ENDSTONE, PURPUR, OBSIDIAN, LOG, STRAW,
	SNOW, METAL, CLOTH, SAND, NYLIUM,
}

enum Mote { EMBER, SMOKE, FIREFLY, PETAL, SPARKLE, SPRAY }
enum Shine { STEADY, FLAME, PULSE }

const MAX_ZONE_LIGHTS := 6
const NAVY := 0x27365e
const UP := Vector3.UP

var track: RefCounted
var origin: float = 0.0
var kind: String = "castle"
var mode: String = "flag"
var mode_spec: Dictionary = {}
var zone_index: int = 0
## True in village districts that this layout visits after dark.
var night := false
var zone: Node3D
var root: Node3D
var rng := RandomNumberGenerator.new()

## One block can contribute to several materials and cells. Remember only
## its contiguous slice of each batch, keeping an entire forest instanced.
class Part:
	var id: int
	var first: int
	var count := 0
	var mesh: MultiMesh

	func _init(block_id: int, start: int) -> void:
		id = block_id
		first = start

	func hide(block: Dictionary) -> void:
		# Keep the tiny hidden voxels below their own cell, so removing one
		# never stretches its culling box back to the world origin.
		var buried := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(block.x, block.y - 2.0, block.z))
		for i in range(first, first + count):
			mesh.set_instance_transform(i, buried)

class Batch:
	var root: Node3D
	var transforms: Array[Transform3D] = []
	var colors := PackedColorArray()
	var custom := PackedColorArray()
	var parts: Array[Part] = []

	func _init(parent: Node3D) -> void:
		root = parent

var _batches: Dictionary[Vector3i, Batch] = {}
var _colors: Dictionary[int, Color] = {}
var _layers: Array = []
var _materials: Dictionary = {}
var _spin: Array[Node3D] = []
var _hover: Array[Node3D] = []
var _water: Array[Node3D] = []
var _ceilings: Array[Dictionary] = []
var _block_id := -1
var _parts: Dictionary[int, Array] = {}
var _smashed_ids: Dictionary[int, bool] = {}
var _zone_lights: int = 0
var _group_stack: Array[Node3D] = []
var _frame := Transform3D.IDENTITY
var _framed := false
var _frame_stack: Array[Transform3D] = []

func configure(layers: Array, spin: Array[Node3D], hover: Array[Node3D], water: Array[Node3D],
		ceilings: Array[Dictionary]) -> void:
	_layers = layers
	_colors.clear()
	_spin = spin
	_hover = hover
	_water = water
	_ceilings = ceilings

func begin_zone(p_track: RefCounted, p_zone: Node3D, p_origin: float, p_kind: String,
		p_mode_spec: Dictionary, p_zone_index: int, p_materials: Dictionary = {}) -> void:
	track = p_track
	zone = p_zone
	root = p_zone
	origin = p_origin
	kind = p_kind
	mode = str(p_track.mode)
	mode_spec = p_mode_spec
	zone_index = p_zone_index
	night = bool(p_track.is_night(p_zone_index))
	_materials = p_materials
	_zone_lights = 0
	_group_stack.clear()
	_frame_stack.clear()
	_frame = Transform3D.IDENTITY
	_framed = false
	rng.seed = int(p_track.variant) * 397 + int(p_origin) * 421 + 4902

## Kits between enter() and leave() work in local metres: x/z centred on the spot
## and y = 0 on its ground. Yaw turns a whole building, `lean` settles old towers.
func enter(x: float, y: float, z: float, yaw: float = 0.0, lean: Vector2 = Vector2.ZERO, scale: float = 1.0) -> void:
	_frame_stack.append(_frame)
	var turn := Basis(UP, yaw) * Basis(Vector3.RIGHT, lean.x) * Basis(Vector3.BACK, lean.y)
	_frame = _frame * Transform3D(turn.scaled(Vector3.ONE * scale), Vector3(x, y, z))
	_framed = true

func leave() -> void:
	_frame = _frame_stack.pop_back()
	_framed = not _frame_stack.is_empty()

func color(rgb: int) -> Color:
	return Color.hex((rgb << 8) | 255)

func box(x: float, y: float, z: float, w: float, h: float, d: float, rgb: int,
		layer: int = Layer.SOLID, roll: float = 0.0, slope: float = 0.0) -> void:
	var base := Basis.from_scale(Vector3(w, h, d))
	base.z.y = d * slope
	if roll != 0.0:
		base = base.rotated(Vector3.BACK, roll)
	_push_instance(z, layer, Transform3D(base, Vector3(x, y + h * 0.5, z)), rgb, _trait_of(layer, rgb))

## Textured voxel with an explicit material. `wear` (0..0.95) is how much moss, ash
## or dirt the accent colour adds. Leave accent at -1 for the biome default.
func vox(mat: int, x: float, y: float, z: float, w: float, h: float, d: float, rgb: int,
		yaw: float = 0.0, wear: float = -1.0, accent: int = -1, layer: int = Layer.SOLID, slope: float = 0.0) -> void:
	var base := Basis.from_scale(Vector3(w, h, d))
	base.z.y = d * slope
	if yaw != 0.0:
		base = base.rotated(UP, yaw)
	_push_instance(z, layer, Transform3D(base, Vector3(x, y + h * 0.5, z)), rgb, surface_trait(mat, wear, accent))

## Free orientation: `at` is the centre and `turn` carries yaw, pitch and roll.
func vox_turned(mat: int, at: Vector3, size: Vector3, rgb: int, turn: Basis,
		wear: float = -1.0, accent: int = -1, layer: int = Layer.SOLID) -> void:
	_push_instance(at.z, layer, Transform3D(turn * Basis.from_scale(size), at), rgb, surface_trait(mat, wear, accent))

func surface_trait(mat: int, wear: float = -1.0, accent: int = -1) -> Color:
	var defaults: Array = _materials.get(mat, [0.0, 0x808080])
	var amount: float = clampf(wear if wear >= 0.0 else float(defaults[0]), 0.0, 0.95)
	var tint := color(accent if accent >= 0 else int(defaults[1]))
	return Color(float(mat) + amount, tint.r, tint.g, tint.b)

func glow(x: float, y: float, z: float, w: float, h: float, d: float, rgb: int,
		energy: float = 1.6, shine: int = Shine.STEADY, yaw: float = 0.0) -> void:
	var base := Basis.from_scale(Vector3(w, h, d))
	if yaw != 0.0:
		base = base.rotated(UP, yaw)
	_push_instance(z, Layer.GLOW, Transform3D(base, Vector3(x, y + h * 0.5, z)), rgb, Color(float(shine), energy, 0.0, 0.0))

## Grass blade, fern frond, vine or petal. `lean` tilts it around Z.
func sprig(x: float, y: float, z: float, w: float, h: float, d: float, rgb: int,
		lean: float = 0.0, yaw: float = 0.0) -> void:
	var base := Basis.from_scale(Vector3(w, h, d))
	if lean != 0.0:
		base = base.rotated(Vector3.BACK, lean)
	if yaw != 0.0:
		base = base.rotated(UP, yaw)
	_push_instance(z, Layer.SPRIG, Transform3D(base, Vector3(x, y, z) + base.y * 0.5), rgb, Color())

func liquid(x: float, y: float, z: float, w: float, h: float, d: float, rgb: int, lava: bool,
		flow: Vector2 = Vector2.ZERO, foam: float = 1.0, slope: float = 0.0) -> void:
	var base := Basis.from_scale(Vector3(w, h, d))
	base.z.y = d * slope
	_push_instance(z, Layer.LIQUID, Transform3D(base, Vector3(x, y + h * 0.5, z)), rgb,
		Color(1.0 if lava else 0.0, flow.x, flow.y, foam))

func light_pool(x: float, y: float, z: float, radius: float, rgb: int, strength: float = 0.5) -> void:
	# Pale or sunlit ground is already near white, so firelight adds less there.
	if night:
		radius *= 1.2
		strength *= 1.5
	else:
		strength *= {"end": 0.45, "snow": 0.5, "village": 0.75, "castle": 0.75, "canyon": 0.7}.get(kind, 0.85)
	var tint := color(rgb)
	var dim := Color(tint.r * strength, tint.g * strength, tint.b * strength).to_rgba32() >> 8
	_push_instance(z, Layer.POOL, Transform3D(Basis.from_scale(Vector3(radius * 2.0, 1.0, radius * 2.0)),
		Vector3(x, y + 0.12, z)), dim, Color())

func beam(x: float, y: float, z: float, w: float, h: float, rgb: int) -> void:
	_push_instance(z, Layer.BEAM, Transform3D(Basis.from_scale(Vector3(w, h, w)), Vector3(x, y + h * 0.5, z)), rgb, Color())

func motes(which: int, at: Vector3, spread: Vector3, count: int, size: float, rgbs: Array,
		reach: float, drift: float) -> void:
	for i in count:
		var p := at + Vector3(rng.randf_range(-spread.x, spread.x), rng.randf_range(-spread.y, spread.y), rng.randf_range(-spread.z, spread.z))
		var s := size * rng.randf_range(0.7, 1.3)
		_push_instance(p.z, Layer.MOTE, Transform3D(Basis.from_scale(Vector3(s, s, s)), p), pick(rgbs),
			Color(float(which), rng.randf(), reach * rng.randf_range(0.75, 1.2), drift))

func _trait_of(layer: int, rgb: int) -> Color:
	if _materials.is_empty():
		return Color()
	match layer:
		Layer.GLOW:
			return Color(float(Shine.STEADY), 1.35, 0.0, 0.0)
		Layer.LEAVES:
			return surface_trait(Mat.LEAF)
		Layer.GROUND:
			return surface_trait(int(_materials.get("ground", Mat.PLAIN)))
		Layer.PAVE:
			return surface_trait(int(_materials.get("path", Mat.COBBLE)))
	return surface_trait(int(_materials.get("by_rgb", {}).get(rgb, Mat.PLAIN)))

func _push_instance(z: float, layer: int, tr: Transform3D, rgb: int, custom: Color) -> void:
	if _framed:
		tr = _frame * tr
		z = tr.origin.z
	var segment := 0
	if root == zone:
		if mode == "adventure":
			# Leaves share the solid material and shadows, so they share its batches.
			# Finer cells suit the wide valley's dense forest and buildings.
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
		# The Compatibility renderer lights in sRGB space, so voxel pigments stay as authored.
		# The arcade style was balanced around darkened pigments and keeps them.
		_colors[rgb] = color(rgb) if bool(_layers[layer].custom) else color(rgb).srgb_to_linear()
	var batch := _batches[key]
	if _block_id >= 0:
		if batch.parts.is_empty() or batch.parts[-1].id != _block_id:
			batch.parts.append(Part.new(_block_id, batch.transforms.size()))
		batch.parts[-1].count += 1
	batch.transforms.append(tr)
	batch.colors.append(_colors[rgb])
	batch.custom.append(custom)

func shade(x: float, y: float, z: float, w: float, d: float, slope: float = 0.0) -> void:
	box(x, y - 0.43, z, w, 1.0, d, NAVY, Layer.CONTACT, 0.0, slope)

func add_light(pos: Vector3, rgb: int, energy: float, radius: float) -> void:
	if _zone_lights >= MAX_ZONE_LIGHTS or zone == null:
		return
	_zone_lights += 1
	var light := OmniLight3D.new()
	light.position = _frame * pos
	light.light_color = color(rgb)
	light.light_energy = energy * (1.3 if night else 1.0)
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

func begin_breakable(bid: int) -> void:
	_block_id = bid

func end_breakable() -> void:
	_block_id = -1

func remove_block(bid: int) -> void:
	_smashed_ids[bid] = true
	if _parts.has(bid):
		for part: Part in _parts[bid]:
			part.hide(track.blocks[bid])
		_parts.erase(bid)

func release_blocks(blocks: Array) -> void:
	for block in blocks:
		_parts.erase(block.id)

func add_ceiling(min_x: float, max_x: float, min_z: float, max_z: float, y: float, relative: bool = false) -> void:
	_ceilings.append({"origin": origin, "min_x": min_x, "max_x": max_x, "min_z": min_z, "max_z": max_z, "y": y, "relative": relative})

func queue_uploads(work: Array[Callable]) -> void:
	# World pops jobs from the back, so preserve the original draw order.
	var keys := _batches.keys()
	keys.reverse()
	for key in keys:
		work.append(_upload.bind(key.y, _batches[key]))
	_batches.clear()

## One hidden instance of every layer for warm_up.gd, including those first
## used in a distant district.
func add_samples(parent: Node3D) -> void:
	for layer in _layers.size():
		var sample := Batch.new(parent)
		sample.transforms.append(Transform3D.IDENTITY)
		sample.colors.append(Color.WHITE)
		sample.custom.append(Color())
		_upload(layer, sample)

func _upload(layer: int, b: Batch) -> void:
	if not is_instance_valid(b.root) or b.root.is_queued_for_deletion():
		return
	var spec: Dictionary = _layers[layer]
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.use_custom_data = bool(spec.custom)
	mesh.mesh = spec.mesh
	mesh.instance_count = b.transforms.size()
	for i in mesh.instance_count:
		mesh.set_instance_transform(i, b.transforms[i])
		mesh.set_instance_color(i, b.colors[i])
	if mesh.use_custom_data:
		for i in mesh.instance_count:
			mesh.set_instance_custom_data(i, b.custom[i])
	# Consume the same random draws on every visit. Apply removals here so
	# even a strike between building and uploading a district takes effect.
	for part in b.parts:
		part.mesh = mesh
		if _smashed_ids.has(part.id):
			part.hide(track.blocks[part.id])
		else:
			if not _parts.has(part.id):
				_parts[part.id] = []
			_parts[part.id].append(part)
	var node := MultiMeshInstance3D.new()
	node.multimesh = mesh
	if not bool(spec.shadow):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = float(spec.reach)
	node.extra_cull_margin = float(spec.get("margin", 0.0))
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
