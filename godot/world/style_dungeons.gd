extends "res://world/style_base.gd"

## Unified Minecraft Dungeons-inspired world renderer ("dungeons").
## Used by BOTH Adventure Mode (isometric camera) AND Zombie Run (chase camera).

const Pal = preload("res://world/biome_palette.gd")
const Props = preload("res://world/props.gd")
const Atlas = preload("res://world/voxel_atlas.gd")
const Terrain = preload("res://world/terrain_kit.gd")
const Flora = preload("res://world/flora_kit.gd")
const Build = preload("res://world/build_kit.gd")
const Realm = preload("res://world/realm_kit.gd")
const Country = preload("res://world/countryside.gd")
const Track = preload("res://track.gd")
const SIDES: Array[float] = [-1.0, 1.0]
const CAMPS := [0, 3, 6]
const EDGE_STEP := 4.0

var _canopy: ShaderMaterial

func style_id() -> String:
	return "dungeons"

func materials(kind: String) -> Dictionary:
	return Pal.materials(kind)

func mood(kind: String, night: bool = false) -> Dictionary:
	var light := Pal.mood("night" if night else kind)
	if _lights_in_linear():
		# The energies are balanced for Compatibility. This curve was fitted to
		# pictures from both renderers, so shade and sunlight look the same.
		var shade: float = 1.6 * pow(light.ambient_energy, 1.5)
		light.sun_energy = 2.25 * pow(light.ambient_energy + light.sun_energy, 2.2) - shade
		light.ambient_energy = shade
	return light

## Windows prefers the Mobile renderer; macOS and Linux use Compatibility.
static func _lights_in_linear() -> bool:
	return RenderingServer.get_current_rendering_method() != "gl_compatibility"

func dress_lighting(env: Environment, sun: DirectionalLight3D) -> void:
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.ssao_enabled = RenderingServer.get_current_rendering_method() != "mobile"
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.fog_aerial_perspective = 0.15
	env.sky.sky_material.set_shader_parameter("to_linear", _lights_in_linear())
	sun.directional_shadow_max_distance = 110.0
	sun.shadow_blur = 1.2
	sun.look_at_from_position(Vector3(31.0, 47.0, 17.0), Vector3.ZERO)

## Rounded voxel used by every textured layer: the 24 vertices of a cube plus
## twelve edge strips and eight corners. voxel.gdshader opens the bevel in metres.
## `sunk` leaves out the underside for paving that always lies in the ground.
static func _bevel_box(sunk: bool = false) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var slot := {}
	var signs := [-1, 1]
	for axis in 3:
		for side: int in signs:
			var normal := Vector3.ZERO
			normal[axis] = side
			for corner in 8:
				var at := Vector3(signs[corner & 1], signs[(corner >> 1) & 1], signs[(corner >> 2) & 1])
				if int(at[axis]) == side:
					slot[[at, axis]] = points.size()
					points.append(at * 0.5)
					normals.append(normal)
	var add_face := func(ring: Array, outward: Vector3) -> void:
		if sunk and outward.y < -0.1:
			return
		var a: Vector3 = points[ring[0]] + normals[ring[0]] * 0.01
		var b: Vector3 = points[ring[1]] + normals[ring[1]] * 0.01
		var c: Vector3 = points[ring[2]] + normals[ring[2]] * 0.01
		var flip := (b - a).cross(c - a).dot(outward) > 0.0
		for i in range(1, ring.size() - 1):
			indices.append_array([ring[0], ring[i + 1], ring[i]] if flip else [ring[0], ring[i], ring[i + 1]])
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side: int in signs:
			var ring: Array = []
			for pair in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var at := Vector3.ZERO
				at[axis] = side
				at[u] = pair[0]
				at[v] = pair[1]
				ring.append(slot[[at, axis]])
			var outward := Vector3.ZERO
			outward[axis] = side
			add_face.call(ring, outward)
		for su: int in signs:
			for sv: int in signs:
				var lo := Vector3.ZERO
				lo[u] = su
				lo[v] = sv
				var hi := lo
				lo[axis] = -1
				hi[axis] = 1
				add_face.call([slot[[lo, u]], slot[[hi, u]], slot[[hi, v]], slot[[lo, v]]], (lo + hi).normalized())
	for corner in 8:
		var at := Vector3(signs[corner & 1], signs[(corner >> 1) & 1], signs[(corner >> 2) & 1])
		add_face.call([slot[[at, 0]], slot[[at, 1]], slot[[at, 2]]], at.normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func layer_specs() -> Array:
	var voxel := ShaderMaterial.new()
	voxel.shader = preload("res://world/voxel.gdshader")
	voxel.set_shader_parameter("atlas", Atlas.texture())
	var slab: ShaderMaterial = voxel.duplicate()
	slab.set_shader_parameter("bevel_scale", 0.0)
	# Walls, roofs and foliage open around the runner. Paving never needs to.
	_canopy = voxel.duplicate()
	_canopy.set_shader_parameter("cutaway", true)
	var liquid := ShaderMaterial.new()
	liquid.shader = preload("res://world/liquid.gdshader")
	liquid.set_shader_parameter("atlas", Atlas.texture())
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://world/contact.gdshader")
	contact.set_shader_parameter("tint", Vector3(0.03, 0.03, 0.09))
	contact.set_shader_parameter("strength", 0.75 if _lights_in_linear() else 0.50)
	var shaded := {}
	for entry in [[Bld.Layer.GLOW, preload("res://world/glow.gdshader")], [Bld.Layer.PENNANT, preload("res://world/pennant.gdshader")],
			[Bld.Layer.SPRIG, preload("res://world/sprig.gdshader")], [Bld.Layer.POOL, preload("res://world/pool.gdshader")],
			[Bld.Layer.BEAM, preload("res://world/beam.gdshader")], [Bld.Layer.MOTE, preload("res://world/motes.gdshader")]]:
		var mat := ShaderMaterial.new()
		mat.shader = entry[1]
		if entry[0] == Bld.Layer.PENNANT:
			mat.set_shader_parameter("authored_srgb", true)
		shaded[entry[0]] = mat
	var rounded := _bevel_box()
	var specs: Array = []
	for layer in Bld.Layer.size():
		var mesh: Mesh = BoxMesh.new()
		var spec := {"custom": true, "shadow": false, "reach": 200.0}
		match layer:
			Bld.Layer.SOLID, Bld.Layer.LEAVES:
				mesh = rounded.duplicate()
				mesh.surface_set_material(0, _canopy)
				spec.shadow = true
			Bld.Layer.PAVE:
				mesh = _bevel_box(true)
				mesh.surface_set_material(0, voxel)
				spec.reach = 130.0
			Bld.Layer.GROUND:
				mesh.material = slab
			Bld.Layer.FAR:
				mesh.material = slab
				spec.reach = 340.0
			Bld.Layer.LIQUID:
				mesh.material = liquid
				spec.reach = 300.0
			Bld.Layer.CONTACT, Bld.Layer.POOL:
				var plane := PlaneMesh.new()
				plane.size = Vector2.ONE
				plane.material = contact if layer == Bld.Layer.CONTACT else shaded[layer]
				mesh = plane
				spec.reach = 110.0
			Bld.Layer.PENNANT:
				mesh.subdivide_width = 15
				mesh.material = shaded[layer]
			_:
				mesh.material = shaded[layer]
				if layer == Bld.Layer.SPRIG:
					spec.reach = 95.0
				elif layer == Bld.Layer.MOTE:
					spec.reach = 140.0
					spec["margin"] = 9.0
		spec["mesh"] = mesh
		specs.append(spec)
	return specs

func canopy() -> ShaderMaterial:
	return _canopy

func _in_camp(b: Bld) -> bool:
	return b.mode == "adventure" and b.zone_index in CAMPS

# --- Ground, roads and edges ---

func render_surface(b: Bld, s: Dictionary) -> void:
	var x: float = float(s.x)
	var z: float = float(s.z)
	var w: float = float(s.w)
	var d: float = float(s.d)
	var pal := Pal.scene(b.kind)
	Terrain.slab(b, s, pal)
	var z_hi := z + d * 0.5
	var z_lo := z - d * 0.5
	match str(s.kind):
		"plaza":
			_camp_road(b, z_hi, z_lo, pal)
		"dungeon":
			_dungeon_road(b, z_hi, z_lo, pal)
		"country":
			pass  # Lanes and clearings follow in queue_features().
		_:
			if absf(x) < 1.0:
				Terrain.road(b, z_hi, z_lo, 12.2, pal, 2.05, 1.6, 0.0, 0.94)
			else:
				Terrain.road(b, z_hi, z_lo, 3.2, pal, 1.5, 1.4, x, 0.5)
	_edges(b, x, z, w, d, pal)

func _camp_road(b: Bld, z_hi: float, z_lo: float, pal: Dictionary) -> void:
	# The road gives way to the round plaza in the middle of the square.
	var ring_hi := b.origin + 3.5 + 8.4
	var ring_lo := b.origin + 3.5 - 8.4
	if z_hi > ring_hi:
		Terrain.road(b, z_hi, maxf(z_lo, ring_hi), 3.1, pal)
	if z_lo < ring_lo:
		Terrain.road(b, minf(z_hi, ring_lo), z_lo, 3.1, pal)

## Nether and End roads widen into a round fighting court at the district's centre.
func _dungeon_road(b: Bld, z_hi: float, z_lo: float, pal: Dictionary) -> void:
	if b.kind not in ["nether", "end"] or z_lo > b.origin + 9.0 or z_hi < b.origin - 9.0:
		Terrain.road(b, z_hi, z_lo, 4.7, pal)
		return
	Terrain.road(b, z_hi, b.origin + 8.8, 4.7, pal)
	Terrain.road(b, b.origin - 8.8, z_lo, 4.7, pal)

## Low borders where walkable ground meets open air. They stay under 1.5 m, so the
## chase camera and the jump gaps are never covered.
func _edges(b: Bld, x: float, z: float, w: float, d: float, pal: Dictionary) -> void:
	var count := maxi(1, roundi(d / EDGE_STEP))
	var step := d / float(count)
	for side in SIDES:
		var rim := x + side * (w * 0.5 - 0.55)
		for i in count:
			var cz := z + d * 0.5 - (float(i) + 0.5) * step
			if not b.is_void(rim + side * 1.6, cz) or b.is_void(rim, cz) or not b.sky_block_clear(rim + side * 3.0, cz, 4.5):
				continue
			_edge_piece(b, rim, b.height_at(rim, cz), cz, step, side, floori(-cz / EDGE_STEP), pal)
	# The start and finish of the valley get the same border.
	if b.mode != "adventure" or absf(x) < 1.0:
		return
	for face in SIDES:
		var cz := z + face * (d * 0.5 - 0.5)
		if not b.is_void(x, cz + face * 1.4):
			continue
		for i in int(w / 3.0):
			var cx := x - w * 0.5 + 1.5 + float(i) * 3.0
			b.enter(cx, b.height_at(cx, cz), cz, PI * 0.5)
			_edge_piece(b, 0.0, 0.0, 0.0, 3.0, 1.0, i, pal, false)
			b.leave()

func _edge_piece(b: Bld, x: float, y: float, z: float, length: float, side: float, i: int, pal: Dictionary, along_z: bool = true) -> void:
	var slope := b.slope_at(z) if along_z else 0.0
	match b.kind:
		"nether":
			var post := i % 3 == 0
			Realm.parapet(b, x, z, y, length, slope, Realm.BLACKSTONE, Bld.Mat.BRICK, post)
			if i % 6 == 0 and along_z:
				Build.brazier(b, x, y + 1.3, z, 0.80)
		"end":
			if i % 7 == 5:
				b.vox(Bld.Mat.PURPUR, x, y - 0.3, z, 0.9, 0.75, length * 0.4, Realm.PURPUR[1], 0.2)
				return
			Realm.parapet(b, x, z, y, length, slope, Realm.PURPUR, Bld.Mat.PURPUR, i % 3 == 0)
			if i % 3 == 0:
				b.glow(x, y + 1.46, z, 0.24, 1.9, 0.24, 0xfff2df, 1.9)
				b.light_pool(x, y, z, 3.0, 0xe9b8ff, 0.18)
		_:
			var tidy: bool = b.kind in ["village", "castle"]
			match posmod(i, 6):
				0, 1:
					if tidy:
						Build.fence(b, x, z - length * 0.5, x, z + length * 0.5, y)
					else:
						Build.stone_wall(b, x, z - length * 0.5, x, z + length * 0.42, y, b.randf_range(0.5, 1.0), pal.ruin_stones)
				2:
					Build.stone_wall(b, x, z - length * 0.46, x, z + length * 0.5, y, b.randf_range(0.55, 0.95), pal.ruin_stones)
				3:
					b.vox(Bld.Mat.ROCK, x, y - 0.3, z, 1.5, b.randf_range(0.8, 1.35), 1.4, b.pick(pal.ruin_stones), b.randf_range(-0.4, 0.4), 0.6)
					b.vox(Bld.Mat.ROCK, x - side * 0.3, y - 0.3, z + 1.3, 1.0, b.randf_range(0.5, 0.9), 1.0, b.pick(pal.ruin_stones), b.randf_range(-0.4, 0.4), 0.6)
				_:
					if Pal.materials(b.kind).ground == Bld.Mat.GRASS:
						Flora.bush(b, x - side * 0.2, y, z, b.randf_range(0.75, 1.05), Flora.ramp_of(b.kind, ""), 0xe8413c if i % 2 == 0 else -1)
					else:
						Terrain.ground_plant(b, x, y, z, pal)

func render_ground_details(b: Bld, s: Dictionary, count: int) -> void:
	var x: float = float(s.x)
	var z: float = float(s.z)
	var w: float = float(s.w)
	var d: float = float(s.d)
	var pal := Pal.scene(b.kind)
	var run_road := b.mode == "run" and absf(x) < 1.0
	var lush: bool = Pal.materials(b.kind).ground == Bld.Mat.GRASS
	var tries := count if b.mode == "run" else count * (4 if lush else 2)
	for j in tries:
		var px := x + b.randf_range(-w * 0.5 + 0.8, w * 0.5 - 0.8)
		var pz := z + b.randf_range(-d * 0.5 + 0.8, d * 0.5 - 0.8)
		if run_road and absf(px) < 12.7:
			continue
		if b.mode == "run" and not run_road and absf(px - x) < 3.8:
			continue
		if b.mode == "adventure" and _trodden(b, px, pz):
			continue
		if not _open_ground(b, px, pz):
			continue
		Terrain.ground_plant(b, px, b.height_at(px, pz), pz, pal)

## True on roads, paths, brooks and stalls, where tall plants would look wrong.
func _trodden(b: Bld, x: float, z: float) -> bool:
	if absf(x) < 18.0 and Terrain.near_magma(b, z, 3.0):
		return true
	if absf(float(b.track.brook_offset(x, z))) > 0.01:
		return true
	if Country.on_lane(b, x, z):
		return true
	if absf(x) > 36.0:
		return false
	if absf(x - float(b.track.adventure_road_x(z))) < (4.2 if _in_camp(b) else 5.6):
		return true
	if not _in_camp(b):
		return absf(x - _wing_x(b)) < 3.6
	var at := Vector2(x, z - b.origin)
	if at.distance_to(Vector2(0.0, 3.5)) < 9.6:
		return true
	for path in _camp_paths():
		for i in path.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, path[i], path[i + 1])) < 2.2:
				return true
	for lot in [Rect2(-23.0, -18.5, 11.0, 13.0), Rect2(12.0, -18.5, 11.0, 13.0), Rect2(-20.4, 40.6, 9.6, 10.0), Rect2(10.6, -43.0, 9.6, 10.0)]:
		if lot.has_point(at):
			return true
	return false

## The worn path through both cracked walls of the Treasure Wing.
func _wing_x(b: Bld) -> float:
	return float(b.track.adventure_trail_side(b.zone_index)) * Track.WING_X

func _open_ground(b: Bld, x: float, z: float) -> bool:
	for block in b.track.blocks_at(x, z):
		if absf(x - float(block.x)) < float(block.w) * 0.5 + 0.5 and absf(z - float(block.z)) < float(block.d) * 0.5 + 0.5:
			return false
	for puddle in b.track.puddles_near(z):
		if Vector2(x - float(puddle.x), z - float(puddle.z)).length() < float(puddle.r) + 0.6:
			return false
	for chest in b.track.chests_near(z):
		if Vector2(x - chest.pos.x, z - chest.pos.z).length() < 2.6:
			return false
	for pad in b.track.pads_near(z):
		if Vector2(x - float(pad.x), z - float(pad.z)).length() < 3.2:
			return false
	return true

# --- Solid blocks: every kit fills the footprint the simulation collides with ---

func render_solid(b: Bld, block: Dictionary, drop: float) -> void:
	var x: float = float(block.x)
	var z: float = float(block.z)
	var y: float = float(block.y)
	var w: float = float(block.w)
	var d: float = float(block.d)
	var h: float = float(block.h)
	var bk := str(block.kind)
	var pal := Pal.scene(b.kind)
	var run := b.mode == "run"
	if bk == "wall" and not run and b.kind != "maze":
		Build.broken_wall(b, x, y, z, w, h, d, pal, drop)
		return
	if bk == "cracked_wall":
		Build.cracked_wall(b, x, y, z, w, h, d, pal, drop)
		return
	if bk == "tree":
		var which := Flora.species(b.kind, b.randf())
		if which == "crimson" and x > 0.0:
			which = "warped"
		elif b.kind == "village" and _in_camp(b) and absf(x) < 24.0 and z > b.origin:
			which = "blossom"
		Flora.tree(b, x, y, z, h, which)
		return
	if bk == "windmill":
		# Spinning parts are placed in world metres, so the whole mill is too.
		b.vox(Bld.Mat.BRICK, x, y - drop, z, w, 1.12 + drop, d, pal.ruin_stones[1], 0.0, 0.6)
		b.vox(Bld.Mat.BRICK, x, y + 1.12, z, w, 0.45, d, pal.ruin_stones[0])
		Props.windmill(b, x, y + 1.57, z, 0.82, Bld.Layer.SOLID)
		return
	var yaw := 0.0
	if bk in ["house", "tower"] and (run or absf(x) < 36.0):
		yaw = PI * 0.5 if x < 0.0 else (-PI * 0.5 if run else 0.0)
	b.enter(x, y, z, yaw)
	match bk:
		"tower":
			_tower(b, w, h, pal, drop)
		"house":
			if b.kind == "nether":
				Realm.bastion_tower(b, w - 0.6, h, drop, false)
			elif b.kind == "end":
				Realm.crystal_spire(b, w - 0.8, h, 1.3, drop)
			else:
				Build.cottage(b, w - 0.5, h, d - 0.5, pal, drop)
		"spring":
			Terrain.spring(b, w, h, d, pal)
		"wall":
			_massif(b, block, w, h, d, pal, drop)
		"pillar":
			Build.pillar(b, w, h, pal, drop)
		"ruin":
			Build.ruin(b, w, h, d, pal, drop)
		"rubble":
			Build.rubble(b, w, h, d, pal, drop)
		"crate":
			Build.crate_row(b, w, h, d, b.kind, drop)
		"hedge":
			Flora.hedge(b, w, h, d, b.kind, drop)
		_:
			b.shade(0.0, 0.0, 0.0, w + 1.5, d + 1.5)
			Props.hurdle_barricade(b, 0.0, 0.0, 0.0, w, h, d, pal, b.kind, drop)
	b.leave()
	if bk == "house" and not run and absf(x) > 36.0:
		Country.garden(b, x, z, w, d, pal)

func _tower(b: Bld, w: float, h: float, pal: Dictionary, drop: float) -> void:
	match b.kind:
		"nether":
			Realm.bastion_tower(b, w - 0.7, h, drop)
		"end":
			Realm.crystal_spire(b, w - 0.5, h, 1.5, drop)
		"village":
			Build.watchtower(b, w - 0.6, h * 1.35, pal, Pal.BLUE, drop)
		_:
			Build.ruined_tower(b, w - 0.6, h, pal, drop)
			if b.kind == "castle":
				Build.banner_pole(b, 0.0, h - 0.2, 0.0, 3.2, Pal.BLUE)
				Build.wall_banner(b, 0.0, h * 0.42, w * 0.5 - 0.2, 0x2f5fc4, 1.1)

func _massif(b: Bld, block: Dictionary, w: float, h: float, d: float, pal: Dictionary, drop: float) -> void:
	match b.kind:
		"maze":
			Realm.maze_hedge(b, w, h, d, drop)
		"nether":
			if int(block.get("id", 0)) % 3 == 0:
				Realm.basalt_stack(b, w, h, d, drop)
			else:
				Realm.bastion_keep(b, w, h, d, drop)
		"end":
			Realm.end_monolith(b, w, h, d, drop)
		_:
			Realm.rock_stack(b, w, h, d, pal, drop)
			if b.kind in ["cave", "crystal"]:
				for s in SIDES:
					Terrain.crystal_cluster(b, s * w * 0.5, 0.0, d * 0.42, 1.7)

func render_sky_block(b: Bld, sb: Dictionary) -> void:
	var w: float = float(sb.w)
	var d: float = float(sb.d)
	var pal := Pal.scene(b.kind)
	var mats := Pal.materials(b.kind)
	b.enter(float(sb.x), float(sb.y), float(sb.z))
	b.vox(int(mats.ground), 0.0, -0.95, 0.0, w, 0.95, d, int(pal.cliff_top), 0.0, -1.0, -1, Bld.Layer.GROUND)
	# Bright trims keep the jump readable from the chase camera.
	for s in SIDES:
		b.vox(Bld.Mat.METAL, 0.0, -0.10, s * (d * 0.5 - 0.10), w + 0.14, 0.18, 0.30, Realm.GOLD)
		b.vox(Bld.Mat.METAL, s * (w * 0.5 - 0.10), -0.10, 0.0, 0.30, 0.18, d + 0.14, Realm.GOLD)
	var level := -0.95
	for j in 4:
		var sf := 0.86 - float(j) * 0.20
		var tall := b.randf_range(0.7, 1.0)
		b.vox(int(mats.cliff), b.randf_range(-0.15, 0.15), level - tall, b.randf_range(-0.15, 0.15), w * sf, tall + 0.04, d * sf, b.pick(pal.cliff_deep))
		level -= tall
	b.glow(0.0, level - 0.55, 0.0, 0.55, 0.60, 0.55, int(pal.accent_glow), 1.8, Bld.Shine.PULSE, PI * 0.25)
	b.motes(Bld.Mote.SPARKLE, Vector3(0.0, 0.2, 0.0), Vector3(w * 0.4, 0.0, d * 0.4), 6, 0.11, [int(pal.accent_glow), 0xfff3c4], 1.8, 0.3)
	b.leave()

# --- Zone scenery, split into short steps so streaming never drops a frame ---

func queue_features(b: Bld, chunk: Dictionary, work: Array[Callable]) -> void:
	var pal := Pal.scene(b.kind)
	var run := b.mode == "run"
	work.append(_plan_terrain.bind(b))
	var roofed: bool = run and b.kind == "cave" and not bool(b.mode_spec.get("open_ceilings", false))
	if b.kind != "end":
		for side in SIDES:
			for i in 8:
				if roofed and i in [2, 3, 4, 5]:
					continue
				var hi := b.origin + 100.0 - 25.0 * float(i)
				work.append(Terrain.hills.bind(b, pal, side, hi, hi - 25.0, false))
				if run or side < 0.0:
					work.append(Terrain.hills.bind(b, pal, side, hi, hi - 25.0, true))
			work.append(_ragged_edges.bind(b, pal, side))
	if roofed:
		work.append(_cavern_roof.bind(b, pal))
	if run:
		work.append(_gate.bind(b, pal))
		if b.night:
			work.append(_night_lamps.bind(b))
		if b.origin == -100.0:
			work.append(_run_start.bind(b, pal))
		if b.origin == -3500.0:
			work.append(_run_finish.bind(b, b.origin - 100.0, pal))
	else:
		Country.queue_features(b, pal, work)
		work.append(_wayfinding.bind(b))
		if _in_camp(b):
			work.append(_camp_square.bind(b, pal))
			if b.kind == "village":
				work.append(_village_life.bind(b, pal))
			work.append(_camp_stalls.bind(b, chunk.npcs, pal))
			work.append(_camp_edges.bind(b, pal))
		else:
			work.append(_dungeon_dressing.bind(b, pal))
			if b.kind in ["nether", "end"]:
				work.append(_court.bind(b, pal))
			if b.kind == "nether":
				work.append(_magma_crossings.bind(b, pal))
			work.append(_dungeon_corners.bind(b, pal))
		work.append(_gate.bind(b, pal))
		if b.zone_index == 8:
			work.append(_adventure_finish.bind(b, b.origin - 100.0, pal))
		if b.track.has_brook(b.zone_index):
			work.append(_brook.bind(b, pal))
	if b.kind == "nether":
		work.append(_lava_sea.bind(b, pal))
		for fort in b.track.fortresses:
			if int(fort.zone) == b.zone_index:
				work.append(_fortress.bind(b, fort))
	elif b.kind == "end":
		for half in 2:
			work.append(_end_void.bind(b, pal, half))
	if run and b.kind != "end":
		work.append(_horizon.bind(b, pal))
	work.append(_air.bind(b))

func _fortress(b: Bld, fort: Dictionary) -> void:
	var across: bool = fort.w > fort.d
	b.enter(fort.x, fort.y, fort.z, 0.0 if across else PI * 0.5)
	Realm.floating_fortress(b, maxf(fort.w, fort.d), minf(fort.w, fort.d))
	b.leave()

func _plan_terrain(b: Bld) -> void:
	var falls: Array = []
	if b.mode == "run":
		for side in SIDES:
			falls.append([side, b.origin + b.randf_range(-34.0, 34.0)])
	Terrain.begin(b, falls)

## Inlaid chevrons can be read from either isometric zoom. Teal continues
## towards the next gate, gold turns off the road towards a chest.
func _wayfinding(b: Bld) -> void:
	var start := b.origin + 100.0
	for distance: float in [32.0, 72.0, 120.0, 170.0]:
		var z := start - distance
		Props.road_arrow(b, float(b.track.adventure_road_x(z)), z, Vector2.UP)
	if _in_camp(b):
		return
	var side: float = b.track.adventure_trail_side(b.zone_index)
	for x: float in [6.0, 11.6, 22.0]:
		Props.road_arrow(b, side * x, start - Track.WING_ENTRY, Vector2.RIGHT * side, true)
		Props.road_arrow(b, side * x, start - Track.WING_EXIT, Vector2.LEFT * side)
	for x: float in [13.5, 17.8]:
		Props.road_arrow(b, -side * x, start - 100.0, Vector2.LEFT * side, true)

func _ragged_edges(b: Bld, pal: Dictionary, side: float) -> void:
	Terrain.ragged_edge(b, pal, side, b.origin + 100.0, b.origin - 100.0)

func _brook(b: Bld, pal: Dictionary) -> void:
	Terrain.brook(b, pal)
	var zi := b.zone_index
	var trail: float = float(b.track.adventure_trail_side(zi))
	if not _in_camp(b):
		# The brook runs into a culvert under the Treasure Wing's divider wall.
		var z: float = float(b.track.brook_z(zi, trail * Track.BROOK_CULVERT_X))
		b.enter(trail * 17.5, b.height_at(0.0, z + 6.0), z, -trail * PI * 0.5)
		b.vox(Bld.Mat.PLAIN, 0.0, -0.5, 0.0, 3.0, 1.5, 0.2, 0x14202a, 0.0, 0.0)
		Build.arch(b, 0.0, 0.25, 0.12, 3.0, 1.1, 0.55, 0.6, Bld.Mat.BRICK, pal.ruin_stones)
		b.leave()

## Biome particles that hang over the whole playable strip.
func _air(b: Bld) -> void:
	for i in 5:
		var z := b.origin + 80.0 - 40.0 * float(i)
		var y := b.height_at(0.0, z)
		var wide := 24.0 if b.mode == "adventure" else 34.0
		match b.kind:
			"nether":
				b.motes(Bld.Mote.EMBER, Vector3(0.0, y + 0.5, z), Vector3(wide, 1.5, 20.0), 26, 0.13, [0xffb84a, 0xff7a2a, 0xffd87a], 7.5, 1.6)
			"end":
				b.motes(Bld.Mote.SPARKLE, Vector3(0.0, y + 1.0, z), Vector3(wide, 3.0, 20.0), 30, 0.12, [0xe07cff, 0xf6c8ff, 0xa86aff], 4.5, 1.4)
			"cave", "crystal":
				b.motes(Bld.Mote.FIREFLY, Vector3(0.0, y + 1.2, z), Vector3(wide, 1.4, 20.0), 20, 0.12, [0x8ff4ff, 0xc9a8ff], 2.4, 1.6)
			"snow":
				b.motes(Bld.Mote.PETAL, Vector3(0.0, y + 9.0, z), Vector3(wide, 3.0, 20.0), 46, 0.13, [0xffffff, 0xeaf5ff], 10.0, 1.8)
			"canyon":
				b.motes(Bld.Mote.SPARKLE, Vector3(0.0, y + 1.0, z), Vector3(wide, 1.5, 20.0), 12, 0.08, [0xffd89a], 2.2, 2.0)
			_:
				b.motes(Bld.Mote.FIREFLY, Vector3(0.0, y + 1.2, z), Vector3(wide, 1.2, 20.0), 44 if b.night else 14, 0.12 if b.night else 0.10, [0xfff0a0, 0xd8ff9a], 2.2, 1.6)

# --- Stage gates ---

func _gate(b: Bld, pal: Dictionary) -> void:
	var z := b.origin - 100.0
	var run := b.mode == "run"
	var y := b.height_at(0.0, z)
	var half := 14.6 if run else 11.2
	var spring := 10.4 if run else 4.6
	var rise := 1.8 if run else 4.2
	# Bosses fight in the last two gateways, so those stay open to the sky.
	var open := not run and b.zone_index in [7, 8]
	if run or b.zone_index == 8:
		for i in int(half * 2.0) - 1:
			for j in 2:
				b.vox(Bld.Mat.PLAIN, float(i) - half + 1.1, y - 0.085, z + float(j) - 0.5, 0.98, 0.15, 0.98, 0xf4f2ea if (i + j) % 2 == 0 else 0x3a3f4c, 0.0, 0.0, -1, Bld.Layer.PAVE)
	if run:
		b.add_ceiling(-16.0, 16.0, z - 2.2, z + 2.2, y + 10.6)
	b.enter(0.0, y, z)
	match b.kind:
		"nether":
			Realm.nether_gate(b, half, spring, rise)
		"end":
			Realm.end_gate(b, half, spring, rise, open)
		_:
			Realm.stone_gate(b, half, spring, rise, pal, 0x2f5fc4 if b.zone_index % 2 == 0 else 0xa3352b)
	b.leave()

# --- Camps ---

## Footpaths across a camp, relative to its centre. Plants keep off them.
func _camp_paths() -> Array:
	return [
		[Vector2(-7.0, -1.0), Vector2(-10.0, -7.0), Vector2(-13.0, -11.0)],
		[Vector2(7.0, -1.0), Vector2(10.5, -6.0), Vector2(14.5, -9.0)],
		[Vector2(6.5, 8.0), Vector2(11.5, 8.5)],
		[Vector2(1.5, 70.0), Vector2(-8.0, 72.5), Vector2(-16.0, 74.0)],
		[Vector2(1.5, 70.0), Vector2(9.0, 74.5), Vector2(16.0, 77.5)],
		[Vector2(-1.0, -48.0), Vector2(-9.0, -52.0), Vector2(-16.0, -54.0)],
		[Vector2(1.0, -46.0), Vector2(9.0, -49.0), Vector2(16.0, -50.0)],
		[Vector2(-1.0, -80.0), Vector2(-9.0, -84.0), Vector2(-15.0, -86.0)],
		[Vector2(13.0, 26.0), Vector2(13.0, 12.0)],
	]

func _camp_square(b: Bld, pal: Dictionary) -> void:
	var o := b.origin
	Terrain.ring_plaza(b, 0.0, 0.0, o + 3.5, 0.0, 8.7, pal.path_stones, {"nether": Bld.Mat.BRICK, "end": Bld.Mat.PURPUR}.get(b.kind, Bld.Mat.PLAIN))
	# The fountain stands beside the road, so runners can head straight through.
	b.enter(-8.5, 0.0, o + 3.5)
	Build.fountain(b, pal)
	b.leave()
	var paths := _camp_paths()
	for i in paths.size():
		var shifted: Array = []
		for p: Vector2 in paths[i]:
			shifted.append(p + Vector2(0.0, o))
		Terrain.footpath(b, shifted, 1.5 if i < 3 else 1.0, pal, i < 3 or b.kind != "village")
	Build.campfire(b, 15.0, 0.0, o + 5.6, pal, 3)
	Build.campfire(b, -10.5, 0.0, o + 54.0, pal, 3)
	Build.hay(b, 11.5, 0.0, o + 69.0, 0.2)
	Build.hand_cart(b, 14.6, 0.0, o + 50.5, -0.7)
	for spot: Vector3 in [Vector3(-14.6, 0.0, 66.8), Vector3(-13.4, 0.0, 67.6), Vector3(-15.6, 0.0, 68.0)]:
		Build.barrel(b, spot.x, 0.0, o + spot.z, 0.95)
	for lamp in [[-5.4, 88.0, 0.0], [5.4, 56.0, PI], [-5.6, 36.0, 0.0], [9.2, -3.6, PI], [-9.2, 10.6, 0.0], [5.4, -32.0, PI], [-5.4, -44.0, 0.0], [5.6, -66.0, PI], [-5.6, -86.0, 0.0]]:
		Build.lamp_post(b, float(lamp[0]), 0.0, o + float(lamp[1]), b.kind, 1.05, float(lamp[2]))

## Gardens, market stalls, trees and flowers that only Oakhearth Village has. Track
## gives the well, stalls and trees solid footprints at the same spots.
func _village_life(b: Bld, pal: Dictionary) -> void:
	var o := b.origin
	for plot in [[-15.6, 45.6, 0.0], [15.4, -38.0, 0.0]]:
		b.enter(float(plot[0]), 0.0, o + float(plot[1]), float(plot[2]))
		Build.garden(b, 7.4, 8.4)
		b.leave()
	b.enter(12.6, 0.0, o + 35.0, -0.3)
	Build.well(b, pal)
	b.leave()
	b.enter(17.4, 0.0, o + 24.0, -0.2)
	Build.market_stall(b, 0xc9473a)
	b.leave()
	b.enter(-13.6, 0.0, o - 31.0, 0.2)
	Build.market_stall(b, 0x3f7fc4)
	b.leave()
	b.enter(-17.4, 0.0, o - 39.5, 0.5)
	Build.training_yard(b)
	b.leave()
	Flora.tree(b, 20.6, 0.0, o + 40.0, 8.6, "blossom")
	Flora.tree(b, -21.2, 0.0, o + 52.0, 8.2, "oak")
	Flora.tree(b, 21.6, 0.0, o - 40.0, 8.4, "birch")
	Flora.tree(b, -21.0, 0.0, o + 36.0, 6.8, "blossom")
	for spot in [Vector3(-8.0, 30.0, 6), Vector3(9.4, 34.0, 6), Vector3(20.6, 8.0, 7), Vector3(-19.5, 21.0, 7), Vector3(-10.4, -20.0, 5), Vector3(7.6, -17.0, 6), Vector3(-9.0, 88.0, 6), Vector3(8.6, 90.0, 6), Vector3(12.0, -56.0, 6)]:
		Flora.flower_patch(b, spot.x, 0.0, o + spot.y, int(spot.z), 1.5)
	for spot in [Vector3(-8.6, -68.0, 1.15), Vector3(-9.8, -69.0, 0.85), Vector3(16.6, 57.0, 1.05), Vector3(17.8, 56.0, 0.8)]:
		Flora.pumpkin(b, spot.x, 0.0, o + spot.y, spot.z, spot.x)

func _camp_stalls(b: Bld, camp_npcs: Array, pal: Dictionary) -> void:
	var o := b.origin
	b.enter(-18.2, 0.0, o - 12.0, PI * 0.5)
	Build.smithy(b, pal)
	b.leave()
	Build.weapon_rack(b, -13.2, 0.0, o - 18.4, 0.5)
	Build.barrel(b, -14.8, 0.0, o - 5.6, 1.0)
	Build.barrel(b, -16.0, 0.0, o - 5.0, 0.92)
	Build.stone_wall(b, -22.6, o - 3.6, -13.4, o - 3.6, 0.0, 0.85, pal.ruin_stones)
	b.enter(17.6, 0.0, o - 14.0, -0.16)
	Build.trader_wagon(b)
	b.leave()
	Build.cauldron(b, 15.6, 0.0, o - 7.4, 0x42e8a4)
	Build.hand_cart(b, 9.4, 0.0, o - 20.5, 0.9)
	Build.barrel(b, 21.8, 0.0, o - 10.8, 1.0)
	Build.crate(b, 20.4, 0.0, o - 6.6, 1.35, 0.2)
	Build.crate(b, 22.0, 0.0, o - 7.6, 1.2, -0.15)
	Build.crate(b, 20.9, 1.35, o - 6.9, 1.0, 0.5)
	Build.stone_wall(b, 22.9, o - 20.0, 22.9, o - 4.0, 0.0, 0.8, pal.ruin_stones)
	var ring_cols := {"blacksmith": 0xff9f15, "trader": 0xd84cff, "scout": 0x57faff}
	for npc in camp_npcs:
		var np: Vector3 = npc.pos
		var tone := int(ring_cols.get(str(npc.kind), 0x57faff))
		Props.glow_ring(b, np.x, np.y, np.z, 2.7, tone, 16)
		b.light_pool(np.x, np.y, np.z, 3.6, tone, 0.34)

func _camp_edges(b: Bld, pal: Dictionary) -> void:
	var o := b.origin
	b.enter(-18.6, 0.0, o - 88.0)
	match b.kind:
		"nether":
			Realm.bastion_tower(b, 4.8, 11.5)
		"end":
			Realm.crystal_spire(b, 4.4, 10.0, 1.6)
		_:
			Build.watchtower(b, 4.8, 12.6, pal, 0x2f5fc4)
	b.leave()
	Build.signpost(b, 9.0, 0.0, o - 84.0, 0.2, [[-1.0, 0x57faff], [1.0, 0xffcf5a]])
	if b.kind == "village":
		for bridge in b.track.brook_bridges(0):
			Flora.bush(b, float(bridge[0]) - 6.2, 0.0, float(b.track.brook_z(0, float(bridge[0]) - 6.2)) + 3.6, 0.9, "garden", 0xe8413c)
	elif b.kind == "nether":
		for side in SIDES:
			for local: float in [52.0, 20.0, -30.0, -66.0]:
				Flora.fungus(b, side * 20.6, 0.0, o + local, b.randf_range(7.0, 8.6), side > 0.0)
	elif b.kind == "end":
		for side in SIDES:
			for local: float in [44.0, -36.0]:
				Flora.chorus(b, side * 20.4, 0.0, o + local, b.randf_range(6.4, 7.6))
		for spot in [Vector3(0.0, 40.0, 0), Vector3(0.0, -36.0, 1), Vector3(0.0, -72.0, 2)]:
			Realm.rune(b, float(b.track.adventure_road_x(o + spot.y)), 0.0, o + spot.y, 0.9, int(spot.z))

# --- Dungeon districts ---

func _dungeon_dressing(b: Bld, pal: Dictionary) -> void:
	var zi := b.zone_index
	var side: float = float(b.track.adventure_trail_side(zi))
	var top := b.origin + 100.0
	var fire_at := Vector2(-side * 13.0, top - 108.0)
	Build.campfire(b, fire_at.x, b.height_at(fire_at.x, fire_at.y), fire_at.y, pal, 3)
	for spot: Vector3 in [Vector3(-16.6, 104.4, 1.0), Vector3(-16.8, 111.0, 0.92), Vector3(-8.6, 112.6, 0.95)]:
		var bx := spot.x * side
		Build.barrel(b, bx, b.height_at(bx, top - spot.y), top - spot.y, spot.z)
	_signpost(b, side, top)
	# Side paths lead to the alcove arch and through the Treasure Wing.
	Terrain.crossway(b, -side * 4.0, -side * 19.0, top - 100.0, 2.1, pal)
	Terrain.road(b, top - Track.WING_ENTRY - 2.6, top - Track.WING_EXIT + 2.6, 2.9, pal, 1.35, 1.2, _wing_x(b), 0.55)
	# Lamps follow alternate shoulders of the winding road.
	for i in 8:
		var local: float = [10.0, 32.0, 56.0, 80.0, 105.0, 136.0, 156.0, 186.0][i]
		var lamp_side: float = side * [1.0, 1.0, -1.0, -1.0, 1.0, 1.0, 1.0, -1.0][i]
		var lz := top - local
		var lx: float = float(b.track.adventure_road_x(lz)) + lamp_side * 5.9
		if _open_ground(b, lx, lz):
			Build.lamp_post(b, lx, b.height_at(lx, lz), lz, b.kind, 1.0, PI if lamp_side > 0.0 else 0.0, i in [1, 5])
	# An arch frames the Lookout Alcove without touching the road.
	var ax := -side * 18.4
	var az := top - 100.0
	b.enter(ax, b.height_at(ax, az), az, side * PI * 0.5)
	if b.kind == "end":
		Realm.colonnade(b, 6.4, 5.2)
	elif b.kind == "nether":
		Realm.nether_gate(b, 3.4, 2.6, 2.2)
	else:
		Build.archway(b, 5.0, 6.4, pal)
	b.leave()

func _dungeon_corners(b: Bld, pal: Dictionary) -> void:
	var side: float = float(b.track.adventure_trail_side(b.zone_index))
	var top := b.origin + 100.0
	if b.kind not in ["nether", "end"]:
		_woodland_corners(b, pal, side, top)
	elif b.kind == "nether":
		_fortress_corners(b, side, top)
	else:
		_sanctuary_corners(b, side, top)

func _signpost(b: Bld, side: float, top: float) -> void:
	var x := side * 10.2
	var z := top - Track.WING_ENTRY + 5.0
	Build.signpost(b, x, b.height_at(x, z), z, 0.2, [[side, 0xffcf33], [-side, 0x57faff]])

func _woodland_corners(b: Bld, pal: Dictionary, side: float, top: float) -> void:
	var green: bool = Pal.materials(b.kind).ground == Bld.Mat.GRASS
	# A second, broken arch spans the lane to the Treasure Wing.
	var arch_z := top - Track.WING_ENTRY
	b.enter(side * 17.0, b.height_at(side * 17.0, arch_z), arch_z, side * PI * 0.5)
	Build.archway(b, 5.6, 5.4, pal)
	b.leave()
	for spot: Vector3 in [Vector3(-12.6, 52.0, 1.0), Vector3(12.8, 58.0, 0.9), Vector3(-12.8, 142.0, 0.9), Vector3(13.4, 140.0, 1.0), Vector3(12.4, 178.0, 1.0)]:
		var x := spot.x * side
		var z := top - spot.y
		if _open_ground(b, x, z):
			b.vox(Bld.Mat.ROCK, x, b.height_at(x, z) - 0.4, z, 1.8 * spot.z, 1.5 * spot.z, 1.6 * spot.z, b.pick(pal.ruin_stones), b.randf_range(-0.6, 0.6), 0.7)
			b.vox(Bld.Mat.ROCK, x + 1.2, b.height_at(x, z) - 0.4, z + 0.5, 1.2, 0.95, 1.1, b.pick(pal.ruin_stones), b.randf_range(-0.6, 0.6), 0.7)
	if not green:
		if b.kind in ["cave", "crystal"]:
			for spot: Vector2 in [Vector2(-9.6, 22.0), Vector2(10.4, 118.0), Vector2(-10.2, 160.0), Vector2(11.6, 88.0)]:
				Terrain.crystal_cluster(b, spot.x * side, b.height_at(spot.x * side, top - spot.y), top - spot.y, 1.5)
		return
	for spot: Vector3 in [Vector3(-8.8, 28.0, 6), Vector3(9.2, 60.0, 6), Vector3(-9.4, 82.0, 7), Vector3(10.6, 106.0, 6), Vector3(-10.4, 140.0, 6), Vector3(9.6, 142.0, 5), Vector3(-9.0, 184.0, 6), Vector3(9.4, 188.0, 6)]:
		Flora.flower_patch(b, spot.x * side, b.height_at(spot.x * side, top - spot.y), top - spot.y, int(spot.z), 1.3)
	for spot: Vector3 in [Vector3(-10.6, 60.0, 1.35), Vector3(-9.7, 61.2, 0.8), Vector3(11.4, 122.0, 1.3), Vector3(12.4, 121.0, 0.75), Vector3(-9.6, 172.0, 1.2), Vector3(10.6, 14.0, 1.2)]:
		Flora.toadstool(b, spot.x * side, b.height_at(spot.x * side, top - spot.y), top - spot.y, spot.z)
	for spot: Vector3 in [Vector3(12.4, 30.0, 1.15), Vector3(-12.6, 122.0, 1.1), Vector3(-11.6, 123.0, 0.8)]:
		Flora.pumpkin(b, spot.x * side, b.height_at(spot.x * side, top - spot.y), top - spot.y, spot.z, spot.y)
	for i in 14:
		var x := b.randf_range(9.0, 16.5) * (1.0 if i % 2 == 0 else -1.0)
		var z := top - b.randf_range(8.0, 192.0)
		if _open_ground(b, x, z) and absf(float(b.track.brook_offset(x, z))) < 0.01:
			Flora.fern(b, x, b.height_at(x, z), z, b.randf_range(1.1, 1.7))

## Round paved court with a light at each corner.
func _court(b: Bld, pal: Dictionary) -> void:
	var y := b.height_at(0.0, b.origin)
	Terrain.ring_plaza(b, 0.0, y, b.origin, 0.0, 9.4, pal.path_stones, Bld.Mat.BRICK if b.kind == "nether" else Bld.Mat.PURPUR, b.slope_at(b.origin))
	for sx in SIDES:
		for sz in SIDES:
			var x := sx * 7.6
			var z := b.origin + sz * 7.8
			if _open_ground(b, x, z):
				Build.lamp_post(b, x, b.height_at(x, z), z, b.kind, 1.15, 0.0, sx < 0.0 and sz > 0.0)

func _magma_crossings(b: Bld, pal: Dictionary) -> void:
	for line in Terrain.magma_lines(b):
		Realm.magma_crossing(b, line, float(b.track.adventure_road_x(line)), 17.9, pal)

func _fortress_corners(b: Bld, side: float, top: float) -> void:
	# Real lava glows under iron grates along both shoulders of the fortress road.
	for local: float in [18.0, 92.0, 108.0, 180.0]:
		for s in SIDES:
			var z := top - local
			var x := s * 11.6
			if _open_ground(b, x, z + 2.4) and _open_ground(b, x, z - 2.4) and _open_ground(b, x, z):
				Realm.lava_grate(b, x, z, 2.4, 7.2)
	for spot: Vector2 in [Vector2(15.8, 12.0), Vector2(15.6, 60.0), Vector2(15.4, 140.0), Vector2(15.8, 188.0)]:
		for s in SIDES:
			var z := top - spot.y
			if _open_ground(b, s * spot.x, z):
				Flora.fungus(b, s * spot.x, b.height_at(s * spot.x, z), z, b.randf_range(7.2, 9.2), s > 0.0)
	for i in 8:
		var x := b.randf_range(8.0, 16.0) * (1.0 if i % 2 == 0 else -1.0)
		var z := top - b.randf_range(8.0, 192.0)
		if _open_ground(b, x, z):
			Flora.quartz(b, x, b.height_at(x, z), z, b.randf_range(1.0, 1.5))

func _sanctuary_corners(b: Bld, side: float, top: float) -> void:
	for spot: Vector3 in [Vector3(26.0, 0, 0.95), Vector3(74.0, 1, 0.9), Vector3(100.0, 0, 1.25), Vector3(158.0, 2, 0.95)]:
		var z := top - spot.x
		var x: float = float(b.track.adventure_road_x(z))
		Realm.rune(b, x, b.height_at(x, z), z, spot.z, int(spot.y), b.slope_at(z))
	for spot: Vector3 in [Vector3(-12.6, 58.0, 0), Vector3(12.8, 34.0, 1), Vector3(-13.0, 146.0, 1), Vector3(13.0, 176.0, 0)]:
		var x := spot.x * side
		var z := top - spot.y
		if _open_ground(b, x, z):
			b.enter(x, b.height_at(x, z), z, 0.25 * side)
			Realm.colonnade(b, 4.2, 5.4, int(spot.z) == 1)
			b.leave()
	for spot: Vector3 in [Vector3(9.4, 58.0, 1.5), Vector3(-10.0, 90.0, 1.3), Vector3(-9.0, 162.0, 1.6), Vector3(10.6, 140.0, 1.3), Vector3(-9.8, 14.0, 1.4)]:
		var x := spot.x * side
		var z := top - spot.y
		if _open_ground(b, x, z):
			b.vox(Bld.Mat.OBSIDIAN, x, b.height_at(x, z) - 0.1, z, spot.z, spot.z, spot.z, 0x2b2140, 0.2 * spot.x)

## Molten sea below every Nether district, with arched piers along the road's near side.
func _lava_sea(b: Bld, pal: Dictionary) -> void:
	var low := INF
	for i in 6:
		low = minf(low, Terrain.floor_y(b, b.origin + 100.0 - 40.0 * float(i)))
	var run := b.mode == "run"
	var depth := 11.0 if run else 6.0
	for s in SIDES:
		var wide := 60.0 if run else (34.0 if s > 0.0 else 12.0)
		var from := 13.0 if run else Track.ROAM_HALF_WIDTH - 0.5
		b.liquid(s * (from + wide * 0.5), low - depth - 0.6, b.origin, wide, 0.6, 200.0, int(pal.water_col), true, Vector2(0.0, 0.7), 0.0)
	if run:
		return
	for i in 20:
		var z := b.origin + 95.0 - 10.0 * float(i)
		var edge := Terrain.edge_at(b, z)
		Realm.bridge_side(b, edge + 0.05, z, Terrain.floor_y(b, z) - 0.25, 10.0, 1.0, Terrain.floor_y(b, z) - low + depth)
	b.motes(Bld.Mote.EMBER, Vector3(Track.ROAM_HALF_WIDTH + 4.0, low - 4.0, b.origin), Vector3(5.0, 1.0, 96.0), 80, 0.16, [0xffb84a, 0xff7a2a], 8.0, 1.2)

## Floating islets, ruins and crystal spires over the nebula. Tops sit well above or
## below the road so none of them reads as somewhere to walk.
func _end_void(b: Bld, pal: Dictionary, half: int) -> void:
	var run := b.mode == "run"
	for i in 5:
		var z := b.origin + 88.0 - 40.0 * float(i) - 20.0 * float(half) + b.randf_range(-4.0, 4.0)
		var y := Terrain.floor_y(b, z)
		for side in SIDES:
			if not run and side > 0.0:
				_drifting_cubes(b, side * (Terrain.edge_at(b, z) + 3.6), y - 4.5, z, pal, 3)
				continue
			var edge := maxf(Terrain.edge_at(b, z), 34.0 if run else 0.0)
			var r := b.randf_range(4.0, 6.6)
			var x := side * (edge + r + b.randf_range(3.2, 8.0) + (6.0 if run else 0.0))
			var lift := y + (b.randf_range(-5.5, -3.0) if (i + half) % 2 == 0 else b.randf_range(2.4, 4.4))
			Terrain.islet(b, x, lift, z, r, pal, Bld.Layer.SOLID)
			_islet_crown(b, x, lift, z, r, (i * 2 + half + (1 if side > 0.0 else 0)) % 5)
			_drifting_cubes(b, x - side * (r + 1.6), lift - 1.0, z + 9.0, pal, 3)
			# A second, hazier rank gives the void depth.
			var fx := x + side * b.randf_range(18.0, 34.0)
			var fy := y + b.randf_range(-14.0, 6.0)
			var fr := b.randf_range(5.0, 9.0)
			Terrain.islet(b, fx, fy, z - 14.0, fr, pal)
			if i % 2 == 0:
				b.enter(fx, fy, z - 14.0)
				Realm.crystal_spire(b, 4.6, b.randf_range(12.0, 20.0), 2.0, 0.0, true)
				b.leave()
			else:
				Flora.chorus(b, fx, fy, z - 14.0, b.randf_range(8.0, 12.0), true)

func _islet_crown(b: Bld, x: float, y: float, z: float, r: float, which: int) -> void:
	var facing := PI * 0.5 if x < 0.0 else -PI * 0.5
	match which:
		0:
			b.enter(x, y, z, facing)
			Realm.temple(b, r * 1.15, r * 1.05, 5.4)
			b.leave()
		1:
			Flora.chorus(b, x - r * 0.3, y, z + r * 0.3, 8.4)
			Flora.chorus(b, x + r * 0.35, y, z - r * 0.3, 6.6)
		2:
			b.enter(x, y, z)
			Realm.crystal_spire(b, 3.4, b.randf_range(8.5, 12.5), 1.6)
			b.leave()
			Flora.chorus(b, x + signf(x) * -r * 0.6, y, z + r * 0.5, 5.4)
		3:
			b.enter(x, y, z, facing + 0.3)
			Realm.colonnade(b, r * 0.95, 5.0, true)
			b.leave()
			Flora.chorus(b, x, y, z - r * 0.6, 6.8)
		_:
			for i in 3:
				var ang := float(i) * TAU / 3.0
				b.vox(Bld.Mat.OBSIDIAN, x + cos(ang) * r * 0.5, y - 0.3, z + sin(ang) * r * 0.5, 1.5, b.randf_range(1.6, 4.4), 1.5, 0x2b2140, ang)
			Flora.chorus(b, x, y, z, 7.4)

func _drifting_cubes(b: Bld, x: float, y: float, z: float, pal: Dictionary, count: int) -> void:
	for i in count:
		var size := b.randf_range(0.6, 1.5)
		b.vox(Bld.Mat.ENDSTONE, x + b.randf_range(-2.0, 2.0), y + b.randf_range(-2.5, 2.5), z + b.randf_range(-6.0, 6.0), size, size, size, b.pick(pal.ground_patches), b.randf_range(0.0, 1.2))

# --- Zombie Run landmarks ---

func _horizon(b: Bld, pal: Dictionary) -> void:
	for side in SIDES:
		for j in 4:
			var z := b.origin + 75.0 - 50.0 * float(j) + b.randf_range(-8.0, 8.0)
			var x := side * b.randf_range(96.0, 132.0)
			var y := Terrain.floor_y(b, z) + b.randf_range(6.0, 22.0)
			var r := b.randf_range(8.0, 13.0)
			Terrain.islet(b, x, y, z, r, pal)
			for k in 3:
				var which := Flora.species(b.kind, b.randf())
				Flora.tree(b, x + (float(k) - 1.0) * r * 0.55, y, z + b.randf_range(-0.4, 0.4) * r, b.randf_range(8.0, 12.0),
					"warped" if which == "crimson" and side > 0.0 else which, true)
		if b.kind in ["village", "forest", "castle"]:
			Props.balloon(b, side * 52.0, b.randf_range(24.0, 32.0), b.origin + b.randf_range(-48.0, 24.0), 1.7, Pal.RED if side < 0.0 else Pal.BLUE)

## Lanterns that light both shoulders of the race through a village after dark.
func _night_lamps(b: Bld) -> void:
	for i in 7:
		var z := b.origin + 54.0 - 18.0 * float(i)
		for side in SIDES:
			var x := side * 14.9
			if _open_ground(b, x, z) and not b.is_void(x, z):
				Build.lamp_post(b, x, b.height_at(x, z), z, b.kind, 1.5, PI if side > 0.0 else 0.0, i % 3 == 1)

func _run_start(b: Bld, pal: Dictionary) -> void:
	for side in SIDES:
		var y := b.height_at(0.0, -24.0) - 2.0
		Terrain.islet(b, side * 34.0, y, -20.0, 7.5, pal, Bld.Layer.SOLID)
		b.enter(side * 34.0, y, -20.0)
		Build.watchtower(b, 5.4, 15.0, pal, Pal.RED if side > 0.0 else Pal.BLUE)
		b.leave()
		Flora.tree(b, side * 29.6, y, -15.0, 7.4, Flora.species(b.kind, b.randf()))
		Props.balloon(b, 36.0 * side, 21.0, -66.0, 1.4, Pal.RED if side > 0.0 else Pal.BLUE)

func _run_finish(b: Bld, z: float, pal: Dictionary) -> void:
	_monument(b, z - 22.0, pal)
	for side in SIDES:
		Terrain.islet(b, side * 26.0, -1.6, z - 12.0, 8.5, pal, Bld.Layer.SOLID)
		b.enter(side * 26.0, -1.6, z - 14.0)
		Realm.crystal_spire(b, 4.6, 14.0, 2.1)
		b.leave()
		Flora.chorus(b, side * 22.0, -1.6, z - 7.0, 7.4)
		Props.balloon(b, side * 20.0, 18.5, z - 44.0, 1.26, Pal.RED if side > 0.0 else Pal.BLUE)

func _adventure_finish(b: Bld, z: float, pal: Dictionary) -> void:
	_monument(b, z - 24.0, pal)
	for side in SIDES:
		Terrain.islet(b, side * 19.0, -1.8, z - 25.0, 6.2, pal, Bld.Layer.SOLID)
		b.enter(side * 19.0, -1.8, z - 25.0)
		Realm.crystal_spire(b, 4.4, 13.0, 2.0)
		b.leave()
		Flora.chorus(b, side * 15.6, -1.8, z - 21.0, 7.0)

## Golden bolt trophy on a floating plinth just past the finish line.
func _monument(b: Bld, z: float, pal: Dictionary) -> void:
	Terrain.islet(b, 0.0, -1.0, z, 9.0, pal, Bld.Layer.SOLID)
	Props.trophy(b, z)

func _cavern_roof(b: Bld, pal: Dictionary) -> void:
	var radius := 44.0
	b.add_ceiling(-INF, INF, b.origin - 61.0, b.origin + 61.0, 19.2, true)
	for i in 14:
		var z := b.origin - 52.0 + 8.0 * float(i)
		var y: float = b.height_at(0.0, z)
		var roof := y + b.randf_range(29.0, 34.0)
		b.vox(Bld.Mat.ROCK, 0.0, roof, z, radius * 2.0, 9.0, 8.5, b.pick(pal.cliff_deep), 0.0, 0.0, -1, Bld.Layer.FAR)
		for s in SIDES:
			b.vox(Bld.Mat.ROCK, s * (radius + 2.0), y - 6.0, z, 6.0, 46.0, 8.54, b.pick(pal.cliff_deep), 0.0, -1.0, -1, Bld.Layer.FAR)
			for tier in 3:
				var out := 4.4 - 1.3 * float(tier)
				b.vox(Bld.Mat.ROCK, s * (radius - 0.6 - out * 0.0 + 0.3 * float(tier)), y - 1.0, z + b.randf_range(-1.5, 1.5), out, 2.6 + 4.2 * float(tier) + b.randf_range(0.0, 2.0), b.randf_range(3.5, 6.5), b.pick(pal.cliff_deep))
			if i % 3 == 1:
				Terrain.crystal_cluster(b, s * (radius - 3.2), y, z, b.randf_range(1.8, 3.0))
		for j in 7:
			var x := b.randf_range(-radius + 2.0, radius - 2.0)
			var height := b.randf_range(1.0, 5.5)
			b.vox(Bld.Mat.ROCK, x, roof - height, z, height * 0.77, height + 0.55, height * 0.77, b.pick(pal.cliff_deep), b.randf_range(0.0, 0.7))
			b.vox(Bld.Mat.ROCK, x, roof - height * 1.6, z, height * 0.40, height * 0.7, height * 0.40, b.pick(pal.cliff_deep), b.randf_range(0.0, 0.7))
			b.glow(x, roof - height * 1.6 - 0.5, z, height * 0.24, 0.8, height * 0.24, b.pick([0x9c93ff, 0x39f7fc, 0xd358f9]), 1.7, Bld.Shine.PULSE)
	b.add_light(Vector3(0.0, b.height_at(0.0, b.origin) + 6.0, b.origin), 0x55ceff, 1.5, 28.0)
