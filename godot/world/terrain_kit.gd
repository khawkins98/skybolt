extends RefCounted

## Ground, roads, brooks and voxel hills for the Dungeons world style. Everything a
## player can stand on follows track.height_at(); hills begin where the track ends.

const Pal = preload("res://world/biome_palette.gd")
const Bld = preload("res://world/builder.gd")
const Flora = preload("res://world/flora_kit.gd")
const Build = preload("res://world/build_kit.gd")
const SIDES: Array[float] = [-1.0, 1.0]
const DIRT_TONES := {
	"snow": 0x9a8f8c, "canyon": 0xb9683c, "cave": 0x4a4a6c, "crystal": 0x6f7f96,
	"nether": 0x4c282c, "end": 0xc4bb85,
}

const MAGMA_HALF := 2.0

## Set by begin(): falls as [side, z] and discs [x, z, r] that hills leave bare.
static var streams: Array = []
static var clearings: Array = []
static var _noise: FastNoiseLite
static var _magma_key := Vector2i(-1, -1)
static var _magma := PackedFloat32Array()

static func begin(b: Bld, p_streams: Array, p_clearings: Array) -> void:
	streams = p_streams
	clearings = p_clearings
	_seeded(b)

static func _seeded(b: Bld) -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		_noise.frequency = 1.0
	_noise.seed = int(b.track.variant) * 31 + 77
	return _noise

static func dirt_of(kind: String) -> int:
	return int(DIRT_TONES.get(kind, 0xb08a58))

static func floor_y(b: Bld, z: float) -> float:
	return float(b.track.base_height_at(0.0, clampf(z, -b.track.course_length(), 0.0)))

static func z_local(b: Bld, z: float) -> float:
	return -z - float(b.zone_index) * float(b.track.checkpoint_spacing)

## Distance from the centre line to the walkable edge on one side.
static func edge_at(b: Bld, side: float, z: float) -> float:
	var local := z_local(b, z)
	if b.mode == "run":
		return 42.0 if local >= 40.0 and local <= 160.0 else 14.0
	if b.zone_index in [0, 3, 6]:
		return 24.0
	var trail: float = float(b.track.adventure_trail_side(b.zone_index))
	if side == trail and local >= 18.0 and local <= 182.0:
		return 36.5
	if side != trail and local >= 64.0 and local <= 136.0:
		return 27.5
	return 18.0

# --- Walkable ground ---

## Slab for one track surface: turf or rock cap over a stratified core. Sections
## crossed by a brook are cut into strips so the channel is truly open.
static func slab(b: Bld, s: Dictionary, pal: Dictionary) -> void:
	var x: float = float(s.x)
	var z: float = float(s.z)
	var w: float = float(s.w)
	var d: float = float(s.d)
	var y := (float(s.y0) + float(s.y1)) * 0.5
	var slope := (float(s.y1) - float(s.y0)) / d
	var mats := Pal.materials(b.kind)
	var ground: int = int(mats.ground)
	var rgb := int(pal.ground_base)
	var brook: bool = b.track.has_brook(b.zone_index) and str(s.kind) in ["plaza", "dungeon", "alcove"] and _brook_crosses(b, x, z, w, d)
	var trenches := magma_lines(b) if str(s.kind) == "dungeon" else PackedFloat32Array()
	if not trenches.is_empty():
		_trenched_slab(b, x, z, w, d, y, slope, ground, rgb, trenches)
	elif not brook:
		b.vox(ground, x, y - 1.58, z, w, 1.6, d, rgb, 0.0, -1.0, -1, Bld.Layer.GROUND, slope)
	else:
		_carved_slab(b, x, z, w, d, y, slope, ground, rgb, pal)
	if b.kind == "end":
		_island_belly(b, x, z, w, d, y, slope, pal)
	else:
		b.vox(int(mats.cliff), x, y - 10.5, z, w - 0.3, 8.95, d, int(pal.cliff_deep[0]), 0.0, -1.0, -1, Bld.Layer.FAR, slope)
	var patches := int(w * d * 0.010)
	for i in patches:
		var px := x + b.randf_range(-w * 0.45, w * 0.45)
		var dz := b.randf_range(-d * 0.46, d * 0.46)
		var near_brook: bool = brook and absf(z + dz - float(b.track.brook_z(b.zone_index, px))) < 6.0
		if near_brook:
			continue
		if near_magma(b, z + dz, 5.0):
			continue
		var tone := b.pick(pal.ground_patches)
		for part in 3:
			# Three overlapping squares read as one ragged patch.
			var pw := b.randf_range(1.4, 3.6)
			var ox := clampf(px + b.randf_range(-1.4, 1.4), x - w * 0.5 + pw * 0.5, x + w * 0.5 - pw * 0.5)
			var oz := dz + b.randf_range(-1.3, 1.3)
			b.vox(ground, ox, y + oz * slope - 0.17 + 0.004 * float(part), z + oz, pw, 0.2, pw * 0.8, tone, 0.0, -1.0, -1, Bld.Layer.GROUND, slope)

## Lava channels that cross a Nether dungeon road, as world z. The floor stays level:
## grates and a basalt bridge cover each trench, so the simulation never changes.
static func magma_lines(b: Bld) -> PackedFloat32Array:
	if b.mode != "adventure" or b.kind != "nether" or b.zone_index in [0, 3, 6]:
		return PackedFloat32Array()
	var key := Vector2i(b.track.get_instance_id() & 0x7fffffff, b.zone_index)
	if key == _magma_key:
		return _magma
	var found := PackedFloat32Array()
	for reach: Array in [[54.0, 84.0], [116.0, 150.0]]:
		var local: float = reach[0]
		while local <= float(reach[1]):
			var z := b.origin + 100.0 - local
			if _strip_clear(b, z):
				found.append(z)
				break
			local += 2.0
	_magma_key = key
	_magma = found
	return found

static func _strip_clear(b: Bld, z: float) -> bool:
	var half := MAGMA_HALF + 0.9
	for near: float in [z - 8.0, z, z + 8.0]:
		for block in b.track.around(near):
			if absf(float(block.x)) - float(block.w) * 0.5 < 16.0 and absf(z - float(block.z)) < half + float(block.d) * 0.5:
				return false
		for pad in b.track.pads_near(near):
			if absf(float(pad.x)) < 18.0 and absf(z - float(pad.z)) < half + 2.6:
				return false
		for chest in b.track.chests_near(near):
			if absf(float(chest.pos.x)) < 18.0 and absf(z - float(chest.pos.z)) < half + 1.8:
				return false
	for puddle in b.track.oil_puddles:
		if absf(float(puddle.x)) < 18.0 and absf(z - float(puddle.z)) < half + float(puddle.r):
			return false
	return true

static func near_magma(b: Bld, z: float, half: float) -> bool:
	for line in magma_lines(b):
		if absf(z - line) < half:
			return true
	return false

static func _trenched_slab(b: Bld, x: float, z: float, w: float, d: float, y: float, slope: float,
		ground: int, rgb: int, trenches: PackedFloat32Array) -> void:
	var top := z + d * 0.5
	var low := z - d * 0.5
	for line in trenches:
		if line + MAGMA_HALF <= low or line - MAGMA_HALF >= top:
			continue
		var length := top - (line + MAGMA_HALF)
		if length > 0.02:
			var mid := top - length * 0.5
			b.vox(ground, x, y + (mid - z) * slope - 1.58, mid, w, 1.6, length, rgb, 0.0, -1.0, -1, Bld.Layer.GROUND, slope)
		top = minf(top, line - MAGMA_HALF)
	if top - low > 0.02:
		var mid := (top + low) * 0.5
		b.vox(ground, x, y + (mid - z) * slope - 1.58, mid, w, 1.6, top - low, rgb, 0.0, -1.0, -1, Bld.Layer.GROUND, slope)

static func _brook_crosses(b: Bld, x: float, z: float, w: float, d: float) -> bool:
	for probe in [x - w * 0.5, x, x + w * 0.5]:
		if absf(float(b.track.brook_z(b.zone_index, probe)) - z) < d * 0.5 + 3.2:
			return true
	return false

static func _carved_slab(b: Bld, x: float, z: float, w: float, d: float, y: float, slope: float,
		ground: int, rgb: int, pal: Dictionary) -> void:
	var half: float = float(b.track.BROOK_HALF)
	var step := 1.5
	var columns := maxi(1, roundi(w / step))
	step = w / float(columns)
	var z_lo := z - d * 0.5
	var z_hi := z + d * 0.5
	var trail: float = float(b.track.adventure_trail_side(b.zone_index))
	var camp: bool = b.zone_index in [0, 3, 6]
	for i in columns:
		var cx := x - w * 0.5 + (float(i) + 0.5) * step
		var mid: float = float(b.track.brook_z(b.zone_index, cx))
		if not camp and cx * trail > 17.4:
			b.vox(ground, cx, y - 1.58, z, step, 1.6, d, rgb, 0.0, -1.0, -1, Bld.Layer.GROUND, slope)
			continue
		var jag := 0.28 * float(i % 3 - 1)
		var cut_lo := clampf(mid - half - jag, z_lo, z_hi)
		var cut_hi := clampf(mid + half + 0.28 * float((i + 1) % 3 - 1), z_lo, z_hi)
		for part in [[z_lo, cut_lo], [cut_hi, z_hi]]:
			var length: float = part[1] - part[0]
			if length < 0.05:
				continue
			var pz: float = (part[0] + part[1]) * 0.5
			b.vox(ground, cx, y + (pz - z) * slope - 1.58, pz, step, 1.6, length, rgb, 0.0, -1.0, -1, Bld.Layer.GROUND, slope)

## Hanging End-stone roots under a floating platform.
static func _island_belly(b: Bld, x: float, z: float, w: float, d: float, y: float, slope: float, pal: Dictionary) -> void:
	var cell := 4.0
	var nx := maxi(1, roundi(w / cell))
	var nz := maxi(1, roundi(d / cell))
	for ix in nx:
		for iz in nz:
			var rim := mini(ix, nx - 1 - ix)
			# Only the outer rows are ever visible past the platform edge.
			if rim > 1:
				continue
			var px := x - w * 0.5 + (float(ix) + 0.5) * w / float(nx)
			var pz := z - d * 0.5 + (float(iz) + 0.5) * d / float(nz)
			var top := y + (pz - z) * slope - 1.5
			var drop := b.randf_range(1.0, 2.6) + float(rim) * 2.6
			b.vox(Bld.Mat.ENDSTONE, px, top - drop, pz, w / float(nx) - 0.02, drop, d / float(nz) - 0.02, int(pal.ground_patches[2]), 0.0, -1.0, -1, Bld.Layer.FAR)
			var deep := b.randf_range(1.6, 4.6) + float(rim) * 2.0
			b.vox(Bld.Mat.ROCK, px, top - drop - deep, pz, w / float(nx) * 0.86, deep, d / float(nz) * 0.86, b.pick([0x6a6480, 0x59536e, 0x4a4560]), 0.0, 0.0, -1, Bld.Layer.FAR)

## Winding road of individual stones over a ragged dirt bed.
static func road(b: Bld, z_from: float, z_to: float, half_w: float, pal: Dictionary, stone_w: float = 1.25,
		stone_d: float = 0.98, centre: float = NAN, ragged: float = 0.84) -> void:
	var tones: Array = pal.path_stones
	var paved: int = {"nether": Bld.Mat.BRICK, "end": Bld.Mat.PURPUR}.get(b.kind, Bld.Mat.PLAIN)
	var tidy: bool = b.kind in ["nether", "end"]
	var dirt := dirt_of(b.kind)
	var trenches := magma_lines(b) if is_nan(centre) else PackedFloat32Array()
	var z := z_from
	var row := 0
	while z > z_to:
		var mid := z - stone_d * 0.5
		var y := floor_y(b, mid)
		var slope := (floor_y(b, mid + 0.4) - floor_y(b, mid - 0.4)) / 0.8
		var cx: float = float(b.track.path_x(mid)) if is_nan(centre) else centre
		var gap: bool = absf(float(b.track.brook_offset(cx, mid))) > 0.01
		for line in trenches:
			gap = gap or absf(mid - line) < MAGMA_HALF + 0.45
		if not gap:
			if row % 2 == 0 and not tidy:
				var bed := half_w + 0.75 + 0.55 * sin(mid * 0.9) + b.randf_range(-0.35, 0.45)
				b.vox(Bld.Mat.DIRT, cx + b.randf_range(-0.3, 0.3), y - 0.178 - slope * stone_d * 0.5, mid - stone_d * 0.5, bed * 2.0, 0.2, stone_d * 2.04, dirt, 0.0, 0.0, -1, Bld.Layer.GROUND, slope)
			var x := -half_w + (stone_w * 0.5 if row % 2 == 1 else 0.0) - b.randf() * 0.4
			while x < half_w:
				var w := stone_w * (1.0 if tidy else b.randf_range(0.72, 1.34))
				var middle := x + w * 0.5
				var rim := absf(middle) / half_w
				if rim < ragged or b.randf() > (rim - ragged + 0.04) * 3.4:
					var lift := 0.034 + (0.0 if tidy else b.randf_range(-0.012, 0.022))
					# Fortress and temple roads get a straight dark kerb course.
					var tone: int = int(pal.kerb_stone) if tidy and (x < -half_w + stone_w * 0.6 or x + w >= half_w) else b.pick(tones)
					b.vox(paved, cx + middle, y + lift - 0.14, mid, w - 0.05, 0.16, stone_d - 0.05, tone,
						0.0 if tidy else b.randf_range(-0.035, 0.035), 0.0 if tidy else -1.0, -1, Bld.Layer.PAVE, slope)
				x += w
		z -= stone_d
		row += 1

## Radial cobble plaza around a fountain or fighting court. `slope` tilts it with the road.
static func ring_plaza(b: Bld, x: float, y: float, z: float, r0: float, r1: float, tones: Array, mat: int = Bld.Mat.PLAIN, slope: float = 0.0) -> void:
	if slope == 0.0:
		for yaw in [0.0, PI * 0.125, PI * 0.25, PI * 0.375]:
			b.vox(Bld.Mat.DIRT, x, y - 0.168 + yaw * 0.004, z, (r1 + 0.7) * 1.86, 0.2, (r1 + 0.7) * 0.80, dirt_of(b.kind), yaw, 0.0, -1, Bld.Layer.GROUND)
			b.vox(Bld.Mat.DIRT, x, y - 0.166 + yaw * 0.004, z, (r1 + 0.7) * 0.80, 0.2, (r1 + 0.7) * 1.86, dirt_of(b.kind), yaw, 0.0, -1, Bld.Layer.GROUND)
	var tidy: bool = b.kind in ["nether", "end"]
	var rim: int = int(Pal.scene(b.kind).kerb_stone)
	var r := r0
	var ring := 0
	while r < r1:
		var band := 0.96
		var count := maxi(5, int(TAU * (r + band * 0.5) / 1.22))
		var turn := 0.5 * float(ring % 2)
		var outer := r + band >= r1
		for i in count:
			var ang := (float(i) + turn) * TAU / float(count)
			if not tidy and r > r1 - 1.6 and b.randf() < 0.16:
				continue
			var arc := TAU * (r + band * 0.5) / float(count)
			var tone: int = int(tones[2]) if ring % 4 == 3 else b.pick(tones)
			if tidy and outer:
				tone = rim
			var dz := sin(ang) * (r + band * 0.5)
			b.vox(mat, x + cos(ang) * (r + band * 0.5), y + dz * slope + b.randf_range(-0.108, -0.082), z + dz,
				band - 0.05, 0.16, arc - 0.05, tone, -ang, -1.0, -1, Bld.Layer.PAVE)
		r += band
		ring += 1

## Paved spur that leaves the road at a right angle.
static func crossway(b: Bld, x_from: float, x_to: float, z: float, half_w: float, pal: Dictionary) -> void:
	var paved: int = {"nether": Bld.Mat.BRICK, "end": Bld.Mat.PURPUR}.get(b.kind, Bld.Mat.PLAIN)
	var tidy: bool = b.kind in ["nether", "end"]
	var slope := (floor_y(b, z + 0.4) - floor_y(b, z - 0.4)) / 0.8
	var y := floor_y(b, z)
	var way := signf(x_to - x_from)
	var columns := int(absf(x_to - x_from) / 1.1)
	for i in columns:
		var x := x_from + way * (float(i) + 0.5) * 1.1
		if i % 2 == 0 and not tidy:
			b.vox(Bld.Mat.DIRT, x + way * 0.55, y - 0.182, z, 2.3, 0.2, (half_w + b.randf_range(0.4, 1.0)) * 2.0, dirt_of(b.kind), 0.0, 0.0, -1, Bld.Layer.GROUND, slope)
		var dz := -half_w - (0.5 if i % 2 == 0 else 0.0)
		while dz < half_w:
			var d := 1.2 if tidy else b.randf_range(0.9, 1.5)
			var mid := dz + d * 0.5
			if tidy or absf(mid) < half_w * 0.7 or b.randf() > 0.4:
				var tone: int = int(pal.kerb_stone) if tidy and absf(mid) > half_w - 0.4 else b.pick(pal.path_stones)
				b.vox(paved, x, y + mid * slope - 0.112 + (0.0 if tidy else b.randf_range(-0.01, 0.015)), z + mid, 1.05, 0.16, d - 0.05, tone,
					0.0, 0.0 if tidy else -1.0, -1, Bld.Layer.PAVE, slope)
			dz += d

## Cobble or dirt footpath through a list of XZ points on flat village ground.
static func footpath(b: Bld, points: Array, half_w: float, pal: Dictionary, paved: bool = true) -> void:
	for i in points.size() - 1:
		var from: Vector2 = points[i]
		var to: Vector2 = points[i + 1]
		var length := from.distance_to(to)
		var heading := (to - from).angle()
		var steps := maxi(1, int(length / 0.98))
		for j in steps:
			var p := from.lerp(to, (float(j) + 0.5) / float(steps))
			var across := Vector2.from_angle(heading + PI * 0.5)
			if j % 2 == 0:
				b.vox(Bld.Mat.DIRT, p.x, -0.172, p.y, 2.3, 0.2, (half_w + b.randf_range(0.4, 1.0)) * 2.0, dirt_of(b.kind), -heading, 0.0, -1, Bld.Layer.GROUND)
			if not paved:
				continue
			var off := -half_w + b.randf_range(-0.3, 0.2)
			while off < half_w:
				var w := b.randf_range(0.8, 1.5)
				if absf(off + w * 0.5) < half_w * 0.8 or b.randf() > 0.35:
					var q := p + across * (off + w * 0.5)
					b.vox(Bld.Mat.PLAIN, q.x, b.randf_range(-0.112, -0.088), q.y, 0.92, 0.16, w - 0.06, b.pick(pal.path_stones), -heading + b.randf_range(-0.05, 0.05), -1.0, -1, Bld.Layer.PAVE)
				off += w

## The visible water, bed stones and banks of a zone's wadeable brook.
static func brook(b: Bld, pal: Dictionary) -> void:
	var zi := b.zone_index
	var camp: bool = zi in [0, 3, 6]
	var trail: float = float(b.track.adventure_trail_side(zi))
	var half: float = float(b.track.BROOK_HALF)
	var x := -24.0 if camp else (-27.5 if trail > 0.0 else -17.4)
	var x_end := 24.0 if camp else (17.4 if trail > 0.0 else 27.5)
	var step := 1.5
	var rock: Array = pal.ruin_stones
	while x < x_end - 0.1:
		var w := minf(step, x_end - x)
		var cx := x + w * 0.5
		var mid: float = float(b.track.brook_z(zi, cx))
		var y: float = float(b.track.base_height_at(clampf(cx, -17.0, 17.0), mid))
		b.vox(Bld.Mat.ROCK, cx, y - 1.5, mid, w, 0.62, half * 2.0 + 1.6, 0x6d6a5c if b.kind != "snow" else 0x8fa6b8, 0.0, 0.0, -1, Bld.Layer.GROUND)
		b.liquid(cx, y - 0.62, mid, w + 0.01, 0.30, half * 2.0 + 1.3, int(pal.water_col), false, Vector2(1.5, 0.5 if camp else 0.0), 0.0)
		var bridged := false
		for bridge in b.track.brook_bridges(zi, mid):
			if absf(cx - float(bridge[0])) < float(bridge[1]) + 0.8:
				bridged = true
		if not bridged:
			for side in SIDES:
				if b.randf() < 0.55:
					var size := b.randf_range(0.45, 1.05)
					b.vox(Bld.Mat.ROCK, cx + b.randf_range(-0.4, 0.4), y - 0.62, mid + side * (half + b.randf_range(-0.25, 0.35)), size, 0.62 + b.randf_range(0.0, 0.22), size * 0.85, b.pick(rock), b.randf_range(-0.5, 0.5), 0.5)
				if b.randf() < 0.45 and b.kind not in ["snow", "canyon", "cave"]:
					Flora.grass_tuft(b, cx, y, mid + side * (half + 0.7), 0.8, 0x5c9a34)
			if b.randf() < 0.26:
				b.vox(Bld.Mat.ROCK, cx, y - 0.75, mid + b.randf_range(-1.2, 1.2), 0.95, 0.52, 0.8, b.pick(rock), b.randf_range(-0.6, 0.6), 0.6)
			if b.randf() < 0.20:
				b.motes(Bld.Mote.SPARKLE, Vector3(cx, y - 0.25, mid), Vector3(0.7, 0.0, 1.4), 2, 0.09, [0xe6fbff], 0.35, 0.1)
		x += step
	var at_z: float = float(b.track.brook_z(zi, float(b.track.path_x(b.origin + 10.0))))
	at_z = float(b.track.brook_z(zi, float(b.track.path_x(at_z))))
	var hump: float = float(b.track.BRIDGE_HUMP)
	for bridge in b.track.brook_bridges(zi, at_z):
		var bx: float = bridge[0]
		var bz: float = float(b.track.brook_z(zi, bx))
		b.enter(bx, float(b.track.base_height_at(0.0, bz)), bz, PI * 0.5)
		Build.timber_bridge(b, half * 2.0 + 2.0, float(bridge[1]) * 2.0, hump)
		b.leave()

# --- Hills, ravines and floating shelves outside the walkable edge ---

static func near_stream(side: float, z: float, half: float) -> bool:
	for entry in streams:
		if float(entry[0]) == side and absf(z - float(entry[1])) < half:
			return true
	return false

## World height of one hill cell, or NAN for open air, rivers and lava.
static func rise_at(b: Bld, side: float, away: float, z: float) -> float:
	var h := _rise(b, side, away, z, _is_ravine(b, side, z), _noise)
	if is_nan(h):
		return NAN
	h = snappedf(h + floor_y(b, z), 0.5)
	if near_stream(side, z, 2.2):
		if b.mode != "run" and side > 0.0:
			return NAN
		h = floor_y(b, z) - 1.6 if b.mode == "run" and away < 3.0 else h - 1.0
	return h

## Highest hill around a spot, so a building's foundation never floats.
static func perch(b: Bld, x: float, z: float, r: float) -> float:
	var best := -INF
	for off: Vector2 in [Vector2.ZERO, Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
		var side := signf(x)
		var h := rise_at(b, side, absf(x + off.x) - edge_at(b, side, z + off.y), z + off.y)
		if not is_nan(h):
			best = maxf(best, h)
	return best if best > -INF else floor_y(b, z)

## Broad terraces with jagged edges: tall readable cliffs instead of noisy steps.
static func _rise(b: Bld, side: float, away: float, z: float, ravine: bool, noise: FastNoiseLite) -> float:
	var jag := noise.get_noise_2d(side * 9.0, z * 0.11) * 2.6 + noise.get_noise_2d(away * 0.05 + side * 5.0, z * 0.31) * 1.1
	var broad := noise.get_noise_2d(side * 40.0 + away * 0.012, z * 0.014)
	var at := away + jag
	if b.mode == "run":
		if edge_at(b, side, z) < 20.0:
			return NAN if away < 20.0 else -6.0 + 3.0 * float(int(maxf(at - 20.0, 0.0) / 5.0))
		if at < 3.2:
			return 0.5
		return (3.0 if at < 10.0 else (6.0 if at < 18.0 else 9.0)) + roundf(broad * 2.4)
	if side > 0.0:
		if b.kind == "nether":
			# Warped ledges stand in an open lava sea under the fortress road.
			return NAN if away < 3.0 or broad + jag * 0.2 < 0.06 else -3.0
		# The camera sits on this side, so the ground falls away under the canopy line.
		return -1.0 if at < 2.6 else (-2.5 if at < 6.5 else -4.5)
	if ravine and away < 6.0:
		return NAN
	if at < 1.6 and not ravine:
		return 0.5
	return (3.5 if at < 8.5 else (6.5 if at < 16.0 else (9.0 if at < 27.0 else 11.0))) + roundf(broad * 2.0)

## Steps the hills beside one stretch of track. `far` builds the outer bands, so the
## work splits into two shorter streaming steps.
static func hills(b: Bld, pal: Dictionary, side: float, z_hi: float, z_lo: float, far: bool) -> void:
	var mats := Pal.materials(b.kind)
	var ground: int = int(mats.ground)
	var cliff: int = int(mats.cliff)
	var run := b.mode == "run"
	var bands := [[0.0, 14.0, 2.0], [14.0, 30.0, 4.0]]
	if run:
		bands = [[0.0, 12.0, 3.0], [12.0, 32.0, 5.0]]
	elif side > 0.0:
		bands = [[0.0, 12.0, 2.0]]
	else:
		bands.append([30.0, 58.0, 7.0])
	for band in bands.slice(1) if far else bands.slice(0, 1):
		var cell: float = band[2]
		var columns := int((float(band[1]) - float(band[0])) / cell)
		var rows := int(round((z_hi - z_lo) / cell))
		var depth := (z_hi - z_lo) / float(rows)
		var below := PackedFloat32Array()
		below.resize(rows)
		for r in rows:
			below[r] = INF
		for c in columns:
			var run_h := NAN
			var run_z := 0.0
			var run_len := 0.0
			var run_x := 0.0
			var run_w := 0.0
			var run_low := INF
			for r in rows + 1:
				var h := NAN
				var cz := z_hi - (float(r) + 0.5) * depth
				var x_in := 0.0
				var x_out := 0.0
				if r < rows:
					# Columns stay on a shared grid. The inner one is trimmed to the track edge.
					var edge := edge_at(b, side, cz)
					x_in = edge + float(band[0]) + float(c) * cell
					x_out = x_in + cell
					h = rise_at(b, side, x_in - edge + cell * 0.5, cz)
				var low := below[r] if r < rows else INF
				var joins := not is_nan(h) and not is_nan(run_h) and is_equal_approx(h, run_h) and is_equal_approx(x_in, run_x) and run_len < 11.0
				if joins:
					run_len += depth
					run_low = minf(run_low, low)
				else:
					if not is_nan(run_h):
						_hill_block(b, pal, ground, cliff, side, run_x, run_w, run_z, run_len, run_h, run_low, cell, float(band[0]))
					run_h = h
					run_x = x_in
					run_w = cell
					run_z = z_hi - float(r) * depth
					run_len = depth
					run_low = low
				if r < rows:
					below[r] = h if not is_nan(h) else -INF
	if far:
		return
	if not run and side < 0.0:
		_ravine_water(b, pal, z_hi, z_lo)
	for entry in streams:
		if float(entry[0]) == side and float(entry[1]) < z_hi and float(entry[1]) >= z_lo:
			cascade(b, pal, side, float(entry[1]))

static func _is_ravine(b: Bld, side: float, z: float) -> bool:
	if b.mode == "run" or side > 0.0 or b.zone_index in [0, 3, 6]:
		return false
	var local := z_local(b, z)
	return edge_at(b, side, z) < 20.0 and local > 6.0 and local < 194.0 and (local < 58.0 or local > 142.0)

static func _hill_block(b: Bld, pal: Dictionary, ground: int, cliff: int, side: float, x: float, w: float,
		z_top: float, length: float, h: float, low: float, cell: float, band: float) -> void:
	var cx := side * (x + w * 0.5)
	var cz := z_top - length * 0.5
	var near := band < 1.0
	var layer: int = Bld.Layer.SOLID if near else Bld.Layer.FAR
	var tone: int = int(pal.cliff_top) if b.randf() < 0.55 else b.pick(pal.ground_patches)
	if b.kind == "nether" and side > 0.0:
		tone = b.pick([0x1f8f88, 0x27a097, 0x1a7f7a])
	var base := floor_y(b, cz)
	# Core only needs to reach just below the neighbour that hides it.
	var foot := base - 9.0 if low == INF or low == -INF else minf(low, h) - 1.2
	if b.mode != "run" and side > 0.0:
		foot = minf(foot, h - 5.0)
	var cap := minf(1.7, maxf(0.9, h - foot))
	b.vox(ground, cx, h - cap, cz, w, cap, length, tone, 0.0, -1.0, -1, layer)
	if h - cap - foot > 0.1:
		b.vox(cliff, cx, foot, cz, w - 0.04, h - cap - foot + 0.02, length - 0.04, b.pick(pal.cliff_deep), 0.0, -1.0, -1, layer)
	var face := h - low if low != INF and low != -INF else 0.0
	var inner := side * x
	if near and face >= 2.0 and int(pal.vine_col) != 0 and b.randf() < 0.34:
		Flora.vines(b, inner - side * 0.08, h - 0.12, cz, minf(length, 2.4), face * 0.85, true, int(pal.vine_col))
	if near and face >= 1.0 and b.randf() < 0.30:
		var size := b.randf_range(0.7, 1.4)
		b.vox(Bld.Mat.ROCK, inner - side * size * 0.25, low - 0.2, cz + b.randf_range(-0.3, 0.3) * length, size, size * 0.95, size, b.pick(pal.ruin_stones), b.randf_range(-0.4, 0.4), 0.6)
	_hill_dressing(b, pal, side, x, w, cz, length, h, near)

static func _hill_dressing(b: Bld, pal: Dictionary, side: float, x: float, w: float, cz: float, length: float, h: float, near: bool) -> void:
	var edge := edge_at(b, side, cz)
	var away := x - edge
	var run := b.mode == "run"
	var area := w * length
	var stream := near_stream(side, cz, 4.0 + length * 0.5)
	for disc in clearings:
		if Vector2(side * (x + w * 0.5) - float(disc[0]), cz - float(disc[1])).length() < float(disc[2]) + maxf(w, length) * 0.5:
			return
	var first := 5.0 if not run else 4.0
	if side > 0.0 and not run:
		first = 2.0
	if away >= first and not stream and b.randf() < area * (0.050 if near else 0.017):
		var tall := b.randf_range(7.0, 11.0) if side < 0.0 or run else b.randf_range(5.0, 7.0)
		var which := Flora.species(b.kind, b.randf())
		Flora.tree(b, side * (x + w * 0.5), h, cz + b.randf_range(-0.3, 0.3) * length, tall, "warped" if which == "crimson" and side > 0.0 else which, not near)
		return
	if not near:
		return
	for i in int(area * 0.5):
		var px := side * (x + b.randf_range(0.2, w - 0.2))
		var pz := cz + b.randf_range(-0.46, 0.46) * length
		ground_plant(b, px, h, pz, pal)

## One seeded piece of low ground cover for the biome.
static func ground_plant(b: Bld, x: float, y: float, z: float, pal: Dictionary) -> void:
	var r := b.randf()
	match b.kind:
		"nether":
			if r < 0.80:
				Flora.root_cluster(b, x, y, z, x > 0.0)
			elif r < 0.90:
				Flora.quartz(b, x, y, z, b.randf_range(0.7, 1.15))
			else:
				b.vox(Bld.Mat.COLUMN, x, y - 0.2, z, 0.8, b.randf_range(0.5, 1.1), 0.8, b.pick(pal.cliff_deep), 0.4)
		"end":
			if r < 0.5:
				b.vox(Bld.Mat.ENDSTONE, x, y - 0.15, z, b.randf_range(0.4, 0.9), b.randf_range(0.3, 0.6), 0.6, int(pal.ground_patches[2]), b.randf_range(-0.6, 0.6))
			elif r < 0.75:
				for i in 3:
					b.sprig(x + float(i) * 0.16, y - 0.02, z + 0.12 * float(i % 2), 0.09, b.randf_range(0.35, 0.7), 0.09, 0xb26bd0, b.randf_range(-0.3, 0.3))
		"snow":
			if r < 0.45:
				b.vox(Bld.Mat.SNOW, x, y - 0.12, z, b.randf_range(0.6, 1.5), b.randf_range(0.2, 0.42), b.randf_range(0.6, 1.2), 0xf1f8ff, b.randf_range(-0.5, 0.5), -1.0, 0xcfe2f2)
			elif r < 0.75:
				Flora.grass_tuft(b, x, y, z, 0.7, 0x8fb7a4)
		"canyon":
			if r < 0.35:
				b.vox(Bld.Mat.ROCK, x, y - 0.15, z, b.randf_range(0.5, 1.1), b.randf_range(0.3, 0.7), 0.7, b.pick(pal.ruin_stones), b.randf_range(-0.6, 0.6))
			elif r < 0.80:
				Flora.grass_tuft(b, x, y, z, 0.8, 0xc9a24a)
		"cave", "crystal":
			if r < 0.24:
				crystal_cluster(b, x, y, z, b.randf_range(0.8, 1.5))
			elif r < 0.45:
				b.vox(Bld.Mat.ROCK, x, y - 0.15, z, b.randf_range(0.5, 1.2), b.randf_range(0.3, 0.8), 0.8, b.pick(pal.ruin_stones), b.randf_range(-0.6, 0.6))
			elif r < 0.85:
				Flora.grass_tuft(b, x, y, z, 0.8, 0x49c7c0 if b.kind == "crystal" else 0x3fa7b8)
		_:
			if r < 0.72:
				Flora.grass_tuft(b, x, y, z, b.randf_range(0.95, 1.6), b.pick([0x5d9c33, 0x6fb03c, 0x4f8c2e, 0x86bf4a]))
			elif r < 0.82:
				Flora.fern(b, x, y, z, b.randf_range(1.0, 1.5))
			elif r < 0.94:
				Flora.flower_patch(b, x, y, z, 3, 0.55)
			elif r < 0.955:
				Flora.toadstool(b, x, y, z, b.randf_range(0.7, 1.2))

static func crystal_cluster(b: Bld, x: float, y: float, z: float, s: float) -> void:
	var tone := b.pick([0x67e6ff, 0xa98bff, 0x5cf0c8, 0x7fb4ff])
	for i in 4:
		var ang := float(i) * TAU / 4.0 + 0.4
		var turn := Basis(Vector3.UP, ang) * Basis(Vector3.BACK, 0.0 if i == 0 else -0.42)
		var tall := s * (1.7 if i == 0 else b.randf_range(0.8, 1.2))
		b.vox_turned(Bld.Mat.OBSIDIAN, Vector3(x, y - 0.1, z) + turn * Vector3(0.0, tall * 0.5, 0.0), Vector3(0.40 * s, tall, 0.40 * s), tone, turn, 0.0, tone)
	b.glow(x, y, z, 0.20 * s, 1.3 * s, 0.20 * s, tone, 1.5, Bld.Shine.PULSE)
	b.light_pool(x, y, z, 2.6 * s, tone, 0.38)

## Sunken stream (or lava river) between the road edge and the western cliffs.
static func _ravine_water(b: Bld, pal: Dictionary, z_hi: float, z_lo: float) -> void:
	var step := 2.0
	var z := z_hi
	var start := NAN
	while z >= z_lo - 0.01:
		var open := z > z_lo + 0.01 and _is_ravine(b, -1.0, z - step * 0.5)
		if open and is_nan(start):
			start = z
		elif not open and not is_nan(start):
			var mid := (start + z) * 0.5
			var y := minf(floor_y(b, start), floor_y(b, z)) - 2.9
			b.liquid(-21.2, y, mid, 7.0, 0.5, start - z, int(pal.water_col), bool(pal.is_lava), Vector2(0.0, 1.1), 1.0)
			b.vox(int(Pal.materials(b.kind).cliff), -21.2, y - 6.0, mid, 7.0, 5.9, start - z, int(pal.cliff_deep[1]), 0.0, -1.0, -1, Bld.Layer.FAR)
			if bool(pal.is_lava):
				b.motes(Bld.Mote.EMBER, Vector3(-21.2, y + 0.6, mid), Vector3(3.0, 0.0, (start - z) * 0.45), int((start - z) * 0.8), 0.13, [0xffb84a, 0xff7a2a], 5.0, 0.9)
			for i in int((start - z) / 3.4):
				var rz := start - (float(i) + b.randf_range(0.2, 0.8)) * 3.4
				var size := b.randf_range(0.8, 1.8)
				b.vox(Bld.Mat.ROCK if not bool(pal.is_lava) else Bld.Mat.COLUMN, -21.2 + b.randf_range(-2.6, 2.6), y - 0.3, rz, size, b.randf_range(0.9, 1.7), size * 0.9, b.pick(pal.ruin_stones), b.randf_range(-0.5, 0.5), 0.7)
			start = NAN
		z -= step

## Stepped waterfall or lava fall that follows the hill cells down to the track.
static func cascade(b: Bld, pal: Dictionary, side: float, z: float) -> void:
	var edge := edge_at(b, side, z)
	var lava := bool(pal.is_lava)
	var fluid := int(pal.water_col)
	var run := b.mode == "run"
	var last := floor_y(b, z) - 0.55
	if _is_ravine(b, side, z):
		last = floor_y(b, z) - 2.5
	elif run:
		last = floor_y(b, z) - 0.9
	var cells := [[0.0, 14.0, 2.0], [14.0, 30.0, 4.0]] if not run else [[0.0, 12.0, 3.0], [12.0, 27.0, 5.0]]
	for band in cells:
		var cell: float = band[2]
		for i in int((float(band[1]) - float(band[0])) / cell):
			var away: float = float(band[0]) + float(i) * cell
			var top := rise_at(b, side, away + cell * 0.5, z)
			if is_nan(top):
				continue
			var h := maxf(top + 0.14, last)
			var x := side * (edge + away + cell * 0.5)
			b.liquid(x, h - 0.12, z, cell + 0.02, 0.14, 3.4, fluid, lava, Vector2(-side * 2.6, 0.0), 0.0)
			if h - last > 0.3:
				var fx := side * (edge + away - 0.10)
				b.liquid(fx, last, z, 0.34, h - last + 0.03, 3.3, fluid, lava, Vector2.ZERO, 0.0)
				var foot := Vector3(fx - side * 0.4, last + 0.1, z)
				if lava:
					b.motes(Bld.Mote.EMBER, foot, Vector3(0.6, 0.0, 1.6), 8, 0.14, [0xffb84a, 0xff7a2a], 3.4, 0.9)
					b.light_pool(foot.x, last, z, 5.0, 0xff7a26, 0.5)
				else:
					b.motes(Bld.Mote.SPRAY, foot, Vector3(0.3, 0.0, 1.5), int(8.0 + (h - last) * 5.0), 0.24, [0xf2fdff, 0xc9f3ff], 0.8 + (h - last) * 0.12, 0.9)
					b.motes(Bld.Mote.SMOKE, foot, Vector3(0.3, 0.0, 1.4), 4, 0.5, [0xeefbff], 1.4, 0.5)
			for s in SIDES:
				if b.randf() < 0.75:
					var size := b.randf_range(0.9, 1.7)
					b.vox(Bld.Mat.ROCK, x + b.randf_range(-0.6, 0.6), h - 0.6, z + s * b.randf_range(1.8, 2.3), size, b.randf_range(1.2, 2.2), size, b.pick(pal.ruin_stones), b.randf_range(-0.3, 0.3), 0.6)
			last = h

## Where an eastbound brook leaves the island it pours into open air.
static func outfall(b: Bld, pal: Dictionary, x: float, z: float) -> void:
	var y := floor_y(b, z) - 0.42
	b.liquid(x + 0.10, y - 13.0, z, 0.40, 13.1, 3.6, int(pal.water_col), bool(pal.is_lava), Vector2.ZERO, 0.0)
	if bool(pal.is_lava):
		b.motes(Bld.Mote.EMBER, Vector3(x + 0.5, y, z), Vector3(0.2, 0.0, 1.6), 14, 0.14, [0xffb84a, 0xff7a2a], 3.0, 0.9)
	else:
		b.motes(Bld.Mote.SPRAY, Vector3(x + 0.5, y, z), Vector3(0.2, 0.0, 1.6), 14, 0.2, [0xf2fdff, 0xc9f3ff], 0.8, 0.9)
	for s in SIDES:
		b.vox(Bld.Mat.ROCK, x - 0.3, y - 0.7, z + s * 2.3, 1.3, 1.5, 1.1, b.pick(pal.ruin_stones), 0.2 * s, 0.6)

## Eroded steps that break up the straight track edge without looking walkable.
static func ragged_edge(b: Bld, pal: Dictionary, side: float, z_hi: float, z_lo: float) -> void:
	var ground: int = int(Pal.materials(b.kind).ground)
	var z := z_hi - 1.0
	while z > z_lo:
		var edge := edge_at(b, side, z)
		if b.mode == "run" and edge < 20.0 and not b.sky_block_clear(side * edge, z, 3.4):
			z -= 2.0
			continue
		var out := b.randf_range(0.5, 2.0)
		var drop := b.randf_range(0.5, 1.2)
		var y := floor_y(b, z) - drop
		b.vox(ground, side * (edge + out * 0.5 - 0.05), y - 1.5, z, out, 1.5, 2.02, b.pick(pal.ground_patches))
		if b.randf() < 0.5:
			b.vox(int(Pal.materials(b.kind).cliff), side * (edge + out * 0.35), y - 3.6 - b.randf(), z, out * 0.8, 3.2, 1.8, b.pick(pal.cliff_deep))
		z -= 2.0

## Free-floating voxel islet with a tapered belly.
static func islet(b: Bld, x: float, y: float, z: float, r: float, pal: Dictionary, layer: int = Bld.Layer.FAR) -> void:
	var ground: int = int(Pal.materials(b.kind).ground)
	var core: int = Bld.Mat.ROCK
	var deep: Array = [0x6a6480, 0x59536e, 0x4a4560] if b.kind == "end" else pal.cliff_deep
	for i in 5:
		var ang := float(i) * TAU / 5.0 + 0.3
		var size := r * b.randf_range(0.85, 1.15)
		b.vox(ground, x + cos(ang) * r * 0.55, y - 1.5 - 0.02 * float(i), z + sin(ang) * r * 0.55, size, 1.5, size * 0.92, int(pal.cliff_top) if i % 2 == 0 else b.pick(pal.ground_patches), 0.0, -1.0, -1, layer)
	b.vox(ground, x, y - 1.5, z, r * 1.5, 1.54, r * 1.5, int(pal.cliff_top), 0.0, -1.0, -1, layer)
	var level := y - 1.45
	for i in 4:
		var span := r * (1.55 - 0.36 * float(i))
		var tall := r * b.randf_range(0.30, 0.42)
		b.vox(core, x + b.randf_range(-0.12, 0.12) * r, level - tall, z + b.randf_range(-0.12, 0.12) * r, span, tall + 0.05, span * 0.92, int(deep[i % deep.size()]), 0.0, 0.0, -1, layer)
		b.vox(core, x + b.randf_range(-0.4, 0.4) * r, level - tall * 1.6, z + b.randf_range(-0.4, 0.4) * r, span * 0.42, tall, span * 0.42, int(deep[(i + 1) % deep.size()]), 0.0, 0.0, -1, layer)
		level -= tall
