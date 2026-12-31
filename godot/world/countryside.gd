extends RefCounted

## Lanes, clearings and cottage gardens of Adventure's open valley. They follow the
## trails and places in track.gd, and stay flush with the floor or ankle-high.
const Bld = preload("res://world/builder.gd")
const Pal = preload("res://world/biome_palette.gd")
const Props = preload("res://world/props.gd")
const Terrain = preload("res://world/terrain_kit.gd")
const Flora = preload("res://world/flora_kit.gd")
const Build = preload("res://world/build_kit.gd")
const SIDES: Array[float] = [-1.0, 1.0]
const MARKERS := {
	"grove": 0x61ffbd, "hamlet": 0xff8079, "ruins": 0xba91ff, "lookout": 0x5edaff,
}
const PAVING := {"nether": Bld.Mat.BRICK, "end": Bld.Mat.PURPUR}
const CLEARING := 4.6
const LANE_STEP := 1.15

static var _key := Vector2i(-1, -1)
static var _lanes: Array[Rect2] = []
static var _rounds: Array[Vector2] = []

## Lane rectangles and clearing centres of the builder's zone.
static func _plan(b: Bld) -> void:
	var key := Vector2i(b.track.get_instance_id() & 0x7fffffff, b.zone_index)
	if key == _key:
		return
	_key = key
	_lanes.clear()
	_rounds.clear()
	for path in b.track.trails:
		if int(path.zone) == b.zone_index:
			_lanes.append(_lane_rect(path))
	for site in b.track.places:
		if int(site.zone) == b.zone_index:
			_rounds.append(Vector2(site.pos.x, site.pos.z))

static func _lane_rect(path: Dictionary) -> Rect2:
	var a: Vector2 = path.a
	var b: Vector2 = path.b
	var half := float(path.width) * 0.5
	var grow := Vector2(0.0, half) if absf(b.x - a.x) > absf(b.y - a.y) else Vector2(half, 0.0)
	return Rect2(a, b - a).abs().grow_individual(grow.x, grow.y, grow.x, grow.y)

## True on a worn lane or a paved clearing, where tall plants would look wrong.
static func on_lane(b: Bld, x: float, z: float) -> bool:
	_plan(b)
	var at := Vector2(x, z)
	for lane in _lanes:
		if lane.grow(0.5).has_point(at):
			return true
	for middle in _rounds:
		if at.distance_squared_to(middle) < 36.0:
			return true
	return false

static func queue_features(b: Bld, pal: Dictionary, work: Array[Callable]) -> void:
	var order := 0
	for path in b.track.trails:
		if int(path.zone) == b.zone_index:
			work.append(_lane.bind(b, path, order, pal))
			order += 1
	for site in b.track.places:
		if int(site.zone) == b.zone_index:
			work.append(_clearing.bind(b, site.pos, str(site.kind), pal))

## The main road, clearings, brooks and earlier lanes already have their own floor.
static func _taken(b: Bld, at: Vector2, order: int) -> bool:
	var road := 3.6 if b.zone_index in b.track.CAMP_ZONES else 5.2
	if absf(at.x - float(b.track.adventure_road_x(at.y))) < road:
		return true
	if absf(float(b.track.brook_offset(at.x, at.y))) > 0.01:
		return true
	for middle in _rounds:
		if at.distance_to(middle) < CLEARING + 0.3:
			return true
	for i in order:
		if _lanes[i].has_point(at):
			return true
	return false

## Trodden earth with scattered stones: quieter than the paved road through the gates.
static func _lane(b: Bld, path: Dictionary, order: int, pal: Dictionary) -> void:
	_plan(b)
	var start: Vector2 = path.a
	var end: Vector2 = path.b
	var width: float = path.width
	var length := start.distance_to(end)
	var along := (end - start) / maxf(length, 0.01)
	var side_step := Vector2(-along.y, along.x)
	var across := absf(along.x) > absf(along.y)
	var paved: int = PAVING.get(b.kind, Bld.Mat.PLAIN)
	var steps := maxi(1, roundi(length / LANE_STEP))
	var slots := maxi(2, roundi(width / 1.55))
	for i in steps:
		var p := start + along * (float(i) + 0.5) * length / float(steps)
		if i % 2 == 0 and not _taken(b, p, order):
			var bed := width + b.randf_range(-0.5, 0.7)
			var long := LANE_STEP * 2.06
			var shift := p + side_step * b.randf_range(-0.25, 0.25)
			# Beds that run across sit a finger higher, so a junction never flickers.
			_slab(b, Bld.Mat.DIRT, shift, Vector2(long, bed) if across else Vector2(bed, long),
				0.056 if across else 0.044, Terrain.dirt_of(b.kind), Bld.Layer.GROUND)
		for j in slots:
			if b.randf() > 0.52:
				continue
			var off := (float(j) + 0.5) * width / float(slots) - width * 0.5 + b.randf_range(-0.25, 0.25)
			var q := p + side_step * off
			if _taken(b, q, order):
				continue
			var size := Vector2(b.randf_range(0.70, 1.25), b.randf_range(0.65, 1.0))
			_slab(b, paved, q, size, b.randf_range(0.068, 0.092), b.pick(pal.path_stones), Bld.Layer.PAVE, b.randf_range(-0.12, 0.12))
	# A visible invitation to turn away from the straight road at each camp.
	if across and minf(absf(start.x), absf(end.x)) < 6.0 and b.zone_index in b.track.CAMP_ZONES:
		var side := signf(start.x + end.x)
		Props.road_arrow(b, 7.6 * side, start.y, Vector2(side, 0.0), true)
		Props.road_arrow(b, 14.8 * side, start.y, Vector2(side, 0.0), true)
		if b.zone_index == 0 and start.y > -50.0:
			_picture_sign(b, side, start.y - 3.6, pal)

## Flat piece whose top lies `lift` above the valley floor.
static func _slab(b: Bld, mat: int, at: Vector2, size: Vector2, lift: float, rgb: int, layer: int, yaw: float = 0.0) -> void:
	b.vox(mat, at.x, Terrain.floor_y(b, at.y) + lift - 0.16, at.y, size.x, 0.16, size.y, rgb, yaw,
		0.0 if mat == Bld.Mat.DIRT else -1.0, -1, layer, _grade(b, at.y))

static func _grade(b: Bld, z: float) -> float:
	return (Terrain.floor_y(b, z + 0.4) - Terrain.floor_y(b, z - 0.4)) / 0.8

# The opening crossroads has two picture signs. A new player can spot the
# woods or houses before reading a place name or opening the map.
static func _picture_sign(b: Bld, side: float, z: float, pal: Dictionary) -> void:
	var x := side * 11.6
	var tint: int = MARKERS.grove if side < 0.0 else MARKERS.hamlet
	b.shade(x, 0.0, z, 4.4, 1.6)
	for s in SIDES:
		b.vox(Bld.Mat.LOG, x + s * 1.7, -0.3, z, 0.34, 4.2, 0.34, 0x6a4528, 0.0, 0.0, 0xb98754)
	b.vox(Bld.Mat.WOOD, x, 1.45, z, 3.9, 2.25, 0.36, int(pal.wood_mid))
	b.vox(Bld.Mat.PLAIN, x, 1.6, z + 0.18, 3.62, 1.95, 0.12, Pal.NAVY, 0.0, 0.0)
	var sign_x := x - side * 0.60
	var front := z + 0.26
	for i in 3:
		b.glow(sign_x, 3.14 - i * 0.27, front, 0.48 + i * 0.54, 0.28, 0.06, tint, 1.35)
	if side < 0.0:
		b.glow(sign_x, 2.28, front, 1.96, 0.30, 0.06, tint, 1.35)
		b.glow(sign_x, 1.83, front, 0.46, 0.45, 0.06, Pal.HONEY, 1.35)
	else:
		b.glow(sign_x, 1.83, front, 1.30, 0.77, 0.06, Pal.WHITE, 1.2)
		b.vox(Bld.Mat.PLAIN, sign_x, 1.83, front + 0.06, 0.44, 0.57, 0.06, Pal.NAVY, 0.0, 0.0)
	for i in range(-2, 3):
		b.glow(x + side * (1.34 - 0.27 * absi(i)), 2.48 + i * 0.27, front, 0.40, 0.29, 0.06, Pal.HONEY, 1.35)

## Round cobbled stop with a glowing compass. Corner motifs tell the four kinds
## apart and leave all four approaches open.
static func _clearing(b: Bld, p: Vector3, kind: String, pal: Dictionary) -> void:
	var accent: int = MARKERS[kind]
	var slope := _grade(b, p.z)
	Terrain.ring_plaza(b, p.x, Terrain.floor_y(b, p.z), p.z, 0.0, CLEARING, pal.path_stones, PAVING.get(b.kind, Bld.Mat.PLAIN), slope)
	for side in SIDES:
		for axis: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			for i in 3:
				var at := Vector2(p.x, p.z) + axis * side * (2.3 + i * 0.55)
				var size := 1.6 - float(i) * 0.55
				_light(b, at, Vector2(0.44, size) if axis.x > 0.0 else Vector2(size, 0.44), 0.115, accent)
	_slab(b, Bld.Mat.PLAIN, Vector2(p.x, p.z), Vector2(3.0, 3.0), 0.10, Pal.NAVY, Bld.Layer.PAVE)
	_light(b, Vector2(p.x, p.z), Vector2(2.6, 2.6), 0.12, accent)
	_slab(b, PAVING.get(b.kind, Bld.Mat.PLAIN), Vector2(p.x, p.z), Vector2(2.1, 2.1), 0.14, int(pal.path_stones[1]), Bld.Layer.PAVE)
	b.light_pool(p.x, p.y, p.z, 4.6, accent, 0.30)
	for sx in SIDES:
		for sz in SIDES:
			var x := p.x + sx * 4.1
			var z := p.z + sz * 4.1
			b.enter(x, b.height_at(x, z), z)
			_motif(b, kind, sx, sz, accent, pal)
			b.leave()

static func _motif(b: Bld, kind: String, sx: float, sz: float, accent: int, pal: Dictionary) -> void:
	match kind:
		"grove":
			if Pal.materials(b.kind).ground == Bld.Mat.GRASS:
				Flora.toadstool(b, 0.2 * sx, 0.0, 0.2 * sz, 1.25)
				Flora.toadstool(b, -0.7 * sx, 0.0, 0.8 * sz, 0.75)
				Flora.fern(b, 0.9 * sx, 0.0, -0.5 * sz, 1.3)
				Flora.flower_patch(b, 0.5 * sx, 0.0, 0.9 * sz, 4, 0.6)
			else:
				for i in 5:
					Terrain.ground_plant(b, b.randf_range(-0.9, 0.9), 0.0, b.randf_range(-0.9, 0.9), pal)
		"hamlet":
			# The light hangs towards the compass on both sides.
			Build.lamp_post(b, 0.0, 0.0, 0.0, b.kind, 1.0, PI if sx > 0.0 else 0.0)
			Build.barrel(b, sx * 0.95, 0.0, sz * 0.2, 0.8)
		"ruins":
			Build.pillar(b, 1.3, b.randf_range(1.9, 2.7), pal)
			b.vox(Bld.Mat.ROCK, sx * 1.15, -0.2, sz * 0.3, 0.8, 0.75, 0.9, b.pick(pal.ruin_stones), b.randf_range(-0.5, 0.5), 0.7)
		"lookout":
			Build.crate(b, 0.0, 0.0, 0.0, 1.15, 0.15 * sx)
			Props.pennant(b, 0.0, 1.1, 0.0, 1.0, accent)

static func _light(b: Bld, at: Vector2, size: Vector2, lift: float, rgb: int) -> void:
	b.box(at.x, Terrain.floor_y(b, at.y) + lift - 0.05, at.y, size.x, 0.05, size.y, rgb, Bld.Layer.GLOW, 0.0, _grade(b, at.y))

## Flower boxes under the front windows and a vegetable bed on the street side.
static func garden(b: Bld, x: float, z: float, w: float, d: float, pal: Dictionary) -> void:
	var green: bool = Pal.materials(b.kind).ground == Bld.Mat.GRASS
	for side in SIDES:
		var px := x + w * 0.30 * side
		var pz := z + d * 0.5 + 0.75
		var y := b.height_at(px, pz)
		b.vox(Bld.Mat.WOOD, px, y - 0.3, pz, 1.8, 0.66, 0.85, int(pal.wood_mid))
		for j in 3:
			var fx := px + (float(j) - 1.0) * 0.55
			if green:
				Flora.flower(b, fx, y + 0.34, pz, b.pick(Flora.FLOWERS), 1.3)
			else:
				Terrain.ground_plant(b, fx, y + 0.36, pz, pal)
	var street := x - signf(x) * (w * 0.5 + 1.35)
	_slab(b, Bld.Mat.DIRT, Vector2(street, z), Vector2(2.1, 4.3), 0.07, 0x7a5233 if green else Terrain.dirt_of(b.kind), Bld.Layer.GROUND)
	for j in 4:
		for side in SIDES:
			var px := street + side * 0.5
			var pz := z + (float(j) - 1.5) * 1.05
			var y := b.height_at(px, pz)
			if not green:
				Terrain.ground_plant(b, px, y, pz, pal)
			elif j % 2 == 0:
				Flora.pumpkin(b, px, y + 0.05, pz, 0.6, side * 0.4)
			else:
				b.vox(Bld.Mat.LEAF, px, y + 0.02, pz, 0.62, 0.40, 0.62, 0x6fae48, 0.4, 0.2, 0xb7e07a, Bld.Layer.LEAVES)
