extends "res://world/style_base.gd"

## Unified Minecraft Dungeons-inspired world renderer ("dungeons").
## Used by BOTH Adventure Mode (isometric camera) AND Zombie Run (chase camera).

const Pal = preload("res://world/biome_palette.gd")
const Country = preload("res://world/countryside.gd")
const Props = preload("res://world/props.gd")
const Track = preload("res://track.gd")
const SIDES: Array[float] = [-1.0, 1.0]

func style_id() -> String:
	return "dungeons"

func render_surface(b: Bld, s: Dictionary) -> void:
	var x: float = float(s.x)
	var z: float = float(s.z)
	var w: float = float(s.w)
	var d: float = float(s.d)
	var y := (float(s.y0) + float(s.y1)) * 0.5
	var slope := (float(s.y1) - float(s.y0)) / d
	var pal := Pal.of(b.kind)
	var sk := str(s.kind)
	var is_run := b.mode == "run"
	if sk == "country":
		Country.surface(b, s, pal)
		return
	# Ground slab and stratified island belly beneath walkable terrain.
	b.box(x, y - 1.0, z, w, 1.0, d, int(pal.ground_base), Bld.Layer.GROUND, 0.0, slope)
	for j in 3:
		var under_col: int = int(pal.cliff_mid) if j == 0 else b.pick(pal.cliff_deep)
		b.box(x, y - 5.0 - 4.0 * float(j), z, w * pow(0.78, j + 1), 4.3, d, under_col, Bld.Layer.FAR, 0.0, slope)
	var is_plaza := sk == "plaza"
	var is_wing := sk == "trail"
	var is_run_hw := is_run and absf(x) < 1.0
	Props.winding_dungeon_path(b, x, y, z, w, d, slope, pal, is_plaza, is_wing, is_run_hw)
	# Adventure plazas and dungeons now meet the open country at their edges.
	if not is_run:
		return
	if absf(x) < 1.0:
		var curb_col: int = int(pal.kerb_stone)
		for side in SIDES:
			var edge_x := x + side * (w * 0.5 - 0.55)
			var outer_x := x + side * (w * 0.5 + 3.2)
			var exposed := b.is_void(outer_x, z)
			if not exposed:
				continue
			if b.sky_block_clear(outer_x, z, 4.5):
				b.box(edge_x, y - 0.05, z, 1.15, 0.56, d, curb_col, Bld.Layer.SOLID, 0.0, slope)
			if absf(fposmod(-z, 28.0) - 14.0) < 2.2 and b.sky_block_clear(outer_x, z, 4.5):
				Props.dungeon_lamp(b, x + side * (w * 0.5 - 1.3), y, z, pal, b.kind, 0.78)
		return
	# Wide flanking wings in Zombie Run get natural biome kerbs on outer void sides.
	for side in SIDES:
		var outer_x := x + side * (w * 0.5 + 3.2)
		if b.is_void(outer_x, z):
			b.box(x + side * (w * 0.5 - 0.55), y - 0.04, z, 1.1, 0.52, d, int(pal.kerb_stone), Bld.Layer.SOLID, 0.0, slope)

func render_ground_details(b: Bld, s: Dictionary, count: int) -> void:
	var sk := str(s.kind)
	if sk == "plaza":
		return
	var x: float = float(s.x)
	var z: float = float(s.z)
	var w: float = float(s.w)
	var d: float = float(s.d)
	var y := (float(s.y0) + float(s.y1)) * 0.5
	var slope := (float(s.y1) - float(s.y0)) / d
	var pal := Pal.of(b.kind)
	var clear_lane := 12.6 if (b.mode == "run" and absf(x) < 1.0) else 5.2
	for j in count:
		var dx := b.randf_range(-w * 0.5 + 0.8, w * 0.5 - 0.8)
		var dz := b.randf_range(-d * 0.5 + 0.8, d * 0.5 - 0.8)
		if sk != "country" and absf(dx) <= clear_lane:
			continue
		var py: float = y + slope * dz
		var px: float = x + dx
		Props.ground_clutter(b, px, py, z + dz, pal, b.kind)

func render_solid(b: Bld, block: Dictionary, drop: float) -> void:
	var x: float = float(block.x)
	var z: float = float(block.z)
	var y: float = float(block.y)
	var w: float = float(block.w)
	var d: float = float(block.d)
	var h: float = float(block.h)
	var bk := str(block.kind)
	var pal := Pal.of(b.kind)
	if bk != "tree":
		b.shade(x, y, z, w + 1.5, d + 1.5, b.slope_at(z))
	match bk:
		"tree":
			Props.tree(b, x, y, z, w, h, pal, b.kind, false)
		"tower":
			Props.watchtower(b, x, y, z, w, h, pal, b.kind, drop, false)
		"windmill":
			b.box(x, y - drop, z, w, 1.12 + drop, d, pal.cliff_mid)
			b.box(x, y + 1.12, z, w, 0.45, d, pal.cliff_top)
			Props.windmill(b, x, y + 1.57, z, 0.82, Bld.Layer.SOLID)
		"house":
			Props.cottage(b, x, y, z, w, h, d, pal, b.kind, drop)
			if b.mode == "adventure" and absf(x) > 36.0:
				Country.garden(b, x, z, w, d, pal)
		"wall":
			_cliff_wall(b, x, y, z, w, h, d, pal, drop)
		"pillar":
			Props.pillar(b, x, y, z, w, h, d, pal, b.kind, drop)
		"ruin":
			Props.ruin(b, x, y, z, w, h, d, pal, b.kind, drop)
		"rubble":
			Props.rubble(b, x, y, z, w, h, d, pal, b.kind, drop)
		"cracked_wall":
			Props.cracked_wall(b, x, y, z, w, h, d, pal, b.kind, drop)
		"crate":
			Props.crate_cluster(b, x, y, z, w, h, d, pal, b.kind, drop)
		"hedge":
			Props.hedge(b, x, y, z, w, h, d, pal, b.kind, drop)
		_:
			Props.hurdle_barricade(b, x, y, z, w, h, d, pal, b.kind, drop)

func render_sky_block(b: Bld, sb: Dictionary) -> void:
	var x: float = float(sb.x)
	var y: float = float(sb.y)
	var z: float = float(sb.z)
	var w: float = float(sb.w)
	var d: float = float(sb.d)
	var pal := Pal.of(b.kind)
	b.box(x, y - 0.85, z, w, 0.85, d, int(pal.cliff_top), Bld.Layer.GROUND)
	for s in SIDES:
		b.box(x, y - 0.06, z + s * (d * 0.5 - 0.14), w + 0.10, 0.14, 0.28, int(pal.trim_metal), Bld.Layer.GLOW)
		b.box(x + s * (w * 0.5 - 0.14), y - 0.06, z, 0.28, 0.14, d + 0.10, int(pal.trim_metal), Bld.Layer.GLOW)
	for j in 3:
		var sf := 1.0 - float(j + 1) * 0.22
		b.box(x, y - 1.75 - float(j) * 0.92, z, w * sf, 0.96, d * sf,
			int(pal.cliff_mid) if j == 0 else b.pick(pal.cliff_deep))
	b.box(x, y - 4.15, z, w * 0.26, 0.65, d * 0.26, int(pal.accent_glow), Bld.Layer.GLOW)

func queue_features(b: Bld, chunk: Dictionary, work: Array[Callable]) -> void:
	var pal := Pal.of(b.kind)
	var zi := b.zone_index
	var is_run := b.mode == "run"
	var is_camp := not is_run and zi in Track.CAMP_ZONES
	if is_run:
		work.append(_run_gate.bind(b, pal))
	else:
		Country.queue_features(b, pal, work)
		work.append(_wayfinding.bind(b, zi))
		if is_camp:
			work.append(_village_hub.bind(b, zi / 3, pal))
			work.append(_village_shops.bind(b, pal))
			work.append(_village_gate.bind(b, chunk.npcs, pal))
		else:
			work.append(Props.fork_signpost.bind(b, zi, pal))
			var z := b.origin - 100.0
			work.append(Props.stage_gate.bind(b, z, b.height_at(0.0, z), 14.2, pal, b.kind, false))
			work.append(_dungeon_dressing.bind(b, zi, pal))
			if zi == 8:
				work.append(_adventure_finish.bind(b, z, pal))
	_queue_cliffs(b, pal, is_camp, is_run, work)
	work.append(_landmarks.bind(b, pal, is_run))
	for side in SIDES:
		work.append(_backdrop.bind(b, pal, side, is_run, is_camp))

func _run_gate(b: Bld, pal: Dictionary) -> void:
	var z := b.origin - 100.0
	Props.stage_gate(b, z, b.height_at(0.0, z), 14.5, pal, b.kind, true)
	if b.origin == -3500.0:
		_run_finish(b, z, pal)

func _landmarks(b: Bld, pal: Dictionary, is_run: bool) -> void:
	var y := b.height_at(0.0, b.origin)
	if b.kind == "cave":
		if bool(b.mode_spec.get("open_ceilings", false)):
			for s in SIDES:
				for off: float in [-48.0, -16.0, 16.0, 48.0]:
					var pz: float = b.origin + off
					Props.gem(b, s * (Track.ROAM_HALF_WIDTH + 4.0), b.height_at(0.0, pz), pz, b.randf_range(6.5, 13.0))
			b.add_light(Vector3(-17.5, y + 6.0, b.origin), 0x55ceff, 1.5, 26.0)
			b.add_light(Vector3(17.5, y + 6.0, b.origin), 0xce6aff, 1.5, 26.0)
		else:
			_cavern_roof(b)
	elif b.kind == "nether":
		b.add_light(Vector3(-14.0, y + 7.5, b.origin - 30.0), 0xff8f38, 1.9, 28.0)
		b.add_light(Vector3(14.0, y + 7.5, b.origin + 30.0), 0x35e6d6, 1.7, 28.0)
	elif b.kind == "end":
		b.add_light(Vector3(-15.0, y + 8.0, b.origin - 25.0), 0xe866ff, 1.6, 28.0)
		b.add_light(Vector3(15.0, y + 8.0, b.origin + 25.0), 0xd8b8ff, 1.4, 28.0)
	if is_run and b.origin == -100.0:
		for s in SIDES:
			var bx := 35.0 * s
			var by: float = b.height_at(0.0, -24.0)
			Props.distant_backdrop_island(b, bx, by, -24.0, 14.0, 17.0, pal, b.kind)
			Props.watchtower(b, bx, by, -24.0, 6.4, 15.2, pal, b.kind, 0.0, true)
			Props.balloon(b, 36.0 * s, 15.0, -58.0, 1.4, Pal.RED if s > 0.0 else Pal.BLUE)

func _backdrop(b: Bld, pal: Dictionary, s: float, is_run: bool, is_camp: bool) -> void:
	var y := b.height_at(0.0, b.origin)
	# Distant layered floating backdrop islands / islets / mesas framing the horizon.
	var edge := 42.0 if is_run else Track.ROAM_HALF_WIDTH
	var count := 6 if b.kind == "end" else 5
	for j in count:
		var z := b.origin + float(j - 2) * 32.0 + b.randf_range(-7.0, 7.0)
		var px := (edge + b.randf_range(24.0, 52.0)) * s
		var py := y + b.randf_range(-12.0, 12.0)
		Props.distant_backdrop_island(b, px, py, z, b.randf_range(12.0, 22.0), b.randf_range(11.0, 20.0), pal, b.kind)
	if b.kind in ["village", "forest", "castle"] and not is_camp:
		Props.balloon(b, s * (edge - 6.0), b.randf_range(22.0, 32.0), b.origin + b.randf_range(-48.0, 24.0), 1.7,
			Pal.RED if s < 0.0 else Pal.BLUE)

func _queue_cliffs(b: Bld, pal: Dictionary, is_camp: bool, is_run: bool, work: Array[Callable]) -> void:
	var z_start := b.origin + 98.0
	var z_end := b.origin - 98.0
	var step := 32.0
	var n := int((z_start - z_end) / step)
	if is_camp:
		# Full multi-tiered stepped camp cliffs matching Concept Plate 1.
		for i in n:
			var za := z_start - float(i) * step
			var zb := za - step
			var zm := (za + zb) * 0.5
			var y := b.height_at(0.0, zm)
			# West cliff carries the twin cascading waterfall feeding the brook!
			work.append(Props.stepped_cliff_terrace.bind(b, -Track.ROAM_HALF_WIDTH, -1.0, za, zb, y, pal, b.kind, i in [1, 3], true))
			work.append(Props.stepped_cliff_terrace.bind(b, Track.ROAM_HALF_WIDTH, 1.0, za, zb, y, pal, b.kind, i == 2 and b.kind == "nether", true))
		return
	for side in SIDES:
		for i in n:
			var za := z_start - float(i) * step
			var zb := za - step
			var zm := (za + zb) * 0.5
			var y := b.height_at(0.0, zm)
			var x_edge := Track.ROAM_HALF_WIDTH
			if is_run:
				x_edge = 14.0
				if not b.is_void(side * 20.0, zm):
					x_edge = 42.0
				elif not b.is_void(side * 22.0, zm):
					x_edge = 27.5
			if is_run and not b.sky_block_clear(side * (x_edge + 4.0), zm, 9.0):
				continue
			# Leave End slightly more open & floating over the starry cosmic nebula!
			if b.kind == "end" and i % 2 == 1 and side > 0.0:
				continue
			var cascade := (i == 2) or (b.kind == "nether" and i in [1, 4])
			work.append(Props.stepped_cliff_terrace.bind(b, side * x_edge, side, za, zb, y, pal, b.kind, cascade, true))

func _village_hub(b: Bld, camp_idx: int, pal: Dictionary) -> void:
	var stone_col: int = int(pal.ruin_stones[1])
	var start_z := b.origin + 100.0
	# --- 1. Spawn courtyard framing (z around start_z - 30 = _origin + 70) ---
	Props.campfire_nook(b, -10.5, 0.0, start_z - 46.0, pal, true, true)
	Props.hay_bales(b, 11.5, 0.0, start_z - 31.0)
	Props.wooden_cart(b, 13.8, 0.0, start_z - 48.0, -1.0)
	Props.barrel(b, -13.8, 0.0, start_z - 32.0, 1.0)
	Props.barrel(b, -12.6, 0.0, start_z - 33.0, 0.92)
	Props.pumpkin(b, 14.0, 0.0, start_z - 28.0, 1.0)
	Props.pumpkin(b, 15.1, 0.0, start_z - 28.6, 0.85)
	if camp_idx == 0:
		# Link the footbridges with a shallow brook along the western path.
		b.box(-20.4, -0.05, b.origin + 38.0, 5.2, 0.15, 58.0, pal.water_col, Bld.Layer.GROUND)
		for bz in [start_z - 38.0, b.origin + 16.0]:
			Props.arched_side_bridge(b, -20.4, 0.10, bz, 6.4, 5.4, pal, b.kind)
		for i in 12:
			var pz := start_z - 44.0 - i * 3.0
			var px := -20.4 + b.randf_range(-1.6, 1.6)
			b.box(px, 0.10, pz, 0.9, 0.02, 0.18, pal.water_foam, Bld.Layer.GLOW)
			if i % 3 == 0:
				b.box(px, 0.10, pz + 1.0, 1.45, 0.06, 1.15, 0x328c58)
				b.box(px, 0.16, pz + 1.0, 0.47, 0.24, 0.45, 0xff8ad1)
	# --- 2. Fountain and cobblestone plaza ---
	for j in range(3):
		var sz := 15.6 - float(j) * 2.8
		b.box(0.0, 0.042 + float(j) * 0.018, b.origin + 3.5, sz, 0.035, sz,
			[int(pal.kerb_stone), int(pal.path_stones[1]), int(pal.trim_metal)][j], Bld.Layer.PAVE)
	# Cross-paths from the plaza to Blacksmith (west) & Oil Trader (east).
	b.box(-8.5, 0.044, b.origin - 6.0, 12.0, 0.03, 5.2, int(pal.path_stones[0]), Bld.Layer.PAVE)
	b.box(8.5, 0.044, b.origin - 6.0, 12.0, 0.03, 5.2, int(pal.path_stones[0]), Bld.Layer.PAVE)
	# Keep the middle of the square open to runners heading through camp.
	var fx := -8.5
	var fz := b.origin + 3.5
	b.box(fx, 0.0, fz, 5.8, 0.48, 5.8, stone_col)
	b.box(fx, 0.48, fz, 4.9, 0.24, 4.9, pal.water_col, Bld.Layer.GLOW)
	for side in SIDES:
		b.box(fx + side * 2.6, 0.48, fz, 0.72, 0.60, 5.8, stone_col)
		b.box(fx, 0.48, fz + side * 2.6, 4.4, 0.60, 0.72, stone_col)
	b.box(fx, 0.70, fz, 1.42, 2.45, 1.42, int(pal.path_stones[1]))
	b.box(fx, 3.10, fz, 2.25, 0.38, 2.25, stone_col)
	b.box(fx, 3.48, fz, 0.90, 0.90, 0.90, pal.accent_glow, Bld.Layer.GLOW, PI * 0.25)
	# Cozy fountain-square campfire & log benches.
	Props.campfire_nook(b, -6.8, 0.0, b.origin + 20.0, pal, true, true)
	Props.campfire_nook(b, 7.6, 0.0, b.origin - 30.0, pal, true, false)
	# Warm hanging lanterns flanking the village square.
	for side in SIDES:
		for lz in [-76.0, -44.0, -14.0, 8.0, 72.0]:
			Props.dungeon_lamp(b, side * 22.0, 0.0, b.origin + lz, pal, b.kind, 0.95)

func _village_shops(b: Bld, pal: Dictionary) -> void:
	var stone_col: int = int(pal.ruin_stones[1])
	var accent: int = int(pal.flame_col)
	# --- 3. Blacksmith Smithy vignette (-17.2, _origin - 12, facing +X) ---
	var sx := -17.2
	var sz := b.origin - 12.0
	b.box(sx, 0.0, sz, 6.6, 0.24, 9.6, stone_col, Bld.Layer.GROUND)
	for px in [sx - 2.8, sx + 2.8]:
		for pz in [sz - 4.3, sz + 4.3]:
			b.box(px, 0.22, pz, 0.50, 4.6, 0.50, pal.wood_dark)
	for step in range(4):
		var rw := 8.0 - float(step) * 1.2
		b.box(sx, 4.7 + float(step) * 0.58, sz, rw, 0.60, 10.4, int(pal.roof_cols[0]))
	# Stone forge hearth, glowing embers & smoking chimney.
	b.box(sx - 1.3, 0.22, sz + 1.0, 3.2, 2.9, 4.4, int(pal.ruin_stones[0]))
	b.box(sx - 1.5, 3.12, sz + 1.0, 1.9, 4.3, 1.9, int(pal.ruin_stones[1]))
	b.box(sx - 1.5, 7.8, sz + 1.0, 0.85, 0.72, 0.85, 0xe8edf5, Bld.Layer.GLOW)
	b.box(sx + 0.35, 0.78, sz + 1.0, 0.48, 1.38, 2.3, pal.flame_col, Bld.Layer.GLOW)
	b.box(sx + 0.52, 0.98, sz + 1.0, 0.28, 0.78, 1.45, pal.flame_core, Bld.Layer.GLOW)
	Props.iron_anvil(b, -14.4, 0.0, sz - 2.8)
	Props.weapon_rack(b, -13.6, 0.0, sz + 4.4, 1.0)
	Props.firewood_stack(b, -19.2, 0.0, sz + 6.2)
	Props.barrel(b, -14.2, 0.0, sz - 5.2, 1.0)
	Props.barrel(b, -15.4, 0.0, sz - 5.8, 0.94)
	Props.dry_stone_wall(b, -15.0, 0.0, sz + 7.6, 6.2, 0.9, pal, b.kind)
	b.add_light(Vector3(sx + 2.8, 2.8, sz + 1.0), accent, 2.1, 18.0)
	# --- 4. Oil Trader Alchemy Wagon (+17.2, _origin - 12, facing -X) ---
	var tx := 17.2
	var tz := b.origin - 12.0
	b.box(tx, 0.68, tz, 5.0, 0.46, 9.2, pal.wood_mid)
	for wx in [tx - 2.3, tx + 2.3]:
		for wz in [tz - 3.3, tz + 3.3]:
			b.box(wx, 0.0, wz, 0.58, 1.24, 1.24, pal.wood_dark)
			b.box(wx, 0.46, wz, 0.66, 0.32, 0.32, Pal.HONEY)
	for px in [tx - 2.2, tx + 2.2]:
		for pz in [tz - 4.1, tz + 4.1]:
			b.box(px, 1.12, pz, 0.36, 3.3, 0.36, pal.wood_dark)
	for ai in range(7):
		var az := tz - 4.0 + float(ai) * 1.33
		b.box(tx, 4.35, az, 6.1, 0.42, 1.30, 0x7b2cd1 if ai % 2 == 0 else Pal.HONEY)
	# Glowing iridescent flasks & bubbling cauldron.
	var flask_cols := [0x42ffd6, 0xd84cff, 0xffd24c]
	for bi in range(3):
		var bz := tz - 2.7 + float(bi) * 2.6
		b.box(tx - 1.1, 1.14, bz, 1.38, 1.72, 1.38, 0x221738)
		b.box(tx - 1.1, 1.78, bz, 1.48, 0.28, 1.48, int(flask_cols[bi]), Bld.Layer.GLOW)
		b.box(tx - 1.1, 2.86, bz, 0.58, 0.42, 0.58, int(flask_cols[(bi + 1) % 3]), Bld.Layer.GLOW)
	b.box(tx - 3.4, 0.0, tz + 4.4, 1.55, 1.15, 1.55, 0x262d3d)
	b.box(tx - 3.4, 1.10, tz + 4.4, 1.25, 0.24, 1.25, 0x42ffd6, Bld.Layer.GLOW)
	Props.barrel(b, tx - 3.8, 0.0, tz - 5.2, 1.0)
	Props.dry_stone_wall(b, 15.2, 0.0, tz + 7.6, 5.8, 0.9, pal, b.kind)
	b.add_light(Vector3(tx - 2.8, 2.8, tz), 0xd866ff, 1.9, 18.0)

func _village_gate(b: Bld, camp_npcs: Array, pal: Dictionary) -> void:
	# --- 5. Glowing NPC interaction rings ---
	var ring_cols := {"blacksmith": 0xff9f15, "trader": 0xd84cff, "scout": 0x57faff}
	for npc in camp_npcs:
		var np: Vector3 = npc.pos
		Props.glow_ring(b, np.x, np.y, np.z, 2.7, int(ring_cols.get(str(npc.kind), 0x57faff)), 16)
	# --- 6. Flowerbeds, hay bales & north Watchtower beside the grand Stage Gate ---
	for side in SIDES:
		b.box(side * 19.6, 0.0, b.origin + 22.0, 3.4, 0.45, 8.2, pal.wood_mid)
		b.box(side * 19.6, 0.45, b.origin + 22.0, 2.8, 0.16, 7.6, int(pal.ground_base))
		for fi in 5:
			Props.ground_clutter(b, side * 19.6 + b.randf_range(-0.8, 0.8), 0.61, b.origin + 18.8 + float(fi) * 1.6, pal, b.kind)
	var gz := b.origin - 96.0
	Props.watchtower(b, -18.5, 0.0, gz + 6.0, 5.4, 11.8, pal, b.kind, 0.0, true)
	Props.stage_gate(b, gz, 0.0, 14.2, pal, b.kind, false)
	# Framing blossom & oak trees inside corners of the village camp.
	for sx_f in [-20.0, 20.0]:
		Props.tree(b, sx_f, 0.0, b.origin - 68.0, 1.5, 8.8, pal, b.kind, false, "blossom" if b.kind == "village" else "")
		Props.tree(b, sx_f, 0.0, b.origin + 68.0, 1.5, 7.6, pal, b.kind, false, "blossom" if (b.kind == "village" and sx_f < 0.0) else "")

# Inlaid chevrons can be read from either isometric zoom. Teal continues
# towards the next gate, gold turns off the road towards a chest.
func _wayfinding(b: Bld, zi: int) -> void:
	var start := b.origin + 100.0
	for distance: float in [32.0, 76.0, 120.0, 170.0]:
		var z := start - distance
		Props.road_arrow(b, float(b.track.adventure_road_x(z)), z, Vector2.UP)
	if zi in Track.CAMP_ZONES:
		return
	var side: float = b.track.adventure_trail_side(zi)
	for x: float in [6.0, 11.6, 22.0]:
		Props.road_arrow(b, side * x, start - Track.WING_ENTRY, Vector2.RIGHT * side, true)
		Props.road_arrow(b, side * x, start - Track.WING_EXIT, Vector2.LEFT * side)
	for x: float in [13.5, 17.8]:
		Props.road_arrow(b, -side * x, start - 100.0, Vector2.LEFT * side, true)

func _dungeon_dressing(b: Bld, zi: int, pal: Dictionary) -> void:
	var side: float = float(b.track.adventure_trail_side(zi))
	# Cozy campfire rest nook tucked off the center trail inside each dungeon zone.
	var cf_z := b.origin - 18.0
	var cf_x := -side * 11.8
	var cf_y := b.height_at(cf_x, cf_z)
	if cf_y > float(b.track.VOID):
		Props.campfire_nook(b, cf_x, cf_y, cf_z, pal, true, true)
		Props.barrel(b, cf_x - side * 2.4, cf_y, cf_z - 1.8, 0.96)
	# Arched side-stream / lava bridge visual connecting the main nave & Treasure Wing entrance.
	for distance: float in [Track.WING_ENTRY, Track.WING_EXIT]:
		var entry_z := b.origin + 100.0 - distance
		var by := b.height_at(side * 17.5, entry_z)
		if by > float(b.track.VOID):
			Props.arched_side_bridge(b, side * 17.5, by + 0.02, entry_z, 5.2, 8.8, pal, b.kind)
	if b.kind == "nether":
		# Bright glowing molten lava grates & Crimson/Warped giant fungi framing the road
		# right inside the isometric camera view (matching Concept Plate 3).
		for s in SIDES:
			for lz_off: float in [-58.0, -28.0, 2.0, 32.0, 62.0]:
				var lz: float = b.origin + lz_off
				var ly: float = b.height_at(0.0, lz)
				b.box(s * 12.6, ly + 0.03, lz, 3.0, 0.06, 16.0, 0x3b2f37, Bld.Layer.GROUND)
				b.box(s * 12.6, ly + 0.06, lz, 2.0, 0.05, 14.2, pal.water_col, Bld.Layer.GLOW)
				b.box(s * 12.6, ly + 0.08, lz, 1.0, 0.04, 6.0, pal.water_foam, Bld.Layer.GLOW)
				Props.tree(b, s * 15.8, ly, lz + 9.0, 1.35, 7.6, pal, b.kind, false, "crimson" if s < 0.0 else "warped")
	elif b.kind == "end":
		# End-Rod colonnade posts, Purpur balustrades & Chorus trees inside isometric view!
		for rz: float in [-56.0, -28.0, 0.0, 28.0, 56.0]:
			var py: float = b.height_at(0.0, b.origin + rz)
			for s in SIDES:
				if rz != 0.0 or s == side:
					Props.dungeon_lamp(b, s * 11.4, py, b.origin + rz, pal, b.kind, 1.05)
				b.box(s * 13.6, py, b.origin + rz + 14.0, 1.1, 1.25, 11.0, 0x9461a6)
				b.box(s * 13.6, py + 1.25, b.origin + rz + 14.0, 1.3, 0.25, 11.2, 0xc494d4)
				if rz in [-28.0, 28.0]:
					Props.tree(b, s * 15.6, py, b.origin + rz + 6.0, 1.05, 7.0, pal, b.kind, false, "chorus")
					b.box(s * 15.6, py, b.origin + rz - 10.0, 2.6, 5.2, 2.6, 0x221436)
					Props.end_crystal(b, s * 15.6, py + 5.2, b.origin + rz - 10.0, 1.6)

func _cliff_wall(b: Bld, x: float, y: float, z: float, w: float, h: float, d: float,
		pal: Dictionary, drop: float = 0.0) -> void:
	var slope: float = b.slope_at(z)
	if b.kind == "maze":
		b.box(x, y - 1.9 - drop, z, w, h + 1.9 + drop, d, 0x107564, Bld.Layer.SOLID, 0.0, slope)
		b.box(x, y + 0.31, z, w + 0.02, h - 0.67, d + 0.02, 0x179456, Bld.Layer.SOLID, 0.0, slope)
		b.box(x, y + h - 0.47, z, w + 0.12, 0.48, d + 0.12, 0x87d838, Bld.Layer.SOLID, 0.0, slope)
		return
	var col_a: int = int(pal.ruin_stones[0])
	var col_b: int = int(pal.ruin_stones[1])
	b.box(x, y - 1.4 - drop, z, w, h + 1.4 + drop, d, col_a)
	for j in 4:
		b.box(x, y + float(j) * h * 0.25, z, w + 0.06, h * 0.23, d + 0.06, col_a if j % 2 == 0 else col_b)
	if b.kind == "nether":
		b.box(x, y + h - 0.36, z, w + 0.16, 0.32, d + 0.16, pal.trim_metal)
		b.box(x, y + h, z, w * 0.85, 0.65, d * 0.85, 0x261d24)
	elif b.kind == "end":
		b.box(x, y + h - 0.32, z, w + 0.18, 0.34, d + 0.18, int(pal.path_stones[2]))
		if b.randf() > 0.65:
			b.box(x, y + h, z, 0.32, 1.35, 0.32, 0xfff4ff, Bld.Layer.GLOW)
	else:
		b.box(x, y + h - 0.26, z, w + 0.14, 0.28, d + 0.14, pal.ruin_moss)
		if int(pal.vine_col) != 0 and d >= 4.0:
			b.box(x + 0.52 * w, y + h * 0.35, z, 0.16, h * 0.60, d * 0.45, int(pal.vine_col))

func _cavern_roof(b: Bld) -> void:
	var radius := 44.0
	b.add_ceiling(-INF, INF, b.origin - 61.0, b.origin + 61.0, 19.2, true)
	for i in 14:
		var z := b.origin - 52.0 + 8.0 * float(i)
		var y: float = b.height_at(0.0, z)
		var roof := y + b.randf_range(29.0, 34.0)
		var rock := b.pick([0x262658, 0x3d367a, 0x252044])
		b.box(0.0, roof, z, radius * 2.0, 9.0, 8.5, rock)
		for s in SIDES:
			b.box(s * (radius + 2.0), y - 6.0, z, 6.0, 46.0, 8.54, rock)
		for j in 8:
			var x := b.randf_range(-radius + 2.0, radius - 2.0)
			var height := b.randf_range(1.0, 5.5)
			b.box(x, roof - height, z, height * 0.77, height + 0.55, height * 0.77, 0x302962)
			b.box(x, roof - height - 0.6, z, height * 0.36, 0.86, height * 0.36,
				b.pick([0x9c93ff, 0x39f7fc, 0xd358f9]), Bld.Layer.GLOW)
	b.add_light(Vector3(0.0, b.height_at(0.0, b.origin) + 6.0, b.origin), 0x55ceff, 1.5, 28.0)

func _run_finish(b: Bld, z: float, pal: Dictionary) -> void:
	Props.trophy(b, z - 22.0)
	for side in SIDES:
		var team := Pal.BLUE if side < 0.0 else Pal.RED
		b.box(side * 22.0, -8.0, z + 10.0, 13.0, 9.0, 36.0, Pal.NAVY, Bld.Layer.FAR)
		b.box(side * 22.0, 0.0, z + 10.0, 13.2, 0.87, 36.1, team, Bld.Layer.FAR)
		for i in 4:
			Props.pennant(b, 26.0 * side, 7.0, z - 5.0 + float(i * 10), 1.38, team)
		Props.balloon(b, side * 18.0, 12.5, z - 38.0, 1.26, Pal.RED if side > 0.0 else Pal.BLUE)
		Props.distant_backdrop_island(b, side * 24.0, -0.6, z - 25.0, 17.0, 23.0, pal, b.kind)
		Props.watchtower(b, side * 24.0, -0.6, z - 25.0, 7.1, 18.0, pal, b.kind, 0.0, false)

func _adventure_finish(b: Bld, z: float, pal: Dictionary) -> void:
	Props.trophy(b, z - 24.0)
	for side in SIDES:
		b.box(side * 18.0, 0.0, z - 22.0, 4.4, 12.0, 4.4, 0x1f1430, Bld.Layer.FAR)
		Props.end_crystal(b, side * 18.0, 12.0, z - 22.0, 2.8)
		Props.tree(b, side * 22.0, 0.0, z - 12.0, 1.2, 8.5, pal, b.kind, true, "chorus")
