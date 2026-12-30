extends RefCounted

## Modular procedural voxel assemblies shared across Skybolt's world styles.
## Buildings, plants and terrain for the Dungeons style live in the *_kit.gd files.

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

## Flat pixel disc built from strips, so it can follow a sloping floor.
static func floor_disc(b: Bld, x: float, y: float, z: float, r: float, rgb: int, lift: float, slope: float) -> void:
	var rows := maxi(3, roundi(r / 0.42))
	var step := r * 2.0 / float(rows)
	for i in rows:
		var dz := (float(i) + 0.5) * step - r
		var half := sqrt(maxf(0.0, r * r - dz * dz))
		half = maxf(0.2, snappedf(half, 0.2))
		b.vox(Bld.Mat.PLAIN, x, y + lift - 0.10 + dz * slope, z + dz, half * 2.0, 0.10, step + 0.01, rgb, 0.0, 0.0, -1, Bld.Layer.GROUND, slope)

## Rainbow-sheened slick with a lobed outline and stray drops.
static func oil_puddle(b: Bld, puddle: Dictionary) -> void:
	var r: float = float(puddle.get("r", 3.6))
	var x: float = float(puddle.x)
	var y: float = float(puddle.y)
	var z: float = float(puddle.z)
	var slope: float = b.slope_at(z)
	var lobes := [Vector3(0.0, 0.0, 0.74), Vector3(0.52, -0.30, 0.44), Vector3(-0.50, 0.34, 0.46), Vector3(-0.42, -0.46, 0.34), Vector3(0.40, 0.52, 0.34)]
	var bands := [[1.0, 0x4b3f86], [0.80, 0x6a57b0], [0.58, 0x5f93b8], [0.36, 0x9a78d2], [0.18, 0x7cc7cf]]
	for ring in bands.size():
		for lobe: Vector3 in lobes:
			var size: float = r * lobe.z * float(bands[ring][0])
			if size > 0.25:
				floor_disc(b, x + lobe.x * r, y + lobe.y * r * slope, z + lobe.y * r, size, int(bands[ring][1]), 0.062 + 0.006 * float(ring), slope)
	for i in 5:
		var ang := float(i) * TAU / 5.0 + 0.7
		var at := Vector2(cos(ang), sin(ang)) * r * 1.14
		floor_disc(b, x + at.x, y + at.y * slope, z + at.y, 0.34, 0x5f4ea0, 0.062, slope)
	b.motes(Bld.Mote.SPARKLE, Vector3(x, y + 0.1, z), Vector3(r * 0.6, 0.0, r * 0.6), 7, 0.11, [0x8ff4ff, 0xe0a8ff], 0.8, 0.2)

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

static func chest_pad(b: Bld, chest: Dictionary, pal: Dictionary) -> void:
	var p: Vector3 = chest.pos
	var slope: float = b.slope_at(p.z)
	b.shade(p.x, p.y, p.z, 3.0, 2.6, slope)
	b.box(p.x, p.y - 0.02, p.z, 2.45, 0.08, 2.25, Pal.NAVY, Bld.Layer.GROUND, 0.0, slope)
	b.box(p.x, p.y + 0.05, p.z, 2.25, 0.04, 2.05, 0xffbf16, Bld.Layer.GLOW, 0.0, slope)
	b.box(p.x, p.y + 0.075, p.z, 1.90, 0.03, 1.70, int(pal.path_stones[0]), Bld.Layer.GROUND, 0.0, slope)

# --- Small plants and clutter for the arcade style ---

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
