extends RefCounted

## Trees, fungi and ground plants for the Dungeons world style. Canopies are built
## from overlapping leaf voxels so silhouettes stay chunky from both cameras.

const Bld = preload("res://world/builder.gd")
const SIDES: Array[float] = [-1.0, 1.0]

## Dark to sunlit leaf ramps.
const RAMPS := {
	"oak": [0x3f7d2a, 0x4f9231, 0x64a83a, 0x7fbe48],
	"birch": [0x5f9a34, 0x74ae3d, 0x8cc24a, 0xa6d45c],
	"pine": [0x1f5c3f, 0x2a7048, 0x388553, 0x4f9c60],
	"blossom": [0xcf6f9c, 0xe38cb2, 0xf0a9c6, 0xfbc9dc],
	"maple": [0xb5472a, 0xd2622c, 0xe88436, 0xf5a94a],
	"frost": [0x5b8fa0, 0x7fb2bf, 0xb8d9e6, 0xe9f6ff],
	"prism": [0x3f9e9c, 0x5abdb4, 0x8a86e0, 0xb7a2ff],
	"glow": [0x2b4f86, 0x35689c, 0x3f8fb4, 0x5fd0d2],
	"garden": [0x2f7a3a, 0x3f9344, 0x59ab4c, 0x7cc45a],
}
const TRUNK := 0x7a5233
const TRUNK_DARK := 0x5b3c27
const FLOWERS := [0xe8413c, 0xf7f3e8, 0xf6c33c, 0x5f8df0, 0xf08ac0]

static func ramp_of(kind: String, variant: String) -> String:
	if RAMPS.has(variant):
		return variant
	return {"snow": "frost", "canyon": "maple", "cave": "glow", "crystal": "prism", "maze": "garden", "forest": "pine"}.get(kind, "oak")

## Picks the species a biome grows. `roll` in 0..1 keeps groves mixed but seeded.
static func species(kind: String, roll: float) -> String:
	match kind:
		"forest":
			return "pine" if roll < 0.46 else ("oak" if roll < 0.88 else "birch")
		"village":
			return "oak" if roll < 0.60 else ("birch" if roll < 0.80 else "blossom")
		"castle":
			return "oak" if roll < 0.55 else ("birch" if roll < 0.85 else "pine")
		"snow":
			return "snowpine"
		"canyon":
			return "maple"
		"cave":
			return "glow"
		"crystal":
			return "prism"
		"maze":
			return "garden" if roll < 0.8 else "blossom"
		"nether":
			return "crimson"
		"end":
			return "chorus"
	return "oak"

static func tree(b: Bld, x: float, y: float, z: float, h: float, which: String, far: bool = false) -> void:
	if not far:
		b.shade(x, y, z, h * 0.62, h * 0.62)
	match which:
		"pine", "snowpine":
			_pine(b, x, y, z, h, which == "snowpine", far)
		"crimson", "warped":
			fungus(b, x, y, z, h, which == "warped", far)
		"chorus":
			chorus(b, x, y, z, h, far)
		_:
			_broadleaf(b, x, y, z, h, which, far)

static func _broadleaf(b: Bld, x: float, y: float, z: float, h: float, which: String, far: bool) -> void:
	var ramp: Array = RAMPS.get(which, RAMPS["oak"])
	var wood: int = Bld.Layer.FAR if far else Bld.Layer.SOLID
	var leaf: int = Bld.Layer.FAR if far else Bld.Layer.LEAVES
	var trunk_w := clampf(h * 0.13, 0.8, 1.5)
	var bark := 0xd9d2c0 if which == "birch" else (0x3b355c if which in ["prism", "glow"] else TRUNK)
	b.vox(Bld.Mat.LOG, x, y - 0.6, z, trunk_w, h * 0.56 + 0.6, trunk_w, bark, 0.0, -1.0, -1, wood)
	if not far:
		for s in SIDES:
			b.vox(Bld.Mat.LOG, x + s * trunk_w * 0.52, y - 0.5, z + s * 0.12, trunk_w * 0.5, 0.95, trunk_w * 0.62, TRUNK_DARK if which != "birch" else bark)
			b.vox(Bld.Mat.LOG, x - s * 0.1, y - 0.5, z + s * trunk_w * 0.52, trunk_w * 0.62, 0.78, trunk_w * 0.5, TRUNK_DARK if which != "birch" else bark)
	var r := h * 0.27
	var base := y + h * 0.40
	b.vox(Bld.Mat.LEAF, x, base, z, r * 2.0, r * 0.95, r * 2.0, int(ramp[1]), 0.0, 0.25, int(ramp[3]), leaf)
	b.vox(Bld.Mat.LEAF, x, base + r * 0.72, z, r * 1.62, r * 0.92, r * 1.62, int(ramp[2]), 0.0, 0.3, int(ramp[3]), leaf)
	b.vox(Bld.Mat.LEAF, x - r * 0.08, base + r * 1.45, z + r * 0.06, r * 1.02, r * 0.62, r * 1.02, int(ramp[3]), 0.0, 0.3, 0xffffff, leaf)
	# Offset clumps break the box outline on every side.
	var clumps := 5 if far else 10
	for i in clumps:
		var ang := (float(i) + b.randf_range(-0.25, 0.25)) * TAU / float(clumps)
		var level := i % 3
		var size := r * b.randf_range(0.62, 0.95)
		var reach := r * (1.02 - 0.16 * float(level))
		b.vox(Bld.Mat.LEAF, x + cos(ang) * reach, base + r * (0.05 + 0.44 * float(level)) + b.randf_range(-0.12, 0.12) * r,
			z + sin(ang) * reach, size, size * 0.86, size, int(ramp[mini(3, level + (1 if b.randf() > 0.6 else 0))]), 0.0, 0.25, int(ramp[3]), leaf)
	if not far and which == "blossom":
		b.motes(Bld.Mote.PETAL, Vector3(x, base + r * 0.6, z), Vector3(r, r * 0.4, r), 7, 0.15, [0xffc4dc, 0xffe3ee], h * 0.52, 1.8)

static func _pine(b: Bld, x: float, y: float, z: float, h: float, snowy: bool, far: bool) -> void:
	var ramp: Array = RAMPS["pine"]
	var leaf: int = Bld.Layer.FAR if far else Bld.Layer.LEAVES
	b.vox(Bld.Mat.LOG, x, y - 0.6, z, 0.95, h * 0.42 + 0.6, 0.95, TRUNK_DARK, 0.0, -1.0, -1, Bld.Layer.FAR if far else Bld.Layer.SOLID)
	var tiers := 4 if far else 6
	for i in tiers:
		var t := float(i) / float(tiers)
		var w := h * lerpf(0.52, 0.13, t)
		var ty := y + h * (0.20 + 0.74 * t)
		var th := h * 0.86 / float(tiers) * 1.18
		b.vox(Bld.Mat.LEAF, x, ty, z, w, th, w, int(ramp[mini(3, i * 4 / tiers)]), 0.0, 0.18, int(ramp[3]), leaf)
		if not far:
			b.vox(Bld.Mat.LEAF, x, ty - th * 0.16, z, w * 0.86, th * 0.72, w * 0.86, int(ramp[mini(2, i * 3 / tiers)]), PI * 0.25, 0.1, int(ramp[3]), leaf)
		if snowy:
			b.vox(Bld.Mat.SNOW, x, ty + th * 0.80, z, w * 0.90, th * 0.30, w * 0.90, 0xeef7ff, 0.0, -1.0, 0xcfe4f5, leaf)
	b.vox(Bld.Mat.LEAF, x, y + h * 0.93, z, h * 0.06, h * 0.10, h * 0.06, int(ramp[3]) if not snowy else 0xeef7ff, 0.0, 0.0, -1, leaf)

## Huge Crimson (left) and Warped (right) fungi with drooping rims, inset
## shroomlights and weeping vines.
static func fungus(b: Bld, x: float, y: float, z: float, h: float, warped: bool, far: bool = false) -> void:
	var wood: int = Bld.Layer.FAR if far else Bld.Layer.SOLID
	var leaf: int = Bld.Layer.FAR if far else Bld.Layer.LEAVES
	var stem := 0x2f6f70 if warped else 0x7d2f3c
	var cap: Array = [0x138079, 0x1c9a90, 0x2bb8a9] if warped else [0x8f1d22, 0xad262a, 0xc93632]
	var vine := 0x35d6c0 if warped else 0xe0452f
	var stem_w := h * 0.125
	b.vox(Bld.Mat.LOG, x, y - 0.6, z, stem_w, h * 0.70 + 0.6, stem_w, stem, 0.0, -1.0, 0x3b1c26, wood)
	b.vox(Bld.Mat.LOG, x, y - 0.5, z, stem_w * 1.55, h * 0.10 + 0.5, stem_w * 1.55, stem, 0.0, -1.0, 0x3b1c26, wood)
	var w := h * 0.66
	var cy := y + h * 0.62
	b.vox(Bld.Mat.LEAF, x, cy, z, w, h * 0.13, w, int(cap[0]), 0.0, 0.2, int(cap[2]), leaf)
	b.vox(Bld.Mat.LEAF, x, cy + h * 0.11, z, w * 0.78, h * 0.13, w * 0.78, int(cap[1]), 0.0, 0.25, int(cap[2]), leaf)
	b.vox(Bld.Mat.LEAF, x, cy + h * 0.22, z, w * 0.50, h * 0.12, w * 0.50, int(cap[2]), 0.0, 0.3, 0xffffff, leaf)
	for s in SIDES:
		# Rim blocks hang lower than the crown, giving the cap a proper brim.
		b.vox(Bld.Mat.LEAF, x + s * w * 0.44, cy - h * 0.07, z + s * w * 0.12, w * 0.20, h * 0.13, w * 0.42, int(cap[1]), 0.0, 0.2, int(cap[2]), leaf)
		b.vox(Bld.Mat.LEAF, x - s * w * 0.14, cy - h * 0.06, z + s * w * 0.44, w * 0.42, h * 0.12, w * 0.20, int(cap[0]), 0.0, 0.2, int(cap[2]), leaf)
		b.glow(x + s * w * 0.32, cy + h * 0.105, z + w * 0.34, w * 0.13, h * 0.075, w * 0.13, 0xffc85a, 1.75, Bld.Shine.PULSE)
	b.glow(x + w * 0.395, cy + h * 0.02, z - w * 0.16, w * 0.13, h * 0.08, w * 0.13, 0xffd36a, 1.75, Bld.Shine.PULSE)
	b.glow(x, cy - h * 0.045, z, w * 0.18, h * 0.05, w * 0.18, 0xffc85a, 1.5, Bld.Shine.PULSE)
	if far:
		return
	b.light_pool(x, y, z, h * 0.42, 0x2fc7b4 if warped else 0xff8a3a, 0.30)
	for i in 9:
		var ang := float(i) * TAU / 9.0 + b.randf_range(-0.2, 0.2)
		var vx := x + clampf(cos(ang) * w * 0.62, -w * 0.47, w * 0.47)
		var vz := z + clampf(sin(ang) * w * 0.62, -w * 0.47, w * 0.47)
		var drop := h * b.randf_range(0.10, 0.27)
		b.vox(Bld.Mat.LEAF, vx, cy - drop, vz, 0.17, drop, 0.17, vine, 0.0, 0.0, -1, leaf)
		if i % 2 == 0:
			b.vox(Bld.Mat.LEAF, vx, cy - drop, vz, 0.34, 0.30, 0.34, vine, 0.6, 0.0, -1, leaf)

## Branching Chorus tree: jointed violet stalks topped with softly lit lavender cubes.
static func chorus(b: Bld, x: float, y: float, z: float, h: float, far: bool = false) -> void:
	var wood: int = Bld.Layer.FAR if far else Bld.Layer.SOLID
	var stalk := 0x6a3a78
	b.vox(Bld.Mat.ENDSTONE, x, y - 0.5, z, 0.78, h * 0.80 + 0.5, 0.78, stalk, 0.0, 0.0, -1, wood)
	var tips: Array[Vector3] = [Vector3(x, y + h * 0.80, z)]
	var arms := 3 if h > 6.5 else 2
	var turn := b.randf_range(0.0, TAU)
	for i in arms:
		var ang := turn + float(i) * TAU / float(arms)
		# Branches step along the axes, the way stacked blocks do.
		var dir := Vector3(signf(cos(ang)), 0.0, 0.0) if absf(cos(ang)) > absf(sin(ang)) else Vector3(0.0, 0.0, signf(sin(ang)))
		var from_y := y + h * (0.30 + 0.15 * float(i))
		var reach := h * b.randf_range(0.17, 0.25)
		var rise := h * b.randf_range(0.16, 0.28)
		var mid := Vector3(x, from_y, z) + dir * reach * 0.5
		b.vox(Bld.Mat.ENDSTONE, mid.x, from_y, mid.z, 0.68 + absf(dir.x) * reach, 0.68, 0.68 + absf(dir.z) * reach, stalk, 0.0, 0.0, -1, wood)
		var tip := Vector3(x, from_y, z) + dir * reach
		b.vox(Bld.Mat.ENDSTONE, tip.x, from_y, tip.z, 0.70, rise, 0.70, 0x7d468c, 0.0, 0.0, -1, wood)
		tips.append(tip + Vector3.UP * rise)
	for i in tips.size():
		var p := tips[i]
		var s := h * (0.165 if i == 0 else 0.145)
		b.vox(Bld.Mat.PURPUR, p.x, p.y, p.z, s, s, s, 0xe2bdf2, 0.0, 0.0, -1, wood)
		for bar: Vector3 in [Vector3(1.05, 0.36, 0.36), Vector3(0.36, 1.05, 0.36), Vector3(0.36, 0.36, 1.05)]:
			b.glow(p.x, p.y + s * 0.5 - bar.y * s * 0.5, p.z, s * bar.x, s * bar.y, s * bar.z, 0xf6d4ff, 1.55, Bld.Shine.PULSE)
	if not far:
		b.light_pool(x, y, z, h * 0.42, 0xb06ae0, 0.20)

static func fern(b: Bld, x: float, y: float, z: float, s: float, rgb: int = 0x3f8f36) -> void:
	for i in 6:
		var ang := float(i) * TAU / 6.0 + b.randf_range(-0.2, 0.2)
		b.sprig(x, y - 0.04, z, 0.17 * s, 0.86 * s, 0.10 * s, rgb if i % 2 == 0 else 0x58a83f, -0.95, ang)

static func grass_tuft(b: Bld, x: float, y: float, z: float, s: float, rgb: int) -> void:
	for i in 6:
		var ang := float(i) * 1.7 + b.randf_range(0.0, 0.8)
		var out := 0.30 * s * float(i) / 6.0
		var tall := s * b.randf_range(0.45, 0.85)
		b.sprig(x + cos(ang) * out, y - 0.03, z + sin(ang) * out, 0.12, tall, 0.12, rgb, b.randf_range(-0.36, 0.36), ang)

static func flower(b: Bld, x: float, y: float, z: float, rgb: int, s: float = 1.0) -> void:
	b.sprig(x, y - 0.02, z, 0.07 * s, 0.46 * s, 0.07 * s, 0x4d9a38)
	b.sprig(x, y + 0.38 * s, z, 0.36 * s, 0.11 * s, 0.13 * s, rgb)
	b.sprig(x, y + 0.38 * s, z, 0.13 * s, 0.11 * s, 0.36 * s, rgb)
	b.sprig(x, y + 0.45 * s, z, 0.13 * s, 0.10 * s, 0.13 * s, 0xffd85a if rgb != 0xf6c33c else 0xb8601e)

static func flower_patch(b: Bld, x: float, y: float, z: float, count: int, spread: float) -> void:
	var rgb := b.pick(FLOWERS)
	for i in count:
		flower(b, x + b.randf_range(-spread, spread), y, z + b.randf_range(-spread, spread), rgb if b.randf() < 0.75 else b.pick(FLOWERS), b.randf_range(1.25, 1.75))

static func toadstool(b: Bld, x: float, y: float, z: float, s: float) -> void:
	b.vox(Bld.Mat.PLAIN, x, y - 0.05, z, 0.26 * s, 0.50 * s, 0.26 * s, 0xf2e8d2, 0.0, 0.0, -1, Bld.Layer.LEAVES)
	b.vox(Bld.Mat.PLAIN, x, y + 0.40 * s, z, 0.92 * s, 0.26 * s, 0.92 * s, 0xc92f2b, 0.0, 0.0, -1, Bld.Layer.LEAVES)
	b.vox(Bld.Mat.PLAIN, x, y + 0.62 * s, z, 0.62 * s, 0.20 * s, 0.62 * s, 0xdb3d36, 0.0, 0.0, -1, Bld.Layer.LEAVES)
	for spot: Vector3 in [Vector3(0.18, 0.79, 0.12), Vector3(-0.16, 0.79, -0.14), Vector3(0.36, 0.63, -0.26), Vector3(-0.34, 0.63, 0.30), Vector3(0.47, 0.46, 0.14), Vector3(-0.08, 0.46, 0.47)]:
		b.vox(Bld.Mat.PLAIN, x + spot.x * s, y + spot.y * s, z + spot.z * s, 0.17 * s, 0.07 * s, 0.17 * s, 0xfbf6ea, 0.0, 0.0, -1, Bld.Layer.LEAVES)

static func pumpkin(b: Bld, x: float, y: float, z: float, s: float, yaw: float = 0.0) -> void:
	b.enter(x, y, z, yaw)
	b.shade(0.0, 0.0, 0.0, 1.6 * s, 1.6 * s)
	b.vox(Bld.Mat.PLAIN, 0.0, 0.0, 0.0, 1.0 * s, 0.82 * s, 0.86 * s, 0xe67e1f, 0.0, 0.0)
	b.vox(Bld.Mat.PLAIN, 0.0, 0.02, 0.0, 0.66 * s, 0.85 * s, 1.0 * s, 0xf08f2a, 0.0, 0.0)
	for i in [-0.26, 0.0, 0.26]:
		b.vox(Bld.Mat.PLAIN, i * s, 0.03, 0.0, 0.05 * s, 0.83 * s, 1.03 * s, 0xb9591a, 0.0, 0.0)
	b.vox(Bld.Mat.LOG, 0.0, 0.84 * s, 0.0, 0.17 * s, 0.26 * s, 0.17 * s, 0x5c7a34)
	b.leave()

static func bush(b: Bld, x: float, y: float, z: float, s: float, ramp_name: String, berries: int = -1) -> void:
	var ramp: Array = RAMPS.get(ramp_name, RAMPS["oak"])
	b.shade(x, y, z, 2.2 * s, 2.2 * s)
	b.vox(Bld.Mat.LEAF, x, y - 0.1, z, 1.35 * s, 0.95 * s, 1.25 * s, int(ramp[1]), 0.3, 0.2, int(ramp[3]), Bld.Layer.LEAVES)
	b.vox(Bld.Mat.LEAF, x + 0.42 * s, y - 0.1, z + 0.3 * s, 0.85 * s, 0.70 * s, 0.85 * s, int(ramp[2]), 0.0, 0.2, int(ramp[3]), Bld.Layer.LEAVES)
	b.vox(Bld.Mat.LEAF, x - 0.38 * s, y + 0.25 * s, z - 0.12 * s, 0.80 * s, 0.75 * s, 0.80 * s, int(ramp[2]), 0.7, 0.2, int(ramp[3]), Bld.Layer.LEAVES)
	if berries >= 0:
		for i in 6:
			var ang := float(i) * TAU / 6.0
			b.vox(Bld.Mat.PLAIN, x + cos(ang) * 0.72 * s, y + b.randf_range(0.25, 0.8) * s, z + sin(ang) * 0.68 * s, 0.17, 0.17, 0.17, berries, 0.0, 0.0, -1, Bld.Layer.LEAVES)

## Vine curtain hanging from a ledge at `top`, spread along one horizontal axis.
static func vines(b: Bld, x: float, top: float, z: float, width: float, drop: float, along_z: bool, rgb: int) -> void:
	var strands := maxi(2, int(width / 0.42))
	for i in strands:
		var off := (float(i) + 0.5) / float(strands) * width - width * 0.5
		var fall := drop * b.randf_range(0.45, 1.0)
		var px := x if along_z else x + off
		var pz := z + off if along_z else z
		b.vox(Bld.Mat.LEAF, px, top - fall, pz, 0.15 if along_z else 0.32, fall, 0.32 if along_z else 0.15, rgb, 0.0, 0.3, 0x8ccf4e, Bld.Layer.LEAVES)

static func root_cluster(b: Bld, x: float, y: float, z: float, warped: bool) -> void:
	var rgb := 0x27b3a4 if warped else 0xb92c34
	for i in 5:
		var ang := float(i) * TAU / 5.0 + b.randf_range(-0.3, 0.3)
		b.sprig(x + cos(ang) * 0.14, y - 0.03, z + sin(ang) * 0.14, 0.10, b.randf_range(0.42, 0.86), 0.10, rgb if i % 2 == 0 else (0x5fe3cf if warped else 0xe0503f), b.randf_range(-0.45, 0.45), ang)

static func quartz(b: Bld, x: float, y: float, z: float, s: float) -> void:
	for i in 5:
		var ang := float(i) * TAU / 5.0
		var lean := 0.0 if i == 0 else 0.46
		var turn := Basis(Vector3.UP, ang) * Basis(Vector3.BACK, -lean)
		var tall := s * (1.05 if i == 0 else b.randf_range(0.5, 0.8))
		b.vox_turned(Bld.Mat.PLAIN, Vector3(x, y - 0.06, z) + turn * Vector3(0.0, tall * 0.5, 0.0), Vector3(0.24 * s, tall, 0.24 * s), 0xf3ecea, turn, 0.0)

## Low hedge block with leaf lumps that break its outline, filling w x h x d.
static func hedge(b: Bld, w: float, h: float, d: float, kind: String, drop: float = 0.0) -> void:
	b.shade(0.0, 0.0, 0.0, w + 1.4, d + 1.4)
	var layer: int = Bld.Layer.LEAVES
	if kind == "nether":
		for s in SIDES:
			var warped := s > 0.0
			b.vox(Bld.Mat.LOG, s * w * 0.25, -0.2 - drop, 0.0, 0.42, h * 0.7 + 0.2 + drop, 0.42, 0x2f6f70 if warped else 0x7d2f3c)
			b.vox(Bld.Mat.LEAF, s * w * 0.25, h * 0.42, 0.0, w * 0.50, h * 0.36, d * 0.98, 0x1c9a90 if warped else 0xad262a, 0.0, 0.2, 0x5fe3cf if warped else 0xe0503f, layer)
			b.vox(Bld.Mat.LEAF, s * w * 0.25, h * 0.74, 0.0, w * 0.34, h * 0.28, d * 0.66, 0x2bb8a9 if warped else 0xc93632, 0.0, 0.2, 0xffffff, layer)
			b.glow(s * w * 0.12, h * 0.36, d * 0.36, 0.26, 0.26, 0.26, 0xffd36a, 1.7, Bld.Shine.PULSE)
		return
	if kind == "end":
		b.vox(Bld.Mat.ENDSTONE, 0.0, -0.2 - drop, 0.0, w, h * 0.55 + 0.2 + drop, d, 0xdcd49a)
		for i in 5:
			var x := (float(i) - 2.0) * w * 0.20
			b.vox(Bld.Mat.ENDSTONE, x, h * 0.5, 0.24 * float(i % 2), 0.24, h * 0.42, 0.24, 0x6a3a78, 0.0, 0.0)
			b.glow(x, h * 0.78, 0.24 * float(i % 2), 0.42, 0.36, 0.42, 0xe9b8ff, 1.35, Bld.Shine.PULSE)
		return
	var ramp: Array = RAMPS[{"snow": "frost", "canyon": "maple", "cave": "glow", "crystal": "prism"}.get(kind, "garden")]
	b.vox(Bld.Mat.LEAF, 0.0, -0.15 - drop, 0.0, w * 0.97, h * 0.88 + drop, d * 0.94, int(ramp[0]), 0.0, 0.2, int(ramp[3]), layer)
	var lumps := maxi(3, int(w * 1.5))
	for i in lumps:
		var x := (float(i) + 0.5) * w / float(lumps) - w * 0.5
		var size := b.randf_range(0.62, 0.92)
		b.vox(Bld.Mat.LEAF, x, h - size * 0.72, d * 0.16 * float(i % 3 - 1), size, size * 0.72, size * 1.1, int(ramp[1 + i % 2]), 0.0, 0.25, int(ramp[3]), layer)
		if i % 2 == 0:
			b.vox(Bld.Mat.PLAIN, x, h - 0.10, d * 0.2 * float(i % 3 - 1), 0.24, 0.20, 0.24, b.pick(FLOWERS), 0.0, 0.0, -1, layer)
