extends RefCounted

## Each moving piece is one baked mesh. Faces look down local +Z.
const Shape = preload("../actors/geometry.gd")
const GOLD := Color("ffac2d")
const SUN := Color("fff078")
const SKY := Color("33eeff")
const INK := Color("221a39")
const CREAM := Color("fff9df")
const COPPER := Color("b84b26")
const WOOD := Color("893647")
const JADE := Color("08716b")
const LIME := Color("aff72f")
const LEAF := Color("27b757")
const MINT := Color("79dbc2")
const PLUM := Color("643099")
const SKIN := Color("df8953")
const FLAT := Vector3(PI / 2, 0, 0)
const SIDE := Vector3(0, PI / 2, 0)

static func _gem(g: Shape, pos: Vector3, r: float) -> void:
	g.disc(pos, r, 0.095, GOLD, Vector3.ZERO, 0.21, 0.08, 8)
	g.disc(pos + Vector3.BACK * 0.05, r * 0.78, 0.06, JADE, Vector3.ZERO, 0.2, 0.0, 4)
	g.disc(pos + Vector3.BACK * 0.08, r * 0.58, 0.05, SKY, Vector3.ZERO, 0.19, 0.62, 4)

static func chest() -> Shape:
	var g := Shape.new()
	g.box(Vector3(0, 0.51, 0), Vector3(1.63, 0.84, 1.07), WOOD, 0.12)
	for i in 3:
		g.box(Vector3(0, 0.31 + i * 0.2, 0), Vector3(1.66, 0.19, 1.1), Color("c84931"), 0.045)
	for x in [-0.62, 0.62]:
		g.box(Vector3(x, 0.47, 0), Vector3(0.17, 0.82, 1.18), GOLD, 0.04, 0.2)
		for z in [-0.44, 0.44]:
			g.box(Vector3(x, 0.1, z), Vector3(0.31, 0.2, 0.31), COPPER, 0.06)
		for y in [0.35, 0.66]:
			g.disc(Vector3(x, y, 0.6), 0.048, 0.04, CREAM, Vector3.ZERO, 0.2, 0.14, 8)
	for y in [0.2, 0.85]:
		g.box(Vector3(0, y, 0), Vector3(1.79, 0.14, 1.22), GOLD, 0.04, 0.21)
	g.box(Vector3(0, 0.924, 0), Vector3(1.5, 0.04, 0.98), INK)
	return g

static func prize() -> Shape:
	var g := Shape.new()
	g.disc(Vector3.ZERO, 0.43, 0.25, JADE, Vector3.ZERO, 0.19, 0.2, 4)
	g.disc(Vector3.ZERO, 0.35, 0.31, SKY, Vector3.ZERO, 0.19, 0.54, 4)
	g.disc(Vector3.ZERO, 0.17, 0.35, CREAM, Vector3.ZERO, 0.22, 0.8, 4)
	return g

static func lid() -> Shape:
	var g := Shape.new()
	# Hinge runs along the rear edge.
	g.box(Vector3(0, 0.29, 0.55), Vector3(1.67, 0.59, 1.1), WOOD, 0.22)
	for x in [-0.62, 0.62]:
		g.box(Vector3(x, 0.29, 0.55), Vector3(0.18, 0.66, 1.19), GOLD, 0.08, 0.23)
	g.box(Vector3(0, 0.07, 0.55), Vector3(1.8, 0.14, 1.24), GOLD)
	g.box(Vector3(0, -0.02, 0.55), Vector3(1.54, 0.05, 1.01), PLUM)
	g.box(Vector3(0, 0.04, 1.2), Vector3(0.59, 0.56, 0.12), INK, 0.06)
	_gem(g, Vector3(0, 0.04, 1.29), 0.26)
	return g

static func sparkle(colour: Color) -> Shape:
	var g := Shape.new()
	for i in 2:
		g.box(Vector3.ZERO, Vector3(0.23, 0.055, 0.055), colour, 0.02, 0.3, 1.15, Vector3(0, 0, i * PI / 2))
	return g

static func sign(sage: bool) -> Shape:
	var g := Shape.new()
	g.disc(Vector3.ZERO, 0.32, 0.13, SKY if sage else GOLD, Vector3.ZERO, 0.22, 0.3)
	g.disc(Vector3.ZERO, 0.263, 0.16, Color("293ba8") if sage else COPPER)
	if sage:
		# Rounded question mark.
		for i in 13:
			var a := PI * (1.0 - i / 8.0)
			g.disc(Vector3(0.1 * cos(a), 0.078 + 0.1 * sin(a), 0.085), 0.039, 0.04, CREAM, Vector3.ZERO, 0.35, 0.5, 8)
		g.box(Vector3(0, -0.04, 0.085), Vector3(0.075, 0.11, 0.04), CREAM)
		g.disc(Vector3(0, -0.166, 0.085), 0.045, 0.04, CREAM)
	else:
		g.bolt(Vector3.BACK * 0.081, 0.43, SUN)
	return g

static func shoe() -> Shape:
	var g := Shape.new()
	g.box(Vector3(0, 0.17, 0.04), Vector3(0.33, 0.34, 0.55), INK, 0.09)
	g.box(Vector3(0, 0.24, 0.25), Vector3(0.15, 0.095, 0.15), GOLD)
	return g

static func villager(sage: bool) -> Shape:
	var coat := Color("233da3") if sage else JADE
	var trim := SKY if sage else SUN
	var g := Shape.new()
	g.box(Vector3(0, 0.71, 0), Vector3(0.89, 0.93, 0.67), coat, 0.21)
	g.box(Vector3(0, 0.38, 0), Vector3(0.92, 0.1, 0.69), trim, 0.05)
	g.box(Vector3(0, 0.65, 0), Vector3(0.9, 0.15, 0.7), INK, 0.07)
	g.box(Vector3(0, 0.8, 0.36), Vector3(0.104, 0.91, 0.053), WOOD, 0.02, 0.45, 0.0, Vector3(0, 0, -0.76))
	# Embossed leather satchel.
	g.box(Vector3(-0.4, 0.59, 0.36), Vector3(0.5, 0.44, 0.28), WOOD, 0.068)
	g.box(Vector3(-0.4, 0.68, 0.39), Vector3(0.52, 0.21, 0.3), COPPER, 0.06)
	g.disc(Vector3(-0.4, 0.59, 0.55), 0.066, 0.06, GOLD)
	g.box(Vector3(0, 1.09, 0.02), Vector3(0.99, 0.23, 0.79), trim, 0.1)
	_gem(g, Vector3(0, 1.06, 0.42), 0.13)
	return g

static func villager_head(sage: bool) -> Shape:
	var g := Shape.new()
	var hair := Color("e8eaff") if sage else Color("632841")
	var hat := Color("2c4cd5") if sage else Color("eb6927")
	g.box(Vector3.ZERO, Vector3(1.02, 0.88, 0.88), SKIN, 0.24)
	g.box(Vector3(0, 0.05, -0.21), Vector3(1.08, 0.91, 0.63), hair, 0.2)
	for x in [-1, 1]:
		g.disc(Vector3(x * 0.5, -0.05, 0.01), 0.14, 0.18, SKIN)
		g.box(Vector3(x * 0.47, 0.12, 0.22), Vector3(0.17, 0.4, 0.25), hair, 0.08)
		g.box(Vector3(x * 0.213, 0.026, 0.444), Vector3(0.097, 0.175, 0.06), INK, 0.045)
		g.disc(Vector3(x * 0.213 + 0.013, 0.07, 0.477), 0.023, 0.02, CREAM)
		g.box(Vector3(x * 0.24, 0.166, 0.44), Vector3(0.19, 0.065, 0.052), hair, 0.025, 0.42, 0, Vector3(0, 0, -x * 0.14))
		g.box(Vector3(x * 0.3, -0.113, 0.412), Vector3(0.16, 0.065, 0.045), Color("ec5554"), 0.021)
		g.box(Vector3(x * 0.14, -0.198, 0.453), Vector3(0.334, 0.145, 0.13), hair, 0.066, 0.47, 0.0, Vector3(0, 0, x * 0.2))
	g.disc(Vector3(0, -0.108, 0.48), 0.108, 0.13, Color("f49468"))
	g.box(Vector3(0, -0.285, 0.43), Vector3(0.17, 0.065, 0.05), INK, 0.03)
	if sage:
		g.box(Vector3(0, -0.38, 0.34), Vector3(0.53, 0.24, 0.18), hair, 0.1)
	g.disc(Vector3(0, 0.31, -0.01), 0.855, 0.105, hat, FLAT)
	g.disc(Vector3(0, 0.335, -0.01), 0.86, 0.05, SUN, FLAT)
	g.disc(Vector3(0, 0.52, -0.02), 0.537, 0.44, hat, FLAT)
	g.disc(Vector3(0, 0.432, -0.02), 0.555, 0.13, JADE if not sage else PLUM, FLAT)
	_gem(g, Vector3(0, 0.47, 0.53), 0.14)
	g.box(Vector3(0.52, 0.656, 0.18), Vector3(0.182, 0.6, 0.092), SKY if sage else CREAM, 0.045, 0.4, 0.0, Vector3(0, 0, -0.55))
	return g

static func sleeve(zombie: bool, sage := false) -> Shape:
	var g := Shape.new()
	var coat := PLUM if zombie else (Color("233da3") if sage else JADE)
	g.box(Vector3(0, -0.14, 0), Vector3(0.28, 0.5, 0.31), coat, 0.12)
	g.box(Vector3(0, -0.344, 0), Vector3(0.304, 0.13, 0.33), GOLD, 0.05)
	g.box(Vector3(0, -0.492, 0), Vector3(0.236, 0.27, 0.26), MINT if zombie else SKIN, 0.11)
	g.box(Vector3(0, -0.47, 0.12), Vector3(0.162, 0.13, 0.094), MINT if zombie else SKIN, 0.04)
	return g

static func zombie() -> Shape:
	var g := Shape.new()
	g.box(Vector3.ZERO, Vector3(0.76, 0.81, 0.59), PLUM, 0.143)
	g.box(Vector3(0, -0.317, 0), Vector3(0.8, 0.12, 0.62), INK)
	g.box(Vector3(0.211, -0.142, 0.309), Vector3(0.235, 0.195, 0.035), Color("fb6339"), 0.012, 0.43, 0.0, Vector3(0, 0, 0.21))
	for i in 3:
		g.box(Vector3(0.2, 0.10 * i - 0.241, 0.328), Vector3(0.026, 0.057, 0.022), SUN)
		g.disc(Vector3(-0.109, 0.18 * i - 0.21, 0.303), 0.052, 0.052, GOLD, Vector3.ZERO, 0.2, 0, 8)
	g.box(Vector3(0, 0.32, 0), Vector3(0.86, 0.162, 0.633), Color("fb6339"), 0.072)
	# A brass wind-up handle sticking out behind the coat.
	g.disc(Vector3(0, 0.08, -0.418), 0.053, 0.43, COPPER)
	for x in [-0.12, 0.12]:
		g.disc(Vector3(x, 0.08, -0.629), 0.15, 0.08, GOLD)
		g.disc(Vector3(x, 0.08, -0.629), 0.068, 0.091, INK)
	return g

static func zombie_head() -> Shape:
	var g := Shape.new()
	g.box(Vector3.ZERO, Vector3(1.02, 0.96, 0.857), MINT, 0.21)
	g.box(Vector3(0, 0.35, -0.02), Vector3(1.05, 0.3, 0.9), JADE, 0.13)
	for i in 4:
		g.box(Vector3(-0.33 + i * 0.219, 0.31 + sin(i) * 0.089, 0.38), Vector3(0.206, 0.3, 0.123), JADE, 0.045, 0.4, 0, Vector3(0, 0, -0.32))
	for x in [-1, 1]:
		g.disc(Vector3(x * 0.547, -0.064, 0), 0.119, 0.22, GOLD, SIDE, 0.21, 0, 8)
		g.disc(Vector3(x * 0.66, -0.064, 0), 0.061, 0.025, COPPER, SIDE, 0.31, 0, 8)
		g.disc(Vector3(x * 0.22, 0.026, 0.418), 0.166, 0.056, INK)
		g.disc(Vector3(x * 0.22, 0.026, 0.453), 0.114, 0.044, SUN, Vector3.ZERO, 0.21, 0.62)
		g.disc(Vector3(x * 0.22, 0.026, 0.476), 0.053, 0.025, INK)
		g.box(Vector3(x * 0.219, 0.133, 0.492), Vector3(0.347, 0.133, 0.05), JADE, 0.024, 0.41, 0.0, Vector3(0, 0, -0.17 * x))
	g.box(Vector3(0, -0.232, 0.414), Vector3(0.44, 0.13, 0.078), INK, 0.047)
	g.box(Vector3(0.084, -0.198, 0.456), Vector3(0.087, 0.08, 0.032), CREAM)
	g.box(Vector3(-0.138, -0.263, 0.456), Vector3(0.084, 0.087, 0.032), CREAM)
	return g

static func boot() -> Shape:
	var g := Shape.new()
	g.box(Vector3(0, -0.19, 0), Vector3(0.245, 0.41, 0.26), JADE)
	g.box(Vector3(0, -0.413, 0.068), Vector3(0.334, 0.24, 0.49), INK, 0.08)
	g.box(Vector3(0, -0.484, 0.07), Vector3(0.34, 0.106, 0.5), Color("ea4a47"))
	return g

static func bramble() -> Shape:
	var g := Shape.new()
	g.box(Vector3.ZERO, Vector3(1.33, 1.037, 1.183), LEAF, 0.5)
	g.box(Vector3(0, 0.0, 0.302), Vector3(1.25, 0.97, 0.677), JADE, 0.33)
	g.box(Vector3(0, 0, 0.46), Vector3(1.079, 0.708, 0.453), INK, 0.218)
	for x in [-1, 1]:
		g.disc(Vector3(0.222 * x, 0.046, 0.694), 0.164, 0.035, GOLD, Vector3.ZERO, 0.2, 0.44)
		g.disc(Vector3(0.222 * x, 0.046, 0.717), 0.131, 0.021, SUN, Vector3.ZERO, 0.2, 0.52)
		g.box(Vector3(0.202 * x, 0.046, 0.735), Vector3(0.07, 0.165, 0.041), INK, 0.02)
		g.box(Vector3(0.253 * x, 0.216, 0.706), Vector3(0.413, 0.101, 0.083), LIME, 0.04, 0.34, 0, Vector3(0, 0, x * 0.36))
		g.box(Vector3(0.388 * x, -0.135, 0.67), Vector3(0.142, 0.068, 0.052), Color("ff7558"))
		for i in 3:
			var tilt := Vector3(-0.32, i * 0.22, x * (i * 0.39 - 1.29))
			g.box(Vector3(x * (0.694 - i * 0.079), i * 0.274, -0.06), Vector3(0.393, 0.74, 0.197), LIME if i % 2 == 0 else LEAF, 0.09, 0.33, 0.02, tilt)
	g.box(Vector3(0, -0.154, 0.68), Vector3(0.16, 0.052, 0.05), CREAM)
	return g

static func tendrils() -> Shape:
	var g := Shape.new()
	for x in [-1, 1]:
		var last := Vector3.ZERO
		for i in 12:
			var a := i * 0.39
			var at := Vector3(x * (0.43 - cos(a) * 0.24), 0.548 + sin(a) * 0.24, 0)
			var delta := at - last
			g.box(last + delta * 0.5, Vector3(0.082, delta.length() + 0.039, 0.089), JADE, 0.028, 0.32, 0.0, Vector3(0, 0, atan2(-delta.x, delta.y)))
			last = at
		g.disc(last, 0.102, 0.133, GOLD, Vector3.ZERO, 0.2, 0.21)
	g.box(Vector3(0, 0.192, 0.035), Vector3(0.192, 0.31, 0.192), Color("ff7947"), 0.093)
	return g

## Three feet plant together, alternating sides like a beetle.
static func tripod(side: int) -> Shape:
	var g := Shape.new()
	for i in [-1, 0, 1]:
		var s: int = side if i == 0 else -side
		var knee := Vector3(s * (0.991 - abs(i) * 0.223), 0.48, i * 0.541)
		g.box(knee * 0.67 + Vector3.UP * 0.147, Vector3(0.79, 0.145, 0.16), JADE, 0.06, 0.3, 0.0, Vector3(0, -s * i * 0.62, 0))
		g.box(knee - Vector3.UP * 0.155, Vector3(0.158, 0.489, 0.154), LEAF, 0.072)
		g.disc(knee, 0.135, 0.18, GOLD, SIDE, 0.22, 0, 8)
		g.box(Vector3(knee.x, 0.115, knee.z), Vector3(0.272, 0.212, 0.32), INK, 0.096)
	return g
