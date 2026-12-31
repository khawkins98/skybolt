extends "res://world/style_base.gd"

## Arcade sky-island style used by Capture the Flag ("arcade_islands").
## Preserves the bright team-coloured bridges, castles, paved lanes & grandstands.

const Pal = preload("res://world/biome_palette.gd")
const Props = preload("res://world/props.gd")
const SIDES: Array[float] = [-1.0, 1.0]

func style_id() -> String:
	return "arcade_islands"

func layer_specs() -> Array:
	var material := ShaderMaterial.new()
	material.shader = preload("res://world/islands.gdshader")
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	var flat := StandardMaterial3D.new()
	flat.vertex_color_use_as_albedo = true
	flat.roughness = 1.0
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://world/contact.gdshader")
	var road := ShaderMaterial.new()
	road.shader = preload("res://world/paving.gdshader")
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://world/pennant.gdshader")
	var specs: Array = []
	var materials_by_layer := [material, material, glow, flat, contact, flat, road, cloth]
	for layer in materials_by_layer.size():
		var mesh: PrimitiveMesh = BoxMesh.new()
		if layer == Bld.Layer.CONTACT:
			var plane := PlaneMesh.new()
			plane.size = Vector2.ONE
			mesh = plane
		elif layer == Bld.Layer.PENNANT:
			mesh.subdivide_width = 15
		mesh.material = materials_by_layer[layer]
		specs.append({
			"mesh": mesh, "custom": false,
			"shadow": layer in [Bld.Layer.SOLID, Bld.Layer.LEAVES],
			"reach": 340.0 if layer == Bld.Layer.FAR else 224.0,
		})
	return specs

func mood(_kind: String, _night: bool = false) -> Dictionary:
	var pal := Pal.of("village")
	return {
		"fog_col": Color.hex((int(pal.fog_col) << 8) | 255), "fog_density": float(pal.fog_density),
		"ambient_col": Color.hex((int(pal.ambient_col) << 8) | 255), "ambient_energy": float(pal.ambient_energy),
		"sun_col": Color.hex((int(pal.sun_col) << 8) | 255), "sun_energy": float(pal.sun_energy),
		"night_sky": 0.0,
	}

func render_surface(b: Bld, s: Dictionary) -> void:
	var x: float = float(s.x)
	var z: float = float(s.z)
	var w: float = float(s.w)
	var d: float = float(s.d)
	var y := (float(s.y0) + float(s.y1)) * 0.5
	var slope := (float(s.y1) - float(s.y0)) / d
	if str(s.kind) == "bridge":
		_bridge(b, x, y, z, w, d, slope)
		return
	var pal := Pal.of(b.kind)
	var land: Array = pal.land_arcade
	b.box(x, y - 1.0, z, w, 1.0, d, int(land[0]), Bld.Layer.GROUND, 0.0, slope)
	for j in 3:
		var under_col: int = 0xbf6745 if j == 0 else b.pick(Pal.ROCK)
		b.box(x, y - 5.0 - 4.0 * float(j), z, w * pow(0.75, j + 1), 4.3, d, under_col, Bld.Layer.FAR, 0.0, slope)
	for lane in [-38.0, 0.0, 38.0]:
		_road(b, lane, y, z, 10.3 if lane == 0.0 else 7.3, d, slope, int(land[1]))
	if absf(z - b.origin) < d * 0.5 + 0.02:
		var length := clampf(d * 0.5 + z - b.origin + 2.7, 0.0, 5.4)
		if length > 0.0:
			var new_z := clampf(b.origin, z - d * 0.5 + length * 0.5, z + d * 0.5 - length * 0.5)
			b.box(x, y + 0.028 + slope * (new_z - z), new_z, 84.0, 0.016, length, int(land[1]), Bld.Layer.PAVE, 0.0, slope)

func render_ground_details(b: Bld, s: Dictionary, count: int) -> void:
	var x: float = float(s.x)
	var z: float = float(s.z)
	var w: float = float(s.w)
	var d: float = float(s.d)
	var y := (float(s.y0) + float(s.y1)) * 0.5
	var slope := (float(s.y1) - float(s.y0)) / d
	var pal := Pal.of(b.kind)
	var land: Array = pal.land_arcade
	for j in count:
		var dx := b.randf_range(-w * 0.5 + 0.6, w * 0.5 - 0.6)
		var dz := b.randf_range(-d * 0.5 + 0.6, d * 0.5 - 0.6)
		var py: float = y + slope * dz
		var px: float = x + dx
		var width := b.randf_range(0.4, 2.4)
		var tint := b.color(int(land[0])).darkened(b.randf_range(0.015, 0.08)).to_rgba32()
		b.box(px, py - 0.06, z + dz, width, 0.065 + b.randf() * 0.008, 0.66 * width, tint >> 8, Bld.Layer.GROUND, 0.0, slope)
		if absf(dx) > 4.95 and absf(absf(px) - 38.0) > 6.0 and absf(z + dz - b.origin) > 3.4:
			Props.ground_clutter(b, px, py, z + dz, pal, b.kind)

func render_solid(b: Bld, block: Dictionary, drop: float) -> void:
	var x: float = float(block.x)
	var z: float = float(block.z)
	var y: float = float(block.y)
	var w: float = float(block.w)
	var d: float = float(block.d)
	var h: float = float(block.h)
	var kind_s: String = str(block.kind)
	var pal := Pal.of(b.kind)
	if kind_s != "tree":
		b.shade(x, y, z, w + 2.3, d + 2.3, b.slope_at(z))
	match kind_s:
		"tree":
			Props.tree(b, x, y, z, w, h, pal, b.kind, false)
		"tower":
			_tower(b, x, y, z, w, h, Pal.BLUE if z > 0.0 else Pal.RED, drop)
		"bastion":
			_bastion(b, x, y, z, w, h, d)
		"house":
			_house(b, x, y, z, w, h, d, drop)
		"wall":
			_wall(b, x, y, z, w, h, d, drop)
		"crate":
			Props.crate_cluster(b, x, y, z, w, h, d, pal, b.kind, drop)
		"hedge":
			Props.hedge(b, x, y, z, w, h, d, pal, b.kind, drop)
		"mound":
			_mound(b, x, y, z, w, h, pal, drop)
		_:
			Props.hurdle_barricade(b, x, y, z, w, h, d, pal, b.kind, drop)

func queue_features(b: Bld, _chunk: Dictionary, work: Array[Callable]) -> void:
	if is_equal_approx(absf(b.origin), absf(float(b.track.zones[0].z))):
		work.append(_base.bind(b, signf(b.origin)))
	work.append(_landmarks.bind(b))
	var pal := Pal.of(b.kind)
	var y := b.height_at(0.0, b.origin)
	for side in SIDES:
		for j in 7:
			work.append(_backdrop_island.bind(b, pal, y, side, j))
		work.append(_clouds_and_bridge.bind(b, pal, y, side))

func _landmarks(b: Bld) -> void:
	var pal := Pal.of(b.kind)
	if b.kind == "cave":
		_cavern(b)
	elif b.kind == "canyon":
		_canyon_bridge(b)
	elif b.kind == "village":
		for s in SIDES:
			var lane := 14.0 * s
			var z := b.origin + lane
			var gate_y: float = b.height_at(0.0, z) + 15.6
			b.add_ceiling(-25.0, 25.0, z - 0.6, z + 0.6, b.height_at(0.0, z) + 13.4)
			for i in 21:
				var arc := float(i) * 0.1 - 1.0
				var lamp_y := gate_y + arc * arc * 2.6
				b.box(arc * 23.0, lamp_y, z, 2.35, 0.11, 0.12, Pal.TIMBER, Bld.Layer.SOLID, arc * 0.24)
				if i % 2 == 0:
					b.box(arc * 23.0, lamp_y - 1.54, z, 0.54, 1.54, 0.64, Pal.NAVY)
					b.box(arc * 23.0, lamp_y - 1.41, z, 0.97, 1.11, 0.95, 0xff8844 if i % 4 == 0 else 0xffdd64, Bld.Layer.GLOW)
	if b.kind == "castle":
		var col := Pal.BLUE if b.origin > 0.0 else Pal.RED
		var side := signf(b.origin)
		var bz: float = float(b.track.base_z)
		for s in SIDES:
			b.box(s * 4.68, 0.032, (bz - 22.0) * side, 0.42, 0.023, 35.0, col, Bld.Layer.GROUND)
			b.box(s * 4.29, 0.032, (bz - 22.0) * side, 0.23, 0.024, 35.0, Pal.WHITE, Bld.Layer.GLOW)
			for i in 9:
				var px := s * (6.38 + b.randf_range(0.1, 1.8))
				var pz := side * ((bz - 5.0) - 3.3 * float(i))
				Props.ground_clutter(b, px, 0.0, pz, pal, b.kind)
			for i in 3:
				for j in 8:
					b.box((float(j) + 0.5) * 0.28 * s, 0.034, side * ((bz - 15.0) + 1.32 * float(i) + 0.13 * float(j)),
						0.28, 0.032, 0.52, col, Bld.Layer.GROUND)
		for s in SIDES:
			b.box(s * 28.0, 12.5, (bz + 12.0) * side, 32.0, 1.1, 3.6, int(Pal.STONE[3]))
			b.box(s * 28.0, 12.18, (bz + 12.0) * side, 32.0, 0.46, 3.9, col)
			for i in 12:
				b.box((13.0 + float(i) * 2.6) * s, 13.58, (bz + 12.0) * side, 1.29, 1.07, 2.5, int(Pal.STONE[1]))
			for i in 4:
				b.box(s * (17.0 + float(i) * 7.2), 7.52, (bz + 12.0) * side, 2.37, 5.16, 0.37, col)
				for face in SIDES:
					Props.bolt(b, s * (17.0 + float(i) * 7.2), 10.18, (bz + 12.0) * side + face * 0.23, 1.65)

func _backdrop_island(b: Bld, pal: Dictionary, y: float, s: float, j: int) -> void:
	var edge := 54.0
	var land: Array = pal.land_arcade
	var z := b.origin + float(j - 3) * 26.0 + b.randf_range(-6.0, 6.0)
	var px := (edge + b.randf_range(23.0, 51.0)) * s
	var py := y + b.randf_range(-15.0, 10.0)
	var w := b.randf_range(12.0, 26.0)
	var d := b.randf_range(11.0, 23.0)
	_island(b, px, py, z, w, d, int(land[0]), true)
	match b.kind:
		"canyon":
			Props.mesa(b, px, py, z, w, b.randf_range(14.0, 48.0), false)
			Props.mesa(b, px + s * 52.0, py - 22.0, z, w * 2.3, b.randf_range(30.0, 75.0), false)
		"snow":
			if j % 2 == 0:
				for k in 6:
					b.box(px, py + float(k * 4), z, w * (1.0 - float(k) * 0.15), 4.0, w * (1.0 - float(k) * 0.15),
						0xb7d8f6 if k < 4 else Pal.WHITE, Bld.Layer.FAR)
			else:
				Props.tree(b, px, py, z, 2.17, 13.2, pal, b.kind, true, "pine")
		"crystal":
			for k in 6:
				Props.gem(b, px + b.randf_range(-4.0, 4.0), py, z, b.randf_range(7.0, 28.0))
		"castle":
			if j % 3 == 0:
				_tower(b, px, py, z, 7.4, 18.0, Pal.BLUE if z > 0.0 else Pal.RED)
			else:
				Props.tree(b, px, py, z, 1.81, 10.5, pal, b.kind, true)
		"village":
			if j % 3 == 1:
				Props.windmill(b, px, py, z, 2.25)
			else:
				_house(b, px, py, z, 8.0, 7.4, 7.0)
		_:
			for k in range(-1, 2):
				Props.tree(b, px + float(k) * 4.6, py, z + 0.3 * float(k), 1.7, b.randf_range(7.0, 13.0), pal, b.kind, true)
	if j % 3 == 2:
		Props.waterfall(b, px, py, z + d * 0.5, w * 0.36)

func _clouds_and_bridge(b: Bld, pal: Dictionary, y: float, s: float) -> void:
	var land: Array = pal.land_arcade
	for j in 9:
		var x := s * b.randf_range(30.0, 138.0)
		var z := b.origin + b.randf_range(-96.0, 96.0)
		var py := -b.randf_range(37.0, 76.0)
		b.box(x, py, z, 48.0, 3.6, 26.0, 0xcfe8ff, Bld.Layer.FAR)
		for i in 4:
			b.box(x + (float(i) - 1.5) * 7.0, py + 3.3, z, 14.0, b.randf_range(0.6, 9.0), 19.0, Pal.WHITE, Bld.Layer.FAR)
	if b.kind in ["castle", "village", "forest"]:
		Props.balloon(b, s * 34.0, b.randf_range(19.0, 31.0), b.origin + b.randf_range(-55.0, 20.0), 1.9,
			Pal.RED if s < 0.0 else Pal.BLUE)
	var gap := b.origin - 85.0
	var gx := 19.0 * s
	if gap > -float(b.track.base_z) + 100.0:
		var py := y + b.randf_range(-3.0, 6.0)
		_island(b, gx, py, gap, 11.0, 14.0, int(land[0]), true)
		Props.tree(b, gx + 3.4, py, gap, 1.7, 8.9, pal, b.kind, true)
		Props.tree(b, gx - 2.4, py, gap - 2.1, 1.9, 10.9, pal, b.kind, true)
		Props.waterfall(b, gx - 0.7, py, gap + 7.0, 3.2)

func _road(b: Bld, x: float, y: float, z: float, w: float, d: float, slope: float, col: int) -> void:
	b.box(x, y - 0.12, z, w, 0.15, d, col, Bld.Layer.PAVE, 0.0, slope)
	for i in int(d / 2.0):
		var p := -d * 0.5 + 2.0 * float(i) + 1.0
		for side in SIDES:
			b.box(x + side * (w * 0.5 + 0.28), y - 0.1 + p * slope, z + p, b.randf_range(0.55, 1.35), 0.122, 1.5,
				col, Bld.Layer.PAVE, 0.0, slope)

func _bridge(b: Bld, x: float, y: float, z: float, w: float, d: float, slope: float) -> void:
	var n := ceili(d / 0.86)
	var delta := d / float(n)
	var col := Pal.BLUE if z > 0.0 else Pal.RED
	b.box(x, y - 0.77, z, w, 0.68, d, 0x6f3a29, Bld.Layer.GROUND, 0.0, slope)
	for j in n:
		var p := (float(j) + 0.5) * delta - d * 0.5
		b.box(x, y + slope * p - 0.27, z + p, w, 0.27, delta - 0.037, b.pick(Pal.OAK), Bld.Layer.GROUND, 0.0, slope)
		for side in SIDES:
			b.box(x + side * (w * 0.5 - 0.86), y + slope * p, z + p, 0.16, 0.025, 0.16, Pal.TIMBER, Bld.Layer.GROUND, 0.0, slope)
	for side in SIDES:
		var edge := x + side * (w * 0.5 + 0.14)
		b.box(edge, y - 0.92, z, 0.54, 1.06, d, Pal.TIMBER, Bld.Layer.GROUND, 0.0, slope)
		b.box(edge, y + 0.14, z, 0.55, 0.16, d, col, Bld.Layer.SOLID, 0.0, slope)
		b.box(edge, y + 0.30, z, 0.39, 0.03, d, Pal.WHITE, Bld.Layer.GLOW, 0.0, slope)
		for j in 5:
			var t := float(j) * d * 0.25 - d * 0.5
			Props.lamp(b, edge, y + slope * t, z + t, col, 0.79 if j in [0, 4] else 0.48)

func _island(b: Bld, x: float, y: float, z: float, w: float, d: float, grass: int, far: bool = false) -> void:
	var layer: int = Bld.Layer.FAR if far else Bld.Layer.GROUND
	var radius := minf(w, d)
	b.box(x, y - 1.0, z, w, 1.0, d, grass, layer)
	b.box(x, y - radius * 0.22 - 0.95, z, w - 0.06, radius * 0.22, d - 0.06, 0xa6603f, layer)
	for i in 4:
		var sy := radius * float(i + 1) * 0.18
		b.box(x, y - radius * 0.2 - 0.9 - sy, z, w * (1.0 - float(i) * 0.2), 0.215 * radius, d * (1.0 - float(i) * 0.21), b.pick(Pal.ROCK), layer)
	for i in int((w + d) * (0.4 if far else 1.1)):
		var h := b.randf_range(0.3, 3.5)
		var px := b.randf_range(-0.5, 0.5)
		var pz := b.randf_range(-0.5, 0.5)
		if i % 2 == 0:
			px = 0.5 if i % 4 == 0 else -0.5
		else:
			pz = 0.5 if i % 4 == 1 else -0.5
		b.box(x + w * px * 0.985, y - 0.28 - h, z + d * pz * 0.985, 1.2, h, 1.2,
			grass if i % 4 == 1 else b.pick([0x72bc2d, 0x499839, 0x72b932]), layer)

func _bastion(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float) -> void:
	var col := Pal.BLUE if z > 0.0 else Pal.RED
	b.box(x, y, z, w, h, d, int(Pal.STONE[0]))
	for j in 5:
		for i in 4:
			b.box(x + (float(i) - 1.5) * w * 0.25, y + float(j) * h / 5.0, z, w * 0.25 - 0.045, h / 5.0 - 0.064, d + 0.07, b.pick(Pal.STONE))
	b.box(x, y + h - 0.55, z, w, 0.28, d + 0.29, col)
	b.box(x, y + h - 0.34, z, w, 0.34, d + 0.39, int(Pal.STONE[3]))
	for j in 6:
		b.box(x + (float(j) - 2.5) * w / 6.0, y + h, z, w * 0.1, 0.72, d * 0.89, int(Pal.STONE[2]))
	for s in SIDES:
		for j in 7:
			var size := b.randf_range(0.52, 1.08)
			b.box(x + float(j - 3) * 1.6, y - 0.03, z + s * (d * 0.5 - 0.05), 1.85, size, 0.83, int(Pal.LEAVES[j % 4]))
		var pos_x := x + s * 3.2
		for f in SIDES:
			b.box(pos_x, y + 3.0, z + f * d * 0.5, 0.52, 1.76, 0.19, Pal.NAVY)
			b.box(pos_x, y + 3.09, z + f * (d * 0.5 + 0.11), 0.23, 1.56, 0.18, Pal.LEMON, Bld.Layer.GLOW)
	b.box(x, y + 1.91, z, 2.1, 4.32, d + 0.24, col)
	b.box(x, y + 6.14, z, 2.6, 0.26, d + 0.34, Pal.HONEY)
	for side in SIDES:
		Props.bolt(b, x, y + 4.0, z + side * (d * 0.5 + 0.19), 1.5)

func _tower(b: Bld, x: float, y: float, z: float, w: float, h: float, col: int, drop: float = 0.0) -> void:
	var shade := 0x9e2751 if col == Pal.RED else 0x183785
	var n := maxi(2, floori(w * 0.64))
	var top := 0.87 * h
	b.box(x, y - 1.6 - drop, z, w, top + 1.6 + drop, w, int(Pal.STONE[0]))
	b.box(x, y - 1.6 - drop, z, w + 0.2, 2.4 + drop, w + 0.2, 0x697fa8)
	for i in n:
		var step := top / float(n)
		b.box(x, y + step * float(i), z, w * 1.01, step - 0.05, w * 1.01, b.pick(Pal.STONE))
	b.box(x, y + top - 0.52, z, w * 1.09, 0.5, w * 1.09, 0x7188b9)
	b.box(x, y + top, z, w * 1.16, 0.54, w * 1.16, Pal.WHITE)
	b.box(x, y + top + 0.52, z, w * 1.12, 0.25, w * 1.12, Pal.HONEY)
	for s in SIDES:
		for face_side in SIDES:
			b.box(x + w * 0.31 * s, y + top * 0.67, z + w * 0.506 * face_side, 0.44, h * 0.13, 0.11, Pal.NAVY)
			b.box(x + w * 0.31 * s, y + top * 0.686, z + w * 0.514 * face_side, 0.19, h * 0.095, 0.15, Pal.LEMON, Bld.Layer.GLOW)
		b.box(x + w * 0.48 * s, y, z, w * 0.079, top - 0.45, w * 1.025, int(Pal.STONE[3]))
	var roof_y := y + top + 0.74
	for j in 6:
		var width := w * (1.21 - float(j) * 0.185)
		var dy := minf(1.0, w * 0.163)
		b.box(x, roof_y, z, width, dy, width, col)
		b.box(x, roof_y - 0.06, z, width + 0.08, dy * 0.23, width + 0.08, shade)
		roof_y += dy
	b.box(x, roof_y, z, 0.65, 0.52, 0.65, Pal.HONEY)
	if w > 4.5 and absf(x) > 22.0:
		Props.pennant(b, x, roof_y, z, 1.15, col)
	if w > 4.0 and absf(x) < 22.0:
		b.box(x, y + 0.94, z, w * 1.04, 0.56, w * 1.04, col)
		for s in SIDES:
			b.box(x, y + 2.6, z + s * w * 0.51, 1.37, 2.15, 0.26, Pal.NAVY)
			b.box(x, y + 2.72, z + s * w * 0.529, 1.09, 1.86, 0.23, Pal.LEMON, Bld.Layer.GLOW)
			b.box(x, y + 2.68, z + s * w * 0.551, 0.12, 1.91, 0.15, Pal.TIMBER)
		return
	var s := minf(1.7, w * 0.28)
	var cloth_y := y + top * 0.68
	for side in SIDES:
		var face := z + w * 0.5 * side
		b.box(x, cloth_y - 1.75 * s, face + 0.18 * side, s * 1.55, 2.88 * s, 0.2, col)
		b.box(x, cloth_y + 1.09 * s, face + 0.28 * side, s * 1.86, 0.2, 0.28, Pal.HONEY)
		Props.bolt(b, x, cloth_y - 0.4 * s, face + 0.32 * side, s)

func _arch(b: Bld, z: float, y: float, w: float, h: float, c: int, stone: bool) -> void:
	b.box(0.0, y + h, z, w, 1.8, 2.3, int(Pal.STONE[2]) if stone else Pal.NAVY)
	b.box(0.0, y + h + 0.28, z, w, 1.23, 2.42, c)
	b.box(0.0, y + h + 1.42, z, w + 0.46, 0.25, 2.67, Pal.HONEY)
	b.box(0.0, y + h, z, w, 0.2, 2.65, Pal.WHITE, Bld.Layer.GLOW)
	for s in SIDES:
		b.box(s * (w * 0.5 - 1.04), y + h - 2.38, z, 0.85, 3.54, 1.81, c, Bld.Layer.SOLID, s * 0.79)
	for j in range(1, int(w / 1.82)):
		b.box(-w * 0.5 + float(j) * 1.82, y + h + 1.8, z, 1.04, 0.82, 1.14, int(Pal.STONE[3]) if stone else c)
	b.box(0.0, y + h - 1.09, z, 3.8, 3.8, 2.88, Pal.NAVY, Bld.Layer.SOLID, PI * 0.25)
	b.box(0.0, y + h - 0.87, z, 3.36, 3.36, 2.99, Pal.HONEY, Bld.Layer.SOLID, PI * 0.25)
	b.box(0.0, y + h - 0.64, z, 2.9, 2.9, 3.09, c, Bld.Layer.SOLID, PI * 0.25)
	for side in SIDES:
		Props.bolt(b, 0.0, y + h + 0.83, z + 1.58 * side, 1.8)

func _base(b: Bld, side: float) -> void:
	var col := Pal.BLUE if side > 0.0 else Pal.RED
	var bz: float = float(b.track.base_z)
	var fz: float = float(b.track.flag_z) * side
	var rz: float = float(b.track.respawn_z) * side
	_arch(b, (bz + 12.0) * side, 0.0, 14.4, 11.1, col, true)
	_arch(b, (bz - 38.0) * side, 0.0, 12.3, 13.2, col, true)
	b.add_ceiling(-8.0, 8.0, side * (bz + 12.0) - 2.2, side * (bz + 12.0) + 2.2, 8.0)
	b.add_ceiling(-55.0, -8.0, side * (bz + 12.0) - 2.2, side * (bz + 12.0) + 2.2, 7.0)
	b.add_ceiling(8.0, 55.0, side * (bz + 12.0) - 2.2, side * (bz + 12.0) + 2.2, 7.0)
	b.add_ceiling(-8.0, 8.0, side * (bz - 38.0) - 2.1, side * (bz - 38.0) + 2.1, 10.0)
	for j in 4:
		var size := 7.5 - float(j) * 0.85
		b.box(0.0, 0.03 + 0.04 * float(j), fz, size, 0.05, size, [Pal.NAVY, col, Pal.WHITE, col][j], Bld.Layer.GROUND)
	b.box(0.0, 0.02, rz, 9.2, 0.05, 6.8, Pal.NAVY, Bld.Layer.GROUND)
	b.box(0.0, 0.06, rz, 8.4, 0.03, 6.0, int(Pal.STONE[2]), Bld.Layer.GROUND)
	for sx in SIDES:
		b.box(sx * 4.3, 0.08, rz, 0.36, 0.04, 6.2, col, Bld.Layer.GLOW)
	for sz in SIDES:
		b.box(0.0, 0.08, rz + sz * 3.1, 8.9, 0.04, 0.36, col, Bld.Layer.GLOW)
	for j in 3:
		b.box(float(j - 1) * 1.6, 0.09, rz - side * 1.9, 0.85, 0.03, 0.65, Pal.WHITE, Bld.Layer.GLOW)
	b.box(0.0, 0.007, (bz - 4.0) * side, 84.0, 0.031, 5.2, 0xffdb94, Bld.Layer.PAVE)
	for s in SIDES:
		for i in 8:
			var x := s * (12.0 + 6.6 * float(i))
			b.box(x, -16.0, (bz + 32.0) * side, 7.0, 23.0, 4.0, int(Pal.STONE[1]))
			b.box(x, 6.8, (bz + 32.0) * side, 7.0, 0.9, 4.45, int(Pal.STONE[3]))
			for j in 3:
				b.box(x + float(j) * 2.2 - 2.2, 7.63, (bz + 32.0) * side, 1.1, 1.4, 3.5, int(Pal.STONE[4]))
		for i in 2:
			_tower(b, s * (19.0 + 30.0 * float(i)), -7.0, (bz + 40.0) * side, 10.0, 37.0 - 5.0 * float(i), col)

func _house(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float, drop: float = 0.0) -> void:
	var roof: int = b.pick([0x0aaea3, 0xda315c, 0x249cf1, 0xc24132])
	var wall: int = b.pick([0xffc777, 0xffdcc5, 0xfff0da, 0xffd684])
	var eaves := y + h * 0.81
	b.box(x, y - 1.5 - drop, z, w, 1.72 + drop, d, int(Pal.STONE[0]))
	b.box(x, y + 0.19, z, w, h * 0.81, d, wall)
	for s in SIDES:
		b.box(x + s * (w * 0.5 - 0.2), y, z, 0.4, h * 0.84, d + 0.14, Pal.TIMBER)
	for side in SIDES:
		var p := z + d * 0.5 * side
		b.box(x, y, p, 1.48, 2.41, 0.18, Pal.TIMBER)
		b.box(x, y, p + side * 0.11, 1.17, 2.18, 0.2, roof)
		b.box(x + 0.32, y + 1.06, p + side * 0.25, 0.14, 0.14, 0.13, Pal.LEMON)
		for s in SIDES:
			var dx := x + s * w * 0.31
			var levels := 2 if h > 7.5 else 1
			for i in levels:
				b.box(dx, y + 1.2 + float(i) * 2.72, p, 1.29, 1.62, 0.19, Pal.NAVY)
				b.box(dx, y + 1.31 + float(i) * 2.72, p + 0.10 * side, 1.06, 1.4, 0.18, Pal.LEMON, Bld.Layer.GLOW)
				b.box(dx, y + 1.31 + float(i) * 2.72, p + 0.18 * side, 0.13, 1.4, 0.07, Pal.TIMBER)
				b.box(dx, y + 1.07 + float(i) * 2.72, p, 1.51, 0.16, 0.64, Pal.TIMBER)
		b.box(x, y + 2.64, p, 3.33, 0.21, 1.65, Pal.TIMBER)
		for i in 7:
			b.box(x + float(i - 3) * 0.48, y + 2.36, p + 0.56 * side, 0.48, 0.41, 0.77, Pal.WHITE if i % 2 != 0 else roof)
	for i in 6:
		var step := w * 0.095
		b.box(x, eaves + float(i) * step, z, w * (1.17 - 0.18 * float(i)), step, d + 0.82, roof)
		if i < 4:
			b.box(x, eaves + float(i) * step, z, w * (1.03 - 0.18 * float(i)), step, d + 0.89, wall)
	b.box(x, eaves + 6.0 * w * 0.095, z, w * 0.34, 0.31, d + 0.95, Pal.TIMBER)
	b.box(x - w * 0.23, eaves + 0.81, z - 1.2, 0.95, 2.9, 0.95, 0xb8553c)
	b.box(x - w * 0.23, eaves + 3.68, z - 1.2, 1.24, 0.44, 1.24, int(Pal.STONE[0]))

## One step of a climbing mountain. The track stacks smaller, taller steps on it,
## so only the ledge around the edge and the outer faces are ever seen.
func _mound(b: Bld, x: float, y: float, z: float, w: float, h: float, pal: Dictionary, drop: float) -> void:
	const RISE := 1.45
	var tier := roundi(h / RISE)
	var peak := w < 6.6
	var land: Array = pal.land_arcade
	var stones := [0xc9cfe4, 0xb3bbd6, 0xdde2f2, 0xbfc6de]
	var top: int = Pal.WHITE if peak else int(land[0])
	var foot := y + h - RISE - (0.6 + drop if tier == 1 else 0.05)
	b.box(x, foot, z, w - 0.10, y + h - 0.34 - foot, w - 0.10, stones[tier % 4])
	b.box(x, y + h - 0.36, z, w + 0.10, 0.36, w + 0.10, top)
	# Uneven blocks and a hanging fringe break up each cliff face.
	for side in 4:
		var turn := float(side) * PI * 0.5
		var out := Vector3.BACK.rotated(Vector3.UP, turn)
		var along := Vector3.RIGHT.rotated(Vector3.UP, turn)
		var count := maxi(3, int(w / 1.7))
		for i in count:
			var off := ((float(i) + 0.5) / float(count) - 0.5) * (w - 0.5)
			var at := Vector3(x, 0.0, z) + along * off + out * (w * 0.5 - 0.05)
			var tall := b.randf_range(0.35, 0.95)
			var low := y + h - RISE + b.randf_range(0.0, 0.25)
			b.box(at.x, low, at.z, 1.15 if absf(out.x) < 0.5 else 0.28, tall, 1.15 if absf(out.x) > 0.5 else 0.28, b.pick(stones))
			if i % 2 == side % 2:
				b.box(at.x, y + h - 0.36 - tall * 0.5, at.z, 0.8 if absf(out.x) < 0.5 else 0.30, tall * 0.5 + 0.02, 0.8 if absf(out.x) > 0.5 else 0.30, top)
	if peak:
		return
	for i in 5:
		var side := i % 4
		var out := Vector3.BACK.rotated(Vector3.UP, float(side) * PI * 0.5)
		var along := Vector3.RIGHT.rotated(Vector3.UP, float(side) * PI * 0.5)
		var at := Vector3(x, 0.0, z) + out * (w * 0.5 - 0.55) + along * b.randf_range(-0.42, 0.42) * w
		b.box(at.x, y + h - 0.02, at.z, 0.12, 0.42, 0.12, 0x3f9a3c)
		b.box(at.x, y + h + 0.36, at.z, 0.34, 0.28, 0.34, b.pick([0xffde55, 0xff8ac0, Pal.WHITE, 0xff6b4a]))

func _wall(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float, drop: float = 0.0) -> void:
	var slope: float = b.slope_at(z)
	if b.kind == "maze":
		b.box(x, y - 1.9 - drop, z, w, h + 1.9 + drop, d, 0x107564, Bld.Layer.SOLID, 0.0, slope)
		b.box(x, y + 0.31, z, w + 0.02, h - 0.67, d + 0.02, 0x179456, Bld.Layer.SOLID, 0.0, slope)
		b.box(x, y + h - 0.47, z, w + 0.12, 0.48, d + 0.12, 0x87d838, Bld.Layer.SOLID, 0.0, slope)
		for s in SIDES:
			var px := x + s * (w - 1.0) * 0.5
			var pz := z + s * (d - 1.0) * 0.5
			b.box(px, y + h - 0.65 + slope * (pz - z), pz, 1.1, 0.81, 1.1, int(Pal.STONE[3]))
			b.box(px, y + h + 0.12 + slope * (pz - z), pz, 0.44, 0.51, 0.44, 0xffde55, Bld.Layer.GLOW)
		return
	var palette := [0x292a5c, 0x444374, 0x50477c, 0x514c8b, 0x514985, 0x393d72, 0x6a63ac, 0x494386]
	if b.kind == "canyon":
		palette = [0x9f4335, 0xb94831, 0xc45c38, 0xe37535, 0xdb6339, 0xac412f, 0xe87b3a, 0xffa753]
	elif b.kind == "crystal":
		palette = [0x1b6383, 0x197788, 0x2d8195, 0x3e92a1, 0x49b6a2, 0x37a9a9, 0x308395, 0x55c5c1]
	b.box(x, y - 3.8, z, w - 0.32, h + 3.8, d - 0.32, palette[0])
	for j in 7:
		var width := w - b.randf_range(-0.09, 0.24)
		var depth := d - b.randf_range(-0.14, 0.21)
		b.box(x, y + float(j) * h / 7.0, z, width, h * 0.149, depth, palette[j + 1])
		if j in [1, 4, 6]:
			b.box(x, y + (float(j) + 0.91) * h / 7.0, z, width + 0.045, 0.13, depth + 0.035,
				0xffb76a if b.kind == "canyon" else palette[0])
	for j in 5:
		var dx := x + b.randf_range(-w * 0.31, w * 0.31)
		var dz := z + b.randf_range(-d * 0.41, d * 0.41)
		if b.kind in ["crystal", "cave"]:
			Props.gem(b, dx, y + h - 0.46, dz, b.randf_range(1.4, 6.0))
		elif j == 0 and b.randf() < 0.72:
			Props.cactus(b, dx, y + h, dz, b.randf_range(0.65, 1.42))
		else:
			b.box(dx, y + h - 0.2, dz, 2.33, b.randf_range(0.3, 2.77), d * 0.21, b.pick(palette))
	if b.kind in ["cave", "crystal"]:
		for side in SIDES:
			for j in 3:
				var pz := z + float(j - 1) * 3.54
				var scale := b.randf_range(0.6, 1.5)
				b.box(x + 0.48 * side * w, y + 2.7 + (pz - z) * slope, pz, 0.51, scale, scale,
					b.pick([Pal.AQUA, 0x9a81ff, 0x26e9cb]), Bld.Layer.GLOW)

func _canyon_bridge(b: Bld) -> void:
	var z: float = b.origin + 14.0
	var supports := []
	for block in b.track.around(z):
		if str(block.kind) == "wall" and float(block.h) >= 23.0 and absf(float(block.z) - z) < 3.0:
			supports.append(block)
	if supports.size() != 2:
		return
	var y: float = b.height_at(0.0, z)
	b.add_ceiling(-23.0, 23.0, z - 5.0, z + 5.0, y + 16.0)
	var left := minf(float(supports[0].x), float(supports[1].x))
	var right := maxf(float(supports[0].x), float(supports[1].x))
	var step := (right - left) / 16.0
	for i in 17:
		var x := left + step * float(i)
		var t := (float(i) - 8.0) / 8.0
		var under := y + b.randf_range(21.9, 22.7) - 4.5 * t * t
		var cap := y + b.randf_range(25.0, 27.0)
		var d := b.randf_range(5.5, 7.8)
		b.box(x, under, z, step + 0.12, cap - under, d, 0xcb5e33)
		b.box(x, cap - 0.8, z, step + 0.14, 0.87, d + 0.08, 0xff963e)
		b.box(x, under + 0.22, z, step + 0.13, 0.24, d + 0.15, 0x972737)
		if i % 6 == 1:
			Props.cactus(b, x, cap, z, 0.91)

func _cavern(b: Bld) -> void:
	var radius := 56.0
	b.add_ceiling(-INF, INF, b.origin - 61.0, b.origin + 61.0, 19.2, true)
	for i in 14:
		var z := b.origin - 52.0 + 8.0 * float(i)
		var y: float = b.height_at(0.0, z)
		var roof := y + b.randf_range(29.0, 34.0)
		var rock := b.pick([0x262658, 0x3d367a, 0x252044])
		b.box(0.0, roof, z, radius * 2.0, 9.0, 8.5, rock)
		for s in SIDES:
			b.box(s * (radius + 2.0), y - 6.0, z, 6.0, 46.0, 8.54, rock)
			b.box(s * radius * 0.42, roof - 4.1, z, radius * 0.44, 6.9, 8.36, 0x3f3471)
		for j in 10:
			var x := b.randf_range(-radius + 2.0, radius - 2.0)
			var height := b.randf_range(1.0, 6.0)
			b.box(x, roof - height, z, height * 0.77, height + 0.55, height * 0.77, 0x302962)
			b.box(x, roof - height - 0.6, z, height * 0.36, 0.86, height * 0.36,
				b.pick([0x9c93ff, 0x39f7fc, 0xd358f9]), Bld.Layer.GLOW)
	for lane in [-1, 0, 1]:
		var x := float(lane) * 38.0
		for s in SIDES:
			var z := b.origin + s * 37.0
			if b.is_void(x, z):
				continue
			b.add_light(Vector3(x, b.height_at(x, z) + 6.0, z), 0x55ceff if lane == 0 else 0xce6aff, 1.3, 22.0)
