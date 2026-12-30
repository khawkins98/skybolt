extends RefCounted

## Fortress, temple and stage-gate architecture for the Dungeons world style.
## Kits build in a local frame opened with b.enter(): front faces +Z, ground is y = 0.

const Pal = preload("res://world/biome_palette.gd")
const Bld = preload("res://world/builder.gd")
const Flora = preload("res://world/flora_kit.gd")
const Build = preload("res://world/build_kit.gd")
const SIDES: Array[float] = [-1.0, 1.0]
const GOLD := 0xf0b92f
const BLACKSTONE := [0x40363f, 0x4c414b, 0x352c35]
const NETHERBRICK := [0x4f262b, 0x5b2e33, 0x431f25]
const PURPUR := [0xa57db0, 0x946c9f, 0xb790c1]
const OBSIDIAN := [0x2b2140, 0x352a4e, 0x231a35]

# --- Nether: blackstone, nether brick and gilded trim ---

## Square bastion tower with corbelled battlements and an iron chain down the front.
static func bastion_tower(b: Bld, w: float, h: float, drop: float = 0.0, lit: bool = true) -> void:
	b.shade(0.0, 0.0, 0.0, w + 2.4, w + 2.4)
	b.vox(Bld.Mat.BRICK, 0.0, -1.2 - drop, 0.0, w + 0.7, 2.6 + drop, w + 0.7, BLACKSTONE[2])
	b.vox(Bld.Mat.BRICK, 0.0, 1.3, 0.0, w, h - 2.0, w, NETHERBRICK[0])
	for sx in SIDES:
		for sz in SIDES:
			b.vox(Bld.Mat.BRICK, sx * w * 0.44, 1.3, sz * w * 0.44, w * 0.20, h - 2.0, w * 0.20, BLACKSTONE[0])
	b.vox(Bld.Mat.BRICK, 0.0, h - 1.15, 0.0, w + 0.5, 0.55, w + 0.5, BLACKSTONE[1])
	b.vox(Bld.Mat.BRICK, 0.0, h - 0.65, 0.0, w + 1.0, 0.70, w + 1.0, BLACKSTONE[0])
	battlement(b, w + 1.0, h)
	b.vox(Bld.Mat.METAL, 0.0, h * 0.42, w * 0.5 + 0.02, w * 0.34, 0.20, 0.14, GOLD)
	b.vox(Bld.Mat.METAL, 0.0, h * 0.70, w * 0.5 + 0.02, w * 0.34, 0.20, 0.14, GOLD)
	b.glow(0.0, h * 0.42 + 0.2, w * 0.5 - 0.04, w * 0.22, h * 0.28 - 0.2, 0.12, 0xff8a34, 1.35, Bld.Shine.PULSE)
	b.glow(w * 0.5 - 0.04, h * 0.42 + 0.2, 0.0, 0.12, h * 0.28 - 0.2, w * 0.22, 0xff8a34, 1.35, Bld.Shine.PULSE)
	for bar in [-0.5, 0.5]:
		b.vox(Bld.Mat.PLAIN, bar * w * 0.13, h * 0.42, w * 0.5 + 0.04, 0.10, h * 0.28, 0.10, 0x2c2630, 0.0, 0.0)
		b.vox(Bld.Mat.PLAIN, w * 0.5 + 0.04, h * 0.42, bar * w * 0.13, 0.10, h * 0.28, 0.10, 0x2c2630, 0.0, 0.0)
	Build.chain(b, w * 0.40, h - 0.7, w * 0.5 + 0.62, h * 0.46)
	if lit:
		Build.fire(b, 0.0, h - 0.02, 0.0, w * 0.26)

static func battlement(b: Bld, w: float, y: float, tones: Array = BLACKSTONE) -> void:
	var teeth := maxi(2, int(w / 1.7))
	for i in teeth:
		var off := (float(i) / float(teeth - 1) - 0.5) * (w - 0.8)
		for face in SIDES:
			b.vox(Bld.Mat.BRICK, off, y, face * (w * 0.5 - 0.35), 0.82, 0.95, 0.72, int(tones[i % 3]))
			if i > 0 and i < teeth - 1:
				b.vox(Bld.Mat.BRICK, face * (w * 0.5 - 0.35), y, off, 0.72, 0.95, 0.82, int(tones[(i + 1) % 3]))

## Gilded arch with a raised iron portcullis between two bastion towers. `spring`
## and `rise` set the clear opening.
static func nether_gate(b: Bld, half: float, spring: float, rise: float) -> void:
	var tower := 3.6
	var top := spring + rise
	for s in SIDES:
		b.enter(s * (half + tower * 0.5), 0.0, 0.0)
		bastion_tower(b, tower, top + 3.4)
		b.leave()
		for i in int(spring / 0.95):
			b.vox(Bld.Mat.METAL, s * (half - 0.05), float(i) * 0.95, 0.0, 0.62, 0.90, 2.3, GOLD if i % 2 == 0 else 0xd89a24)
		Build.chain(b, s * half * 0.72, top + 0.2, 1.5, 2.2)
	Build.arch(b, 0.0, spring, 0.0, half * 2.0 - 0.5, rise, 0.72, 2.4, Bld.Mat.METAL, [GOLD, 0xd89a24], 0xffd45a)
	_arch_spandrel(b, half, spring, rise, 2.0, top + 1.0, NETHERBRICK)
	b.vox(Bld.Mat.BRICK, 0.0, top + 0.9, 0.0, half * 2.0, 0.9, 2.6, BLACKSTONE[0])
	for i in int(half * 2.0 / 1.9):
		b.vox(Bld.Mat.BRICK, (float(i) + 0.5) * 1.9 - half, top + 1.75, 0.0, 1.05, 0.95, 2.5, BLACKSTONE[i % 3])
	# Portcullis stays fully raised: only its teeth show below the crown.
	var bars := int(half * 1.1)
	for i in bars:
		var off := (float(i) - float(bars - 1) * 0.5) * 1.35
		var crown := spring + rise * sqrt(maxf(0.0, 1.0 - pow(off / half, 2.0)))
		b.vox(Bld.Mat.PLAIN, off, crown - 0.62, 0.0, 0.20, 1.2, 0.20, 0x39343f, 0.0, 0.0)
		b.vox_turned(Bld.Mat.PLAIN, Vector3(off, crown - 0.66, 0.0), Vector3(0.24, 0.24, 0.18), 0x39343f, Basis(Vector3.BACK, PI * 0.25), 0.0)

## Masonry that fills the corners between an elliptical arch and a flat parapet.
static func _arch_spandrel(b: Bld, half: float, spring: float, rise: float, depth: float, top: float, tones: Array, mat: int = Bld.Mat.BRICK) -> void:
	var steps := maxi(8, int(half * 1.5))
	var w := half * 2.0 / float(steps)
	for i in steps:
		var x := (float(i) + 0.5) * w - half
		var under := spring + (rise + 0.42) * sqrt(maxf(0.0, 1.0 - pow(x / half, 2.0)))
		if top - under > 0.05:
			b.vox(mat, x, under, 0.0, w + 0.01, top - under, depth, int(tones[i % tones.size()]))

## Arched deck side seen from below: piers, voussoirs and shadowed vaults over lava.
static func bridge_side(b: Bld, x: float, z: float, y: float, length: float, side: float, depth: float) -> void:
	b.enter(x, y, z, side * PI * 0.5)
	b.vox(Bld.Mat.BRICK, 0.0, -depth, -0.55, length, depth - 1.5, 0.5, 0x3a2a30)
	for s in SIDES:
		b.vox(Bld.Mat.BRICK, s * length * 0.5, -depth, 0.25, 2.2, depth - 0.05, 1.5, 0x8d8389)
		b.vox(Bld.Mat.BRICK, s * length * 0.5, -1.9, 0.30, 2.5, 0.45, 1.7, BLACKSTONE[0])
	var span := length - 2.2
	Build.arch(b, 0.0, -depth * 0.68, 0.30, span - 1.0, depth * 0.42, 0.55, 1.1, Bld.Mat.BRICK, [0x978c94, 0x857b84])
	b.vox(Bld.Mat.BRICK, 0.0, -1.62, 0.12, length, 1.55, 0.9, 0x857b84)
	b.glow(0.0, -depth + 0.1, -0.18, span - 0.6, 1.3, 0.10, 0xff6a1c, 0.75)
	b.leave()

## Low blackstone parapet with capped posts, following the slope of the road.
static func parapet(b: Bld, x: float, z: float, y: float, length: float, slope: float, tones: Array = BLACKSTONE, mat: int = Bld.Mat.BRICK, post: bool = true) -> void:
	b.vox(mat, x, y - 0.35, z, 0.92, 1.15, length, int(tones[0]), 0.0, -1.0, -1, Bld.Layer.SOLID, slope)
	b.vox(mat, x, y + 0.76, z, 1.12, 0.26, length + 0.02, int(tones[1]), 0.0, -1.0, -1, Bld.Layer.SOLID, slope)
	if post:
		b.vox(mat, x, y - 0.4, z, 1.34, 1.70, 1.34, int(tones[1]))
		b.vox(mat, x, y + 1.26, z, 1.50, 0.24, 1.50, int(tones[0]))

## Flush iron grate above glowing lava. Everything stays within a boot's height of the road.
static func lava_grate(b: Bld, x: float, z: float, w: float, d: float) -> void:
	# The slab under it is straight between track sections, so fit the grate to its ends.
	var y_far := b.height_at(x, z - d * 0.5)
	var y_near := b.height_at(x, z + d * 0.5)
	var y := (y_far + y_near) * 0.5 + 0.05
	var slope := (y_near - y_far) / d
	b.liquid(x, y - 0.26, z, w, 0.28, d, 0xff8126, true, Vector2(0.0, 0.5), 0.0, slope)
	for s in SIDES:
		b.vox(Bld.Mat.BRICK, x + s * (w * 0.5 + 0.16), y - 0.26, z, 0.42, 0.33, d + 0.6, BLACKSTONE[1], 0.0, -1.0, -1, Bld.Layer.PAVE, slope)
		b.vox(Bld.Mat.BRICK, x, y - 0.26 + s * d * 0.5 * slope, z + s * (d * 0.5 + 0.14), w, 0.33, 0.40, BLACKSTONE[1], 0.0, -1.0, -1, Bld.Layer.PAVE)
	for i in int(d / 1.15):
		var dz := (float(i) + 0.5) * 1.15 - d * 0.5
		b.vox(Bld.Mat.PLAIN, x, y - 0.06 + dz * slope, z + dz, w, 0.11, 0.17, 0x3f3843, 0.0, 0.0, -1, Bld.Layer.PAVE)
	b.light_pool(x, y, z, maxf(w, d) * 0.72, 0xff7a26, 0.42)
	b.motes(Bld.Mote.EMBER, Vector3(x, y, z), Vector3(w * 0.4, 0.0, d * 0.45), int(d * 0.7), 0.10, [0xffb84a, 0xff7a2a], 2.8, 0.6)

## A trench of running lava across the whole road: iron bars over the shoulders, a
## basalt deck with gilded parapets on the road. Its walkable top is level with the floor.
static func magma_crossing(b: Bld, z: float, road_x: float, half_w: float, pal: Dictionary) -> void:
	var span := 4.0
	var y := b.height_at(0.0, z)
	var slope := (b.height_at(0.0, z + 2.6) - b.height_at(0.0, z - 2.6)) / 5.2
	b.liquid(0.0, y - 1.25, z, half_w * 2.0, 0.55, span + 0.3, int(pal.water_col), true, Vector2(2.2, 0.0), 0.0, slope)
	var deck := 5.6
	for s in SIDES:
		var lip := s * (span * 0.5 + 0.2)
		b.vox(Bld.Mat.BRICK, 0.0, y - 1.5 + lip * slope, z + lip, half_w * 2.0, 1.56, 0.62, BLACKSTONE[1], 0.0, -1.0, -1, Bld.Layer.PAVE)
		var edge := road_x + s * deck
		# Bars run from the deck's parapet to the retaining wall at the rim.
		var reach := half_w - absf(edge)
		var bars := int(reach / 0.95)
		for i in bars:
			var bx := edge + s * (0.9 + float(i) * 0.95)
			if absf(bx) < half_w - 0.3:
				b.vox(Bld.Mat.PLAIN, bx, y - 0.10, z, 0.20, 0.13, span + 0.2, 0x3b3440, 0.0, 0.0, -1, Bld.Layer.PAVE, slope)
		for dz: float in [-1.15, 0.0, 1.15]:
			b.vox(Bld.Mat.PLAIN, edge + s * reach * 0.5, y - 0.13 + dz * slope, z + dz, reach, 0.13, 0.18, 0x3b3440, 0.0, 0.0, -1, Bld.Layer.PAVE)
		parapet(b, edge, z, y, span + 1.8, slope, BLACKSTONE, Bld.Mat.BRICK, false)
		for end in SIDES:
			var ez := z + end * (span * 0.5 + 0.9)
			var ey := y + (ez - z) * slope
			b.vox(Bld.Mat.BRICK, edge, ey - 0.4, ez, 1.36, 1.85, 1.36, BLACKSTONE[0])
			b.vox(Bld.Mat.METAL, edge, ey + 1.42, ez, 1.52, 0.24, 1.52, GOLD)
			Build.brazier(b, edge, ey + 1.62, ez, 0.72)
		for i in 3:
			b.light_pool(edge + s * (1.8 + float(i) * 3.4), y, z, 4.2, 0xff7a26, 0.34)
	for ix in 9:
		for iz in 4:
			b.vox(Bld.Mat.BRICK, road_x + (float(ix) - 4.0) * 1.2, y - 0.26 + (float(iz) - 1.5) * 1.15 * slope, z + (float(iz) - 1.5) * 1.15, 1.17, 0.30, 1.12,
				b.pick([0x9b9094, 0x8d8287, 0xa89da0]), 0.0, -1.0, -1, Bld.Layer.PAVE, slope)
	b.add_light(Vector3(road_x - 8.0, y + 1.4, z), 0xff7a2c, 1.5, 11.0)
	b.motes(Bld.Mote.EMBER, Vector3(0.0, y - 0.4, z), Vector3(half_w, 0.0, 1.8), 34, 0.13, [0xffb84a, 0xff7a2a, 0xffd87a], 4.5, 0.9)

## Clustered basalt columns, the Nether's version of a rock outcrop.
static func basalt_stack(b: Bld, w: float, h: float, d: float, drop: float = 0.0) -> void:
	b.shade(0.0, 0.0, 0.0, w + 2.0, d + 2.0)
	var nx := maxi(2, roundi(w / 2.1))
	var nz := maxi(2, roundi(d / 2.1))
	for ix in nx:
		for iz in nz:
			var tall := h * b.randf_range(0.56, 1.0)
			b.vox(Bld.Mat.COLUMN, (float(ix) + 0.5) * w / float(nx) - w * 0.5, -1.0 - drop, (float(iz) + 0.5) * d / float(nz) - d * 0.5,
				w / float(nx) - 0.05, tall + 1.0 + drop, d / float(nz) - 0.05, b.pick([0x564b55, 0x655a63, 0x4a4049]))
	b.glow(0.0, 0.0, 0.0, w * 0.80, h * 0.36, d * 0.80, 0xff6a1c, 1.0, Bld.Shine.PULSE)

## Solid gilded bastion block for the tall fortress walls beside the race.
static func bastion_keep(b: Bld, w: float, h: float, d: float, drop: float = 0.0) -> void:
	b.shade(0.0, 0.0, 0.0, w + 2.2, d + 2.2)
	b.vox(Bld.Mat.BRICK, 0.0, -1.2 - drop, 0.0, w, 3.0 + drop, d, BLACKSTONE[2])
	b.vox(Bld.Mat.BRICK, 0.0, 1.7, 0.0, w - 0.5, h - 2.8, d - 0.5, NETHERBRICK[0])
	b.vox(Bld.Mat.BRICK, 0.0, h - 1.2, 0.0, w, 1.2, d, BLACKSTONE[0])
	for s in SIDES:
		for i in 3:
			b.vox(Bld.Mat.BRICK, s * (w * 0.5 - 0.22), 0.0, (float(i) - 1.0) * d * 0.40, 0.55, h - 0.8, 1.3, BLACKSTONE[1])
			b.vox(Bld.Mat.METAL, s * (w * 0.5 + 0.03), h * 0.62, (float(i) - 1.0) * d * 0.40, 0.12, 0.66, 0.66, GOLD)
		for i in 2:
			b.glow(s * (w * 0.5 - 0.26), h * 0.40, (float(i) - 0.5) * d * 0.40, 0.14, h * 0.20, 1.0, 0xff8a34, 1.3, Bld.Shine.PULSE)
		for i in int(d / 1.9):
			b.vox(Bld.Mat.BRICK, s * (w * 0.5 - 0.35), h - 0.04, (float(i) + 0.5) * 1.9 - d * 0.5, 0.70, 0.90, 1.05, BLACKSTONE[i % 3])

## Nether brick fortress hanging in the sky. The deck is level with y = 0, its
## long side runs along X, and both walkways stay clear for the piglin patrol.
static func floating_fortress(b: Bld, length: float, width: float) -> void:
	b.vox(Bld.Mat.BRICK, 0.0, -1.1, 0.0, length, 1.1, width, NETHERBRICK[1], 0.0, 0.0)
	b.vox(Bld.Mat.BRICK, 0.0, -1.75, 0.0, length + 1.2, 0.8, width + 1.2, BLACKSTONE[0])
	for s in SIDES:
		b.vox(Bld.Mat.METAL, 0.0, -0.72, s * (width * 0.5 + 0.06), length, 0.24, 0.16, GOLD)
		var teeth := int(length / 2.1)
		for i in teeth:
			b.vox(Bld.Mat.BRICK, (float(i) + 0.5) * length / float(teeth) - length * 0.5, -0.05, s * (width * 0.5 - 0.3), 1.15, 0.95, 0.62, BLACKSTONE[i % 3])
	# Hanging piers read as a broken-off piece of a bigger fortress.
	var piers := maxi(3, int(length / 7.0))
	for i in piers:
		var x := (float(i) + 0.5) * length / float(piers) - length * 0.5
		var middle := 1.0 - absf(x) / (length * 0.5)
		var level := -1.7
		for j in 3:
			var tall := b.randf_range(1.5, 2.4) + middle * 1.6
			var fit := 0.94 - float(j) * 0.27
			b.vox(Bld.Mat.BRICK, x + b.randf_range(-0.2, 0.2), level - tall, 0.0, length / float(piers) * fit, tall + 0.05, width * fit, NETHERBRICK[(i + j) % 3])
			level -= tall
		if i % 2 == 0:
			b.glow(x, level - 3.4, 0.0, 0.42, 4.6, 0.42, 0xff7a22, 1.5, Bld.Shine.FLAME)
			b.motes(Bld.Mote.EMBER, Vector3(x, level - 5.4, 0.0), Vector3(1.2, 1.5, 1.2), 7, 0.15, [0xffb84a, 0xff7a2a], 3.0, 0.7)
	# A roofed hall down the middle with glowing windows on both long sides.
	var hall := length * 0.42
	var deep := maxf(2.2, width - 6.6)
	b.vox(Bld.Mat.BRICK, 0.0, 0.0, 0.0, hall, 4.0, deep, NETHERBRICK[0])
	b.vox(Bld.Mat.BRICK, 0.0, 4.0, 0.0, hall + 0.7, 0.6, deep + 0.7, BLACKSTONE[0])
	b.vox(Bld.Mat.BRICK, 0.0, 4.55, 0.0, hall * 0.82, 0.8, deep * 0.62, NETHERBRICK[2])
	var windows := maxi(2, int(hall / 3.2))
	for s in SIDES:
		for i in windows:
			var x := (float(i) + 0.5) * hall / float(windows) - hall * 0.5
			b.glow(x, 1.1, s * (deep * 0.5 + 0.02), 0.95, 1.9, 0.10, 0xff8a34, 1.4, Bld.Shine.PULSE)
			b.vox(Bld.Mat.PLAIN, x, 1.0, s * (deep * 0.5 + 0.10), 0.13, 2.1, 0.10, 0x2c2630, 0.0, 0.0)
	for s in SIDES:
		b.enter(s * (length * 0.5 + 1.0), 0.0, 0.0)
		bastion_tower(b, 3.4, 8.2, 3.2)
		b.leave()

# --- The End: purpur temples, obsidian and crystals ---

## Obsidian pillar crowned by a caged End crystal and its beacon.
static func crystal_spire(b: Bld, w: float, h: float, s: float = 1.0, drop: float = 0.0, far: bool = false) -> void:
	var layer: int = Bld.Layer.FAR if far else Bld.Layer.SOLID
	if not far:
		b.shade(0.0, 0.0, 0.0, w + 2.0, w + 2.0)
	b.vox(Bld.Mat.OBSIDIAN, 0.0, -1.0 - drop, 0.0, w * 0.86, h + 1.0 + drop, w * 0.86, OBSIDIAN[0], 0.0, 0.0, -1, layer)
	for i in 8:
		var ang := float(i) * TAU / 8.0
		b.vox(Bld.Mat.OBSIDIAN, cos(ang) * w * 0.36, -1.0 - drop, sin(ang) * w * 0.36, w * 0.34, 1.0 + drop + h * b.randf_range(0.62, 0.97), w * 0.34, b.pick(OBSIDIAN), 0.0, 0.0, -1, layer)
	b.vox(Bld.Mat.PURPUR, 0.0, h - 0.05, 0.0, w * 0.80, 0.34, w * 0.80, PURPUR[0], 0.0, -1.0, -1, layer)
	for sx in SIDES:
		for sz in SIDES:
			b.glow(sx * w * 0.32, h + 0.28, sz * w * 0.32, 0.16 * s, 0.85 * s, 0.16 * s, 0xfff2df, 1.8)
	crystal(b, 0.0, h + 1.75 * s, 0.0, s)
	b.beam(0.0, h + 2.4 * s, 0.0, 0.62 * s, 22.0, 0xd86aff)

## Nested tilted cubes read as a faceted gem from both cameras.
static func crystal(b: Bld, x: float, y: float, z: float, s: float) -> void:
	var tilt := Basis(Vector3(1.0, 0.0, -1.0).normalized(), 0.9553)
	for ring in 2:
		var turn := Basis(Vector3.UP, float(ring) * PI / 3.0) * tilt
		b.vox_turned(Bld.Mat.OBSIDIAN, Vector3(x, y, z), Vector3.ONE * (1.28 - 0.18 * float(ring)) * s, [0xe07cff, 0xf3b0ff][ring], turn, 0.0, 0xff8cff)
	b.glow(x, y - 0.42 * s, z, 0.84 * s, 0.84 * s, 0.84 * s, 0xff9cff, 2.1, Bld.Shine.PULSE, PI * 0.25)
	b.motes(Bld.Mote.SPARKLE, Vector3(x, y - 0.6 * s, z), Vector3(1.4, 0.8, 1.4) * s, 9, 0.13, [0xff9cff, 0xd070ff, 0xfff0ff], 2.4, 0.8)

static func column(b: Bld, x: float, z: float, h: float, w: float = 1.25, broken: bool = false) -> void:
	b.vox(Bld.Mat.PURPUR, x, -0.4, z, w + 0.35, 0.85, w + 0.35, PURPUR[1])
	b.vox(Bld.Mat.PURPUR, x, 0.42, z, w, h - (0.0 if broken else 0.95), w, PURPUR[0])
	if not broken:
		b.vox(Bld.Mat.PURPUR, x, h - 0.55, z, w + 0.35, 0.55, w + 0.35, PURPUR[2])

## Post-and-lintel purpur arch. A broken one loses a column's worth of beam.
static func colonnade(b: Bld, span: float, h: float, broken: bool = false) -> void:
	b.shade(0.0, 0.0, 0.0, span + 4.0, 3.4)
	column(b, -span * 0.5, 0.0, h)
	column(b, span * 0.5, 0.0, h * (0.62 if broken else 1.0), 1.25, broken)
	if broken:
		b.vox(Bld.Mat.PURPUR, -span * 0.27, h, 0.0, span * 0.62, 0.80, 1.45, PURPUR[1])
		b.vox(Bld.Mat.PURPUR, -span * 0.40, h + 0.78, 0.0, span * 0.32, 0.55, 1.2, PURPUR[2])
		b.vox(Bld.Mat.PURPUR, span * 0.24, -0.1, 0.9, 1.5, 0.75, 1.0, PURPUR[0], 0.5)
		return
	b.vox(Bld.Mat.PURPUR, 0.0, h, 0.0, span + 2.0, 0.80, 1.45, PURPUR[1])
	b.vox(Bld.Mat.PURPUR, 0.0, h + 0.78, 0.0, span + 2.5, 0.42, 1.75, PURPUR[2])
	b.vox(Bld.Mat.PURPUR, 0.0, h + 1.18, 0.0, span * 0.62, 0.55, 1.35, PURPUR[0])
	b.glow(0.0, h + 0.12, 0.76, 0.52, 0.52, 0.10, 0xf08cff, 1.5, Bld.Shine.PULSE, 0.0)

## Stepped temple: broad stairs, colonnade, pediment and a violet rune in the gable.
static func temple(b: Bld, w: float, d: float, h: float) -> void:
	b.shade(0.0, 0.0, 0.0, w + 5.0, d + 5.0)
	for i in 4:
		b.vox(Bld.Mat.PURPUR, 0.0, -1.0 + 0.5 * float(i), 1.6 - 0.55 * float(i), w + 4.2 - 1.05 * float(i), 1.02, d + 5.2 - 1.25 * float(i), PURPUR[(i + 1) % 3])
	b.enter(0.0, 1.5, 0.0)
	for s in SIDES:
		for i in 3:
			column(b, s * (w * 0.5 - 0.7), (float(i) - 1.0) * (d * 0.5 - 0.7), h)
	for s in SIDES:
		column(b, s * w * 0.17, -d * 0.5 + 0.7, h)
		b.vox(Bld.Mat.PURPUR, s * (w * 0.5 - 0.7), h, 0.0, 1.6, 0.85, d + 0.5, PURPUR[1])
		b.vox(Bld.Mat.PURPUR, 0.0, h, s * (d * 0.5 - 0.7), w + 0.5, 0.85, 1.6, PURPUR[1])
	# Ridge along Z puts the stepped pediment over the stairs.
	var steps := 6
	for i in steps:
		var t := float(i) / float(steps)
		b.vox(Bld.Mat.PURPUR, 0.0, h + 0.80 + float(i) * 0.52, 0.0, (w + 1.8) * (1.0 - t * 0.92), 0.55, d + 1.6 - 0.1 * float(i), PURPUR[(i + 2) % 3])
	b.vox(Bld.Mat.PURPUR, 0.0, h + 1.2, d * 0.5 + 0.55, w * 0.5, 1.4, 0.7, PURPUR[1])
	b.glow(0.0, h + 1.45, d * 0.5 + 0.86, 0.92, 0.92, 0.12, 0xf08cff, 1.7, Bld.Shine.PULSE)
	b.glow(0.0, 0.35, -d * 0.18, 1.0, 1.0, 1.0, 0xf08cff, 1.7, Bld.Shine.PULSE, PI * 0.25)
	b.light_pool(0.0, 0.0, 0.0, w * 0.7, 0xd070ff, 0.55)
	b.leave()

## Magenta inlay carved into the floor: square spirals, brackets and dots.
static func rune(b: Bld, x: float, y: float, z: float, s: float, which: int, slope: float = 0.0) -> void:
	var tone := 0xd77ae6
	var strokes: Array
	match which % 3:
		0:
			strokes = [[0, -2, 5, 0.42], [0, 2, 5, 0.42], [-2.3, 0, 0.42, 3.6], [2.3, 0, 0.42, 3.6], [0, 0, 1.6, 1.6], [0, -1.15, 2.6, 0.3], [0, 1.15, 2.6, 0.3]]
		1:
			strokes = [[-1.4, -1.2, 2.2, 0.42], [-2.3, 0, 0.42, 2.4], [-1.2, 1.2, 1.8, 0.42], [1.4, -1.2, 1.6, 0.42], [2.2, 0.2, 0.42, 2.6], [0.9, 0.2, 0.42, 1.6], [0, 0, 0.6, 0.6]]
		_:
			strokes = [[-2.4, 0, 1.4, 0.42], [-1.1, -0.9, 0.42, 1.8], [0, 0.6, 1.8, 0.42], [1.1, -0.4, 0.42, 1.8], [2.3, 0.5, 1.8, 0.42], [2.3, -0.9, 0.5, 0.5]]
	for stroke in strokes:
		var dz: float = float(stroke[1]) * s
		b.box(x + float(stroke[0]) * s, y + 0.075 + dz * slope, z + dz, float(stroke[2]) * s, 0.03, float(stroke[3]) * s, tone, Bld.Layer.PAVE, 0.0, slope)
		b.glow(x + float(stroke[0]) * s, y + 0.085 + dz * slope, z + dz, float(stroke[2]) * s * 0.92, 0.035, maxf(0.12, float(stroke[3]) * s * 0.5), tone, 1.05, Bld.Shine.PULSE)
	b.light_pool(x, y, z, 4.0 * s, 0xc65cf0, 0.34)

## Obsidian and End-stone bulk for tall blocks beside the race.
static func end_monolith(b: Bld, w: float, h: float, d: float, drop: float = 0.0) -> void:
	b.shade(0.0, 0.0, 0.0, w + 2.0, d + 2.0)
	b.vox(Bld.Mat.PURPUR, 0.0, -1.0 - drop, 0.0, w, 2.2 + drop, d, PURPUR[1])
	var parts := maxi(1, roundi(d / 5.0))
	for i in parts:
		var z := (float(i) + 0.5) * d / float(parts) - d * 0.5
		var tall := h * (1.0 if i == parts / 2 else b.randf_range(0.5, 0.78))
		var dark := (i % 2) == 0
		b.vox(Bld.Mat.OBSIDIAN if dark else Bld.Mat.PURPUR, 0.0, 1.1, z, w - 0.5, tall - 1.6, d / float(parts) - 0.3, OBSIDIAN[i % 3] if dark else PURPUR[0])
		b.vox(Bld.Mat.PURPUR, 0.0, tall - 0.6, z, w, 0.6, d / float(parts), PURPUR[2])
		if i == parts / 2:
			crystal(b, 0.0, tall + 1.1, z, 0.95)
		else:
			b.glow(0.0, tall, z, 0.26, 2.0, 0.26, 0xfff2df, 1.8)

## Temple gateway between two crystal spires.
## `open` leaves out the arch, so nothing hides a boss standing in the gateway.
static func end_gate(b: Bld, half: float, spring: float, rise: float, open: bool = false) -> void:
	var top := spring + rise
	for s in SIDES:
		b.enter(s * (half + 1.8), 0.0, 0.0)
		crystal_spire(b, 3.6, top + 2.6, 1.35)
		b.leave()
		b.vox(Bld.Mat.PURPUR, s * (half - 0.35), -0.3, 0.0, 1.1, spring + 0.4, 2.2, PURPUR[0])
		b.vox(Bld.Mat.PURPUR, s * (half - 0.35), spring - 0.1, 0.0, 1.45, 0.42, 2.5, PURPUR[2])
	if open:
		for s in SIDES:
			b.glow(0.0, 0.08, s * 1.6, half * 2.0 - 2.0, 0.05, 0.22, 0xf08cff, 1.5)
		return
	Build.arch(b, 0.0, spring + 0.2, 0.0, half * 2.0 - 1.4, rise - 0.2, 0.85, 2.1, Bld.Mat.PURPUR, PURPUR, 0xf0c4ff)
	_arch_spandrel(b, half, spring, rise, 1.7, top + 1.0, PURPUR, Bld.Mat.PURPUR)
	for i in 4:
		b.vox(Bld.Mat.PURPUR, 0.0, top + 0.9 + float(i) * 0.52, 0.0, half * (2.0 - 0.42 * float(i)), 0.56, 2.7 - 0.16 * float(i), PURPUR[(i + 1) % 3])
	b.glow(0.0, top + 1.25, 1.42, 1.1, 1.1, 0.12, 0xf08cff, 1.8, Bld.Shine.PULSE)

# --- Overworld ---

## Mossy stone arch with battlements, lanterns and flags.
static func stone_gate(b: Bld, half: float, spring: float, rise: float, pal: Dictionary, flag: int) -> void:
	var stones: Array = pal.ruin_stones
	var top := spring + rise
	var tower := 3.6
	for s in SIDES:
		var gx := s * (half + tower * 0.5)
		b.shade(gx, 0.0, 0.0, 6.4, 6.0)
		b.vox(Bld.Mat.BRICK, gx, -1.2, 0.0, tower + 0.7, 2.5, tower + 0.5, int(stones[2]), 0.0, 0.6)
		b.vox(Bld.Mat.BRICK, gx, 1.2, 0.0, tower, top + 1.2, tower - 0.2, int(stones[0]))
		b.vox(Bld.Mat.BRICK, gx, top + 2.3, 0.0, tower + 0.6, 0.6, tower + 0.4, int(stones[1]))
		b.enter(gx, 0.0, 0.0)
		battlement(b, tower + 0.6, top + 2.9, stones)
		Build.wall_banner(b, 0.0, top * 0.44, tower * 0.5 + 0.02, flag, 1.25)
		Build.banner_pole(b, 0.0, top + 2.9, 0.0, 2.8, flag)
		b.leave()
		if int(pal.vine_col) != 0:
			Flora.vines(b, gx - s * 0.8, top + 2.2, tower * 0.5 + 0.02, 1.5, top * 0.7, false, int(pal.vine_col))
		var lx := s * (half - 0.7)
		b.vox(Bld.Mat.WOOD, lx, spring - 0.5, 1.25, 1.5, 0.20, 0.22, 0x65401f)
		Build.lantern(b, lx - s * 0.4, spring - 1.4, 1.25, 1.35)
		b.light_pool(lx, 0.0, 1.6, 5.0, 0xffa03a, 0.5)
	Build.arch(b, 0.0, spring, 0.0, half * 2.0 - 0.4, rise, 1.0, 2.6, Bld.Mat.BRICK, stones, int(stones[1]))
	_arch_spandrel(b, half, spring, rise + 0.3, 1.9, top + 1.2, stones)
	for i in int(half * 2.0 / 1.7):
		var x := (float(i) + 0.5) * half * 2.0 / float(int(half * 2.0 / 1.7)) - half
		b.vox(Bld.Mat.BRICK, x, top + 1.0, 0.0, 1.25, b.randf_range(0.55, 1.2), 2.2, b.pick(stones), 0.0, 0.75)

## Weathered rock tower made of offset strata, for tall canyon and cavern blocks.
static func rock_stack(b: Bld, w: float, h: float, d: float, pal: Dictionary, drop: float = 0.0) -> void:
	b.shade(0.0, 0.0, 0.0, w + 2.2, d + 2.2)
	var tones: Array = pal.cliff_deep
	var mats := Pal.materials(b.kind)
	var parts := maxi(1, roundi(d / 5.0))
	for i in parts:
		var z := (float(i) + 0.5) * d / float(parts) - d * 0.5
		var tall := h * (1.0 if i == parts / 2 else b.randf_range(0.55, 0.85))
		var layers := maxi(3, int(tall / 2.8))
		for j in layers:
			var grow := 1.0 - 0.10 * float(j % 2) - 0.12 * float(j) / float(layers)
			var tone := int(pal.cliff_mid) if (b.kind == "canyon" and j % 3 == 1) else int(tones[(i + j) % 3])
			b.vox(Bld.Mat.ROCK, 0.0, float(j) * tall / float(layers) - (1.0 + drop if j == 0 else 0.0), z, w * grow, tall / float(layers) + (1.0 + drop if j == 0 else 0.0) + 0.02, d / float(parts) * grow, tone)
		b.vox(int(mats.ground), 0.0, tall - 0.05, z, w * 0.92, 0.55, d / float(parts) * 0.90, int(pal.cliff_top))
		if int(pal.vine_col) != 0:
			for s in SIDES:
				Flora.vines(b, s * w * 0.48, tall + 0.2, z, 2.2, tall * 0.42, true, int(pal.vine_col))

## Clipped maze hedge on a mossy stone kerb.
static func maze_hedge(b: Bld, w: float, h: float, d: float, drop: float = 0.0) -> void:
	b.shade(0.0, 0.0, 0.0, w + 1.6, d + 1.6)
	var along_z := d >= w
	var length := maxf(w, d)
	var thick := minf(w, d)
	var parts := maxi(1, roundi(length / 3.0))
	b.vox(Bld.Mat.BRICK, 0.0, -0.8 - drop, 0.0, w + 0.24, 1.25 + drop, d + 0.24, 0x969d96, 0.0, 0.6)
	for i in parts:
		var off := (float(i) + 0.5) * length / float(parts) - length * 0.5
		var tall := h - 0.3 - 0.16 * float(i % 2)
		var size := Vector3(thick + 0.1 * float(i % 2), tall, length / float(parts) + 0.06)
		b.vox(Bld.Mat.LEAF, 0.0 if along_z else off, 0.4, off if along_z else 0.0, size.x if along_z else size.z, size.y, size.z if along_z else size.x,
			[0x2f7a3a, 0x37853f][i % 2], 0.0, 0.3, 0x7cc45a, Bld.Layer.LEAVES)
		b.vox(Bld.Mat.LEAF, 0.0 if along_z else off, tall + 0.1, off if along_z else 0.0, size.x * 0.9 if along_z else size.z * 0.8, 0.45, size.z * 0.8 if along_z else size.x * 0.9,
			0x59ab4c, 0.0, 0.3, 0x9bd86a, Bld.Layer.LEAVES)
		if b.randf() < 0.4:
			for s in SIDES:
				b.vox(Bld.Mat.PLAIN, s * thick * 0.52 if along_z else off, b.randf_range(1.0, h * 0.8), off if along_z else s * thick * 0.52, 0.28, 0.28, 0.28, b.pick([0xf08ac0, 0xf7f3e8, 0xe8413c]), 0.0, 0.0, -1, Bld.Layer.LEAVES)
