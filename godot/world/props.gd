extends RefCounted

## Modular procedural voxel assemblies shared across Skybolt's world styles.
## Dungeons-style kits are calibrated against the four Nano Banana concept plates.

const Pal = preload("res://world/biome_palette.gd")
const Bld = preload("res://world/builder.gd")
const SIDES: Array[float] = [-1.0, 1.0]

static func pennant(b: Bld, x: float, y: float, z: float, s: float, col: int) -> void:
	b.box(x, y, z, s * 0.1, s * 2.7, s * 0.1, Pal.NAVY)
	b.box(x, y + s * 2.62, z, s * 0.32, s * 0.32, s * 0.32, Pal.HONEY)
	b.box(x + s * 1.29, y + s * 1.1, z, s * 2.58, s * 1.4, s * 0.17, col, Bld.Layer.PENNANT)

static func bolt(b: Bld, x: float, y: float, z: float, s: float) -> void:
	b.box(x + s * 0.08, y - 0.73 * s, z, s * 0.48, s * 0.93, 0.18, Pal.LEMON, Bld.Layer.GLOW, -0.48)
	b.box(x, y - 0.13 * s, z, s, s * 0.26, 0.19, Pal.LEMON, Bld.Layer.GLOW)
	b.box(x - s * 0.08, y - 0.2 * s, z, s * 0.48, s * 0.93, 0.18, Pal.LEMON, Bld.Layer.GLOW, -0.48)

static func lamp(b: Bld, x: float, y: float, z: float, col: int, s: float) -> void:
	b.box(x, y - 0.51 * s, z, s, 2.1 * s, s, Pal.NAVY)
	b.box(x, y + s * 1.25, z, s * 1.14, s * 0.27, s * 1.14, col)
	b.box(x, y + s * 1.54, z, s * 1.15, s * 0.24, s * 1.15, Pal.HONEY)
	b.box(x, y + s * 1.78, z, s * 0.88, s * 0.8, s * 0.88, 0xffef9c, Bld.Layer.GLOW)
	b.box(x, y + s * 2.57, z, s * 1.05, s * 0.26, s * 1.05, Pal.NAVY)

static func dungeon_lamp(b: Bld, x: float, y: float, z: float, pal: Dictionary, kind: String, s: float = 1.0) -> void:
	if kind == "nether":
		b.box(x, y - 0.25, z, 0.95 * s, 1.35 * s, 0.95 * s, 0x3b2f37)
		b.box(x, y + 1.1 * s, z, 1.25 * s, 0.35 * s, 1.25 * s, 0x261d24)
		b.box(x, y + 1.35 * s, z, 1.05 * s, 0.24 * s, 1.05 * s, pal.trim_metal)
		b.box(x, y + 1.55 * s, z, 0.72 * s, 0.62 * s, 0.72 * s, pal.flame_col, Bld.Layer.GLOW)
		b.box(x, y + 1.92 * s, z, 0.42 * s, 0.45 * s, 0.42 * s, pal.flame_core, Bld.Layer.GLOW)
		return
	if kind == "end":
		b.box(x, y - 0.25, z, 0.72 * s, 0.72 * s, 0.72 * s, pal.kerb_stone)
		b.box(x, y + 0.47 * s, z, 0.48 * s, 0.22 * s, 0.48 * s, 0x2d1d42)
		b.box(x, y + 0.69 * s, z, 0.28 * s, 2.05 * s, 0.28 * s, 0xfff5ff, Bld.Layer.GLOW)
		b.box(x, y + 2.74 * s, z, 0.46 * s, 0.24 * s, 0.46 * s, pal.accent_glow, Bld.Layer.GLOW)
		return
	b.box(x, y - 0.28, z, 0.34 * s, 3.35 * s, 0.34 * s, pal.wood_dark)
	b.box(x, y - 0.28, z, 0.66 * s, 0.44 * s, 0.66 * s, pal.kerb_stone)
	b.box(x + 0.42 * s, y + 2.86 * s, z, 1.05 * s, 0.22 * s, 0.22 * s, pal.wood_mid)
	b.box(x + 0.80 * s, y + 2.46 * s, z, 0.10 * s, 0.42 * s, 0.10 * s, 0x2b344a)
	b.box(x + 0.80 * s, y + 1.88 * s, z, 0.50 * s, 0.60 * s, 0.50 * s, pal.flame_col, Bld.Layer.GLOW)
	b.box(x + 0.80 * s, y + 2.00 * s, z, 0.30 * s, 0.36 * s, 0.30 * s, pal.flame_core, Bld.Layer.GLOW)
	b.box(x + 0.80 * s, y + 2.48 * s, z, 0.60 * s, 0.14 * s, 0.60 * s, 0x2b344a)

static func pad(b: Bld, p: Dictionary) -> void:
	var x: float = float(p.x)
	var y: float = float(p.y)
	var z: float = float(p.z)
	var slope: float = (b.height_at(x, z + 0.1) - b.height_at(x, z - 0.1)) * 5.0
	if absf(slope) > 0.6:
		slope = 0.0
	var col: int = {"speed": 0xffb40c, "jump": 0x52ff72, "classroom": 0x51efff}.get(str(p.kind), Pal.AQUA)
	b.box(x, y - 0.084, z, 4.52, 0.19, 4.52, Pal.NAVY, Bld.Layer.GROUND, 0.0, slope)
	b.box(x, y + 0.102, z, 4.22, 0.023, 4.22, col, Bld.Layer.GLOW, 0.0, slope)
	b.box(x, y + 0.124, z, 3.98, 0.022, 3.98, 0x18306c, Bld.Layer.GROUND, 0.0, slope)
	b.begin_group(x, y + 2.23, z, "hover")
	if p.kind == "classroom":
		for s in SIDES:
			b.box(s * 0.78, -0.94, 0.0, 1.67, 1.97, 0.34, Pal.NAVY, Bld.Layer.SOLID, s * 0.18)
			b.box(s * 0.76, -0.86, 0.0, 1.56, 1.8, 0.4, Pal.AQUA, Bld.Layer.GLOW, s * 0.18)
			b.box(s * 0.75, -0.76, 0.0, 1.44, 1.61, 0.45, Pal.WHITE, Bld.Layer.GLOW, s * 0.18)
			for j in 3:
				b.box(s * 0.71, 0.39 - j * 0.38, 0.0, 0.95, 0.12, 0.49, Pal.BLUE, Bld.Layer.GLOW, s * 0.18)
	else:
		for s in SIDES:
			if p.kind == "jump":
				for h in [-0.39, 0.21]:
					b.box(0.32 * s, h, 0.0, 0.28, 1.11, 0.24, col, Bld.Layer.GLOW, s * 0.77)
			else:
				b.box(-0.1 * s, -0.42 + 0.29 * s, 0.0, 0.42, 0.93, 0.27, col, Bld.Layer.GLOW, -0.49)
				b.box(0.0, -0.11, 0.0, 0.88, 0.26, 0.29, col, Bld.Layer.GLOW)
	for j in 8:
		b.box(1.72 * cos(j * TAU / 8.0), -1.47 + sin(j), 1.72 * sin(j * TAU / 8.0), 0.096, 0.19, 0.096, col, Bld.Layer.GLOW)
	b.end_group()

static func stealth_bush(b: Bld, bush: Dictionary) -> void:
	var x: float = float(bush.x)
	var y: float = float(bush.y)
	var z: float = float(bush.z)
	var r: float = float(bush.r)
	var slope: float = b.slope_at(z)
	b.shade(x, y, z, r * 2.1, r * 2.1, slope)
	for i in 12:
		var ang := float(i) * TAU / 12.0
		b.box(x + cos(ang) * r * 0.92, y + 0.04, z + sin(ang) * r * 0.92, 0.55, 0.08, 0.22, 0x45ffbe, Bld.Layer.GLOW, 0.0, slope)
	for i in 4:
		var ang := float(i) * TAU * 0.25 + 0.4
		b.box(x + cos(ang) * r * 0.28, y - 0.02, z + sin(ang) * r * 0.28,
			0.62, 0.24, 0.62, 0x0f8f6b if i % 2 == 0 else 0x16ba82, Bld.Layer.LEAVES, 0.0, slope)
	for i in 8:
		var ang := float(i) * TAU / 8.0 + b.randf_range(-0.08, 0.08)
		var rad := r * b.randf_range(0.74, 0.82)
		var px := x + cos(ang) * rad
		var pz := z + sin(ang) * rad
		var s := b.randf_range(0.86, 1.15)
		b.box(px, y - 0.04, pz, 0.86, 0.38 * s, 0.86, 0x0f8f6b, Bld.Layer.LEAVES, 0.0, slope)
		b.box(px, y + 0.34 * s, pz, 0.60, 0.32 * s, 0.60, 0x16ba82, Bld.Layer.LEAVES)
		b.box(px, y + 0.66 * s, pz, 0.36, 0.22 * s, 0.36, 0x32eb9d, Bld.Layer.LEAVES)
		b.box(px, y + 0.88 * s, pz, 0.16, 0.14, 0.16, 0x66ffd8, Bld.Layer.GLOW)
	for i in 8:
		var ang := float(i) * TAU / 8.0 + b.randf_range(-0.22, 0.22)
		var rad := r * b.randf_range(0.35, 0.82)
		b.box(x + cos(ang) * rad, y + b.randf_range(1.15, 2.05), z + sin(ang) * rad,
			0.20, 0.20, 0.20, 0x78ffe0 if i % 2 == 0 else 0xc6fff0, Bld.Layer.GLOW)

static func waterfall(b: Bld, x: float, y: float, z: float, width: float, depth: float = 53.0) -> void:
	b.box(x, y - depth, z, width, depth, 2.7, 0x048bde, Bld.Layer.FAR)
	for i in 5:
		var px := x + (i - 2) * 0.20 * width
		b.box(px, y - depth, z, width * 0.245, depth, 2.76 + sin(2.4 * i) * 0.3,
			b.pick([0x0cacfa, 0x0696f6, 0x42caff, 0x26c7ff]), Bld.Layer.FAR)
	b.box(x, y, z, width + 0.03, 0.28, 3.8, 0x5cd9ff, Bld.Layer.FAR)
	b.box(x, y - 0.68, z, width + 0.05, 0.91, 3.01, 0x97e9ff, Bld.Layer.FAR)
	b.begin_group(0.0, 0.0, 0.0, "water")
	var steps := maxi(3, int(depth / 4.2))
	for i in steps:
		var t := float(i)
		for s in SIDES:
			b.box(x + sin(i * 0.7) * width * 0.28, y - t * 4.0 - 1.81, z + s * 1.51,
				width * b.randf_range(0.13, 0.40), 1.27, 0.28, 0x9deaff, Bld.Layer.FAR)
	b.end_group()

static func lavafall(b: Bld, x: float, y: float, z: float, width: float, depth: float = 53.0) -> void:
	b.box(x, y - depth, z, width, depth, 2.7, 0xe84812, Bld.Layer.GLOW)
	for i in 5:
		var px := x + (i - 2) * 0.20 * width
		b.box(px, y - depth, z, width * 0.245, depth, 2.78 + sin(2.4 * i) * 0.3,
			b.pick([0xff5a14, 0xff8c1a, 0xffcc33, 0xff701f]), Bld.Layer.GLOW)
	b.box(x, y, z, width + 0.04, 0.32, 3.8, 0xffdf5c, Bld.Layer.GLOW)

static func windmill(b: Bld, x: float, y: float, z: float, s: float, layer := Bld.Layer.FAR) -> void:
	b.box(x, y, z, s * 4.6, s * 8.6, s * 4.6, 0xffe6bc, layer)
	b.box(x, y + 8.6 * s, z, 5.6 * s, 0.6 * s, 5.6 * s, Pal.TIMBER, layer)
	for j in 4:
		var w := (5.62 - j * 1.2) * s
		b.box(x, y + (9.2 + j * 0.81) * s, z, w, s * 0.81, w, 0xe3342d, layer)
	b.begin_group(x, y + 7.61 * s, z + 2.55 * s, "spin")
	for j in 4:
		var t := j * PI / 2.0
		b.box(cos(t) * s * 3.6, s * (sin(t) * 3.6 - 0.12), 0.0, s * 7.2, s * 0.24, s * 0.35, Pal.TIMBER, layer, t)
		b.box(cos(t) * s * 4.84, s * (sin(t) * 4.84 - 0.75), 0.0, s * 4.58, s * 1.55, s * 0.21, Pal.WHITE, layer, t)
	b.box(0.0, -0.83 * s, 0.0, 1.66 * s, 1.66 * s, s, Pal.NAVY, layer)
	b.box(0.0, -0.56 * s, 0.0, 1.12 * s, 1.12 * s, s * 1.35, Pal.HONEY, layer)
	b.end_group()

static func balloon(b: Bld, x: float, y: float, z: float, s: float, c: int) -> void:
	b.begin_group(x, y, z, "hover")
	for i in 8:
		var r := sqrt(16.0 - pow(i - 3.5, 2.0)) * s
		b.box(0.0, i * s, 0.0, r * 2.0, s, r * 1.6, c, Bld.Layer.FAR)
		b.box(0.0, i * s, 0.0, r * 0.55, s, r * 1.67, Pal.WHITE, Bld.Layer.FAR)
		b.box(0.0, i * s, 0.0, r * 1.21, s, r * 1.99, c, Bld.Layer.FAR)
		b.box(0.0, i * s, 0.0, r * 1.25, s, r * 2.01, Pal.WHITE if i in [3, 4] else c, Bld.Layer.FAR)
	for side in SIDES:
		for f in SIDES:
			b.box(side * 0.71 * s, -2.61 * s, f * 0.73 * s, 0.12 * s, 2.91 * s, 0.12 * s, Pal.TIMBER, Bld.Layer.FAR, -side * 0.061)
	b.box(0.0, -3.45 * s, 0.0, 1.82 * s, s, 1.82 * s, Pal.TIMBER, Bld.Layer.FAR)
	b.box(0.0, -2.66 * s, 0.0, 1.94 * s, 0.29 * s, 1.94 * s, Pal.HONEY, Bld.Layer.FAR)
	b.end_group()

static func mesa(b: Bld, x: float, y: float, z: float, r: float, h: float, is_nether: bool = false) -> void:
	var tones: Array = [0x3b242c, 0x5c2026, 0x7a2a29, 0x91322d, 0x452d36, 0xb53c2b, 0xff7024] if is_nether else [0x924436, 0xcc4934, 0xe94227, 0xff7339, 0xc45c43, 0xfb902f, 0xfab657]
	for i in 7:
		var w := r * (1.0 - i * 0.08)
		b.box(x, y + h * i / 7.0, z, w, 0.15 * h, w, int(tones[i]), Bld.Layer.FAR)
	for j in 3:
		b.box(x + r * (j - 1) * 0.16, y + h - 0.4, z, r * 0.155, h * b.randf_range(0.06, 0.27),
			r * 0.18, b.pick(tones), Bld.Layer.FAR)

static func cactus(b: Bld, x: float, y: float, z: float, s: float) -> void:
	b.box(x, y - 0.24, z, 0.64 * s, 3.8 * s, 0.68 * s, 0x1eb976, Bld.Layer.LEAVES)
	for side in SIDES:
		var py := y + (1.4 + 0.51 * side) * s
		b.box(x + side * 0.55 * s, py, z, 1.13 * s, 0.48 * s, 0.48 * s, 0x179768, Bld.Layer.LEAVES)
		b.box(x + side * 0.94 * s, py, z, 0.46 * s, 1.12 * s, 0.47 * s, 0x10a76b, Bld.Layer.LEAVES)
	b.box(x, y - 0.24 + 3.8 * s, z, 0.49 * s, 0.35 * s, 0.48 * s, 0xff4269, Bld.Layer.LEAVES)

static func gem(b: Bld, x: float, y: float, z: float, scale: float) -> void:
	var col := b.pick([0x64fcff, 0xa84eff, 0x40b8fc, 0x40ffca])
	var width := scale * 0.27
	var roll := b.randf_range(-0.2, 0.2)
	b.box(x, y, z, width, scale, width, b.color(col).darkened(0.18).to_rgba32() >> 8, Bld.Layer.SOLID, roll)
	b.box(x - width * 0.22, y + 0.1 * scale, z, width * 0.47, scale * 0.82, width * 1.04, col, Bld.Layer.GLOW, roll)

static func end_crystal(b: Bld, x: float, y: float, z: float, s: float) -> void:
	b.box(x, y, z, s * 0.95, s * 0.34, s * 0.95, 0x201032, Bld.Layer.SOLID)
	b.box(x, y + s * 0.52, z, s * 0.72, s * 0.72, s * 0.72, 0xff42f5, Bld.Layer.GLOW, PI * 0.25)
	b.box(x, y + s * 0.64, z, s * 0.42, s * 0.42, s * 0.42, Pal.WHITE, Bld.Layer.GLOW, -PI * 0.25)
	# Soft vertical beacon shaft rising from End Crystal spire.
	b.box(x, y + s * 1.15, z, s * 0.18, s * 4.2, s * 0.18, 0xe866ff, Bld.Layer.GLOW)

static func nether_pillar(b: Bld, x: float, y: float, z: float, w: float, h: float) -> void:
	b.box(x, y - 2.0, z, w, h + 2.0, w, 0x2c222a, Bld.Layer.FAR)
	b.box(x, y + h - 1.4, z, w * 1.18, 1.4, w * 1.18, 0x47333b, Bld.Layer.FAR)
	b.box(x, y + h, z, w * 0.84, 1.3, w * 0.84, 0xff8c1a, Bld.Layer.GLOW)
	b.box(x, y + h - 1.65, z, w * 1.22, 0.32, w * 1.22, 0xf4ba2e, Bld.Layer.SOLID)
	for j in 3:
		b.box(x, y + h * (0.28 + j * 0.24), z, w * 1.06, 0.42, w * 1.06, 0xff6b24, Bld.Layer.GLOW)

static func trophy(b: Bld, z: float) -> void:
	b.box(0.0, -1.3, z, 16.0, 1.0, 11.0, 0x81d32d if b.kind != "end" else 0xded599, Bld.Layer.GROUND)
	b.box(0.0, -0.3, z, 9.0, 1.1, 9.0, Pal.NAVY)
	b.box(0.0, 0.8, z, 7.0, 2.6, 7.0, Pal.BLUE)
	b.box(0.0, 3.4, z, 8.0, 0.65, 8.0, Pal.NAVY)
	b.box(0.0, 4.0, z, 4.4, 1.1, 4.4, Pal.HONEY)
	b.box(0.0, 5.1, z, 2.9, 2.9, 2.9, Pal.HONEY)
	b.box(0.0, 8.0, z, 6.7, 1.6, 5.6, 0xff8a0a)
	b.box(0.0, 9.6, z, 9.4, 4.54, 6.4, Pal.HONEY)
	b.box(0.0, 14.11, z, 10.1, 0.93, 7.29, Pal.LEMON)
	b.box(0.0, 9.81, z + 3.31, 4.0, 4.0, 0.21, 0xff7a07, Bld.Layer.SOLID, PI * 0.25)
	bolt(b, 0.0, 11.81, z + 3.49, 2.1)
	for s in SIDES:
		b.box(s * 6.4, 12.88, z, 3.4, 0.99, 1.15, Pal.HONEY)
		b.box(s * 7.61, 10.19, z, 0.99, 3.23, 1.15, Pal.HONEY)
		b.box(s * 5.61, 9.4, z, 4.82, 0.89, 1.15, Pal.HONEY)

static func glow_ring(b: Bld, x: float, y: float, z: float, r: float, col: int, segments: int = 16) -> void:
	for i in range(segments):
		var ang := float(i) * TAU / float(segments)
		var rx := x + cos(ang) * r
		var rz := z + sin(ang) * r
		var seg_w := (TAU * r / float(segments)) * 0.82
		var dir := Vector2(-sin(ang), cos(ang))
		b.box(rx, y + 0.06, rz, maxf(0.28, seg_w * absf(dir.x) + 0.20), 0.07, maxf(0.28, seg_w * absf(dir.y) + 0.20), col, Bld.Layer.GLOW)

static func oil_puddle(b: Bld, puddle: Dictionary) -> void:
	var x: float = float(puddle.x)
	var y: float = float(puddle.y)
	var z: float = float(puddle.z)
	var r: float = float(puddle.get("r", 3.6))
	var slope: float = b.slope_at(z)
	b.box(x, y + 0.068, z, r * 1.45, 0.04, r * 1.45, 0x1e1633, Bld.Layer.GROUND, 0.0, slope)
	b.box(x + r * 0.22, y + 0.072, z - r * 0.18, r * 1.15, 0.04, r * 1.1, 0x140f24, Bld.Layer.GROUND, 0.0, slope)
	b.box(x - r * 0.24, y + 0.072, z + r * 0.16, r * 1.05, 0.04, r * 0.95, 0x261a3f, Bld.Layer.GROUND, 0.0, slope)
	b.box(x - r * 0.20, y + 0.092, z - r * 0.12, r * 0.82, 0.03, r * 0.18, 0x42ffd6, Bld.Layer.GLOW, 0.0, slope)
	b.box(x + r * 0.18, y + 0.092, z + r * 0.14, r * 0.76, 0.03, r * 0.16, 0xc04aff, Bld.Layer.GLOW, 0.0, slope)
	b.box(x + r * 0.05, y + 0.092, z - r * 0.34, r * 0.44, 0.03, r * 0.14, 0x8f66ff, Bld.Layer.GLOW, 0.0, slope)
	for i in range(4):
		var ang := float(i) * TAU * 0.25 + 0.5
		b.box(x + cos(ang) * r * 0.92, y + 0.068, z + sin(ang) * r * 0.88, 0.58, 0.04, 0.52, 0x1e1633, Bld.Layer.GROUND, 0.0, slope)

static func chest_pad(b: Bld, chest: Dictionary, pal: Dictionary) -> void:
	var p: Vector3 = chest.pos
	var slope: float = b.slope_at(p.z)
	b.shade(p.x, p.y, p.z, 3.0, 2.6, slope)
	b.box(p.x, p.y - 0.02, p.z, 2.45, 0.08, 2.25, Pal.NAVY, Bld.Layer.GROUND, 0.0, slope)
	b.box(p.x, p.y + 0.05, p.z, 2.25, 0.04, 2.05, 0xffbf16, Bld.Layer.GLOW, 0.0, slope)
	b.box(p.x, p.y + 0.075, p.z, 1.90, 0.03, 1.70, int(pal.path_stones[0]), Bld.Layer.GROUND, 0.0, slope)

static func road_arrow(b: Bld, x: float, z: float, forward: Vector2, gold := false) -> void:
	var slope := b.slope_at(z)
	var y := b.height_at(x, z) + 0.11
	var across := Vector2(-forward.y, forward.x)
	var tint := 0xffca2f if gold else 0x46f5dd
	for i in range(-2, 3):
		var offset := 0.44 * (across * float(i) + forward * float(1 - absi(i)))
		var py := y + offset.y * slope
		b.box(x + offset.x, py, z + offset.y, 0.78, 0.03, 0.78, Pal.NAVY, Bld.Layer.PAVE, 0.0, slope)
		b.box(x + offset.x, py + 0.034, z + offset.y, 0.52, 0.02, 0.52, tint, Bld.Layer.GLOW, 0.0, slope)

static func fork_signpost(b: Bld, zi: int, pal: Dictionary) -> void:
	var side: float = float(b.track.adventure_trail_side(zi))
	var sz: float = -float(zi) * float(b.track.checkpoint_spacing) - float(b.track.WING_ENTRY) + 5.0
	var sx := side * 10.2
	var y: float = b.height_at(sx, sz)
	b.box(sx, y - 0.2, sz, 0.55, 5.2, 0.55, pal.wood_dark)
	b.box(sx, y + 4.9, sz, 0.95, 0.55, 0.95, Pal.HONEY)
	b.box(sx - side * 1.5, y + 3.4, sz, 2.8, 0.78, 0.28, 0x163859)
	b.box(sx - side * 1.6, y + 3.55, sz + 0.16, 2.2, 0.48, 0.12, 0x2ee88a, Bld.Layer.GLOW)
	b.box(sx - side * 2.9, y + 3.35, sz + 0.12, 0.65, 0.85, 0.32, 0x38d9ff, Bld.Layer.GLOW)
	b.box(sx + side * 1.8, y + 2.35, sz, 3.2, 0.82, 0.28, 0x5c3610)
	b.box(sx + side * 1.9, y + 2.50, sz + 0.16, 2.5, 0.52, 0.12, 0xffcf33, Bld.Layer.GLOW)
	b.box(sx + side * 3.4, y + 2.30, sz + 0.12, 0.72, 0.92, 0.34, 0xff9f15, Bld.Layer.GLOW)
	b.box(sx + side * 1.8, y + 3.22, sz, 0.95, 0.55, 0.65, 0x8f562b)
	b.box(sx + side * 1.8, y + 3.42, sz + 0.34, 0.28, 0.24, 0.12, Pal.HONEY, Bld.Layer.GLOW)
	for i in range(3):
		var cz: float = sz - 6.0 - float(i) * 4.5
		var cx := side * (15.2 + float(i) * 1.8)
		var cy: float = b.height_at(cx, cz)
		if cy > float(b.track.VOID):
			b.box(cx, cy + 0.05, cz, 2.1, 0.06, 0.75, 0xffcf33, Bld.Layer.GLOW, 0.0, b.slope_at(cz))

# --- Dungeons micro-props (shared by Camp, Dungeons & Run) ---

static func barrel(b: Bld, x: float, y: float, z: float, s: float = 1.0) -> void:
	b.shade(x, y, z, 1.3 * s, 1.3 * s)
	b.box(x, y, z, 0.92 * s, 1.15 * s, 0.92 * s, 0x8a522c)
	b.box(x, y + 0.18 * s, z, 0.98 * s, 0.13 * s, 0.98 * s, 0x3b4252)
	b.box(x, y + 0.84 * s, z, 0.98 * s, 0.13 * s, 0.98 * s, 0x3b4252)
	b.box(x, y + 1.12 * s, z, 0.80 * s, 0.08 * s, 0.80 * s, 0x693a1f)

static func firewood_stack(b: Bld, x: float, y: float, z: float) -> void:
	for row in 2:
		var count := 3 - row
		for i in count:
			var lz := z + (float(i) - float(count - 1) * 0.5) * 0.48
			b.box(x, y + float(row) * 0.36, lz, 1.45, 0.34, 0.40, 0x6e3d21 if i % 2 == 0 else 0x854d2b)
			b.box(x + 0.73, y + float(row) * 0.36 + 0.05, lz, 0.06, 0.24, 0.28, 0xd49c66)

static func hay_bales(b: Bld, x: float, y: float, z: float) -> void:
	b.box(x, y, z, 1.2, 0.95, 1.2, 0xe8b93a)
	b.box(x, y + 0.36, z, 1.26, 0.12, 1.26, 0x993524)
	b.box(x + 1.25, y, z + 0.2, 1.1, 0.90, 1.1, 0xdca92b)
	b.box(x + 1.25, y + 0.36, z + 0.2, 1.16, 0.12, 1.16, 0x993524)
	b.box(x + 0.55, y + 0.95, z - 0.1, 1.05, 0.88, 1.05, 0xf2c94c)

static func wooden_cart(b: Bld, x: float, y: float, z: float, dir: float = 1.0) -> void:
	b.shade(x, y, z, 2.8, 3.8)
	b.box(x, y + 0.52, z, 1.7, 0.24, 2.4, Pal.TIMBER)
	for s in SIDES:
		b.box(x + s * 0.78, y + 0.76, z, 0.16, 0.65, 2.4, 0xa86c43)
		b.box(x + s * 0.92, y, z + 0.2, 0.20, 0.98, 0.98, 0x3b2618)
		b.box(x + s * 0.96, y + 0.35, z + 0.2, 0.24, 0.26, 0.26, 0x8791a1)
		b.box(x + s * 0.68, y + 0.56, z + dir * 1.55, 0.14, 0.14, 1.15, Pal.TIMBER_DARK)
	b.box(x, y + 0.76, z - dir * 1.12, 1.7, 0.65, 0.16, 0xa86c43)
	b.box(x - 0.32, y + 0.76, z - 0.25, 0.75, 0.62, 0.75, 0xe8b93a)
	b.box(x + 0.36, y + 0.76, z + 0.30, 0.68, 0.62, 0.68, 0xf27d24)

static func weapon_rack(b: Bld, x: float, y: float, z: float, facing: float = 1.0) -> void:
	for s in SIDES:
		b.box(x, y, z + s * 1.15, 0.24, 2.25, 0.24, Pal.TIMBER_DARK)
		b.box(x, y, z + s * 1.15, 0.72, 0.22, 0.36, Pal.TIMBER_DARK)
	b.box(x, y + 1.55, z, 0.22, 0.20, 2.45, Pal.TIMBER)
	b.box(x, y + 0.65, z, 0.22, 0.20, 2.45, Pal.TIMBER)
	# Glowing diamond, gold and iron swords leaning on the rack.
	var blades := [0x57faff, 0xffd24c, 0xd8e3f0]
	for i in 3:
		var wz := z + (float(i) - 1.0) * 0.68
		b.box(x + facing * 0.18, y + 0.62, wz, 0.10, 1.42, 0.18, int(blades[i]), Bld.Layer.GLOW if i < 2 else Bld.Layer.SOLID)
		b.box(x + facing * 0.20, y + 0.66, wz, 0.12, 0.14, 0.46, 0x3b4252)
		b.box(x + facing * 0.20, y + 0.30, wz, 0.10, 0.36, 0.12, Pal.TIMBER_DARK)

static func iron_anvil(b: Bld, x: float, y: float, z: float) -> void:
	b.box(x, y, z, 1.45, 0.35, 0.98, 0x2b344a)
	b.box(x, y + 0.35, z, 0.88, 0.44, 0.66, 0x3f4c66)
	b.box(x, y + 0.79, z, 1.92, 0.44, 0.96, 0x5c6a87)
	b.box(x + 0.98, y + 0.92, z, 0.42, 0.24, 0.56, 0x71809e)

static func dry_stone_wall(b: Bld, x: float, y: float, z: float, w: float, d: float, pal: Dictionary, kind: String) -> void:
	b.box(x, y - 0.15, z, w, 1.15, d, int(pal.ruin_stones[0]))
	var segs := maxi(1, int(maxf(w, d) / 1.45))
	var along_z := d > w
	for i in segs:
		var t := (float(i) + 0.5) / float(segs) - 0.5
		var sx := x if along_z else x + t * w
		var sz := z + t * d if along_z else z
		b.box(sx, y + 0.96, sz, (w + 0.14) if along_z else (w / float(segs) - 0.10),
			0.22 + b.randf_range(0.0, 0.14), (d / float(segs) - 0.10) if along_z else (d + 0.14),
			b.pick(pal.ruin_stones))
		if b.randf() > 0.55 and kind != "nether":
			b.box(sx, y + 1.15, sz, 0.42, 0.10, 0.42, pal.ruin_moss)

static func wooden_fence_run(b: Bld, x: float, y: float, z0: float, z1: float, pal: Dictionary) -> void:
	var lo := minf(z0, z1)
	var hi := maxf(z0, z1)
	var length := hi - lo
	if length < 1.0:
		return
	var mid := (lo + hi) * 0.5
	b.box(x, y + 0.72, mid, 0.16, 0.14, length, pal.wood_mid)
	b.box(x, y + 0.36, mid, 0.16, 0.14, length, pal.wood_mid)
	var posts := maxi(2, int(length / 3.2) + 1)
	for i in posts:
		var pz := lo + length * float(i) / float(posts - 1)
		b.box(x, y - 0.1, pz, 0.28, 1.12, 0.28, pal.wood_dark)

static func pumpkin(b: Bld, x: float, y: float, z: float, s: float = 1.0) -> void:
	b.box(x, y, z, 0.78 * s, 0.68 * s, 0.78 * s, 0xf27d24)
	b.box(x, y + 0.66 * s, z, 0.18 * s, 0.22 * s, 0.18 * s, 0x3b8c2a)

static func red_mushroom(b: Bld, x: float, y: float, z: float, s: float = 1.0) -> void:
	b.box(x, y, z, 0.22 * s, 0.38 * s, 0.22 * s, 0xf5ecd5)
	b.box(x, y + 0.36 * s, z, 0.68 * s, 0.30 * s, 0.68 * s, 0xd63333)
	b.box(x + 0.16 * s, y + 0.64 * s, z - 0.14 * s, 0.18 * s, 0.08 * s, 0.18 * s, Pal.WHITE)
	b.box(x - 0.18 * s, y + 0.56 * s, z + 0.20 * s, 0.14 * s, 0.08 * s, 0.14 * s, Pal.WHITE)

static func ground_clutter(b: Bld, x: float, y: float, z: float, pal: Dictionary, kind: String) -> void:
	if kind == "nether":
		var r := b.randf()
		if r < 0.35:
			# White glowing Nether quartz cluster.
			b.box(x, y - 0.04, z, 0.34, 0.78, 0.34, 0xf4f0ff, Bld.Layer.GLOW, 0.12)
			b.box(x + 0.26, y - 0.04, z + 0.12, 0.24, 0.52, 0.24, 0xded5eb, Bld.Layer.GLOW, -0.18)
		elif r < 0.72:
			# Teal Warped roots sprout.
			b.box(x, y - 0.04, z, 0.28, 0.42, 0.28, 0x22b5aa, Bld.Layer.LEAVES)
			b.box(x + 0.18, y + 0.32, z - 0.12, 0.18, 0.22, 0.18, 0x42ffd6, Bld.Layer.GLOW)
		else:
			b.box(x, y - 0.04, z, 0.28, 0.38, 0.28, 0xb52a2b, Bld.Layer.LEAVES)
			b.box(x, y + 0.32, z, 0.22, 0.18, 0.22, 0xffd24c, Bld.Layer.GLOW)
		return
	if kind == "end":
		var r := b.randf()
		if r < 0.4:
			# Faint glowing magenta End rune tile.
			b.box(x, y + 0.025, z, 0.92, 0.03, 0.92, 0xe866ff, Bld.Layer.GLOW)
			b.box(x, y + 0.04, z, 0.58, 0.03, 0.58, 0xa874b8, Bld.Layer.PAVE)
		elif r < 0.72:
			b.box(x, y - 0.04, z, 0.48, 0.34, 0.48, 0x241738)
			b.box(x + 0.2, y + 0.26, z, 0.20, 0.20, 0.20, 0xf0d8ff, Bld.Layer.GLOW)
		else:
			b.box(x, y - 0.04, z, 0.62, 0.28, 0.52, 0xbfb578)
		return
	if kind in ["cave", "crystal"]:
		var c: int = 0x64eefa if kind == "cave" else 0xa687ff
		b.box(x, y - 0.06, z, 0.32, 0.36, 0.32, c, Bld.Layer.GLOW)
		b.box(x + 0.24, y - 0.04, z + 0.16, 0.22, 0.26, 0.22, c, Bld.Layer.GLOW)
		return
	if kind == "snow":
		b.box(x, y - 0.05, z, 0.46, 0.24, 0.42, Pal.WHITE, Bld.Layer.LEAVES)
		return
	if kind == "canyon":
		b.box(x, y - 0.05, z, 0.44, 0.28, 0.38, 0xc4582f, Bld.Layer.LEAVES)
		return
	var pick := b.randf()
	if pick < 0.14:
		pumpkin(b, x, y, z, b.randf_range(0.75, 1.08))
	elif pick < 0.30:
		red_mushroom(b, x, y, z, b.randf_range(0.75, 1.15))
	else:
		var h := b.randf_range(0.20, 0.46)
		for s in SIDES:
			b.box(x + s * 0.12, y - 0.05, z, 0.15, h * 0.9, 0.14, 0x3b9e2b, Bld.Layer.LEAVES, -s * 0.48)
		b.box(x, y - 0.04, z, 0.12, h, 0.12, 0x56bf32, Bld.Layer.LEAVES)
		if b.randf() > 0.42:
			b.box(x, y + h - 0.04, z, 0.32, 0.14, 0.32, b.pick([0xff3962, 0xff8e1c, 0xff68ef, Pal.WHITE]), Bld.Layer.LEAVES)
			b.box(x, y + h + 0.10, z, 0.14, 0.06, 0.14, Pal.LEMON, Bld.Layer.GLOW)

static func campfire_nook(b: Bld, x: float, y: float, z: float, pal: Dictionary,
		with_benches: bool = true, with_light: bool = true) -> void:
	# Soft warm hearth glow disk.
	b.box(x, y + 0.015, z, 3.4, 0.02, 3.4, 0x6b4728 if not bool(pal.is_lava) else 0x452221, Bld.Layer.PAVE)
	for i in 8:
		var ang := float(i) * TAU / 8.0
		b.box(x + cos(ang) * 0.98, y, z + sin(ang) * 0.98, 0.56, 0.36, 0.56, int(pal.ruin_stones[0]))
	b.box(x, y + 0.08, z, 1.42, 0.24, 0.36, pal.wood_dark)
	b.box(x, y + 0.08, z, 0.36, 0.24, 1.42, pal.wood_dark)
	b.box(x, y + 0.28, z, 0.78, 0.68, 0.78, pal.flame_col, Bld.Layer.GLOW)
	b.box(x, y + 0.62, z, 0.46, 0.58, 0.46, pal.flame_core, Bld.Layer.GLOW)
	if with_benches:
		b.box(x, y, z + 2.45, 2.7, 0.54, 0.68, pal.wood_mid)
		b.box(x - 2.35, y, z - 0.35, 0.68, 0.54, 2.5, pal.wood_mid)
		b.box(x + 2.25, y, z - 0.55, 0.68, 0.54, 2.3, pal.wood_dark)
	if with_light:
		b.add_light(Vector3(x, y + 1.8, z), int(pal.flame_col), 1.9, 16.0)

static func tree(b: Bld, x: float, y: float, z: float, w: float, h: float,
		pal: Dictionary, kind: String, far: bool = false, force_variant: String = "") -> void:
	var layer: int = Bld.Layer.FAR if far else Bld.Layer.LEAVES
	var style: String = force_variant if not force_variant.is_empty() else str(pal.tree_style)
	if kind == "nether" or style in ["crimson", "warped", "crimson_warped"]:
		var is_warped := (style == "warped") or (style == "crimson_warped" and (x > 2.0 or (absf(x) <= 2.0 and b.randf() > 0.5)))
		if not far:
			b.shade(x, y, z, w * 3.8, w * 3.8, b.slope_at(z))
		var stem_col := 0x165e61 if is_warped else 0x5c1a24
		var cap_a := 0x188c8c if is_warped else 0xa6212a
		var cap_b := 0x2fd6c6 if is_warped else 0xc72b30
		var vine_c := 0x20b5aa if is_warped else 0xd93829
		b.box(x, y - 0.5, z, w * 0.88, h * 0.64, w * 0.88, stem_col, layer)
		var cap_w := h * 0.58
		b.box(x, y + h * 0.58, z, cap_w, h * 0.25, cap_w, cap_a, layer)
		b.box(x, y + h * 0.82, z, cap_w * 0.72, h * 0.16, cap_w * 0.72, cap_b, layer)
		for s in SIDES:
			b.box(x + s * cap_w * 0.26, y + h * 0.60, z + s * cap_w * 0.22, 0.64, 0.62, 0.64, 0xffd24c, Bld.Layer.GLOW)
			b.box(x + s * cap_w * 0.42, y + h * 0.30, z - s * cap_w * 0.26, 0.24, h * 0.30, 0.24, vine_c, layer)
			if not far:
				b.box(x - s * cap_w * 0.34, y + h * 0.38, z + s * cap_w * 0.38, 0.22, h * 0.22, 0.22, vine_c, layer)
		return
	if kind == "end" or style == "chorus":
		if not far:
			b.shade(x, y, z, w * 3.0, w * 3.0, b.slope_at(z))
		var solid_l: int = Bld.Layer.FAR if far else Bld.Layer.SOLID
		b.box(x, y - 0.4, z, 0.96, h * 0.72, 0.96, 0x6b2f8c, solid_l)
		b.box(x, y + h * 0.70, z, 1.55, 1.45, 1.55, 0xf2d9ff, Bld.Layer.GLOW)
		for s in SIDES:
			var bh := h * b.randf_range(0.32, 0.56)
			b.box(x + s * 1.45, y + bh, z, 2.35, 0.78, 0.78, 0x5c247a, solid_l)
			b.box(x + s * 2.35, y + bh, z, 0.88, 2.45, 0.88, 0x7b32a3, solid_l)
			b.box(x + s * 2.35, y + bh + 2.35, z, 1.25, 1.25, 1.25, 0xf5c2ff, Bld.Layer.GLOW)
		return
	var foliage: Array = Pal.LEAVES
	if style == "pine" or (style == "oak_blossom" and kind == "forest" and b.randf() > 0.45):
		foliage = Pal.PINES
	elif style == "blossom" or (style == "oak_blossom" and b.randf() > 0.72):
		foliage = Pal.BLOSSOM
	elif style == "maple":
		foliage = Pal.MAPLE
	if not far:
		b.shade(x, y, z, w * 4.4, w * 4.4, b.slope_at(z))
	b.box(x, y - 0.55, z, w * 0.92, h * 0.77, w * 0.92, 0x7c452d, layer)
	b.box(x, y - 0.45, z, w * 1.18, h * 0.16, w * 1.18, 0x593121, layer)
	if foliage == Pal.PINES:
		for j in 5:
			var width := h * (0.50 - j * 0.091)
			b.box(x, y + h * (0.30 + j * 0.138), z, width, h * 0.15, width, int(foliage[j]), layer)
			if kind == "snow":
				b.box(x, y + h * (0.44 + j * 0.138), z, width * 1.04, h * 0.03, width * 1.04, Pal.WHITE, layer)
		return
	var r := h * 0.30
	b.box(x, y + h * 0.40, z, r * 1.94, h * 0.25, r * 1.66, int(foliage[0]), layer)
	b.box(x, y + h * 0.59, z, r * 1.78, h * 0.28, r * 1.86, int(foliage[2]), layer)
	b.box(x - r * 0.20, y + h * 0.82, z, r * 1.36, h * 0.17, r * 1.34, int(foliage[4]), layer)
	for i in 6:
		var ang := i * TAU / 6.0
		var k := b.randi_range(1, 3)
		var dx := cos(ang) * r * 0.96
		var dz := sin(ang) * r * 0.96
		var py := h * (k * 0.11 + 0.25) + y
		b.box(x + dx, py, z + dz, r * 0.84, r * 0.96, r * 0.82, int(foliage[k]), layer)
		if not far and b.randf() > 0.64 and foliage == Pal.LEAVES:
			b.box(x + dx, py - 0.26, z + dz, 0.32, 0.36, 0.32, 0xff4934, layer)

static func hedge(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float,
		pal: Dictionary, kind: String, drop: float = 0.0) -> void:
	# Biome-authentic shrub: organic fungal caps in Nether (no green hedges!),
	# Purpur/Chorus clusters in End, leafy blossom hedges in Overworld.
	var cols: Array = pal.hedge_cols
	var accent: int = int(pal.hedge_accent)
	if kind == "nether":
		b.box(x - w * 0.26, y - drop, z, w * 0.34, h * 0.52 + drop, d * 0.42, 0x165e61)
		b.box(x - w * 0.26, y + h * 0.50, z, w * 0.62, h * 0.48, d * 0.78, int(cols[1]))
		b.box(x - w * 0.26, y + h * 0.92, z, w * 0.42, h * 0.20, d * 0.56, int(cols[2]))
		b.box(x + w * 0.26, y - drop, z + 0.14, w * 0.30, h * 0.46 + drop, d * 0.38, 0x5c1a24)
		b.box(x + w * 0.26, y + h * 0.44, z + 0.14, w * 0.54, h * 0.40, d * 0.68, int(cols[0]))
		b.box(x, y + h * 0.62, z - d * 0.20, 0.34, 0.34, 0.34, accent, Bld.Layer.GLOW)
		return
	var accent_layer: int = Bld.Layer.GLOW if kind in ["end", "cave", "crystal"] else Bld.Layer.SOLID
	b.box(x, y - 0.08 - drop, z, w, h + drop, d, int(cols[0]))
	b.box(x, y + 0.40 * h, z, w + 0.04, h * 0.56, d + 0.05, int(cols[1]))
	b.box(x, y + h - 0.14, z, w + 0.08, 0.14, d + 0.08, int(cols[2]))
	var dots := maxi(2, int(w * 1.8))
	for j in dots:
		b.box(x + b.randf_range(-w * 0.45, w * 0.45), y + h - 0.02, z + b.randf_range(-d * 0.38, d * 0.38),
			0.22, 0.10, 0.22, accent if j % 2 == 0 else int(cols[2]), accent_layer)

static func crate_cluster(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float,
		pal: Dictionary, kind: String, drop: float = 0.0) -> void:
	if drop > 0.0:
		b.box(x, y - drop, z, w, drop, d, pal.wood_dark)
	var body_c := 0x5c2b30 if kind == "nether" else (0x6e428c if kind == "end" else 0x985732)
	var plank_c := 0x7d3a3a if kind == "nether" else (0x9260a3 if kind == "end" else 0xc78145)
	var trim_c := 0xf4ba2e if kind == "nether" else (0xe0c87e if kind == "end" else 0xffb255)
	var count := maxi(1, roundi(w / 1.82))
	var length := w / float(count)
	b.box(x, y, z, w, h, d, body_c)
	for i in count:
		var px := x + (float(i) + 0.5) * length - w * 0.5
		b.box(px, y + 0.074, z, length - 0.16, h - 0.16, d + 0.02, plank_c)
		for s in SIDES:
			b.box(px + s * (length - 0.2) * 0.5, y, z, 0.14, h + 0.034, d + 0.04, trim_c)
			b.box(px, y + h * 0.5 - 0.07, z, length - 0.18, 0.14, d + 0.062,
				trim_c, Bld.Layer.SOLID, atan2(h * 0.80, length) * s)
	for height in [0.0, h - 0.16]:
		b.box(x, y + height, z, w, 0.16, d + 0.08, trim_c)

static func hurdle_barricade(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float,
		pal: Dictionary, kind: String, drop: float = 0.0) -> void:
	if kind == "nether" or kind == "end":
		b.box(x, y - 0.1 - drop, z, w, h + drop, d, int(pal.kerb_stone))
		b.box(x, y + h - 0.16, z, w + 0.08, 0.16, d + 0.08, pal.trim_metal)
		var segs := maxi(1, int(w / 1.3))
		for j in segs:
			var px := x + (float(j) + 0.5) * w / float(segs) - w * 0.5
			b.box(px, y + h * 0.35, z, 0.28, h * 0.32, d + 0.06, pal.accent_glow, Bld.Layer.GLOW)
		return
	b.box(x, y - 0.1 - drop, z, w, h + drop, d, pal.wood_dark)
	b.box(x, y + h - 0.16, z, w + 0.06, 0.16, d + 0.08, Pal.HONEY)
	var count := maxi(1, int(w / 1.3))
	for j in count:
		var px := x + (float(j) + 0.5) * w / float(count) - w * 0.5
		for s in SIDES:
			b.box(px + 0.17 * s, y + h * 0.5 - 0.33, z, 0.22, 0.66, d + 0.05, Pal.LEMON, Bld.Layer.GLOW, s * 0.7)

static func cottage(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float,
		pal: Dictionary, kind: String, drop: float = 0.0) -> void:
	if kind == "nether":
		b.box(x, y - 1.2 - drop, z, w, h * 0.74 + 1.2 + drop, d, 0x3b2c35)
		b.box(x, y + h * 0.74, z, w + 0.55, 0.72, d + 0.55, 0x4f353d)
		b.box(x, y + h * 0.74 - 0.12, z, w + 0.62, 0.22, d + 0.62, pal.trim_metal)
		for sx in SIDES:
			for sz in SIDES:
				b.box(x + sx * w * 0.40, y + h * 0.74 + 0.72, z + sz * d * 0.40, 0.90, 1.05, 0.90, 0x261d24)
		for side in SIDES:
			b.box(x, y + 1.6, z + side * (d * 0.5 + 0.08), 1.45, 1.85, 0.16, pal.flame_col, Bld.Layer.GLOW)
			b.box(x, y + 1.78, z + side * (d * 0.5 + 0.16), 0.78, 1.25, 0.12, pal.flame_core, Bld.Layer.GLOW)
		return
	if kind == "end":
		b.box(x, y - 1.2 - drop, z, w, h * 0.72 + 1.2 + drop, d, 0xc7bd85)
		b.box(x, y + h * 0.72, z, w + 0.6, 0.68, d + 0.6, 0x9461a6)
		b.box(x, y + h * 0.72 + 0.68, z, w * 0.68, 0.85, d * 0.68, 0xa874b8)
		b.box(x, y + h * 0.72 + 1.53, z, 0.42, 1.45, 0.42, 0xfff4ff, Bld.Layer.GLOW)
		for side in SIDES:
			b.box(x, y + 1.5, z + side * (d * 0.5 + 0.08), 1.25, 1.9, 0.16, 0x3a2452)
			b.box(x, y + 1.8, z + side * (d * 0.5 + 0.16), 0.78, 1.2, 0.14, 0xe866ff, Bld.Layer.GLOW)
		return
	var roof: int = b.pick(pal.roof_cols)
	var wall: int = b.pick(pal.wall_cols)
	var eaves := y + h * 0.78
	b.box(x, y - 1.5 - drop, z, w + 0.25, 1.95 + drop, d + 0.25, int(pal.ruin_stones[0]))
	b.box(x, y + 0.42, z, w, h * 0.78 - 0.3, d, wall)
	for s in SIDES:
		b.box(x + s * (w * 0.5 - 0.2), y + 0.3, z, 0.42, h * 0.78, d + 0.14, pal.wood_dark)
	for side in SIDES:
		var p := z + d * 0.5 * side
		b.box(x, y + 0.2, p, 1.48, 2.35, 0.18, pal.wood_dark)
		b.box(x, y + 0.22, p + side * 0.11, 1.15, 2.12, 0.18, pal.wood_mid)
		for s in SIDES:
			var dx := x + s * w * 0.30
			b.box(dx, y + 1.35, p, 1.28, 1.56, 0.19, Pal.NAVY)
			b.box(dx, y + 1.46, p + 0.10 * side, 1.04, 1.34, 0.18, Pal.LEMON, Bld.Layer.GLOW)
			b.box(dx, y + 1.46, p + 0.18 * side, 0.13, 1.34, 0.08, pal.wood_dark)
			b.box(dx, y + 1.18, p + 0.22 * side, 1.45, 0.22, 0.42, pal.wood_mid)
			b.box(dx, y + 1.38, p + 0.28 * side, 1.12, 0.16, 0.26, pal.ruin_moss)
		b.box(x, y + 2.65, p, 3.25, 0.20, 1.35, pal.wood_dark)
	for i in 6:
		var step := w * 0.095
		b.box(x, eaves + i * step, z, w * (1.22 - 0.18 * i), step, d + 0.90, roof)
		if i < 4:
			b.box(x, eaves + i * step, z, w * (1.04 - 0.18 * i), step, d + 0.96, wall)
	b.box(x, eaves + 6.0 * w * 0.095, z, w * 0.36, 0.32, d + 1.02, pal.wood_dark)
	# Smoking stone chimney.
	b.box(x - w * 0.26, eaves + 0.5, z - 1.1, 1.05, 3.1, 1.05, int(pal.ruin_stones[0]))
	b.box(x - w * 0.26, eaves + 3.55, z - 1.1, 1.32, 0.44, 1.32, int(pal.ruin_stones[1]))
	b.box(x - w * 0.26, eaves + 4.35, z - 1.1, 0.65, 0.55, 0.65, 0xe8edf5, Bld.Layer.GLOW)

static func watchtower(b: Bld, x: float, y: float, z: float, w: float, h: float,
		pal: Dictionary, kind: String, drop: float = 0.0, with_pennant: bool = false) -> void:
	if kind == "nether":
		b.box(x, y - 1.2 - drop, z, w, h * 0.88 + 1.2 + drop, w, 0x3b2c35)
		b.box(x, y - 1.2 - drop, z, w + 0.4, 2.0 + drop, w + 0.4, 0x261d24)
		b.box(x, y + h * 0.52, z, w + 0.32, 0.36, w + 0.32, pal.trim_metal)
		b.box(x, y + h * 0.88, z, w + 0.55, 0.8, w + 0.55, 0x4f353d)
		for sx in SIDES:
			for sz in SIDES:
				b.box(x + sx * w * 0.42, y + h * 0.88 + 0.8, z + sz * w * 0.42, 0.95, 1.2, 0.95, 0x34242b)
		b.box(x, y + h * 0.88 + 0.8, z, w * 0.56, 0.85, w * 0.56, pal.flame_col, Bld.Layer.GLOW)
		for side in SIDES:
			b.box(x, y + h * 0.34, z + side * (w * 0.5 + 0.08), 0.92, 1.55, 0.18, pal.flame_col, Bld.Layer.GLOW)
		return
	if kind == "end":
		b.box(x, y - 1.2 - drop, z, w, h * 0.94 + 1.2 + drop, w, 0x1e1330)
		b.box(x, y - 1.2 - drop, z, w + 0.35, 1.8 + drop, w + 0.35, 0x2f1e47)
		b.box(x, y + h * 0.94, z, w + 0.45, 0.72, w + 0.45, 0x804f94)
		end_crystal(b, x, y + h * 0.94 + 0.72, z, 2.35)
		return
	b.box(x, y - 1.6 - drop, z, w, h * 0.78 + 1.6 + drop, w, int(pal.ruin_stones[0]))
	b.box(x, y - 1.6 - drop, z, w + 0.3, 1.8 + drop, w + 0.3, int(pal.ruin_stones[2]))
	var courses := maxi(3, int(h * 0.45))
	for i in courses:
		b.box(x, y + float(i) * (h * 0.78 / float(courses)), z, w * 1.02, 0.48, w * 1.02, b.pick(pal.ruin_stones))
	var top := y + h * 0.78
	b.box(x, top, z, w + 0.85, 0.55, w + 0.85, pal.wood_dark)
	b.box(x, top + 0.55, z, w + 0.65, 1.15, w + 0.65, int(pal.ruin_stones[1]))
	for sx in SIDES:
		for sz in SIDES:
			b.box(x + sx * (w * 0.5 + 0.12), top + 1.7, z + sz * (w * 0.5 + 0.12), 0.95, 0.95, 0.95, int(pal.ruin_stones[0]))
			b.box(x + sx * (w * 0.5 + 0.12), top + 2.65, z + sz * (w * 0.5 + 0.12), 0.72, 0.16, 0.72, pal.ruin_moss)
	for side in SIDES:
		b.box(x, y + h * 0.42, z + side * (w * 0.5 + 0.06), 0.85, 1.45, 0.16, Pal.NAVY)
		b.box(x, y + h * 0.45, z + side * (w * 0.5 + 0.12), 0.48, 1.05, 0.14, Pal.LEMON, Bld.Layer.GLOW)
	if with_pennant:
		for i in 4:
			var rw := (w + 0.6) * (1.0 - float(i) * 0.22)
			b.box(x, top + 2.2 + float(i) * 0.65, z, rw, 0.68, rw, 0x8c4727)
		pennant(b, x, top + 4.8, z, 1.35, Pal.BLUE)

static func ruin(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float,
		pal: Dictionary, kind: String, drop: float = 0.0) -> void:
	var stone_a: int = int(pal.ruin_stones[0])
	var stone_b: int = int(pal.ruin_stones[1])
	b.box(x, y - drop, z, w, h * 0.34 + drop, d, stone_a)
	b.box(x - w * 0.24, y + h * 0.34, z - d * 0.18, w * 0.52, h * 0.66, d * 0.52, stone_a)
	b.box(x + w * 0.22, y + h * 0.34, z + d * 0.22, w * 0.42, h * 0.38, d * 0.42, stone_b)
	if kind == "nether":
		b.box(x - w * 0.24, y + h, z - d * 0.18, w * 0.58, 0.26, d * 0.58, pal.trim_metal)
		b.box(x + w * 0.22, y + h * 0.72, z + d * 0.22, 0.64, 0.56, 0.64, pal.flame_col, Bld.Layer.GLOW)
		b.box(x + w * 0.04, y + h * 0.46, z - d * 0.16, 0.16, h * 0.42, 0.16, 0x261d24)
	elif kind == "end":
		b.box(x - w * 0.24, y + h, z - d * 0.18, w * 0.64, 0.30, d * 0.64, int(pal.path_stones[2]))
		b.box(x + w * 0.22, y + h * 0.72, z + d * 0.22, 0.28, 1.35, 0.28, 0xfff4ff, Bld.Layer.GLOW)
	else:
		b.box(x - w * 0.24, y + h, z - d * 0.18, w * 0.62, 0.24, d * 0.62, pal.ruin_moss)
		if int(pal.vine_col) != 0:
			b.box(x - w * 0.24, y + h * 0.45, z - d * 0.46, 0.36, h * 0.50, 0.14, int(pal.vine_col))
		b.box(x + w * 0.22, y + h * 0.72, z + d * 0.22, 0.48, 0.44, 0.48, pal.flame_col, Bld.Layer.GLOW)

static func rubble(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float,
		pal: Dictionary, kind: String, drop: float = 0.0) -> void:
	b.box(x - w * 0.2, y - drop, z, w * 0.58, h + drop, d * 0.85, int(pal.ruin_stones[0]))
	b.box(x + w * 0.22, y - drop, z + d * 0.12, w * 0.48, h * 0.74 + drop, d * 0.72, int(pal.ruin_stones[1]))
	b.box(x - w * 0.2, y + h, z, w * 0.44, 0.20, d * 0.54, int(pal.ruin_moss),
		Bld.Layer.GLOW if kind == "nether" else Bld.Layer.SOLID)

static func pillar(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float,
		pal: Dictionary, kind: String, drop: float = 0.0) -> void:
	b.box(x, y - drop, z, w + 0.55, 0.55 + drop, d + 0.55, int(pal.ruin_stones[1]))
	b.box(x, y + 0.55, z, w * 0.84, h - 1.15, d * 0.84, int(pal.ruin_stones[0]))
	b.box(x, y + h * 0.52, z, w * 0.92, 0.28, d * 0.92, pal.accent_glow, Bld.Layer.GLOW)
	b.box(x, y + h - 0.60, z, w + 0.48, 0.60, d + 0.48, int(pal.ruin_stones[1]))
	if kind == "end":
		b.box(x, y + h, z, 0.30, 1.3, 0.30, 0xfff4ff, Bld.Layer.GLOW)
	elif kind == "nether":
		b.box(x, y + h, z, w * 0.52, 0.65, d * 0.52, pal.flame_col, Bld.Layer.GLOW)

static func cracked_wall(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float,
		pal: Dictionary, kind: String, drop: float = 0.0) -> void:
	var stone_cols: Array = [0x6e7b94, 0x8692ab, 0x566078]
	var crack_col := 0xffaa22
	var core_col := 0xffe484
	if kind == "nether":
		stone_cols = [0x3b2c35, 0x4f353d, 0x2a1c24]
	elif kind == "end":
		stone_cols = [0x2a1a42, 0x3d2859, 0x1e1230]
		crack_col = 0xff44ff
		core_col = 0xffb8ff
	b.box(x, y - drop, z, w, h + drop, d, int(stone_cols[0]))
	for row in range(4):
		var by := y + float(row) * (h / 4.0)
		var bh := h / 4.0 - 0.05
		var offset := 0.55 if row % 2 == 1 else 0.0
		for col in range(4):
			var bx := x + (float(col) - 1.5) * (w * 0.24) + offset * 0.45
			var bw := w * 0.22
			if absf(bx - x) + bw * 0.5 <= w * 0.52:
				b.box(bx, by, z, bw, bh, d + 0.06, int(stone_cols[(row + col) % 3]))
	b.box(x, y + h - 0.22, z, w + 0.16, 0.24, d + 0.16, crack_col, Bld.Layer.GLOW)
	for face in SIDES:
		var fz := z + face * (d * 0.5 + 0.08)
		for seg in [
			Vector4(-2.2, 0.85, 0.62, 1.9),
			Vector4(-0.7, 1.30, -0.58, 2.2),
			Vector4(0.8, 0.90, 0.66, 2.0),
			Vector4(2.1, 1.25, -0.54, 1.8),
		]:
			b.box(x + seg.x, y + seg.y - seg.w * 0.5, fz, 0.30, seg.w, 0.10, crack_col, Bld.Layer.GLOW, seg.z)
			b.box(x + seg.x, y + seg.y - seg.w * 0.36, fz + face * 0.03, 0.13, seg.w * 0.72, 0.08, core_col, Bld.Layer.GLOW, seg.z)
	# Flanking low stone jambs frame the secret alcove wall nicely.
	for s in SIDES:
		b.box(x + s * (w * 0.5 + 0.45), y - drop, z, 0.9, h + 0.6 + drop, d + 0.4, int(pal.ruin_stones[1]))

# --- Tiered Minecraft Dungeons terrain, cliffs, bridges & grand gates ---

static func winding_dungeon_path(b: Bld, x: float, y: float, z: float, w: float, d: float,
		slope: float, pal: Dictionary, is_plaza: bool, is_wing: bool, is_run_highway: bool) -> void:
	var use_sand := is_plaza and b.kind not in ["nether", "end", "snow", "canyon", "cave", "crystal"]
	var base_c: int = int(pal.ground_base) if not use_sand else 0x72c742
	var patch_cols: Array = pal.ground_patches
	var stone_cols: Array = pal.path_stones
	b.box(x, y - 0.14, z, w, 0.16, d, base_c, Bld.Layer.GROUND, 0.0, slope)
	# Subtle tonal biome patches (no harsh dark rectangles!).
	var patch_n := maxi(4, int(w * d * 0.012))
	for i in patch_n:
		var px := x + b.randf_range(-w * 0.44, w * 0.44)
		var dz := b.randf_range(-d * 0.44, d * 0.44)
		var pw := b.randf_range(3.2, 7.0)
		var pd := b.randf_range(3.0, 6.2)
		b.box(px, y + dz * slope + 0.012, z + dz, pw, 0.024, pd, b.pick(patch_cols), Bld.Layer.GROUND, 0.0, slope)
	if is_run_highway:
		# Connected weathered cobblestone/basalt/Purpur highway ribbon for Zombie Run.
		b.box(x, y + 0.026, z, 24.4, 0.04, d + 0.08, int(stone_cols[0]), Bld.Layer.PAVE, 0.0, slope)
		var segs := maxi(1, int(d / 6.0))
		for i in segs:
			var dz := -d * 0.5 + (float(i) + 0.5) * (d / float(segs))
			var py := y + dz * slope
			for col_i in [-2, -1, 0, 1, 2]:
				b.box(x + float(col_i) * 4.6, py + 0.036, z + dz, 4.4, 0.026, 5.8,
					b.pick(stone_cols), Bld.Layer.PAVE, 0.0, slope)
		for side in SIDES:
			b.box(12.6 * side, y + 0.028, z, 1.15, 0.09, d, int(pal.kerb_stone), Bld.Layer.GROUND, 0.0, slope)
			b.box(12.0 * side, y + 0.05, z, 0.24, 0.04, d, int(pal.accent_glow), Bld.Layer.GLOW, 0.0, slope)
			for j in int(d / 5.0):
				var p := -d * 0.5 + 2.5 + float(j) * 5.0
				var launch_open := false
				for sb in b.track.sky_blocks_near(z + p):
					if bool(sb.launch) and signf(float(sb.side)) == side and absf((z + p) - float(sb.z)) < 4.8:
						launch_open = true
						break
				if launch_open:
					b.box(13.05 * side, y + slope * p + 0.05, z + p, 1.15, 0.07, 2.3, 0xffd646, Bld.Layer.GLOW, 0.0, slope)
					b.box(13.70 * side, y + slope * p + 0.07, z + p, 0.48, 0.07, 1.3, Pal.WHITE, Bld.Layer.GLOW, 0.0, slope)
		return
	if is_plaza:
		# Continuous cobblestone village square with grassy perimeter & cosy warm dirt shoulders.
		b.box(x, y + 0.020, z, 31.0, 0.032, d + 0.08, 0xd4be8e if use_sand else int(pal.ground_base), Bld.Layer.GROUND, 0.0, slope)
		b.box(x, y + 0.036, z, 11.2, 0.034, d + 0.08, int(stone_cols[0]), Bld.Layer.PAVE, 0.0, slope)
		var step_pz := 5.0
		var cnt_p := maxi(1, int(d / step_pz))
		for i in cnt_p:
			var dz := -d * 0.5 + (float(i) + 0.5) * (d / float(cnt_p))
			var py := y + dz * slope
			for ox in [-3.4, 0.0, 3.4]:
				b.box(x + ox + b.randf_range(-0.3, 0.3), py + 0.044, z + dz, 3.6, 0.028, 4.9, b.pick(stone_cols), Bld.Layer.PAVE, 0.0, slope)
			for side in SIDES:
				b.box(x + side * 6.0, py + 0.038, z + dz, 1.1, 0.038, 3.2, int(pal.kerb_stone), Bld.Layer.PAVE, 0.0, slope)
		return
	if not is_wing and w >= 24.0:
		# Continuous curving cobblestone / ash-basalt / Purpur causeway ribbon!
		var count := maxi(1, int(d / 4.0))
		var step_z := d / float(count)
		for i in count:
			var dz := -d * 0.5 + (float(i) + 0.5) * step_z
			var wz := z + dz
			var curve_x: float = b.track.adventure_road_x(wz) if b.mode == "adventure" else sin(wz * 0.042) * 2.8
			var sx := x + curve_x
			var py := y + dz * slope
			var road_w := 10.6 if b.kind != "nether" else 12.2
			# Adjacent strips meet at their edges. Raise the inset stones slightly
			# above the base so their coplanar faces cannot flicker while running.
			b.box(sx, py + 0.030, wz, road_w, 0.036, step_z, b.pick(stone_cols), Bld.Layer.PAVE, 0.0, slope)
			var jog := 1.0 if i % 2 == 0 else -1.0
			b.box(sx + jog * (road_w * 0.25), py + 0.052, wz, road_w * 0.52, 0.028, step_z * 0.9, b.pick(stone_cols), Bld.Layer.PAVE, 0.0, slope)
			for side in SIDES:
				b.box(sx + side * (road_w * 0.5 + 0.55), py + 0.036, wz, 1.15, 0.05, step_z, int(pal.kerb_stone), Bld.Layer.GROUND, 0.0, slope)

static func stepped_cliff_terrace(b: Bld, x_inner: float, side: float, z0: float, z1: float,
		y_base: float, pal: Dictionary, kind: String, with_cascade: bool = false, with_props: bool = true) -> void:
	# Places multi-tiered Minecraft Dungeons cliffs just outside exposed void boundaries.
	var lo := minf(z0, z1)
	var hi := maxf(z0, z1)
	var mid := (lo + hi) * 0.5
	var length := hi - lo
	if length < 4.0:
		return
	var cx := x_inner + side * 4.4
	if not b.sky_block_clear(cx, mid, 7.5):
		return
	var strata_h := b.randf_range(2.6, 4.4)
	# Tier 1: rocky cliff face directly flanking the edge (low enough for camera sightline).
	b.box(x_inner + side * 2.8, y_base - 4.2, mid, 5.2, 4.2 + strata_h * 0.55, length + 0.6, int(pal.cliff_mid))
	b.box(x_inner + side * 2.8, y_base + strata_h * 0.55, mid, 5.5, 0.55, length + 0.8, int(pal.cliff_top))
	# Tier 2: higher stepped cliff ridge with deep volcanic/moss/obsidian strata behind.
	b.box(x_inner + side * 7.6, y_base - 6.5, mid, 5.8, 6.5 + strata_h * 1.35, length + 1.0, b.pick(pal.cliff_deep))
	b.box(x_inner + side * 7.6, y_base + strata_h * 1.35, mid, 6.1, 0.65, length + 1.2, int(pal.cliff_top))
	# Tier 3: occasional upper ledge overhang + hanging vines.
	if int(pal.vine_col) != 0:
		var vine_n := maxi(2, int(length / 5.5))
		for i in vine_n:
			var vz := lo + (float(i) + 0.5) * length / float(vine_n)
			var vh := b.randf_range(1.6, 3.2)
			b.box(x_inner + side * 0.15, y_base + strata_h * 0.55 - vh, vz, 0.22, vh, 0.65, int(pal.vine_col), Bld.Layer.LEAVES)
	if with_cascade and kind != "end":
		var cz := mid + b.randf_range(-length * 0.18, length * 0.18)
		if bool(pal.is_lava):
			lavafall(b, x_inner + side * 0.55, y_base + strata_h * 1.35, cz, b.randf_range(3.2, 4.6), 24.0)
			# Recessed glowing lava trench strip running right beneath the cliff face.
			b.box(x_inner + side * 1.8, y_base - 1.65, mid, 3.2, 0.35, length * 0.82, pal.water_col, Bld.Layer.GLOW)
			b.box(x_inner + side * 1.8, y_base - 1.48, cz, 2.2, 0.22, 4.4, pal.water_foam, Bld.Layer.GLOW)
		else:
			waterfall(b, x_inner + side * 0.55, y_base + strata_h * 1.35, cz, b.randf_range(3.0, 4.4), 24.0)
			b.box(x_inner + side * 1.6, y_base - 1.55, mid, 3.0, 0.30, length * 0.82, pal.water_col, Bld.Layer.FAR)
			b.box(x_inner + side * 1.6, y_base - 1.40, cz, 2.4, 0.20, 4.0, pal.water_foam, Bld.Layer.FAR)
	if with_props:
		# Place framing trees / giant fungi / Chorus trees on Tier 2 cliff ledge.
		var tree_n := maxi(1, int(length / 13.0))
		for i in tree_n:
			var tz := lo + (float(i) + 0.5) * length / float(tree_n) + b.randf_range(-1.6, 1.6)
			var tx := x_inner + side * 7.8
			if kind == "nether":
				tree(b, tx, y_base + strata_h * 1.35 + 0.65, tz, 1.4, b.randf_range(6.8, 9.8), pal, kind, false, "crimson" if side < 0.0 else "warped")
			elif kind == "end":
				tree(b, tx, y_base + strata_h * 1.35 + 0.65, tz, 1.2, b.randf_range(6.0, 9.2), pal, kind, false, "chorus")
			else:
				var fvar := "blossom" if (kind == "village" and (i + int(absf(mid))) % 3 == 0) else ""
				tree(b, tx, y_base + strata_h * 1.35 + 0.65, tz, 1.5, b.randf_range(6.8, 10.2), pal, kind, false, fvar)
			# Small micro-clutter on Tier 1 terrace.
			ground_clutter(b, x_inner + side * 2.4, y_base + strata_h * 0.55 + 0.55, tz + 1.8, pal, kind)

static func arched_side_bridge(b: Bld, x: float, y: float, z: float, w: float, d: float,
		pal: Dictionary, kind: String) -> void:
	if kind == "nether":
		b.box(x, y - 0.55, z, w, 0.55, d, 0x3b2f37)
		b.box(x, y - 0.08, z, w, 0.14, d, int(pal.path_stones[1]), Bld.Layer.PAVE)
		for side in SIDES:
			b.box(x, y + 0.0, z + side * (d * 0.5 - 0.35), w + 0.4, 0.72, 0.70, 0x261d24)
			b.box(x, y + 0.72, z + side * (d * 0.5 - 0.35), w + 0.5, 0.18, 0.80, pal.trim_metal)
			dungeon_lamp(b, x + 0.0, y + 0.85, z + side * (d * 0.5 - 0.35), pal, kind, 0.65)
		return
	if kind == "end":
		b.box(x, y - 0.55, z, w, 0.55, d, 0x804f94)
		b.box(x, y - 0.08, z, w, 0.14, d, int(pal.path_stones[0]), Bld.Layer.PAVE)
		for side in SIDES:
			b.box(x, y + 0.0, z + side * (d * 0.5 - 0.35), w + 0.4, 0.68, 0.65, 0x9461a6)
			dungeon_lamp(b, x, y + 0.68, z + side * (d * 0.5 - 0.35), pal, kind, 0.75)
		return
	# Cozy arched wooden bridge over a brook.
	var planks := maxi(5, int(w / 0.85))
	var dx := w / float(planks)
	for i in planks:
		var t := (float(i) + 0.5) / float(planks) - 0.5
		var lift := (1.0 - 4.0 * t * t) * 0.38
		b.box(x + t * w, y - 0.12 + lift, z, dx - 0.04, 0.24, d, b.pick(Pal.OAK))
	for side in SIDES:
		var rz := z + side * (d * 0.5 - 0.22)
		b.box(x, y + 0.76, rz, w, 0.18, 0.22, pal.wood_dark)
		for px in [-w * 0.46, 0.0, w * 0.46]:
			b.box(x + px, y + 0.02, rz, 0.26, 1.02, 0.26, pal.wood_dark)

static func stage_gate(b: Bld, z: float, y: float, half_span: float, pal: Dictionary,
		kind: String, is_race_gate: bool = false) -> void:
	# Adventure's overhead camera sees through the gate as we cross. Connect
	# its towers with inlaid lines so a lintel cannot hide the runner or bosses.
	var open_gate := b.mode == "adventure"
	if open_gate:
		for edge in SIDES:
			var edge_z := z + edge * 1.1
			b.box(0.0, b.height_at(0.0, edge_z) + 0.12, edge_z, half_span * 2.0, 0.04, 0.24,
					pal.accent_glow, Bld.Layer.GLOW, 0.0, b.slope_at(edge_z))
	if is_race_gate:
		b.add_ceiling(-half_span - 1.5, half_span + 1.5, z - 2.2, z + 2.2, y + 10.6)
	if is_race_gate or (open_gate and z == -b.track.adventure_length):
		for i in int(half_span * 2.0):
			for j in 2:
				var cx := float(i) - half_span + 0.5
				var cy := b.height_at(0.0, z + float(j) - 0.5) + 0.055
				b.box(cx, cy, z + float(j) - 0.5, 1.0, 0.03, 1.0,
					Pal.WHITE if (i + j) % 2 == 0 else int(pal.kerb_stone), Bld.Layer.GROUND, 0.0, b.slope_at(z + float(j) - 0.5))
	var top_y := y + (11.2 if is_race_gate else 8.8)
	var span_w := half_span * 2.0 + 3.0
	if kind == "nether":
		# Gilded blackstone bastion arch with iron portcullis teeth & braziers.
		for side in SIDES:
			var gx := side * (half_span + 0.8)
			b.box(gx, y - 1.2, z, 3.8, top_y - y + 2.6, 3.8, 0x34242b)
			b.box(gx, y + 1.2, z, 4.1, 0.45, 4.1, pal.trim_metal)
			b.box(gx, top_y + 1.4, z, 4.3, 0.85, 4.3, 0x47333b)
			for cx in [-1.4, 1.4]:
				for cz in [-1.4, 1.4]:
					b.box(gx + cx, top_y + 2.25, z + cz, 0.9, 1.2, 0.9, 0x261d24)
			b.box(gx, top_y + 2.25, z, 1.4, 1.1, 1.4, pal.flame_col, Bld.Layer.GLOW)
		if open_gate:
			return
		b.box(0.0, top_y, z, span_w, 1.85, 3.0, 0x34242b)
		b.box(0.0, top_y - 0.16, z, span_w - 1.0, 0.42, 3.2, pal.trim_metal)
		# Portcullis hanging teeth (high overhead so camera & players stay completely clear).
		var bars := maxi(4, int(span_w / 3.4))
		for bi in bars:
			var bx := (float(bi) - float(bars - 1) * 0.5) * 3.1
			b.box(bx, top_y - 1.55, z, 0.30, 1.55, 0.30, 0x1d1820)
		return
	if kind == "end":
		# Monolithic Purpur temple pediment arch flanked by obsidian End-Crystal spires.
		for side in SIDES:
			var gx := side * (half_span + 0.8)
			b.box(gx, y - 1.2, z, 3.8, top_y - y + 3.2, 3.8, 0x221436)
			b.box(gx, top_y + 2.0, z, 4.2, 0.72, 4.2, 0x9461a6)
			end_crystal(b, gx, top_y + 2.72, z, 2.2)
		if open_gate:
			return
		b.box(0.0, top_y, z, span_w, 1.9, 3.0, 0xa874b8)
		b.box(0.0, top_y + 1.9, z, span_w * 0.72, 1.3, 2.6, 0x9461a6)
		b.box(0.0, top_y + 3.2, z, span_w * 0.42, 1.05, 2.2, 0xbc88cc)
		b.box(0.0, top_y - 0.15, z, span_w - 2.0, 0.28, 3.1, pal.accent_glow, Bld.Layer.GLOW)
		return
	# Overworld medieval stone archway with timber trim & warm hanging lanterns.
	for side in SIDES:
		var gx := side * (half_span + 0.8)
		b.box(gx, y - 1.2, z, 3.6, top_y - y + 2.2, 3.6, int(pal.ruin_stones[0]))
		b.box(gx, top_y + 1.0, z, 4.2, 0.85, 4.2, int(pal.ruin_stones[1]))
		b.box(gx, top_y + 1.85, z, 1.3, 1.15, 1.3, pal.flame_col, Bld.Layer.GLOW)
		pennant(b, gx, top_y + 2.0, z, 1.25, Pal.BLUE if z > -900.0 else Pal.RED)
	if open_gate:
		return
	b.box(0.0, top_y, z, span_w, 1.8, 2.8, int(pal.ruin_stones[1]))
	b.box(0.0, top_y + 1.8, z, span_w, 0.55, 3.1, int(pal.ruin_stones[0]))
	for ci in int(span_w / 3.0):
		var cx := (float(ci) - float(int(span_w / 3.0) - 1) * 0.5) * 2.9
		b.box(cx, top_y + 2.35, z, 1.15, 0.82, 2.6, int(pal.ruin_stones[2]))
	for s in SIDES:
		b.box(s * (half_span - 1.2), top_y - 1.75, z, 0.22, 1.75, 0.22, 0x2b344a)
		b.box(s * (half_span - 1.2), top_y - 2.35, z, 0.72, 0.78, 0.72, pal.flame_col, Bld.Layer.GLOW)

static func floating_end_islet(b: Bld, x: float, y: float, z: float, w: float, d: float) -> void:
	b.box(x, y - 1.0, z, w, 1.0, d, 0xded599, Bld.Layer.FAR)
	b.box(x, y - 3.6, z, w * 0.78, 2.7, d * 0.78, 0x3a2a54, Bld.Layer.FAR)
	b.box(x, y - 6.8, z, w * 0.48, 3.4, d * 0.48, 0x201433, Bld.Layer.FAR)
	# Mini Purpur colonnade / stray floating End-stone cubes matching Concept Plate 4.
	b.box(x, y, z, w * 0.56, 3.6, 1.4, 0xa874b8, Bld.Layer.FAR)
	b.box(x, y + 3.6, z, w * 0.64, 0.8, 1.8, 0x9461a6, Bld.Layer.FAR)
	b.box(x + w * 0.38, y + b.randf_range(0.5, 4.5), z - d * 0.35, 1.4, 1.4, 1.4, 0xded599, Bld.Layer.FAR)
	b.box(x - w * 0.42, y - b.randf_range(1.5, 4.0), z + d * 0.28, 1.2, 1.2, 1.2, 0xa874b8, Bld.Layer.FAR)

static func distant_backdrop_island(b: Bld, x: float, y: float, z: float, w: float, d: float,
		pal: Dictionary, kind: String) -> void:
	var grass: int = int(pal.cliff_top)
	if kind == "end":
		floating_end_islet(b, x, y, z, w, d)
		return
	b.box(x, y - 1.0, z, w, 1.0, d, grass, Bld.Layer.FAR)
	b.box(x, y - 3.4, z, w * 0.92, 2.5, d * 0.92, int(pal.cliff_mid), Bld.Layer.FAR)
	for i in 3:
		b.box(x, y - 6.6 - float(i) * 3.8, z, w * (0.76 - float(i) * 0.18), 4.0, d * (0.76 - float(i) * 0.18),
			b.pick(pal.cliff_deep), Bld.Layer.FAR)
	if kind == "nether":
		if b.randf() > 0.45:
			nether_pillar(b, x, y, z, 5.8, b.randf_range(14.0, 28.0))
		else:
			mesa(b, x, y, z, w * 0.85, b.randf_range(14.0, 26.0), true)
		if b.randf() > 0.55:
			lavafall(b, x, y, z + d * 0.5, w * 0.34, 38.0)
	elif kind == "village":
		if b.randf() > 0.65:
			windmill(b, x, y, z, 1.95)
		else:
			cottage(b, x, y, z, 6.2, 5.4, 5.6, pal, kind)
		waterfall(b, x, y, z + d * 0.5, w * 0.32, 42.0)
	elif kind == "canyon":
		mesa(b, x, y, z, w, b.randf_range(16.0, 42.0), false)
	elif kind == "crystal":
		for k in 4:
			gem(b, x + b.randf_range(-3.6, 3.6), y, z, b.randf_range(7.0, 22.0))
	else:
		for k in range(-1, 2):
			tree(b, x + float(k) * 4.2, y, z + float(k) * 0.5, 1.7, b.randf_range(7.5, 12.5), pal, kind, true)
		if b.randf() > 0.55:
			waterfall(b, x, y, z + d * 0.5, w * 0.32, 40.0)
