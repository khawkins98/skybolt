extends RefCounted

## Adventure's wider landscape. Tracks, clearings and collision all share
## world coordinates. Details here are inlaid in the floor or ankle-high.
const Bld = preload("res://world/builder.gd")
const Pal = preload("res://world/biome_palette.gd")
const Props = preload("res://world/props.gd")
const SIDES: Array[float] = [-1.0, 1.0]
const MARKERS := {
	"grove": 0x61ffbd, "hamlet": 0xff8079, "ruins": 0xba91ff, "lookout": 0x5edaff,
}

static func surface(b: Bld, s: Dictionary, pal: Dictionary) -> void:
	var y := (float(s.y0) + float(s.y1)) * 0.5
	var slope := (float(s.y1) - float(s.y0)) / float(s.d)
	# Match the main ground without stamping another central road on each side.
	b.box(s.x, y - 5.0, s.z, s.w, 5.02, s.d, pal.ground_base, Bld.Layer.GROUND, 0.0, slope)
	b.box(s.x, y - 11.0, s.z, s.w, 6.0, s.d, pal.cliff_mid, Bld.Layer.FAR, 0.0, slope)
	# One irregular patch per cell keeps coloured faces from overlapping.
	var cols := maxi(1, floori(s.w / 10.0))
	var rows := maxi(1, floori(s.d / 8.0))
	var cell := Vector2(s.w / cols, s.d / rows)
	for row in rows:
		for col in cols:
			var size := cell * Vector2(b.randf_range(0.35, 0.96), b.randf_range(0.25, 0.96))
			var drift := Vector2(b.randf_range(-0.49, 0.49), b.randf_range(-0.49, 0.49))
			var offset := Vector2(col + 0.5, row + 0.5) * cell + drift * (cell - size) - Vector2(s.w, s.d) * 0.5
			b.box(s.x + offset.x, y + offset.y * slope + 0.01, s.z + offset.y,
				size.x, 0.025, size.y, b.pick(pal.ground_patches), Bld.Layer.GROUND, 0.0, slope)

# Country paths can cross several terrain sections. Split the thin paving
# precisely at changes of grade to keep it flush even on a steep descent.
static func _inlay(b: Bld, x: float, z: float, width: float, depth: float, height: float,
		color: int, layer := Bld.Layer.PAVE) -> void:
	var low := z - depth * 0.5
	var high := z + depth * 0.5
	while low < high - 0.0001:
		var end := minf(high, (floorf(low / 40.0) + 1.0) * 40.0)
		var y0 := b.height_at(0.0, low)
		var y1 := b.height_at(0.0, end)
		b.box(x, (y0 + y1) * 0.5 + height - 0.05, (low + end) * 0.5,
			width, 0.05, end - low, color, layer, 0.0, (y1 - y0) / (end - low))
		low = end

static func queue_features(b: Bld, pal: Dictionary, work: Array[Callable]) -> void:
	for path in b.track.trails:
		if int(path.zone) == b.zone_index:
			work.append(_trail.bind(b, path, pal))
	for site in b.track.places:
		if int(site.zone) == b.zone_index:
			work.append(_clearing.bind(b, site.pos, site.kind, pal))

static func _trail(b: Bld, path: Dictionary, pal: Dictionary) -> void:
	var start: Vector2 = path.a
	var end: Vector2 = path.b
	var center := (start + end) * 0.5
	var delta := (end - start).abs()
	var across := delta.x > delta.y
	var width: float = path.width
	var size := Vector2(delta.x, width) if across else Vector2(width, delta.y)
	var tint := 0xc98d54
	if b.kind == "nether":
		tint = 0xc2794a
	elif b.kind == "end":
		tint = 0x99779d
	# Different heights for the two directions prevent flicker at junctions.
	var top := 0.058 if across else 0.078
	_inlay(b, center.x, center.y, size.x, size.y, top, tint)
	var length := delta.x + delta.y
	var steps := maxi(1, floori(length / 3.5))
	for i in steps:
		var p := start.lerp(end, (float(i) + 0.5) / float(steps))
		var strip := length / float(steps)
		var shift := b.randf_range(-0.35, 0.35)
		var tile := Vector2(strip * 0.98, width * 0.77) if across else Vector2(width * 0.77, strip * 0.98)
		p += Vector2(0, shift) if across else Vector2(shift, 0)
		_inlay(b, p.x, p.y, tile.x, tile.y, top + 0.009, b.pick([0xe5b371, 0xe7be89, 0xd8a968]) if b.kind != "end" else b.pick(pal.path_stones))
	# A visible invitation to turn away from the straight road at each camp.
	if across and minf(absf(start.x), absf(end.x)) < 6.0 and b.track.camp_index(center.y) >= 0:
		var side := signf(center.x)
		Props.road_arrow(b, 7.6 * side, center.y, Vector2(side, 0.0), true)
		Props.road_arrow(b, 14.8 * side, center.y, Vector2(side, 0.0), true)
		if b.zone_index == 0 and center.y > -50:
			_signpost(b, side, center.y - 3.6, pal)

# The opening crossroads has two picture signs. A new player can spot the
# woods or houses before reading a place name or opening the map.
static func _signpost(b: Bld, side: float, z: float, pal: Dictionary) -> void:
	var x := side * 11.6
	var color: int = MARKERS.grove if side < 0 else MARKERS.hamlet
	b.box(x, 0, z, 0.35, 3.4, 0.35, pal.wood_dark)
	b.box(x, 1.45, z, 3.9, 2.25, 0.36, pal.wood_mid)
	b.box(x, 1.6, z + 0.18, 3.62, 1.95, 0.12, Pal.NAVY)
	var sign_x := x - side * 0.60
	var front := z + 0.26
	for i in 3:
		b.box(sign_x, 3.14 - i * 0.27, front, 0.48 + i * 0.54, 0.28, 0.06, color, Bld.Layer.GLOW)
	if side < 0:
		b.box(sign_x, 2.28, front, 1.96, 0.30, 0.06, color, Bld.Layer.GLOW)
		b.box(sign_x, 1.83, front, 0.46, 0.45, 0.06, Pal.HONEY, Bld.Layer.GLOW)
	else:
		b.box(sign_x, 1.83, front, 1.30, 0.77, 0.06, Pal.WHITE, Bld.Layer.GLOW)
		b.box(sign_x, 1.83, front + 0.06, 0.44, 0.57, 0.06, Pal.NAVY)
	for i in range(-2, 3):
		b.box(x + side * (1.34 - 0.27 * absi(i)), 2.48 + i * 0.27, front,
			0.40, 0.29, 0.06, Pal.HONEY, Bld.Layer.GLOW)

static func _clearing(b: Bld, p: Vector3, kind: String, pal: Dictionary) -> void:
	var accent: int = MARKERS[kind]
	# A stepped octagonal mosaic, with a matching compass at the centre.
	var stone := int(pal.kerb_stone)
	var pavement := int(pal.path_stones[1])
	_inlay(b, p.x, p.z, 7.4, 7.4, 0.101, stone)
	_inlay(b, p.x, p.z, 9.2, 4.8, 0.106, stone)
	_inlay(b, p.x, p.z, 4.8, 9.2, 0.111, stone)
	_inlay(b, p.x, p.z, 6.7, 6.7, 0.119, pavement)
	_inlay(b, p.x, p.z, 8.5, 4.1, 0.125, pavement)
	_inlay(b, p.x, p.z, 4.1, 8.5, 0.131, pavement)
	for side in SIDES:
		for axis in [Vector2.RIGHT, Vector2.UP]:
			for i in 3:
				var pos: Vector2 = Vector2(p.x, p.z) + axis * side * (2.5 + i * 0.55)
				var size := 1.6 - float(i) * 0.55
				_inlay(b, pos.x, pos.y, 0.5 if axis.x else size, size if axis.x else 0.5, 0.149, accent, Bld.Layer.GLOW)
	_inlay(b, p.x, p.z, 3.8, 3.8, 0.155, Pal.NAVY)
	_inlay(b, p.x, p.z, 3.3, 3.3, 0.163, accent, Bld.Layer.GLOW)
	_inlay(b, p.x, p.z, 2.8, 2.8, 0.171, stone)
	# Keep all four approaches open. Each stop has its own corner motifs.
	for sx in SIDES:
		for sz in SIDES:
			var x := p.x + sx * 4.0
			var z := p.z + sz * 4.0
			var y := b.height_at(x, z)
			match kind:
				"grove":
					_inlay(b, x, z, 2.5, 2.5, 0.116, pal.ruin_moss, Bld.Layer.GROUND)
					for i in 7:
						var px := x + b.randf_range(-1.0, 1.0)
						var pz := z + b.randf_range(-1.0, 1.0)
						Props.ground_clutter(b, px, b.height_at(px, pz) + 0.1, pz, pal, b.kind)
				"hamlet":
					Props.dungeon_lamp(b, x, y, z, pal, b.kind, 1.15)
					Props.barrel(b, x + sx * 0.8, y, z, 0.8)
				"ruins":
					Props.pillar(b, x, y, z, 1.4, b.randf_range(1.5, 2.2), 1.4, pal, b.kind, 0.3)
					b.box(x + sx * 0.9, y - 0.12, z, 0.62, 0.55, 0.86, pal.ruin_moss)
				"lookout":
					b.box(x, y - 0.24, z, 1.52, 0.86, 1.52, pal.wood_dark)
					b.box(x, y + 0.6, z, 1.66, 0.22, 1.66, pal.wood_mid)
					Props.pennant(b, x, y + 0.82, z, 1.0, accent)

# Dress the cottages along the outer streets. Doorways and trails stay clear.
static func garden(b: Bld, x: float, z: float, w: float, d: float, pal: Dictionary) -> void:
	var flower := b.pick([0xff6079, 0xffc225, 0xfff5dc, 0xff75ec])
	var leaf := 0x388b3e
	if b.kind == "nether" or b.kind == "end":
		flower = pal.accent_glow
		leaf = pal.ruin_moss
	for side in SIDES:
		var px := x + w * 0.30 * side
		var pz := z + d * 0.5 + 0.85
		var y := b.height_at(px, pz)
		b.box(px, y - 0.22, pz, 1.88, 0.58, 1.0, pal.wood_mid)
		b.box(px, y + 0.34, pz, 1.98, 0.16, 1.08, pal.wood_dark)
		for j in 3:
			var fx := px + (j - 1) * 0.57
			b.box(fx, y + 0.49, pz, 0.54, 0.30, 0.65, leaf, Bld.Layer.LEAVES)
			b.box(fx, y + 0.77, pz, 0.31, b.randf_range(0.15, 0.36), 0.31, flower, Bld.Layer.GLOW)
	var into_street := -signf(x)
	var patch := x + into_street * (w * 0.5 + 1.35)
	_inlay(b, patch, z, 2.1, 4.3, 0.066, pal.wood_dark, Bld.Layer.GROUND)
	for j in 4:
		var pz := z + (j - 1.5) * 1.05
		for side in SIDES:
			var px := patch + side * 0.50
			var y := b.height_at(px, pz)
			if b.kind == "village" and j % 2 == 0:
				Props.pumpkin(b, px, y + 0.05, pz, 0.67)
			else:
				b.box(px, y + 0.04, pz, 0.57, 0.32, 0.86, leaf, Bld.Layer.LEAVES)
				b.box(px, y + 0.24, pz, 0.80, 0.22, 0.48, pal.ruin_moss, Bld.Layer.LEAVES)
