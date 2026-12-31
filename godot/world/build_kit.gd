extends RefCounted

## Architecture and set dressing for the Dungeons world style. Most kits build in a
## local frame opened with b.enter(): front faces +Z, ground is y = 0.

const Pal = preload("res://world/biome_palette.gd")
const Bld = preload("res://world/builder.gd")
const Flora = preload("res://world/flora_kit.gd")
const SIDES: Array[float] = [-1.0, 1.0]
const IRON := 0x3a4150
const GOLD := 0xf0b92f
const LAMP_WARM := 0xffb347

# --- Shared parts ---

## Row of voussoirs along a half ellipse in the local XY plane.
static func arch(b: Bld, x: float, spring: float, z: float, span: float, rise: float, thick: float,
		depth: float, mat: int, tones: Array, keystone: int = -1) -> void:
	var count := maxi(7, int((span + rise) * 0.95 / maxf(0.7, thick * 0.85)))
	count += 1 - count % 2
	var rx := span * 0.5 + thick * 0.5
	var ry := rise + thick * 0.5
	for i in count:
		var ang := PI * (float(i) + 0.5) / float(count)
		var at := Vector3(x + cos(ang) * rx, spring + sin(ang) * ry, z)
		var tangent := Vector2(-sin(ang) * rx, cos(ang) * ry)
		var length := tangent.length() * PI / float(count) * 1.10
		var turn := Basis(Vector3.BACK, tangent.angle())
		var is_key := i == count / 2
		var grow := 1.22 if is_key and keystone >= 0 else (1.06 if i % 2 == 0 else 1.0)
		b.vox_turned(mat, at, Vector3(length, thick * grow, depth * (1.08 if is_key else (1.0 + 0.04 * float(i % 2)))),
			keystone if is_key and keystone >= 0 else int(tones[i % tones.size()]), turn)

## Overlapping boards on a pitched roof with its ridge along local Z.
static func gable_roof(b: Bld, y: float, span: float, depth: float, rise: float, tones: Array, trim: int, eave: float = 0.7) -> void:
	var half := span * 0.5 + eave
	var drop := rise * half / (span * 0.5)
	var rows := maxi(4, int(Vector2(half, drop).length() / 0.66))
	var pitch := atan2(drop, half)
	for s in SIDES:
		for i in rows:
			var t := (float(i) + 0.5) / float(rows)
			var at := Vector3(s * half * (1.0 - t), y + rise - drop + drop * t + 0.14, 0.0)
			var turn := Basis(Vector3.BACK, -s * pitch * 0.80)
			b.vox_turned(Bld.Mat.WOOD, at, Vector3(half / float(rows) / cos(pitch) * 1.34, 0.24, depth + eave * 1.7 + (0.16 if i % 2 == 0 else 0.0)), b.pick(tones), turn)
		for face in SIDES:
			var turn := Basis(Vector3.BACK, -s * pitch)
			b.vox_turned(Bld.Mat.WOOD, Vector3(s * half * 0.5, y + rise - drop * 0.5 - 0.04, face * (depth * 0.5 + eave * 0.72)),
				Vector3(Vector2(half, drop).length(), 0.34, 0.24), trim, turn)
	b.vox(Bld.Mat.WOOD, 0.0, y + rise + 0.10, 0.0, 0.52, 0.34, depth + eave * 2.0, trim)

## Stepped gable infill under a pitched roof.
static func gable_wall(b: Bld, y: float, span: float, rise: float, z: float, thick: float, rgb: int, mat: int = Bld.Mat.PLAIN) -> void:
	var steps := maxi(3, int(rise / 0.55))
	for i in steps:
		var t := float(i) / float(steps)
		# Sized to the top of each step, so no corner pokes through the roof.
		b.vox(mat, 0.0, y + rise * t, z, maxf(0.2, span * (1.0 - t - 1.0 / float(steps)) - 0.05), rise / float(steps) + 0.02, thick, rgb)

static func chimney(b: Bld, x: float, y: float, z: float, w: float, h: float, tones: Array) -> void:
	b.vox(Bld.Mat.BRICK, x, y, z, w, h, w, int(tones[0]))
	b.vox(Bld.Mat.BRICK, x, y + h - 0.12, z, w + 0.36, 0.42, w + 0.36, int(tones[1]))
	b.vox(Bld.Mat.PLAIN, x, y + h + 0.26, z, w * 0.55, 0.10, w * 0.55, 0x241c1c)
	b.motes(Bld.Mote.SMOKE, Vector3(x, y + h + 0.4, z), Vector3(0.14, 0.0, 0.14), 9, 0.62, [0xf2f0ec, 0xdcdcdc, 0xcfd3d8], 5.2, 0.5)

static func window(b: Bld, x: float, y: float, z: float, w: float, h: float, trim: int, box_flowers: bool = false, side_wall: bool = false) -> void:
	b.enter(x, y, z, PI * 0.5 if side_wall else 0.0)
	b.glow(0.0, 0.0, 0.0, w, h, 0.14, 0xffcf73, 1.7 if b.night else 1.15)
	for s in SIDES:
		b.vox(Bld.Mat.WOOD, s * (w * 0.5 + 0.06), -0.08, 0.0, 0.16, h + 0.16, 0.30, trim)
		b.vox(Bld.Mat.WOOD, 0.0, h * 0.5 + s * (h * 0.5 + 0.06) - 0.08, 0.0, w + 0.36, 0.16, 0.32, trim)
	b.vox(Bld.Mat.WOOD, 0.0, 0.0, 0.0, 0.09, h, 0.24, trim)
	b.vox(Bld.Mat.WOOD, 0.0, h * 0.5 - 0.045, 0.0, w, 0.09, 0.24, trim)
	if box_flowers:
		b.vox(Bld.Mat.WOOD, 0.0, -0.42, 0.22, w + 0.30, 0.30, 0.42, 0x8a5a34)
		for i in 4:
			b.vox(Bld.Mat.LEAF, (float(i) - 1.5) * w * 0.28, -0.16, 0.24, 0.26, 0.24, 0.30, b.pick([0xe8413c, 0xf7c33c, 0x4f9a38, 0xf08ac0]))
	b.leave()

static func lantern(b: Bld, x: float, y: float, z: float, s: float = 1.0, rgb: int = LAMP_WARM) -> void:
	b.vox(Bld.Mat.PLAIN, x, y, z, 0.52 * s, 0.10 * s, 0.52 * s, IRON)
	b.glow(x, y + 0.08 * s, z, 0.36 * s, 0.46 * s, 0.36 * s, rgb, 2.1, Bld.Shine.PULSE)
	for sx in SIDES:
		for sz in SIDES:
			b.vox(Bld.Mat.PLAIN, x + sx * 0.21 * s, y + 0.06 * s, z + sz * 0.21 * s, 0.07 * s, 0.50 * s, 0.07 * s, IRON)
	b.vox(Bld.Mat.PLAIN, x, y + 0.54 * s, z, 0.56 * s, 0.12 * s, 0.56 * s, IRON)
	b.vox(Bld.Mat.PLAIN, x, y + 0.64 * s, z, 0.30 * s, 0.14 * s, 0.30 * s, IRON)

static func chain(b: Bld, x: float, top: float, z: float, drop: float) -> void:
	var links := maxi(2, int(drop / 0.42))
	for i in links:
		var across := i % 2 == 0
		b.vox(Bld.Mat.PLAIN, x, top - float(i + 1) * 0.42, z, 0.26 if across else 0.10, 0.46, 0.10 if across else 0.26, 0x4a4650)

static func fire(b: Bld, x: float, y: float, z: float, s: float, tones: Array = [0xffb02e, 0xff7a1f, 0xffe37a]) -> void:
	b.glow(x, y, z, 0.78 * s, 0.92 * s, 0.78 * s, int(tones[1]), 1.7, Bld.Shine.FLAME)
	b.glow(x + 0.12 * s, y, z - 0.08 * s, 0.54 * s, 1.24 * s, 0.54 * s, int(tones[0]), 1.9, Bld.Shine.FLAME, 0.7)
	b.glow(x - 0.05 * s, y, z + 0.06 * s, 0.32 * s, 0.74 * s, 0.32 * s, int(tones[2]), 2.3, Bld.Shine.FLAME, 0.3)
	b.glow(x - 0.24 * s, y, z - 0.2 * s, 0.32 * s, 0.66 * s, 0.32 * s, int(tones[0]), 1.8, Bld.Shine.FLAME, 0.4)
	b.motes(Bld.Mote.EMBER, Vector3(x, y + 0.6 * s, z), Vector3(0.25, 0.1, 0.25) * s, 7, 0.10 * s, [0xffc24a, 0xff8a2a], 2.6 * s, 0.5 * s)

static func crossed_logs(b: Bld, y: float, s: float) -> void:
	for i in 3:
		var turn := Basis(Vector3.UP, float(i) * PI / 3.0) * Basis(Vector3.BACK, 0.16)
		b.vox_turned(Bld.Mat.LOG, Vector3(0.0, y + 0.18 * s, 0.0), Vector3(1.5 * s, 0.26 * s, 0.26 * s), 0x5a3a24, turn)

# --- Small props ---

static func barrel(b: Bld, x: float, y: float, z: float, s: float = 1.0, open_col: int = -1) -> void:
	b.shade(x, y, z, 1.6 * s, 1.6 * s)
	for yaw in [0.0, PI * 0.25]:
		b.vox(Bld.Mat.WOOD, x, y, z, 0.86 * s, 1.20 * s, 0.86 * s, 0x94602f if yaw == 0.0 else 0x865529, yaw)
		b.vox(Bld.Mat.WOOD, x, y + 0.34 * s, z, 0.96 * s, 0.52 * s, 0.96 * s, 0x9c6733 if yaw == 0.0 else 0x8c592b, yaw)
		for ring in [0.14, 0.92]:
			b.vox(Bld.Mat.PLAIN, x, y + ring * s, z, 0.95 * s, 0.13 * s, 0.95 * s, IRON, yaw, 0.0)
	if open_col >= 0:
		b.vox(Bld.Mat.PLAIN, x, y + 1.18 * s, z, 0.68 * s, 0.05 * s, 0.68 * s, open_col, 0.0, 0.0)

static func crate(b: Bld, x: float, y: float, z: float, s: float, yaw: float = 0.0, tones: Array = [0xb57a3e, 0x8a5a2c]) -> void:
	b.enter(x, y, z, yaw)
	b.shade(0.0, 0.0, 0.0, s * 1.5, s * 1.5)
	b.vox(Bld.Mat.WOOD, 0.0, 0.0, 0.0, s * 0.94, s * 0.96, s * 0.94, int(tones[0]))
	var beam := s * 0.14
	for sx in SIDES:
		for sz in SIDES:
			b.vox(Bld.Mat.WOOD, sx * s * 0.45, 0.0, sz * s * 0.45, beam, s, beam, int(tones[1]))
	for h in [0.0, s - beam]:
		for s2 in SIDES:
			b.vox(Bld.Mat.WOOD, 0.0, h, s2 * s * 0.45, s * 0.8, beam, beam * 1.05, int(tones[1]))
			b.vox(Bld.Mat.WOOD, s2 * s * 0.45, h, 0.0, beam * 1.05, beam, s * 0.8, int(tones[1]))
	var diagonal := Basis(Vector3.BACK, PI * 0.25)
	b.vox_turned(Bld.Mat.WOOD, Vector3(0.0, s * 0.5, s * 0.47), Vector3(s * 1.08, beam, 0.06), int(tones[1]), diagonal)
	b.vox_turned(Bld.Mat.WOOD, Vector3(s * 0.47, s * 0.5, 0.0), Vector3(s * 1.08, beam, 0.06), int(tones[1]), Basis(Vector3.UP, PI * 0.5) * diagonal)
	b.leave()

static func hay(b: Bld, x: float, y: float, z: float, yaw: float = 0.0) -> void:
	b.enter(x, y, z, yaw)
	b.shade(0.5, 0.0, 0.0, 3.6, 2.2)
	for spot: Vector3 in [Vector3(-0.1, 0.0, 0.0), Vector3(1.3, 0.0, 0.12), Vector3(0.55, 0.92, 0.02)]:
		b.vox(Bld.Mat.STRAW, spot.x, spot.y, spot.z, 1.32, 0.92, 1.1, 0xe2b13c, 0.06 * spot.x)
		for band in SIDES:
			b.vox(Bld.Mat.PLAIN, spot.x + band * 0.36, spot.y - 0.01, spot.z, 0.09, 0.96, 1.14, 0xa8632b, 0.06 * spot.x, 0.0)
	b.leave()

static func log_seat(b: Bld, x: float, y: float, z: float, yaw: float, length: float = 2.7) -> void:
	b.enter(x, y, z, yaw)
	b.shade(0.0, 0.0, 0.0, length * 1.2, 1.5)
	var turn := Basis(Vector3.BACK, PI * 0.5)
	b.vox_turned(Bld.Mat.LOG, Vector3(0.0, 0.32, 0.0), Vector3(0.66, length, 0.60), 0x7b5130, turn, 0.0, 0xd8ab6c)
	b.vox_turned(Bld.Mat.LOG, Vector3(0.0, 0.33, 0.0), Vector3(0.50, length * 0.985, 0.76), 0x6c4629, turn, 0.0, 0xd8ab6c)
	b.leave()

static func log_pile(b: Bld, x: float, y: float, z: float, yaw: float = 0.0) -> void:
	b.enter(x, y, z, yaw)
	b.shade(0.0, 0.0, 0.0, 2.8, 2.4)
	var turn := Basis(Vector3.RIGHT, PI * 0.5)
	for row in 3:
		for i in 4 - row:
			b.vox_turned(Bld.Mat.LOG, Vector3((float(i) - float(3 - row) * 0.5) * 0.50, 0.24 + float(row) * 0.42, b.randf_range(-0.06, 0.06)),
				Vector3(0.46, 1.65, 0.46), 0x74492a if (i + row) % 2 == 0 else 0x855733, turn, 0.0, 0xdcb074)
	b.leave()

## Post-and-rail fence between two ground points.
static func fence(b: Bld, x0: float, z0: float, x1: float, z1: float, y: float = 0.0, tone: int = 0x8a5a34) -> void:
	var from := Vector2(x0, z0)
	var to := Vector2(x1, z1)
	var length := from.distance_to(to)
	if length < 0.8:
		return
	var posts := maxi(2, int(length / 1.9) + 1)
	b.enter((x0 + x1) * 0.5, y, (z0 + z1) * 0.5, -(to - from).angle())
	for i in posts:
		b.vox(Bld.Mat.LOG, length * (float(i) / float(posts - 1) - 0.5), -0.2, 0.0, 0.32, 1.40, 0.32, tone, 0.0, 0.0, 0xb98754)
	for rail in [0.40, 0.84]:
		b.vox(Bld.Mat.WOOD, 0.0, rail, 0.0, length, 0.20, 0.17, 0x9c6a3e)
	b.leave()

## Dry-stone wall with uneven capping stones.
static func stone_wall(b: Bld, x0: float, z0: float, x1: float, z1: float, y: float, h: float, tones: Array, thick: float = 0.9) -> void:
	var from := Vector2(x0, z0)
	var to := Vector2(x1, z1)
	var length := from.distance_to(to)
	b.enter((x0 + x1) * 0.5, y, (z0 + z1) * 0.5, -(to - from).angle())
	b.shade(0.0, 0.0, 0.0, length + 0.8, thick * 2.0)
	b.vox(Bld.Mat.BRICK, 0.0, -0.3, 0.0, length, h + 0.3, thick, int(tones[0]))
	var caps := maxi(1, int(length / 1.15))
	for i in caps:
		b.vox(Bld.Mat.BRICK, length * ((float(i) + 0.5) / float(caps) - 0.5), h - 0.06, 0.0, length / float(caps) * 0.95,
			b.randf_range(0.18, 0.46), thick * 1.18, b.pick(tones))
	b.leave()

static func anvil(b: Bld, x: float, y: float, z: float, yaw: float = 0.0) -> void:
	b.enter(x, y, z, yaw)
	b.shade(0.0, 0.0, 0.0, 2.2, 1.6)
	b.vox(Bld.Mat.LOG, 0.0, 0.0, 0.0, 1.05, 0.50, 0.95, 0x6b4528)
	b.vox(Bld.Mat.PLAIN, 0.0, 0.50, 0.0, 0.92, 0.16, 0.66, 0x474f60)
	b.vox(Bld.Mat.PLAIN, 0.0, 0.64, 0.0, 0.46, 0.28, 0.42, 0x3e4555)
	b.vox(Bld.Mat.PLAIN, 0.0, 0.90, 0.0, 1.34, 0.34, 0.60, 0x5a6478)
	b.vox(Bld.Mat.PLAIN, 0.86, 0.98, 0.0, 0.52, 0.20, 0.34, 0x667187)
	b.leave()

static func weapon_rack(b: Bld, x: float, y: float, z: float, yaw: float = 0.0) -> void:
	b.enter(x, y, z, yaw)
	b.shade(0.0, 0.0, 0.0, 3.2, 1.6)
	for s in SIDES:
		for lean in SIDES:
			b.vox_turned(Bld.Mat.WOOD, Vector3(s * 1.2, 0.86, lean * 0.24), Vector3(0.20, 1.9, 0.20), 0x7c5030, Basis(Vector3.RIGHT, -lean * 0.27))
	for rail in [0.62, 1.42]:
		b.vox(Bld.Mat.WOOD, 0.0, rail, 0.16, 2.6, 0.18, 0.20, 0x936338)
	var blades := [0x7fe9ff, 0xd9e4f2, 0xffd25a, 0xb8a2ff]
	for i in 4:
		var at := (float(i) - 1.5) * 0.56
		var turn := Basis(Vector3.RIGHT, -0.20) * Basis(Vector3.BACK, 0.06 * float(i - 1))
		b.vox_turned(Bld.Mat.METAL, Vector3(at, 0.92, 0.36), Vector3(0.20, 1.30, 0.08), int(blades[i]), turn)
		b.vox_turned(Bld.Mat.PLAIN, Vector3(at, 1.56, 0.24), Vector3(0.54, 0.14, 0.14), IRON, turn, 0.0)
		b.vox_turned(Bld.Mat.LOG, Vector3(at, 1.78, 0.20), Vector3(0.14, 0.40, 0.14), 0x5b3a22, turn)
	b.leave()

## Spoked wheel standing in the local YZ plane.
static func wheel(b: Bld, x: float, y: float, z: float, r: float) -> void:
	for i in 12:
		var turn := Basis(Vector3.RIGHT, float(i) * TAU / 12.0)
		b.vox_turned(Bld.Mat.WOOD, Vector3(x, y, z) + turn * Vector3(0.0, r * 0.88, 0.0), Vector3(0.20, r * 0.22, r * 0.52), 0x6a4226, turn)
	for i in 4:
		b.vox_turned(Bld.Mat.WOOD, Vector3(x, y, z), Vector3(0.12, r * 1.70, 0.14), 0x8f6036, Basis(Vector3.RIGHT, float(i) * PI * 0.25 + 0.2))
	b.vox(Bld.Mat.PLAIN, x, y - 0.17, z, 0.34, 0.34, 0.34, IRON, 0.0, 0.0)

static func hand_cart(b: Bld, x: float, y: float, z: float, yaw: float, load_col: int = 0xe2b13c) -> void:
	b.enter(x, y, z, yaw)
	b.shade(0.0, 0.0, 0.0, 3.0, 4.2)
	var tilt := Basis(Vector3.RIGHT, 0.10)
	b.vox_turned(Bld.Mat.WOOD, Vector3(0.0, 0.80, 0.0), Vector3(1.6, 0.18, 2.5), 0x9c6a3e, tilt)
	for s in SIDES:
		b.vox_turned(Bld.Mat.WOOD, Vector3(s * 0.78, 1.10, 0.0), Vector3(0.14, 0.62, 2.5), 0x8a5a34, tilt)
		b.vox_turned(Bld.Mat.WOOD, Vector3(0.0, 1.10, 0.0) + tilt * Vector3(0.0, 0.0, s * 1.22), Vector3(1.6, 0.56, 0.14), 0x8a5a34, tilt)
		b.vox_turned(Bld.Mat.WOOD, Vector3(s * 0.62, 0.62, 2.1), Vector3(0.14, 0.14, 1.9), 0x6a4226, tilt)
		wheel(b, s * 0.98, 0.68, -0.25, 0.68)
	b.vox_turned(Bld.Mat.STRAW, Vector3(0.0, 1.20, -0.1), Vector3(1.4, 0.62, 2.1), load_col, tilt)
	b.leave()

static func signpost(b: Bld, x: float, y: float, z: float, yaw: float, boards: Array) -> void:
	b.enter(x, y, z, yaw)
	b.shade(0.0, 0.0, 0.0, 1.4, 1.4)
	b.vox(Bld.Mat.LOG, 0.0, -0.3, 0.0, 0.36, 3.6, 0.36, 0x6a4528, 0.0, 0.0, 0xb98754)
	for i in boards.size():
		var dir: float = boards[i][0]
		var by := 2.72 - float(i) * 0.72
		b.vox(Bld.Mat.WOOD, dir * 0.72, by, 0.16, 1.9, 0.54, 0.18, 0xa8713f)
		b.vox_turned(Bld.Mat.WOOD, Vector3(dir * 1.70, by + 0.27, 0.16), Vector3(0.38, 0.38, 0.17), 0xa8713f, Basis(Vector3.BACK, PI * 0.25))
		b.glow(dir * 0.80, by + 0.17, 0.27, 1.0, 0.20, 0.05, int(boards[i][1]), 1.3)
	b.leave()

static func campfire(b: Bld, x: float, y: float, z: float, pal: Dictionary, seats: int = 3, lit: bool = true) -> void:
	b.enter(x, y, z)
	b.shade(0.0, 0.02, 0.0, 4.2, 4.2)
	for i in 10:
		var ang := float(i) * TAU / 10.0
		b.vox(Bld.Mat.ROCK, cos(ang) * 1.10, -0.05, sin(ang) * 1.10, b.randf_range(0.50, 0.68), b.randf_range(0.34, 0.50), b.randf_range(0.46, 0.60), b.pick(pal.ruin_stones), -ang, 0.0)
	b.vox(Bld.Mat.PLAIN, 0.0, 0.0, 0.0, 1.7, 0.10, 1.7, 0x2c211d, 0.4, 0.0)
	crossed_logs(b, 0.08, 1.0)
	var tones := [0xffb02e, 0xff7a1f, 0xffe37a]
	if b.kind == "end":
		tones = [0xd884ff, 0xa24ae8, 0xf7dcff]
	fire(b, 0.0, 0.22, 0.0, 1.25, tones)
	b.motes(Bld.Mote.SMOKE, Vector3(0.0, 1.5, 0.0), Vector3(0.2, 0.0, 0.2), 5, 0.42, [0xd8d6d2, 0xc4c6ca], 4.4, 0.4)
	b.light_pool(0.0, 0.0, 0.0, 6.4, int(tones[1]), 0.62)
	for i in seats:
		var ang: float = [0.35, 2.45, 4.35, 5.4][i]
		log_seat(b, cos(ang) * 2.75, 0.0, sin(ang) * 2.75, -ang + PI * 0.5, 2.5)
	if lit:
		b.add_light(Vector3(0.0, 1.9, 0.0), int(tones[0]), 2.0, 15.0)
	b.leave()

## Biome lamp: timber bracket and lantern, blackstone brazier or End rod.
static func lamp_post(b: Bld, x: float, y: float, z: float, kind: String, s: float = 1.0, yaw: float = 0.0, lit: bool = false) -> void:
	b.enter(x, y, z, yaw, Vector2.ZERO, s)
	b.shade(0.0, 0.0, 0.0, 1.7, 1.7)
	if kind == "nether":
		brazier(b, 0.0, 0.0, 0.0, 1.0)
	elif kind == "end":
		b.vox(Bld.Mat.PURPUR, 0.0, -0.2, 0.0, 0.95, 0.62, 0.95, 0xb287c4)
		b.vox(Bld.Mat.PURPUR, 0.0, 0.40, 0.0, 0.62, 0.22, 0.62, 0x8f63a4)
		b.glow(0.0, 0.60, 0.0, 0.26, 2.35, 0.26, 0xfff2df, 1.9)
		b.light_pool(0.0, 0.0, 0.0, 3.4, 0xe9b8ff, 0.20)
	else:
		b.vox(Bld.Mat.BRICK, 0.0, -0.3, 0.0, 0.78, 0.72, 0.78, 0x8b9088)
		b.vox(Bld.Mat.LOG, 0.0, 0.40, 0.0, 0.32, 3.05, 0.32, 0x6a4528, 0.0, 0.0, 0xb98754)
		b.vox(Bld.Mat.WOOD, 0.40, 3.10, 0.0, 1.30, 0.22, 0.24, 0x7c5030)
		b.vox_turned(Bld.Mat.WOOD, Vector3(0.36, 2.80, 0.0), Vector3(0.72, 0.16, 0.16), 0x7c5030, Basis(Vector3.BACK, 0.78))
		b.vox(Bld.Mat.PLAIN, 0.86, 2.92, 0.0, 0.07, 0.22, 0.07, IRON)
		lantern(b, 0.86, 2.14, 0.0, 1.0)
		b.light_pool(0.86, 0.0, 0.0, 4.6, 0xffa03a, 0.46)
	if lit:
		b.add_light(Vector3(0.6, 2.4, 0.0), {"nether": 0xff8f38, "end": 0xe9b8ff}.get(kind, 0xffb45a), 1.6, 12.0)
	b.leave()

static func brazier(b: Bld, x: float, y: float, z: float, s: float) -> void:
	b.vox(Bld.Mat.BRICK, x, y - 0.2, z, 0.98 * s, 1.10 * s, 0.98 * s, 0x8a8288, 0.0, 0.0)
	b.vox(Bld.Mat.BRICK, x, y + 0.86 * s, z, 1.16 * s, 0.20 * s, 1.16 * s, 0x4a3f49, 0.0, 0.0)
	b.vox(Bld.Mat.METAL, x, y + 1.05 * s, z, 0.92 * s, 0.12 * s, 0.92 * s, 0x7d5a34)
	for sx in SIDES:
		for sz in SIDES:
			b.vox(Bld.Mat.METAL, x + sx * 0.46 * s, y + 1.05 * s, z + sz * 0.46 * s, 0.12 * s, 0.55 * s, 0.12 * s, 0x8f6a3c)
	b.vox(Bld.Mat.METAL, x, y + 1.44 * s, z, 1.06 * s, 0.10 * s, 0.16 * s, 0x8f6a3c)
	b.vox(Bld.Mat.METAL, x, y + 1.44 * s, z, 0.16 * s, 0.10 * s, 1.06 * s, 0x8f6a3c)
	fire(b, x, y + 1.12 * s, z, 0.86 * s)
	b.light_pool(x, y, z, 5.0 * s, 0xff7a26, 0.60)

static func cauldron(b: Bld, x: float, y: float, z: float, brew: int) -> void:
	b.enter(x, y, z)
	b.shade(0.0, 0.0, 0.0, 2.6, 2.6)
	crossed_logs(b, 0.0, 0.86)
	fire(b, 0.0, 0.10, 0.0, 0.62)
	for yaw in [0.0, PI * 0.25]:
		b.vox(Bld.Mat.PLAIN, 0.0, 0.62, 0.0, 1.30, 0.86, 1.30, 0x2f3440, yaw, 0.0)
		b.vox(Bld.Mat.PLAIN, 0.0, 0.48, 0.0, 1.00, 0.30, 1.00, 0x272b36, yaw, 0.0)
		b.vox(Bld.Mat.PLAIN, 0.0, 1.40, 0.0, 1.46, 0.16, 1.46, 0x434a5a, yaw, 0.0)
		b.glow(0.0, 1.53, 0.0, 1.10, 0.06, 1.10, brew, 1.25, Bld.Shine.PULSE, yaw)
	b.motes(Bld.Mote.SPARKLE, Vector3(0.0, 1.6, 0.0), Vector3(0.4, 0.0, 0.4), 8, 0.15, [brew, 0xd8fff2], 1.7, 0.3)
	b.light_pool(0.0, 0.0, 0.0, 3.6, 0xff8a3a, 0.45)
	b.leave()

static func potion(b: Bld, x: float, y: float, z: float, rgb: int, s: float = 1.0) -> void:
	for yaw in [0.0, PI * 0.25]:
		b.glow(x, y, z, 0.44 * s, 0.42 * s, 0.44 * s, rgb, 1.35, Bld.Shine.PULSE, yaw)
	b.vox(Bld.Mat.PLAIN, x, y + 0.40 * s, z, 0.20 * s, 0.22 * s, 0.20 * s, 0xdfeef5, 0.0, 0.0)
	b.vox(Bld.Mat.LOG, x, y + 0.60 * s, z, 0.24 * s, 0.12 * s, 0.24 * s, 0x9a6a3c)

# --- Village buildings (front faces local +Z) ---

static func cottage(b: Bld, w: float, h: float, d: float, pal: Dictionary, drop: float = 0.0) -> void:
	var stones: Array = pal.ruin_stones
	var wall: int = b.pick(pal.wall_cols)
	var eave := h * 0.52
	var rise := h * 0.42
	b.shade(0.0, 0.0, 0.0, w + 2.4, d + 2.4)
	b.vox(Bld.Mat.BRICK, 0.0, -1.2 - drop, 0.0, w + 0.24, 2.05 + drop, d + 0.24, int(stones[0]))
	b.vox(Bld.Mat.PLAIN, 0.0, 0.84, 0.0, w - 0.10, eave - 0.84, d - 0.10, wall)
	for sx in SIDES:
		for sz in SIDES:
			b.vox(Bld.Mat.WOOD, sx * (w * 0.5 - 0.10), 0.5, sz * (d * 0.5 - 0.10), 0.46, eave - 0.4, 0.46, 0x6f4729)
	for face in SIDES:
		b.vox(Bld.Mat.WOOD, 0.0, eave - 0.30, face * (d * 0.5 - 0.02), w + 0.1, 0.34, 0.26, 0x6f4729)
		b.vox(Bld.Mat.WOOD, face * (w * 0.5 - 0.02), eave - 0.30, 0.0, 0.26, 0.34, d + 0.1, 0x6f4729)
		gable_wall(b, eave, w - 0.2, rise, face * (d * 0.5 - 0.22), 0.36, wall)
		b.vox(Bld.Mat.WOOD, 0.0, eave, face * (d * 0.5 - 0.02), 0.28, rise * 0.82, 0.22, 0x6f4729)
		window(b, face * w * 0.17, eave + rise * 0.14, d * 0.5 - 0.02, 0.62, 0.66, 0x6f4729)
	# Door, step and porch posts on the front; lit windows on the visible sides.
	b.vox(Bld.Mat.WOOD, -w * 0.17, 0.10, d * 0.5 + 0.02, 1.24, 2.22, 0.18, 0x8f5f33)
	for s in SIDES:
		b.vox(Bld.Mat.WOOD, -w * 0.17 + s * 0.72, 0.0, d * 0.5 + 0.06, 0.22, 2.44, 0.26, 0x5f3b22)
	b.vox(Bld.Mat.WOOD, -w * 0.17, 2.32, d * 0.5 + 0.06, 1.70, 0.24, 0.30, 0x5f3b22)
	b.vox(Bld.Mat.METAL, -w * 0.17 + 0.40, 1.12, d * 0.5 + 0.14, 0.12, 0.16, 0.12, GOLD)
	b.vox(Bld.Mat.BRICK, -w * 0.17, -0.1, d * 0.5 + 0.62, 1.9, 0.26, 0.9, int(stones[1]))
	window(b, w * 0.25, 1.28, d * 0.5 + 0.02, 1.02, 1.06, 0x5f3b22, true)
	window(b, w * 0.5 + 0.02, 1.28, d * 0.12, 1.10, 1.06, 0x5f3b22, true, true)
	window(b, -w * 0.5 - 0.02, 1.28, d * 0.12, 1.10, 1.06, 0x5f3b22, false, true)
	gable_roof(b, eave, w, d, rise, pal.roof_cols, 0x5a3620)
	chimney(b, w * 0.27, eave + 0.2, -d * 0.22, 1.0, rise + 1.5, stones)
	lantern(b, -w * 0.17 + 1.08, 1.75, d * 0.5 + 0.30, 0.72)
	b.light_pool(-w * 0.1, 0.0, d * 0.5 + 1.6, 3.6, 0xffa03a, 0.42)

## Blacksmith: stone forge with a lit hearth under a deep timber roof.
static func smithy(b: Bld, pal: Dictionary) -> void:
	var stones: Array = pal.ruin_stones
	b.shade(0.0, 0.0, 0.0, 12.0, 10.0)
	b.vox(Bld.Mat.COBBLE, 0.0, -0.4, 0.2, 9.6, 0.50, 7.6, int(stones[1]), 0.0, 0.1)
	b.vox(Bld.Mat.BRICK, 0.0, 0.0, -3.0, 8.8, 3.9, 0.7, int(stones[0]))
	b.vox(Bld.Mat.BRICK, -4.1, 0.0, -0.9, 0.7, 3.9, 4.8, int(stones[0]))
	b.vox(Bld.Mat.PLAIN, 0.6, 2.0, -2.72, 6.6, 1.9, 0.34, int(pal.wall_cols[0]))
	for px in [-4.1, 0.2, 4.2]:
		b.vox(Bld.Mat.WOOD, px, 0.0, 3.0, 0.50, 3.95, 0.50, 0x7a4e2c)
		for s in SIDES:
			b.vox_turned(Bld.Mat.WOOD, Vector3(px + s * 0.56, 3.36, 3.0), Vector3(1.25, 0.24, 0.26), 0x7a4e2c, Basis(Vector3.BACK, -s * 0.78))
	b.vox(Bld.Mat.WOOD, 4.2, 0.0, -2.7, 0.50, 3.95, 0.50, 0x7a4e2c)
	b.vox(Bld.Mat.WOOD, 0.0, 3.72, 3.0, 9.4, 0.38, 0.42, 0x65401f)
	for face in SIDES:
		b.vox(Bld.Mat.WOOD, face * 4.2, 3.72, 0.0, 0.42, 0.38, 6.4, 0x65401f)
	# Ridge runs along local X so both the hearth and shingles face the square.
	b.enter(0.0, 0.0, 0.0, PI * 0.5)
	gable_roof(b, 4.0, 6.6, 8.8, 2.7, pal.roof_cols, 0x5a3620, 0.95)
	for face in SIDES:
		gable_wall(b, 4.0, 6.2, 2.5, face * 4.1, 0.34, int(pal.wall_cols[0]))
	b.leave()
	# Hearth with an arched mouth, firebrick glow and tall chimney.
	b.vox(Bld.Mat.BRICK, -2.1, 0.0, -1.5, 3.5, 1.05, 2.6, int(stones[2]))
	b.vox(Bld.Mat.BRICK, -3.45, 1.0, -1.5, 0.8, 1.7, 2.6, int(stones[0]))
	b.vox(Bld.Mat.BRICK, -0.75, 1.0, -1.5, 0.8, 1.7, 2.6, int(stones[0]))
	b.vox(Bld.Mat.BRICK, -2.1, 2.6, -1.5, 3.5, 1.5, 2.6, int(stones[0]))
	arch(b, -2.1, 1.35, -0.12, 1.9, 0.95, 0.42, 0.40, Bld.Mat.BRICK, [0xb5654a, 0xa1573f])
	b.glow(-2.1, 1.0, -1.7, 1.9, 1.55, 1.7, 0xff6a1c, 1.5, Bld.Shine.PULSE)
	fire(b, -2.1, 1.05, -0.75, 1.15)
	chimney(b, -2.1, 4.0, -1.9, 1.7, 4.6, stones)
	b.motes(Bld.Mote.EMBER, Vector3(-2.1, 8.8, -1.9), Vector3(0.3, 0.0, 0.3), 6, 0.13, [0xffc24a, 0xff8a2a], 2.8, 0.6)
	# Quench trough, bench and hanging tools.
	b.vox(Bld.Mat.WOOD, 1.7, 0.0, -2.1, 2.7, 0.92, 1.0, 0x8a5a34)
	b.vox(Bld.Mat.WOOD, 1.7, 0.90, -2.1, 3.0, 0.16, 1.25, 0xa8713f)
	for i in 4:
		b.vox(Bld.Mat.METAL, 0.8 + float(i) * 0.62, 1.95, -2.46, 0.14, 0.86 - 0.12 * float(i % 2), 0.12, [0xc5d2e2, 0x8b94a6, 0xf0b92f, 0xc5d2e2][i])
	barrel(b, 0.2, 0.1, 1.5, 1.0, 0x3aa6d8)
	anvil(b, -2.0, 0.1, 1.9, 0.35)
	log_pile(b, 5.4, 0.0, -1.0, 0.05)
	b.light_pool(-1.6, 0.1, 2.0, 7.0, 0xff7a22, 0.75)
	b.add_light(Vector3(-1.6, 2.2, 1.6), 0xff8a35, 2.6, 13.0)

## Arrow Trader: high-wheeled wagon with a scalloped striped awning, brews on
## the shelves and a barrel of arrows beside a straw target.
static func trader_wagon(b: Bld) -> void:
	b.shade(0.0, 0.0, 0.0, 9.0, 6.2)
	b.vox(Bld.Mat.WOOD, 0.0, 0.92, 0.0, 6.6, 0.30, 3.2, 0x8a5a34)
	b.vox(Bld.Mat.WOOD, 0.0, 1.20, 1.44, 6.6, 0.92, 0.26, 0xa06a3a)
	b.vox(Bld.Mat.WOOD, 0.0, 2.08, 1.62, 6.9, 0.18, 0.94, 0xb98048)
	b.vox(Bld.Mat.WOOD, 0.0, 1.20, -1.44, 6.6, 2.7, 0.22, 0x7c4f2c)
	for sx in SIDES:
		b.vox(Bld.Mat.WOOD, sx * 3.2, 1.20, -0.4, 0.22, 1.9, 2.0, 0x8a5a34)
		for sz in SIDES:
			b.vox(Bld.Mat.WOOD, sx * 3.2, 0.92, sz * 1.42, 0.30, 3.4, 0.30, 0x65401f)
		b.enter(sx * 2.05, 0.0, 1.78, PI * 0.5)
		wheel(b, 0.0, 0.98, 0.0, 0.98)
		b.leave()
		b.enter(sx * 2.05, 0.0, -1.78, PI * 0.5)
		wheel(b, 0.0, 0.98, 0.0, 0.98)
		b.leave()
		b.vox(Bld.Mat.WOOD, sx * 2.05, 0.86, 0.0, 0.22, 0.22, 3.6, 0x5a3820)
		b.vox(Bld.Mat.WOOD, 3.9 + 0.0, 0.70, sx * 0.62, 1.6, 0.18, 0.18, 0x65401f)
	# Awning: sloped stripes that drape over the front with a scalloped hem.
	var tilt := Basis(Vector3.RIGHT, 0.20)
	for i in 9:
		var x := (float(i) - 4.0) * 0.84
		var tone := 0x7a3fb0 if i % 2 == 0 else 0xf3bb3e
		b.vox_turned(Bld.Mat.CLOTH, Vector3(x, 4.52, 0.30), Vector3(0.85, 0.16, 4.5), tone, tilt)
		b.vox(Bld.Mat.CLOTH, x, 3.46 + (0.12 if i % 2 == 0 else 0.0), 2.52, 0.85, 0.64, 0.14, tone)
		b.vox_turned(Bld.Mat.CLOTH, Vector3(x, 3.50 + (0.12 if i % 2 == 0 else 0.0), 2.52), Vector3(0.50, 0.50, 0.12), tone, Basis(Vector3.BACK, PI * 0.25))
		b.vox(Bld.Mat.CLOTH, x, 4.62, -1.98, 0.85, 0.42, 0.14, tone)
	# Shelves of glowing brews behind the counter.
	for shelf in [2.55, 3.35]:
		b.vox(Bld.Mat.WOOD, 0.0, shelf, -1.10, 6.0, 0.12, 0.60, 0xa06a3a)
	var brews := [0x42e8c4, 0xc65cff, 0xffc24a, 0x5fb4ff, 0xff6a8a]
	for i in 8:
		potion(b, (float(i) - 3.5) * 0.72, 2.66 if i % 2 == 0 else 3.46, -1.06, int(brews[i % 5]), 0.74)
	for i in 4:
		potion(b, -2.4 + float(i) * 1.25, 2.26, 1.66, int(brews[(i + 1) % 5]), 1.15)
	barrel(b, -4.3, 0.0, 1.5, 0.95, 0x3a2412)
	for i in 5:
		var stem := Vector3(-4.3 + [-0.2, 0.18, 0.0, -0.1, 0.22][i], 1.62, 1.5 + [0.1, 0.14, -0.2, -0.05, -0.12][i])
		b.vox(Bld.Mat.WOOD, stem.x, 0.9, stem.z, 0.07, 1.25, 0.07, 0xd9a35c)
		for turn in [0.0, PI * 0.5]:
			b.vox(Bld.Mat.CLOTH, stem.x, 1.86, stem.z, 0.30, 0.34, 0.05, 0xe8483c if i % 2 == 0 else 0xf2f6ff, turn)
	# Straw target leaning on the wagon's other side.
	b.vox(Bld.Mat.WOOD, 4.1, 0.0, 1.95, 0.16, 1.7, 0.16, 0x65401f)
	for ring in 4:
		var wide: float = 1.4 - 0.36 * float(ring)
		b.vox(Bld.Mat.CLOTH, 4.1, 1.30 - wide * 0.5, 2.12 + 0.05 * float(ring), wide, wide, 0.16, [0xe0b35a, 0xf2f6ff, 0xe8483c, 0xffd23f][ring])
	lantern(b, -3.2, 3.02, 1.95, 0.95)
	lantern(b, 3.2, 3.02, 1.95, 0.95)
	b.light_pool(0.0, 0.0, 3.2, 5.6, 0xc06aff, 0.42)
	b.add_light(Vector3(-0.6, 3.0, 3.0), 0xe09aff, 1.9, 12.0)

## Scout watchtower: stone foot, timber-framed shaft, railed lookout and pyramid roof.
static func watchtower(b: Bld, w: float, h: float, pal: Dictionary, flag: int = Pal.BLUE, drop: float = 0.0) -> void:
	var stones: Array = pal.ruin_stones
	var deck := h * 0.60
	b.shade(0.0, 0.0, 0.0, w + 2.6, w + 2.6)
	b.vox(Bld.Mat.BRICK, 0.0, -1.2 - drop, 0.0, w + 0.5, 1.9 + drop, w + 0.5, int(stones[2]))
	b.vox(Bld.Mat.BRICK, 0.0, 0.6, 0.0, w, h * 0.24, w, int(stones[0]))
	b.vox(Bld.Mat.PLAIN, 0.0, 0.6 + h * 0.24, 0.0, w - 0.5, deck - 0.6 - h * 0.24, w - 0.5, int(pal.wall_cols[0]))
	for sx in SIDES:
		for sz in SIDES:
			b.vox(Bld.Mat.WOOD, sx * (w * 0.5 - 0.22), 0.5, sz * (w * 0.5 - 0.22), 0.48, h * 0.80, 0.48, 0x7a4e2c)
	for face in SIDES:
		b.vox(Bld.Mat.WOOD, 0.0, 0.5 + h * 0.24, face * (w * 0.5 - 0.16), w, 0.30, 0.28, 0x65401f)
		b.vox(Bld.Mat.WOOD, face * (w * 0.5 - 0.16), 0.5 + h * 0.24, 0.0, 0.28, 0.30, w, 0x65401f)
	window(b, 0.0, deck - 1.7, w * 0.5 - 0.22, 0.80, 1.0, 0x5f3b22)
	window(b, w * 0.5 - 0.22, deck - 1.7, 0.0, 0.80, 1.0, 0x5f3b22, false, true)
	b.vox(Bld.Mat.WOOD, 0.0, 0.0, w * 0.5 + 0.03, 1.2, 2.1, 0.18, 0x8f5f33)
	arch(b, 0.0, 1.5, w * 0.5 + 0.06, 1.3, 0.75, 0.36, 0.36, Bld.Mat.BRICK, stones)
	b.vox(Bld.Mat.WOOD, 0.0, deck, 0.0, w + 1.3, 0.36, w + 1.3, 0x8a5a34)
	for face in SIDES:
		for i in 5:
			var off := (float(i) - 2.0) * (w + 0.9) * 0.25
			b.vox(Bld.Mat.WOOD, off, deck + 0.3, face * (w * 0.5 + 0.48), 0.20, 1.0, 0.20, 0x7a4e2c)
			b.vox(Bld.Mat.WOOD, face * (w * 0.5 + 0.48), deck + 0.3, off, 0.20, 1.0, 0.20, 0x7a4e2c)
		b.vox(Bld.Mat.WOOD, 0.0, deck + 1.22, face * (w * 0.5 + 0.48), w + 1.3, 0.20, 0.28, 0xa06a3a)
		b.vox(Bld.Mat.WOOD, face * (w * 0.5 + 0.48), deck + 1.22, 0.0, 0.28, 0.20, w + 1.3, 0xa06a3a)
	var eave := h * 0.84
	b.glow(0.0, deck + 1.4, 0.0, 0.7, 0.8, 0.7, LAMP_WARM, 1.9, Bld.Shine.PULSE)
	for i in 6:
		var size := (w + 2.0) * (1.0 - float(i) / 6.2)
		b.vox(Bld.Mat.WOOD, 0.0, eave + float(i) * 0.52, 0.0, size, 0.58, size, b.pick(pal.roof_cols))
	banner_pole(b, 0.0, eave + 3.0, 0.0, 2.6, flag)

static func banner_pole(b: Bld, x: float, y: float, z: float, s: float, rgb: int) -> void:
	b.vox(Bld.Mat.LOG, x, y, z, 0.16, s, 0.16, 0x6a4528)
	b.vox(Bld.Mat.METAL, x, y + s, z, 0.30, 0.26, 0.30, GOLD)
	b.box(x + s * 0.40, y + s * 0.52, z, s * 0.78, s * 0.42, 0.10, rgb, Bld.Layer.PENNANT)

## Hanging cloth standard with a gold emblem, for gate towers and walls.
static func wall_banner(b: Bld, x: float, y: float, z: float, rgb: int, s: float = 1.0) -> void:
	b.vox(Bld.Mat.WOOD, x, y + 2.3 * s, z, 1.5 * s, 0.16 * s, 0.24 * s, 0x65401f)
	b.vox(Bld.Mat.CLOTH, x, y + 0.4 * s, z, 1.2 * s, 1.9 * s, 0.12 * s, rgb)
	b.vox_turned(Bld.Mat.CLOTH, Vector3(x, y + 0.42 * s, z), Vector3(0.84 * s, 0.84 * s, 0.11 * s), rgb, Basis(Vector3.BACK, PI * 0.25))
	b.vox_turned(Bld.Mat.METAL, Vector3(x, y + 1.42 * s, z + 0.08 * s), Vector3(0.50 * s, 0.50 * s, 0.06 * s), GOLD, Basis(Vector3.BACK, PI * 0.25))

static func fountain(b: Bld, pal: Dictionary) -> void:
	var stones: Array = pal.ruin_stones
	var is_end := b.kind == "end"
	var is_nether := b.kind == "nether"
	var fluid: int = 0xff7a1f if is_nether else (0xb06cff if is_end else int(pal.water_col))
	var mat: int = Bld.Mat.PURPUR if is_end else Bld.Mat.BRICK
	b.shade(0.0, 0.05, 0.0, 9.0, 9.0)
	# Octagonal basin: two rotated squares of rim stones around a real water surface.
	for i in 16:
		var ang := (float(i) + 0.5) * TAU / 16.0
		b.vox(mat, cos(ang) * 2.75, -0.2, sin(ang) * 2.75, 0.72, 1.02, 1.16, int(stones[i % 3]), -ang)
		b.vox(mat, cos(ang) * 2.78, 0.76, sin(ang) * 2.78, 0.92, 0.22, 1.20, int(stones[1]), -ang)
	for yaw in [0.0, PI * 0.125, PI * 0.25, PI * 0.375]:
		b.enter(0.0, 0.0, 0.0, yaw)
		b.liquid(0.0, 0.46, 0.0, 4.9, 0.12 + 0.01 * yaw, 2.2, fluid, is_nether, Vector2(0.2, 0.1), 0.0)
		b.leave()
	for yaw in [0.0, PI * 0.25]:
		b.vox(mat, 0.0, 0.0, 0.0, 1.15, 1.75, 1.15, int(stones[0]), yaw)
		b.vox(mat, 0.0, 1.70, 0.0, 2.10, 0.34, 2.10, int(stones[1]), yaw)
		b.vox(mat, 0.0, 1.30, 0.0, 1.50, 0.44, 1.50, int(stones[2]), yaw)
		b.enter(0.0, 0.0, 0.0, yaw)
		b.liquid(0.0, 2.0, 0.0, 1.7, 0.08, 1.7, fluid, is_nether, Vector2.ZERO, 0.0)
		b.leave()
	b.vox(mat, 0.0, 2.0, 0.0, 0.52, 0.85, 0.52, int(stones[1]))
	b.glow(0.0, 2.86, 0.0, 0.50, 0.50, 0.50, 0x8df3ff if not is_nether else 0xffd36a, 1.5, Bld.Shine.PULSE, PI * 0.25)
	for i in 8:
		var ang := float(i) * TAU / 8.0
		b.enter(cos(ang) * 1.02, 0.0, sin(ang) * 1.02, -ang)
		b.liquid(0.0, 0.52, 0.0, 0.12, 1.50, 0.34, fluid, is_nether, Vector2.ZERO, 0.0)
		b.leave()
	if not is_nether:
		b.motes(Bld.Mote.SPRAY, Vector3(0.0, 3.0, 0.0), Vector3(0.1, 0.0, 0.1), 26, 0.13, [0xe6fbff, 0x9fe6ff], 1.1, 1.3)
		b.motes(Bld.Mote.SPRAY, Vector3(0.0, 0.6, 0.0), Vector3(1.1, 0.0, 1.1), 18, 0.11, [0xe6fbff, 0x9fe6ff], 0.5, 0.5)
	b.light_pool(0.0, 0.0, 0.0, 6.0, fluid, 0.34)

## Humpbacked timber bridge crossing along local X. Decks stay level when flush.
static func timber_bridge(b: Bld, length: float, width: float, hump: float, railed: bool = true) -> void:
	var planks := maxi(6, int(length / 0.62))
	var step := length / float(planks)
	for i in planks:
		var t := (float(i) + 0.5) / float(planks) * 2.0 - 1.0
		var lift := (1.0 - t * t) * hump
		var turn := Basis(Vector3.BACK, atan(-4.0 * hump * t / length))
		b.vox_turned(Bld.Mat.WOOD, Vector3(t * length * 0.5, lift - 0.04, 0.0), Vector3(step * 0.96, 0.20, width + (0.18 if i % 3 == 0 else 0.0)), b.pick([0xab7844, 0xb88349, 0x9d6d3d, 0xc08c52]), turn)
	for s in SIDES:
		for i in 6:
			var t := (float(i) + 0.5) / 6.0 * 2.0 - 1.0
			b.vox_turned(Bld.Mat.WOOD, Vector3(t * length * 0.5, (1.0 - t * t) * hump - 0.30, s * (width * 0.5 - 0.1)), Vector3(length / 5.6, 0.42, 0.26), 0x6a4226,
				Basis(Vector3.BACK, atan(-4.0 * hump * t / length)))
		if not railed:
			continue
		for i in 5:
			var t := float(i) / 4.0 * 2.0 - 1.0
			b.vox(Bld.Mat.LOG, t * (length * 0.5 - 0.2), (1.0 - t * t) * hump - 0.35, s * (width * 0.5 + 0.02), 0.32, 1.62 if absf(t) > 0.9 else 1.42, 0.32, 0x7a4e2c, 0.0, 0.0, 0xb98754)
		for i in 4:
			var t0 := float(i) / 4.0 * 2.0 - 1.0
			var t1 := float(i + 1) / 4.0 * 2.0 - 1.0
			var y0 := (1.0 - t0 * t0) * hump
			var y1 := (1.0 - t1 * t1) * hump
			var span := Vector2((t1 - t0) * (length * 0.5 - 0.2), y1 - y0)
			for rail in [0.42, 0.90]:
				b.vox_turned(Bld.Mat.WOOD, Vector3((t0 + t1) * 0.5 * (length * 0.5 - 0.2), (y0 + y1) * 0.5 + rail, s * (width * 0.5 + 0.02)),
					Vector3(span.length(), 0.18, 0.16), 0x9c6a3e, Basis(Vector3.BACK, span.angle()))

## Fenced kitchen garden with tilled rows, crops and a scarecrow.
static func garden(b: Bld, w: float, d: float) -> void:
	for row in int(w / 1.5):
		var x := (float(row) + 0.5) * 1.5 - w * 0.5
		b.vox(Bld.Mat.DIRT, x, -0.12, 0.0, 1.05, 0.34, d - 1.4, 0x7a5233, 0.0, 0.0)
		for i in int(d / 1.0) - 2:
			var z := (float(i) + 1.5) - d * 0.5
			match row % 3:
				0:
					Flora.grass_tuft(b, x, 0.2, z, 1.1, 0xd9b545)
				1:
					b.vox(Bld.Mat.LEAF, x, 0.18, z, 0.62, 0.40, 0.62, 0x6fae48, 0.4, 0.2, 0xb7e07a, Bld.Layer.LEAVES)
				_:
					b.sprig(x, 0.18, z, 0.12, 0.62, 0.12, 0x4d9a38, 0.2)
					b.vox(Bld.Mat.PLAIN, x + 0.1, 0.40, z, 0.22, 0.22, 0.22, 0xe0492f, 0.0, 0.0, -1, Bld.Layer.LEAVES)
	fence(b, -w * 0.5 - 0.4, -d * 0.5, w * 0.5 + 0.4, -d * 0.5)
	fence(b, -w * 0.5 - 0.4, -d * 0.5, -w * 0.5 - 0.4, d * 0.5)
	fence(b, w * 0.5 + 0.4, -d * 0.5, w * 0.5 + 0.4, d * 0.5)
	b.vox(Bld.Mat.LOG, 0.0, 0.0, 0.0, 0.18, 2.1, 0.18, 0x6a4528)
	b.vox(Bld.Mat.LOG, 0.0, 1.40, 0.0, 1.7, 0.16, 0.16, 0x6a4528)
	b.vox(Bld.Mat.CLOTH, 0.0, 0.95, 0.0, 0.72, 0.80, 0.42, 0x4f73b8)
	Flora.pumpkin(b, 0.0, 1.86, 0.0, 0.62)

## Roofed stone well with a bucket.
static func well(b: Bld, pal: Dictionary) -> void:
	var stones: Array = pal.ruin_stones
	b.shade(0.0, 0.0, 0.0, 4.0, 4.0)
	for i in 10:
		var ang := (float(i) + 0.5) * TAU / 10.0
		b.vox(Bld.Mat.BRICK, cos(ang) * 1.15, -0.2, sin(ang) * 1.15, 0.56, 1.15, 0.82, int(stones[i % 3]), -ang, 0.5)
	b.liquid(0.0, 0.42, 0.0, 1.7, 0.10, 1.7, int(pal.water_col), bool(pal.is_lava), Vector2.ZERO, 0.0)
	for s in SIDES:
		b.vox(Bld.Mat.WOOD, s * 1.25, 0.6, 0.0, 0.26, 2.3, 0.26, 0x7a4e2c)
	b.vox(Bld.Mat.LOG, 0.0, 2.30, 0.0, 2.5, 0.22, 0.22, 0x6a4528)
	b.vox(Bld.Mat.PLAIN, 0.1, 1.55, 0.0, 0.05, 0.78, 0.05, 0xd8c9a0, 0.0, 0.0)
	b.vox(Bld.Mat.WOOD, 0.1, 1.15, 0.0, 0.46, 0.44, 0.46, 0x94602f)
	b.enter(0.0, 0.0, 0.0, PI * 0.5)
	gable_roof(b, 2.7, 2.2, 2.5, 0.95, pal.roof_cols, 0x5a3620, 0.4)
	b.leave()

## Small market stall: striped canopy over baskets of produce.
static func market_stall(b: Bld, tone: int) -> void:
	b.shade(0.0, 0.0, 0.0, 5.0, 4.0)
	b.vox(Bld.Mat.WOOD, 0.0, 0.0, 0.5, 3.8, 1.02, 1.1, 0x9c6a3e)
	b.vox(Bld.Mat.WOOD, 0.0, 1.0, 0.5, 4.1, 0.16, 1.4, 0xb98048)
	for sx in SIDES:
		for sz in SIDES:
			b.vox(Bld.Mat.WOOD, sx * 1.95, 0.0, sz * 1.15, 0.22, 2.9 if sz > 0.0 else 3.4, 0.22, 0x7a4e2c)
	var tilt := Basis(Vector3.RIGHT, 0.20)
	for i in 6:
		var stripe := tone if i % 2 == 0 else 0xf4ead2
		b.vox_turned(Bld.Mat.CLOTH, Vector3((float(i) - 2.5) * 0.76, 3.18, 0.1), Vector3(0.77, 0.14, 3.2), stripe, tilt)
		b.vox(Bld.Mat.CLOTH, (float(i) - 2.5) * 0.76, 2.42, 1.70, 0.77, 0.46, 0.12, stripe)
	for i in 4:
		var x := (float(i) - 1.5) * 0.92
		b.vox(Bld.Mat.WOOD, x, 1.14, 0.62, 0.74, 0.24, 0.80, 0x7c4f2c)
		for j in 4:
			b.vox(Bld.Mat.PLAIN, x + 0.17 * SIDES[j % 2], 1.30, 0.62 + 0.18 * SIDES[j / 2], 0.28, 0.24, 0.28, [0xe0492f, 0xf2b53a, 0x7fb84a, 0xe8853a][i], 0.0, 0.0)

## Straw archery target and practice dummy.
static func training_yard(b: Bld) -> void:
	for s in SIDES:
		b.vox_turned(Bld.Mat.WOOD, Vector3(s * 0.7, 0.95, -0.15), Vector3(0.16, 2.2, 0.16), 0x7a4e2c, Basis(Vector3.BACK, s * 0.16))
	b.vox(Bld.Mat.STRAW, 0.0, 0.55, 0.0, 1.7, 1.7, 0.42, 0xe2b13c)
	for ring in 3:
		var size := 1.3 - 0.42 * float(ring)
		b.vox(Bld.Mat.CLOTH, 0.0, 1.40 - size * 0.5, 0.20 + 0.02 * float(ring), size, size, 0.06, [0xe0492f, 0xf4ead2, 0xe0492f][ring])
	b.shade(0.0, 0.0, 0.0, 2.8, 2.0)
	b.shade(3.0, 0.0, 0.4, 1.8, 1.8)
	b.vox(Bld.Mat.LOG, 3.0, 0.0, 0.4, 0.24, 1.9, 0.24, 0x6a4528)
	b.vox(Bld.Mat.LOG, 3.0, 1.25, 0.4, 1.5, 0.20, 0.20, 0x6a4528)
	b.vox(Bld.Mat.STRAW, 3.0, 0.75, 0.4, 0.70, 0.95, 0.52, 0xe2b13c)
	b.vox(Bld.Mat.STRAW, 3.0, 1.80, 0.4, 0.52, 0.52, 0.52, 0xd9a736)

# --- Mossy ruins ---

static func ruined_tower(b: Bld, w: float, h: float, pal: Dictionary, drop: float = 0.0) -> void:
	var stones: Array = pal.ruin_stones
	b.shade(0.0, 0.0, 0.0, w + 2.2, w + 2.2)
	b.vox(Bld.Mat.BRICK, 0.0, -1.0 - drop, 0.0, w + 0.55, 1.75 + drop, w + 0.55, int(stones[2]), 0.0, 0.62)
	b.vox(Bld.Mat.BRICK, 0.0, 0.7, 0.0, w - 0.2, h * 0.70, w - 0.2, int(stones[0]))
	var top := 0.7 + h * 0.70
	b.vox(Bld.Mat.BRICK, 0.0, top - 0.1, 0.0, w + 0.62, 0.62, w + 0.62, int(stones[1]))
	b.vox(Bld.Mat.PLAIN, 0.0, top + 0.44, 0.0, w - 0.9, 0.12, w - 0.9, 0x3b4038, 0.0, 0.0)
	for i in 12:
		var side := i / 3
		var off := (float(i % 3) - 1.0) * (w + 0.1) * 0.5
		var at := Vector2(off, (w + 0.1) * 0.5).rotated(float(side) * PI * 0.5)
		if i == 4 or i == 5:
			continue
		b.vox(Bld.Mat.BRICK, at.x, top + 0.45, at.y, 1.0, b.randf_range(0.8, 1.35), 1.0, b.pick(stones), 0.0, 0.7)
	for face in SIDES:
		b.vox(Bld.Mat.PLAIN, face * w * 0.22, h * 0.45, w * 0.5 - 0.1, 0.42, 1.15, 0.10, 0x23262b, 0.0, 0.0)
	b.vox(Bld.Mat.PLAIN, w * 0.5 - 0.1, h * 0.45, 0.0, 0.10, 1.15, 0.42, 0x23262b, 0.0, 0.0)
	b.vox(Bld.Mat.PLAIN, 0.0, 0.0, w * 0.5 + 0.20, 1.3, 1.9, 0.14, 0x1c1e22, 0.0, 0.0)
	arch(b, 0.0, 1.35, w * 0.5 + 0.24, 1.35, 0.75, 0.38, 0.34, Bld.Mat.BRICK, stones)
	if int(pal.vine_col) != 0:
		Flora.vines(b, w * 0.5 - 0.02, top - 0.1, -w * 0.18, w * 0.42, h * 0.42, true, int(pal.vine_col))
		Flora.vines(b, -w * 0.24, top - 0.1, w * 0.5 - 0.02, w * 0.32, h * 0.36, false, int(pal.vine_col))

## Broken corner or stub of masonry filling a w x d footprint.
static func ruin(b: Bld, w: float, h: float, d: float, pal: Dictionary, drop: float = 0.0) -> void:
	var stones: Array = pal.ruin_stones
	var mat: int = Bld.Mat.PURPUR if b.kind == "end" else Bld.Mat.BRICK
	b.shade(0.0, 0.0, 0.0, w + 1.8, d + 1.8)
	b.vox(mat, 0.0, -0.5 - drop, 0.0, w, 0.95 + drop, d, int(stones[2]))
	b.vox(mat, -w * 0.31, 0.3, 0.0, w * 0.36, h * 0.62, d * 0.94, int(stones[0]))
	b.vox(mat, w * 0.12, 0.3, -d * 0.31, w * 0.72, h * 0.46, d * 0.36, int(stones[1]))
	b.vox(mat, -w * 0.31, h * 0.60, -d * 0.18, w * 0.34, h * 0.40, d * 0.56, int(stones[1]))
	b.vox(mat, -w * 0.08, h * 0.54, -d * 0.31, w * 0.42, h * 0.20, d * 0.33, int(stones[0]))
	b.vox(mat, w * 0.27, 0.35, d * 0.24, w * 0.32, h * 0.17, d * 0.34, int(stones[0]), 0.3)
	if b.kind == "nether":
		b.vox(Bld.Mat.METAL, -w * 0.31, h, -d * 0.18, w * 0.38, 0.18, d * 0.60, GOLD)
		fire(b, w * 0.26, h * 0.24, d * 0.24, 0.72)
		b.light_pool(w * 0.2, 0.0, d * 0.5, 3.6, 0xff7a26, 0.5)
	elif b.kind == "end":
		b.glow(w * 0.27, h * 0.27, d * 0.24, 0.26, 1.5, 0.26, 0xfff2df, 1.8)
		b.light_pool(w * 0.2, 0.0, d * 0.5, 3.0, 0xd9a4ff, 0.2)
	else:
		if int(pal.vine_col) != 0:
			Flora.vines(b, -w * 0.12, h * 0.98, d * 0.05, d * 0.4, h * 0.55, true, int(pal.vine_col))
		lantern(b, w * 0.27, h * 0.26, d * 0.24, 0.9)
		b.light_pool(w * 0.3, 0.0, d * 0.5, 3.2, 0xffa03a, 0.4)

static func rubble(b: Bld, w: float, h: float, d: float, pal: Dictionary, drop: float = 0.0) -> void:
	var stones: Array = pal.ruin_stones
	var mat: int = Bld.Mat.PURPUR if b.kind == "end" else Bld.Mat.BRICK
	b.shade(0.0, 0.0, 0.0, w + 1.6, d + 1.6)
	b.vox(mat, -w * 0.22, -0.2 - drop, -d * 0.08, w * 0.54, h + 0.2 + drop, d * 0.78, int(stones[0]), 0.0, 0.7)
	b.vox(mat, w * 0.24, -0.2 - drop, d * 0.10, w * 0.46, h * 0.70 + drop, d * 0.70, int(stones[1]), 0.0, 0.6)
	b.vox(mat, w * 0.10, -0.2, d * 0.36, w * 0.24, h * 0.42, d * 0.26, int(stones[2]), 0.35)
	b.vox(mat, -w * 0.40, -0.2, d * 0.38, w * 0.18, h * 0.34, d * 0.20, int(stones[1]), -0.4)
	if b.kind not in ["nether", "end"]:
		b.vox(Bld.Mat.LEAF, -w * 0.24, h - 0.05, -d * 0.06, w * 0.40, 0.18, d * 0.52, int(pal.ruin_moss))

## Long divider wall whose top crumbles in steps.
static func broken_wall(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float, pal: Dictionary, drop: float = 0.0) -> void:
	var stones: Array = pal.ruin_stones
	var along_z := d >= w
	var length := maxf(w, d)
	var thick := minf(w, d)
	var mat: int = Bld.Mat.PURPUR if b.kind == "end" else Bld.Mat.BRICK
	var slope := b.slope_at(z)
	b.shade(x, y, z, w + 1.6, d + 1.6, slope)
	b.enter(x, y, z, 0.0 if along_z else PI * 0.5)
	var parts := maxi(2, int(length / 2.0))
	for i in parts:
		var t := (float(i) + 0.5) / float(parts) - 0.5
		var lift := slope * t * length if along_z else 0.0
		var tall := h * (0.98 if i % 3 == 1 else b.randf_range(0.70, 0.96))
		b.vox(mat, 0.0, -1.0 - drop, t * length, thick - 0.05 * float(i % 2), tall + 1.0 + drop + lift, length / float(parts) + 0.02, int(stones[i % 3]))
		if b.kind == "nether":
			b.vox(mat, 0.0, tall + lift - 0.06, t * length, thick + 0.26, 0.34, length / float(parts) - 0.06, 0x3a3039)
			if i % 2 == 0:
				b.vox(mat, 0.0, tall + lift + 0.24, t * length, thick, 0.62, length / float(parts) * 0.62, 0x453a45)
			if i % 3 == 1:
				b.vox(Bld.Mat.METAL, thick * 0.5 + 0.02, tall * 0.55, t * length, 0.10, 0.62, 0.62, GOLD)
		elif b.kind == "end":
			b.vox(mat, 0.0, tall + lift - 0.05, t * length, thick + 0.24, 0.26, length / float(parts) - 0.04, 0xcba4da)
		elif i % 2 == 0:
			b.vox(mat, 0.0, tall + lift - 0.05, t * length, thick * 1.10, 0.30, length / float(parts) * 0.8, int(stones[1]), 0.0, 0.9)
	if int(pal.vine_col) != 0 and b.kind not in ["nether", "end"]:
		for i in maxi(1, int(length / 6.0)):
			Flora.vines(b, thick * 0.5 + 0.04, h * 0.84, b.randf_range(-0.4, 0.4) * length, 1.7, h * 0.62, true, int(pal.vine_col))
	b.leave()

## Freestanding broken arch for off-lane pockets.
static func archway(b: Bld, span: float, h: float, pal: Dictionary, broken: bool = true) -> void:
	var stones: Array = pal.ruin_stones
	var thick := 1.05
	var depth := 1.5
	var spring := h * 0.52
	b.shade(0.0, 0.0, 0.0, span + 4.6, 3.4)
	for s in SIDES:
		b.vox(Bld.Mat.BRICK, s * (span * 0.5 + 0.75), -0.6, 0.0, 1.5, spring + 0.75, depth + 0.1, int(stones[0]), 0.0, 0.6)
		b.vox(Bld.Mat.BRICK, s * (span * 0.5 + 0.75), -0.6, 0.0, 1.95, 1.15, depth + 0.6, int(stones[2]), 0.0, 0.8)
		b.vox(Bld.Mat.BRICK, s * (span * 0.5 + 0.75), spring, 0.0, 1.75, 0.34, depth + 0.35, int(stones[1]))
		b.vox(Bld.Mat.BRICK, s * (span * 0.5 + 2.2), -0.6, -0.1, 1.6, spring * (0.92 if s < 0.0 else 0.55), depth * 0.9, int(stones[1]), 0.0, 0.7)
		b.vox(Bld.Mat.BRICK, s * (span * 0.5 + 3.5), -0.6, -0.1, 1.3, spring * (0.62 if s < 0.0 else 0.34), depth * 0.8, int(stones[0]), 0.0, 0.8)
	arch(b, 0.0, spring + 0.3, 0.0, span + 0.2, h * 0.36, thick, depth, Bld.Mat.BRICK, stones)
	for i in 3:
		var off := (float(i) - 1.0) * span * 0.30
		if broken and i == 2:
			continue
		b.vox(Bld.Mat.BRICK, off, spring + h * 0.36 + thick * (0.95 if i == 1 else 0.62), 0.0, span * 0.26, 0.62, depth * 0.94, int(stones[(i + 1) % 3]), 0.0, 0.85)
	if int(pal.vine_col) != 0:
		Flora.vines(b, span * 0.18, spring + h * 0.34, depth * 0.5 + 0.05, span * 0.4, h * 0.34, false, int(pal.vine_col))
		Flora.vines(b, -span * 0.5 - 0.8, spring + 0.2, depth * 0.5 + 0.08, 1.2, h * 0.4, false, int(pal.vine_col))
	else:
		wall_banner(b, 0.0, spring * 0.8, depth * 0.55, 0xa3352b, 0.9)

## Fissured secret wall: amber light leaks through real cracks between its stones.
static func cracked_wall(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float, pal: Dictionary, drop: float = 0.0) -> void:
	var stones: Array = pal.ruin_stones
	var glow_col := 0xffa52e
	var mat: int = Bld.Mat.BRICK
	if b.kind == "nether":
		stones = [0x453a43, 0x524650, 0x392f38]
		glow_col = 0xff7a26
	elif b.kind == "end":
		stones = [0x9a73a6, 0xab83b7, 0x865f93]
		glow_col = 0xee66ff
		mat = Bld.Mat.PURPUR
	b.enter(x, y, z)
	b.shade(0.0, 0.0, 0.0, w + 1.4, d + 2.2)
	b.glow(0.0, 0.05, 0.0, w - 0.7, h - 0.55, d * 0.72, glow_col, 1.9, Bld.Shine.PULSE)
	b.vox(mat, 0.0, -0.8 - drop, 0.0, w, 0.95 + drop, d, int(stones[2]))
	var rows := 4
	for row in rows:
		var bh := h / float(rows)
		var x0 := -w * 0.5
		var i := 0
		while x0 < w * 0.5 - 0.2:
			var bw := minf(b.randf_range(0.85, 1.7), w * 0.5 - x0)
			var gap := 0.16 if (i + row) % 2 == 0 else 0.05
			b.vox(mat, x0 + bw * 0.5, float(row) * bh, b.randf_range(-0.07, 0.07), bw - gap, bh - (0.13 if (row + i) % 3 == 0 else 0.04), d, int(stones[(row + i) % 3]), b.randf_range(-0.03, 0.03), 0.35)
			x0 += bw
			i += 1
	for s in SIDES:
		b.vox(mat, s * (w * 0.5 + 0.32), -0.8 - drop, 0.0, 0.8, h + 1.35 + drop, d + 0.35, int(stones[1]))
		b.light_pool(0.0, 0.0, s * (d * 0.5 + 1.0), 3.4, glow_col, 0.6)
	b.leave()

static func pillar(b: Bld, w: float, h: float, pal: Dictionary, drop: float = 0.0) -> void:
	var stones: Array = pal.ruin_stones
	var mat: int = {"end": Bld.Mat.PURPUR, "nether": Bld.Mat.COLUMN}.get(b.kind, Bld.Mat.BRICK)
	b.shade(0.0, 0.0, 0.0, w + 1.8, w + 1.8)
	b.vox(Bld.Mat.BRICK if b.kind == "nether" else mat, 0.0, -0.6 - drop, 0.0, w, 1.15 + drop, w, int(stones[2]))
	b.vox(mat, 0.0, 0.5, 0.0, w * 0.66, h - 1.2, w * 0.66, int(stones[0]))
	b.vox(mat, 0.0, 0.5, 0.0, w * 0.82, 0.42, w * 0.82, int(stones[1]))
	b.vox(mat, 0.0, h - 1.05, 0.0, w * 0.82, 0.38, w * 0.82, int(stones[1]))
	b.vox(mat, 0.0, h - 0.72, 0.0, w, 0.60, w, int(stones[2]))
	if b.kind == "end":
		b.glow(0.0, h - 0.12, 0.0, 0.30, 1.9, 0.30, 0xfff2df, 1.9)
		b.light_pool(0.0, 0.0, 0.0, 3.6, 0xd9a4ff, 0.2)
	elif b.kind == "nether":
		b.vox(Bld.Mat.METAL, 0.0, h - 0.95, 0.0, w * 0.90, 0.18, w * 0.90, GOLD)
		fire(b, 0.0, h - 0.12, 0.0, 1.05)
		b.light_pool(0.0, 0.0, 0.0, 4.6, 0xff7a26, 0.5)
	else:
		lantern(b, 0.0, h - 0.12, 0.0, 1.35)
		b.vox(Bld.Mat.LEAF, w * 0.30, h - 0.14, -w * 0.26, w * 0.36, 0.16, w * 0.40, int(pal.ruin_moss))
		b.light_pool(0.0, 0.0, 0.0, 4.2, 0xffa03a, 0.42)

## Strapped crates and a barrel filling a w x h x d obstacle.
static func crate_row(b: Bld, w: float, h: float, d: float, kind: String, drop: float = 0.0) -> void:
	b.shade(0.0, 0.0, 0.0, w + 1.2, d + 1.2)
	var body := 0x6e3a3c if kind == "nether" else (0x8a5aa0 if kind == "end" else 0xb57a3e)
	var beam := 0x4a2a30 if kind == "nether" else (0x5f3a78 if kind == "end" else 0x80502a)
	var strap: int = GOLD if kind in ["nether", "end"] else 0xe0a548
	var count := maxi(1, roundi(w / 1.6))
	var length := w / float(count)
	if drop > 0.0:
		b.vox(Bld.Mat.WOOD, 0.0, -drop, 0.0, w, drop + 0.02, d, beam)
	for i in count:
		var x := (float(i) + 0.5) * length - w * 0.5
		b.vox(Bld.Mat.WOOD, x, 0.02, 0.0, length - 0.10, h - 0.05, d - 0.08, body)
		for face in SIDES:
			for s in SIDES:
				b.vox(Bld.Mat.WOOD, x + s * (length * 0.5 - 0.11), 0.0, face * (d * 0.5 - 0.08), 0.20, h, 0.20, beam)
			for level in [0.0, h - 0.20]:
				b.vox(Bld.Mat.WOOD, x, level, face * (d * 0.5 - 0.08), length - 0.06, 0.20, 0.22, beam)
			var across := Vector2(length - 0.3, h - 0.3)
			b.vox_turned(Bld.Mat.WOOD, Vector3(x, h * 0.5, face * (d * 0.5 - 0.05)), Vector3(across.length(), 0.17, 0.12), beam,
				Basis(Vector3.BACK, across.angle() * (1.0 if i % 2 == 0 else -1.0)))
			b.vox(Bld.Mat.WOOD, x + face * (length * 0.5 - 0.09), h - 0.20, 0.0, 0.18, 0.22, d - 0.1, beam)
		b.vox(Bld.Mat.METAL, x, h * 0.5 - 0.14, d * 0.5 + 0.01, 0.30, 0.30, 0.08, strap)
