extends RefCounted

## Metres, with up along y. The renderer and simulation consume the same geometry.
const Mode = preload("mode.gd")
const VOID := -100.0
const BIN_SIZE := 8.0
const EMPTY_BIN := []
const BLOCK_MARGIN := 0.5
const SIDE_LANE := 38.0
const FLAG_SPACING := 170.0
const PAD_RADIUS := 2.4
const BOOK_PROMPT_RADIUS := 7.0
const BARRIER_GATES := [4, 8, 12]
# Distances from a boss gate to the edges of its trigger, in metres.
const WARDEN_FRONT := 10.0
const WARDEN_BACK := 15.0
const DRAGON_FRONT := 12.0
const BOSS_HALF_WIDTH := 12.0
const CHEST_LOOT := ["arrows", "sword", "pickaxe", "forge", "heart", "gold"]
const CAMP_ZONES := [0, 3, 6]
const Country = preload("adventure_country.gd")
const ROAM_HALF_WIDTH := 128.0
const SITE_RADIUS := 4.0
# Bridge distances from the start of each dungeon and the mirrored wing lane.
const WING_ENTRY := 38.0
const WING_EXIT := 162.0
const WING_X := 26.5
## Adventure's Overworld zones each have one wadeable brook. It crosses the road
## and opens into a pool at the edge of the countryside. The same dip and bridge humps shape the floor for
## runners and the carved scenery.
const BROOK_DEPTH := 0.5
const BROOK_HALF := 2.1
const BROOK_POOL_X := 31.0
const BROOK_POOL_RADIUS := 4.4
const BROOK_CULVERT_X := 17.4
const BRIDGE_HUMP := 0.36
const OVERWORLD_THEMES := ["castle", "village", "maze", "canyon", "forest", "cave", "crystal", "snow"]
const THEMES := {
	"castle": ["Sapphire Keep", "Ember Citadel", "Cloud Fortress"],
	"village": ["Lantern Village", "Millstream", "Bell Harbour"],
	"maze": ["The Turning Maze", "Mirror Labyrinth", "Garden Maze"],
	"canyon": ["Copper Canyon", "Redstone Gorge", "Falcon Bluff"],
	"forest": ["Dawnwood", "Emerald Forest", "Mosswood"],
	"cave": ["Echo Cavern", "Moonlit Grotto", "Starfall Caves"],
	"crystal": ["Prism Peaks", "Crystal Hollow", "Quartz Reach"],
	"snow": ["Snowcap Ridge", "Glacier Pass", "Frost Summit"],
	"nether": ["Crimson Wastes", "Basalt Bridge", "Soul Valley", "Blaze Fortress", "Magma Spire"],
	"end": ["Void Crossing", "Chorus Reach", "Obsidian Spires", "Dragon's Roost"]
}

var base_z := 260.0
var flag_z := 236.0
var respawn_z := 266.0
var race_length := 3600.0
var adventure_length := 1800.0
var checkpoint_spacing := 200.0
var mode: String
var variant: int
var zones: Array[Dictionary] = []
var surfaces: Array[Dictionary] = []
var blocks: Array[Dictionary] = []
var pads: Array[Dictionary] = []
var pickups: Array[Dictionary] = []
var items: Array[Dictionary] = []
var bushes: Array[Dictionary] = []
var sky_blocks: Array[Dictionary] = []
## Zombie Run's floating Nether fortresses. They are scenery with piglins on
## patrol, well above or beside anywhere a runner can reach.
var fortresses: Array[Dictionary] = []
var chests: Array[Dictionary] = []
var places: Array[Dictionary] = []
var trails: Array[Dictionary] = []
var npcs: Array[Dictionary] = []
var oil_puddles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _elevations := PackedFloat32Array()
var _bins: Dictionary = {}
var _collision_cells: Dictionary[Vector2i, Array] = {}
var _oil_bins: Dictionary = {}
var _pad_bins: Dictionary = {}
var _star_bins: Dictionary = {}
var _item_bins: Dictionary = {}
var _bush_bins: Dictionary = {}
var _sky_bins: Dictionary = {}
var _chest_bins: Dictionary = {}
var _npc_bins: Dictionary = {}

func _init(game_mode: String = "flag", layout: int = 0) -> void:
	mode = game_mode
	variant = layout
	_rng.seed = layout
	_zones()
	match mode:
		"flag":
			_build_islands()
		"run":
			_build_race()
		"adventure":
			_build_adventure()
		_:
			push_error("Unknown Skybolt mode: " + mode)

func _start_z() -> float:
	match mode:
		"flag":
			return base_z
		"run", "adventure":
			return 0.0
		_:
			push_error("Unknown Skybolt mode: " + mode)
			return base_z

func _zones() -> void:
	var bag: Array = []
	var visits := {}
	var count: int = Mode.of(mode).districts
	var start_z := _start_z()
	if mode == "adventure":
		var ow_bag := OVERWORLD_THEMES.duplicate()
		ow_bag.erase("village")
		zones.append({"name": "Oakhearth Village", "kind": "village", "z": start_z - 100.0, "camp": 0})
		for i in [1, 2]:
			var pick := _rng.randi_range(0, ow_bag.size() - 1)
			var ow_kind: String = ow_bag.pop_at(pick)
			zones.append({"name": THEMES[ow_kind][0], "kind": ow_kind, "z": start_z - 100.0 - i * checkpoint_spacing})
		zones.append({"name": "Emberwatch Camp", "kind": "nether", "z": start_z - 100.0 - 3 * checkpoint_spacing, "camp": 1})
		zones.append({"name": "Crimson Wastes", "kind": "nether", "z": start_z - 100.0 - 4 * checkpoint_spacing})
		zones.append({"name": "Blaze Fortress", "kind": "nether", "z": start_z - 100.0 - 5 * checkpoint_spacing})
		zones.append({"name": "Starlight Sanctuary", "kind": "end", "z": start_z - 100.0 - 6 * checkpoint_spacing, "camp": 2})
		zones.append({"name": "Obsidian Spires", "kind": "end", "z": start_z - 100.0 - 7 * checkpoint_spacing})
		zones.append({"name": "Dragon's Roost", "kind": "end", "z": start_z - 100.0 - 8 * checkpoint_spacing})
		return
	if mode == "run":
		for i in range(count):
			var z := start_z - 100.0 - i * checkpoint_spacing
			var kind: String
			if i < 9:
				if bag.is_empty():
					bag = OVERWORLD_THEMES.duplicate()
				var choice := _rng.randi_range(0, bag.size() - 1)
				if not zones.is_empty() and zones.back().kind == bag[choice]:
					choice = (choice + 1) % bag.size()
				kind = bag.pop_at(choice)
			elif i < 14:
				kind = "nether"
			else:
				kind = "end"
			var visit := int(visits.get(kind, 0))
			visits[kind] = visit + 1
			zones.append({"name": THEMES[kind][visit], "kind": kind, "z": z})
		return
	for i in range(count):
		var z := float(1 - i) * FLAG_SPACING if mode == "flag" else (start_z - 100.0 - i * checkpoint_spacing)
		var kind: String
		if mode == "flag" and (i == 0 or i == count - 1):
			kind = "castle"
		else:
			if bag.is_empty():
				bag = OVERWORLD_THEMES.duplicate()
				match mode:
					"flag":
						bag.erase("castle")
						# Keep every core destination. Two additional biomes vary by seed.
						bag.erase(["forest", "snow", "crystal"][_rng.randi_range(0,2)])
					"run":
						pass
					_:
						push_error("Unknown Skybolt mode: " + mode)
			var choice := _rng.randi_range(0, bag.size()-1)
			if not zones.is_empty() and zones.back().kind == bag[choice]:
				choice = (choice+1) % bag.size()
			kind = bag.pop_at(choice)
		var visit := int(visits.get(kind, 0))
		visits[kind] = visit + 1
		zones.append({"name": THEMES[kind][visit], "kind": kind, "z": z})

func zone_index(z: float) -> int:
	if mode == "flag":
		return 0 if z > 85.0 else (2 if z < -85.0 else 1)
	var distance := _start_z() - z
	return clampi(floori(distance / checkpoint_spacing), 0, zones.size()-1)

func zone_kind(z: float) -> String:
	return zones[zone_index(z)].kind

## Some layouts reach their villages after dark. The layout number decides, so a
## replayed or shared route always looks the same.
func is_night(zi: int) -> bool:
	if mode == "flag" or zi < 0 or zi >= zones.size() or zones[zi].kind != "village":
		return false
	return bool(zones[zi].get("night", hash("%d village %d" % [variant, zi]) % 2 == 0))

func zone_at(z: float) -> String:
	return zones[zone_index(z)].name

func has_brook(zi: int) -> bool:
	return mode == "adventure" and zi >= 0 and zi < zones.size() and zones[zi].kind not in ["nether", "end"]

## World z of the brook's centre where it passes x. Village brooks run diagonally.
func brook_z(zi: int, x: float) -> float:
	var local := 90.8 + 0.6 * sin(x * 0.32 + float(variant % 7))
	if zi in CAMP_ZONES:
		local = 79.5 + 0.25 * x + 0.7 * sin(x * 0.3 + 1.0)
	return -float(zi) * checkpoint_spacing - local

## Half the brook's width at x. It opens into a round pool at each end.
func brook_half(x: float) -> float:
	var past := absf(x) - BROOK_POOL_X
	var pool := sqrt(maxf(0.0, BROOK_POOL_RADIUS * BROOK_POOL_RADIUS - past * past))
	return maxf(pool, BROOK_HALF if past < 0.0 else 0.0)

## Bridges over a zone's brook as [centre x, half width].
func brook_bridges(zi: int) -> Array:
	var road := adventure_road_x(brook_z(zi, 0.0))
	return [[road, 3.8], [13.0, 1.9]] if zi in CAMP_ZONES else [[road, 5.7]]

func brook_offset(x: float, z: float) -> float:
	if absf(x) >= BROOK_POOL_X + BROOK_POOL_RADIUS:
		return 0.0
	var zi := zone_index(z)
	if not has_brook(zi):
		return 0.0
	# A dungeon's brook runs into a culvert under the Treasure Wing's divider.
	if zi not in CAMP_ZONES and x * adventure_trail_side(zi) > BROOK_CULVERT_X:
		return 0.0
	var half := brook_half(x)
	var away := absf(z - brook_z(zi, x))
	if away >= half + 0.9:
		return 0.0
	for bridge in brook_bridges(zi):
		if absf(x - float(bridge[0])) <= float(bridge[1]):
			var t := away / (half + 0.9)
			return BRIDGE_HUMP * (1.0 - t * t)
	return -BROOK_DEPTH * minf(1.0, half) * (1.0 - smoothstep(half - 0.5, half + 0.5, away))

func height_at(x: float, z: float) -> float:
	var floor_y := base_height_at(x, z)
	if mode == "adventure" and floor_y > VOID and z < 0.0:
		return floor_y + brook_offset(x, z)
	return floor_y

## Floor height before brooks and bridges, used for whole ground slabs.
func base_height_at(x: float, z: float) -> float:
	var ax := absf(x)
	match mode:
		"adventure":
			# The entire valley is walkable. Camps, treasure wings and the
			# countryside meet at the same grade, including across districts.
			if ax > ROAM_HALF_WIDTH or z > 10.0 or z < -adventure_length - 15.0:
				return VOID
			if z >= 0.0 or z <= -adventure_length:
				return 0.0
			var section := floori(-z / 40.0)
			return lerpf(_elevations[section], _elevations[section + 1], -z / 40.0 - section)
		"run":
			if z > 10 or z < -race_length - 15.0 or ax > 42:
				return VOID
			var district := fposmod(-z, 200.0)
			if ax > 14 and (district < 40 or district > 160):
				for sb in _sky_bins.get(floori(z / BIN_SIZE), EMPTY_BIN):
					if absf(x - float(sb.x)) <= float(sb.w) * 0.5 and absf(z - float(sb.z)) <= float(sb.d) * 0.5:
						return float(sb.y)
				return VOID
			if z >= 0 or z <= -race_length:
				return 0.0
			var section := floori(-z / 40.0)
			return lerpf(_elevations[section], _elevations[section+1], -z/40.0 - section)
		"flag":
			if ax > 54.0 or absf(z) > base_z + 16.0:
				return VOID
			if absf(z) >= 110.0:
				return _elevations[0 if z > 0.0 else 2]
			if absf(z) <= 60.0:
				return _elevations[1]
			if ax > 6.0 and absf(ax - SIDE_LANE) > 4.5:
				return VOID
			var end_i := 0 if z > 0.0 else 2
			return lerpf(_elevations[1], _elevations[end_i], (absf(z) - 60.0) / 50.0)
		_:
			push_error("Unknown Skybolt mode: " + mode)
			return VOID

func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height_at(x,z), z)

func safe_point(z: float) -> Vector3:
	# A checkpoint, map warp or fall recovery must never drop the player inside a hurdle.
	var target := z
	match mode:
		"flag":
			target = clampf(z, -base_z, base_z)
		"run", "adventure":
			target = clampf(z, -course_length(), 0)
		_:
			push_error("Unknown Skybolt mode: " + mode)
	for offset in [0, 3, -3, 5, -5]:
		var clear := true
		for b in around(target + offset):
			if absf(b.x) < b.w*0.5 + 0.5 and absf(target + offset - b.z) < b.d*0.5 + 0.5:
				clear = false
				break
		if clear:
			return ground(0,target + offset)
	return ground(0,target)

func _surface(x: float, z: float, w: float, d: float, kind: String) -> void:
	surfaces.append({
		"x": x, "z": z, "w": w, "d": d,
		"y0": base_height_at(x, z - d * 0.5), "y1": base_height_at(x, z + d * 0.5),
		"kind": kind
	})

func _index(bins: Dictionary, z: float, radius: float, entry: Dictionary) -> void:
	for i in range(floori((z - radius) / BIN_SIZE), floori((z + radius) / BIN_SIZE) + 1):
		if not bins.has(i):
			bins[i] = []
		bins[i].append(entry)

func _block(x: float, z: float, w: float, d: float, h: float, kind: String) -> void:
	var b := {"id": blocks.size(), "x": x, "y": height_at(x, z), "z": z, "w": w, "d": d, "h": h, "kind": kind}
	blocks.append(b)
	index_block(b, _bins, _collision_cells)

## Temporary cover uses the same margins in its own per-match index.
func index_block(b: Dictionary, rows: Dictionary, cells: Dictionary[Vector2i, Array]) -> void:
	# Keep whole rows for ranged queries. Point collision needs only the blocks
	# covered by one cell, including overlap from a runner at either edge.
	var x := float(b.x)
	var z := float(b.z)
	var rx := float(b.w) * 0.5 + BLOCK_MARGIN
	var rz := float(b.d) * 0.5 + BLOCK_MARGIN
	_index(rows, z, rz, b)
	for col in range(floori((x - rx) / BIN_SIZE), floori((x + rx) / BIN_SIZE) + 1):
		for row in range(floori((z - rz) / BIN_SIZE), floori((z + rz) / BIN_SIZE) + 1):
			var cell := Vector2i(col, row)
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append(b)

func blocks_at(x: float, z: float) -> Array:
	return _collision_cells.get(Vector2i(floori(x / BIN_SIZE), floori(z / BIN_SIZE)), EMPTY_BIN)

func puddles_near(z: float) -> Array:
	return _oil_bins.get(floori(z / BIN_SIZE), EMPTY_BIN)

func around(z: float) -> Array:
	return _bins.get(floori(z / BIN_SIZE), EMPTY_BIN)

func pads_near(z: float) -> Array:
	return _pad_bins.get(floori(z / BIN_SIZE), EMPTY_BIN)

func stars_near(z: float) -> Array:
	return _star_bins.get(floori(z / BIN_SIZE), EMPTY_BIN)

func items_near(z: float) -> Array:
	return _item_bins.get(floori(z / BIN_SIZE), EMPTY_BIN)

func bushes_near(z: float) -> Array:
	return _bush_bins.get(floori(z / BIN_SIZE), EMPTY_BIN)

func sky_blocks_near(z: float) -> Array:
	return _sky_bins.get(floori(z / BIN_SIZE), EMPTY_BIN)

func course_length() -> float:
	return adventure_length if mode == "adventure" else race_length

# The two courses run down negative Z. Gate numbers start at one.
func gate_z(gate: int) -> float:
	return -float(gate) * checkpoint_spacing

func finish_gate() -> int:
	return int(course_length() / checkpoint_spacing)

func warden_gate() -> int:
	return finish_gate() - (1 if mode == "adventure" else 3)

# The paved route and steering assistance use the same centreline.
# Ease into the straight road at each gate so the turn is gradual.
func adventure_road_x(z: float) -> float:
	if z >= 0.0 or z <= -adventure_length or zone_index(z) in CAMP_ZONES:
		return 0.0
	var local := fposmod(-z, checkpoint_spacing)
	var bend := smoothstep(0.0, 22.0, minf(local, checkpoint_spacing - local))
	return sin(z * 0.042) * 2.8 * bend

func adventure_trail_side(zi: int) -> float:
	return 1.0 if (variant + zi) % 2 == 0 else -1.0

func is_safe_camp(z: float) -> bool:
	if mode != "adventure":
		return false
	var zi := zone_index(z)
	if zi not in CAMP_ZONES:
		return false
	var camp_south: float = 10.0 if zi == 0 else -float(zi) * checkpoint_spacing
	var camp_north: float = -float(zi + 1) * checkpoint_spacing
	return z <= camp_south and z >= camp_north + 10.0

func camp_index(z: float) -> int:
	if mode != "adventure":
		return -1
	var zi := zone_index(z)
	if zi == 0:
		return 0
	if zi == 3:
		return 1
	if zi == 6:
		return 2
	return -1

func chests_near(z: float) -> Array:
	return _chest_bins.get(floori(z / BIN_SIZE), EMPTY_BIN)

func npcs_near(z: float) -> Array:
	return _npc_bins.get(floori(z / BIN_SIZE), EMPTY_BIN)

func _npc(x: float, z: float, kind: String, label: String, ci: int, tip: String) -> void:
	var entry := {"id": npcs.size(), "kind": kind, "name": label, "camp": ci, "pos": ground(x, z), "tip": tip}
	npcs.append(entry)
	_index(_npc_bins, z, 4.0, entry)

func _chest(x: float, z: float, gold: int, loot: String) -> void:
	var entry := {"id": chests.size(), "pos": ground(x, z), "gold": gold, "loot": loot, "opened": false}
	chests.append(entry)
	_index(_chest_bins, z, 3.5, entry)

func _oil_puddle(x: float, z: float, r: float = 3.6) -> void:
	var y := height_at(x, z)
	if y <= VOID:
		return
	var entry := {"x": x, "y": y, "z": z, "r": r}
	oil_puddles.append(entry)
	_index(_oil_bins, z, r, entry)

func _sky_block(x: float, y: float, z: float, w: float, d: float, launch: bool = false, side: float = 0.0) -> void:
	var entry := {"x": x, "y": y, "z": z, "w": w, "d": d, "launch": launch, "side": side}
	sky_blocks.append(entry)
	_index(_sky_bins, z, d * 0.5 + 1.0, entry)

func _bush(x: float, z: float, r: float = 2.7) -> void:
	var y := height_at(x, z)
	if y <= VOID:
		return
	for b in around(z):
		if absf(x - float(b.x)) <= float(b.w) * 0.5 + 0.85 and absf(z - float(b.z)) <= float(b.d) * 0.5 + 0.85:
			return
	for p in pads_near(z):
		if Vector2(x - float(p.x), z - float(p.z)).length_squared() <= 16.0:
			return
	var entry := {"x": x, "y": y, "z": z, "r": r}
	bushes.append(entry)
	_index(_bush_bins, z, r + 1.0, entry)

func _item(x: float, z: float, kind: String, lift := 1.25) -> void:
	var p := {"pos": ground(x, z) + Vector3.UP * lift, "kind": kind, "taken": false, "id": items.size()}
	items.append(p)
	_index(_item_bins, z, 2.0, p)

func _pad(x: float, z: float, kind: String) -> void:
	var p := {"x": x, "y": height_at(x, z), "z": z, "kind": kind}
	pads.append(p)
	_index(_pad_bins, z, BOOK_PROMPT_RADIUS if kind == "classroom" else PAD_RADIUS, p)

func _star(x: float, z: float, bonus: bool = false, lift: float = 1.15, place_id := -1) -> void:
	var p := {"pos": ground(x,z) + Vector3.UP * lift, "bonus": bonus, "taken": false, "id": pickups.size()}
	if place_id >= 0:
		p["place_id"] = place_id
	pickups.append(p)
	_index(_star_bins, z, SITE_RADIUS if place_id >= 0 else 2.0, p)

func _build_islands() -> void:
	var count: int = zones.size()
	for i in range(count):
		_elevations.push_back(0.0 if i == 0 or i == count - 1 else _rng.randi_range(-6,12))
	_pad(-9,base_z - 9.0,"classroom")
	for i in range(count):
		var z: float = zones[i].z
		var home := i == 0 or i == count - 1
		var side := signf(z)
		_surface(0, side * 193.0 if home else 0.0, 108.0, 166.0 if home else 120.0, "turf")
		if i < count - 1:
			for lane in [0, -SIDE_LANE, SIDE_LANE]:
				_surface(lane, z - 85.0, 12.0 if lane == 0 else 9.0, 50.0, "bridge")
		if home:
			for f in [-1, 1]:
				_block(f * 10, side * (base_z + 12.0), 8, 8, 20, "tower")
				_block(f * 46, side * (base_z + 12.0), 8, 8, 20, "tower")
				_block(f * 7, side * (base_z - 38.0), 3, 3, 17, "tower")
				_block(f * 14, side * (base_z - 38.0), 12, 2, 7, "bastion")
				for tree in [
					Vector2(10, base_z - 14.0), Vector2(14, base_z - 16.0), Vector2(20, base_z - 15.0),
					Vector2(10, base_z - 28.0), Vector2(19, base_z - 26.0), Vector2(22, base_z - 30.0)
				]:
					_block(f * tree.x, side * tree.y, 1.5, 1.5, 8 + int(tree.x) % 5, "tree")
				_block(f * 26, side * (base_z - 20.0), 7, 7, 13, "tower")
				_block(f * 31, side * (base_z - 14.0), 5, 4, 1.3, "hedge")
				_block(f * 15, side * (base_z - 26.0), 4, 3, 1.5, "crate")
				for x in [9, 17, 25, 33]:
					_star(f * x, side * (base_z - 4.0))
				_pad(f * SIDE_LANE, side * (base_z - 10.0), "speed")
			for x in [-SIDE_LANE, 0, SIDE_LANE]:
				_star(x, side * (base_z - 20.0))
				_star(x, side * (base_z - 30.0))
		_pad(-8, z + 5, "classroom")
		# Open transverse streets give players and bots room to switch bridges.
		for f in [-1, 1]:
			for x in [10, 18, 26, 34]:
				_star(f * x, z)
			_pad(SIDE_LANE * f, z, "speed")
			_build_poi(22.0 * f, z, 24.0, 76.0 if home else 88.0, zones[i].kind)
			for offset in [-44, -22, 0, 22, 44]:
				_block(f * _rng.randf_range(47.0, 51.0), z + offset, 1.6, 1.6, 9, "tree")
			for offset in [-32, 32]:
				_star(f * 44.0, z + offset, true)
		var opening := _rng.randi_range(-1, 1)
		for f in [-1, 1]:
			_block(opening * 2.6 * f, z + 28 * f, 7.6, 1.8, 1.32, "hurdle")
			_star(0, z + 28 * f, true, 2.5)
			_pad(0, z + 48 * f, "speed")
			_pad(SIDE_LANE * f, z + 48 * f, "jump")
		# Strings of coins mark both edges of the bridges.
		for x in [-SIDE_LANE, 0, SIDE_LANE]:
			for offset in [-50, -36, -18, -9, 9, 18, 36, 50]:
				_star(x, z + offset)
			if i < count - 1:
				for offset in [68, 76, 85, 94, 102]:
					_star(x, z - offset, offset == 85 and x != 0)
	# CTF tactical gadgets on open cross-streets and bridges.
	for i in range(count):
		var z: float = zones[i].z
		_item(-14.0, z, "shockwave" if i % 2 == 0 else "cloak")
		_item(14.0, z, "cloak" if i % 2 == 0 else "turbo")
		if i < count - 1:
			var bz_mid: float = z - 85.0
			_item(0.0, bz_mid, "shockwave" if i == 0 else "turbo")
			_item(-SIDE_LANE, bz_mid, "cloak")
			_item(SIDE_LANE, bz_mid, "cloak" if i == 1 else "turbo")
		for f in [-1, 1]:
			_item(26.0 * f, z, "apple" if f == 1 else "bread")
	# Lives only come back with food, so some waits on the middle road too.
	for f in [-1, 1]:
		_item(0.0, 62.0 * f, "apple")
		_item(0.0, 148.0 * f, "bread")
	_build_mountains()
	# Glowing walkthrough stealth bushes placed after solid blocks and pads.
	for i in range(count):
		var z: float = zones[i].z
		var home := i == 0 or i == count - 1
		var side := signf(z)
		for f in [-1, 1]:
			_bush(f * 9.5, z + 16.0)
			_bush(f * 9.5, z - 16.0)
			_bush(f * 9.5, z + 38.0)
			_bush(f * 9.5, z - 38.0)
			_bush(f * 9.5, z + 50.0)
			_bush(f * 9.5, z - 50.0)
			_bush(f * 34.0, z + 16.0)
			_bush(f * 34.0, z - 16.0)
			_bush(f * 34.0, z + 36.0)
			_bush(f * 34.0, z - 36.0)
			_bush(f * 22.0, z + 6.5)
			_bush(f * 22.0, z - 6.5)
			if home:
				_bush(f * 10.5, side * (base_z - 19.0))
				_bush(f * 22.0, side * (base_z - 33.0))

# Little mountains to climb and fight on. Each step is an easy jump, and the
# best gear waits on top. They stand clear of the lanes that runners follow.
func _build_mountains() -> void:
	var mirror := 1.0 if variant % 2 == 0 else -1.0
	var edge := base_z - 140.0
	_mountain(22.0 * mirror, edge, 12.0, 3, "sword")
	_mountain(-22.0 * mirror, edge, 12.0, 3, "bow")
	_mountain(22.0 * mirror, 51.0, 13.4, 4, "guard")
	_mountain(-22.0 * mirror, -51.0, 13.4, 4, "chicken")
	_mountain(22.0 * mirror, -edge, 12.0, 3, "bow")
	_mountain(-22.0 * mirror, -edge, 12.0, 3, "guard")

func _mountain(x: float, z: float, width: float, steps: int, prize: String) -> void:
	const RISE := 1.45
	const LEDGE := 1.7
	for i in steps:
		var span := width - LEDGE * 2.0 * i
		_block(x, z, span, span, RISE * (i + 1), "mound")
		if i < steps - 1:
			# Coins lead the way up the side that faces the road.
			_star(x - signf(x) * (span - LEDGE) * 0.5, z, false, RISE * (i + 1) + 1.1)
	_item(x, z, prize, RISE * steps + 1.25)

func _build_poi(centre_x: float, centre_z: float, width: float, depth: float, kind: String) -> void:
	var race := false
	match mode:
		"flag":
			race = false
		"run":
			race = true
		_:
			push_error("Unknown Skybolt mode: " + mode)
	var f := signf(centre_x)
	var extent := 7.0 if race else (6.0 if width <= 28.0 else 14.0)
	if kind == "maze":
		# Four recursive quadrants surrounding the open cross street.
		for s in [-1,1]:
			_divide(centre_x,centre_z + s*depth*0.25,width-4,depth*0.5-12)
		return
	var rows := 2 if (not race and depth <= 90.0) else 3
	for sign_z in [-1,1]:
		for row in range(rows):
			var z: float = centre_z+sign_z*(14+row*17+_rng.randf_range(-2,2))
			for j in [-1,1]:
				var x: float = centre_x + j*(extent - _rng.randf_range(0,2))
				if kind == "castle":
					if row == 1:
						_block(x,z,4,2,1.4,"hedge")
					else:
						_block(x,z,6,6,_rng.randi_range(9,17),"tower")
				elif kind == "village":
					_block(x,z,7,7,_rng.randi_range(5,9),"house")
				elif kind == "forest" or kind == "snow":
					for n in [-1,1]:
						_block(x + n*_rng.randf_range(1.0,3.0),z+3*n,1.6,1.6,_rng.randi_range(7,13),"tree")
				else:
					var height := _rng.randi_range(8,19)
					if kind == "canyon" and row == 0 and sign_z == 1 and j == -f:
						height = 23  # Paired stone piers for the natural arch.
					_block(x,z,6,15,height,"wall")
			if not race:
				_star(centre_x,z,row == 1)

func _divide(x: float,z: float,w: float,d: float) -> void:
	# Recursive division. Each new wall has a real, reachable doorway.
	if w < 15 and d < 15:
		if _rng.randf() < 0.3:
			_star(x,z,true)
		return
	var f := 1.0 if _rng.randi() % 2 == 0 else -1.0
	if w > d:
		_block(x,z+3.0*f,1.6,d-6.0,4.0,"wall")
		_divide(x-w*0.25,z,w*0.5,d)
		_divide(x+w*0.25,z,w*0.5,d)
	else:
		_block(x+3.0*f,z,w-6.0,1.6,4.0,"wall")
		_divide(x,z-d*0.25,w,d*0.5)
		_divide(x,z+d*0.25,w,d*0.5)

func _build_race() -> void:
	# Four sampled elevations per district. Keep checkpoints perfectly flat.
	_elevations.push_back(0.0)
	for district in range(18):
		_elevations.push_back(_rng.randi_range(-6,9))
		_elevations.push_back(_rng.randi_range(0,6))
		_elevations.push_back(_rng.randi_range(-5,7))
		_elevations.push_back(_rng.randi_range(-3,6))
		_elevations.push_back(0.0)
	_surface(0,5,28,10,"road")
	_pad(-10.5,-10.0,"classroom")
	for district in range(18):
		var start := district * 200
		if district > 0:
			_pad(-11,-start-9,"classroom")
		for section in range(5):
			var z := -start-20-section*40
			_surface(0,z,28,40,"road")
			if section in [1,2,3]:
				for lane in [-28,28]:
					_surface(lane,z,28,40,"road")
		for lane in [-28,28]:
			_build_poi(lane,-start-100,28,112,zones[district].kind)
			if zones[district].kind == "maze":
				# Preserve a clear exit through the transverse street. Collectibles
				# inside the maze are already in the centres of leaf rooms.
				_pad(lane,-start-100,"speed")
				continue
			_pad(lane,-start-70,"speed")
			_pad(lane,-start-129,"jump")
			for offset in [54,83,100,116,146]:
				_star(lane,-start-offset,offset == 100)
		_race_line(start,district)
		var side_a := 1.0 if (variant + district) % 2 == 0 else -1.0
		_build_sky_chain(start, district, 14.0, side_a, ["forge", "sword", "pickaxe", "aegis", "turbo"][district % 5])
		if district < 17:
			_build_sky_chain(start, district, 168.0, -side_a, ["sword", "turbo", "forge", "chicken", "pickaxe"][district % 5])
		if zones[district].kind == "nether":
			_build_fortresses(start, district)
	_surface(0,-race_length-7.5,28,15,"road")

func _build_fortresses(start: int, district: int) -> void:
	var side := 1.0 if (variant + district) % 2 == 0 else -1.0
	# x, distance along the district, height above the road, width, length
	for plan: Array in [[side * 4.0, 112.0, 18.0, 66.0, 11.0], [-side * 31.0, 42.0, 21.0, 12.0, 34.0], [side * 31.0, 166.0, 21.0, 12.0, 34.0]]:
		var z: float = -float(start) - plan[1]
		fortresses.append({"x": plan[0], "y": height_at(0.0, z) + plan[2], "z": z, "w": plan[3], "d": plan[4], "zone": district})

func _build_sky_chain(start: int, _district: int, base_offset: float, side: float, reward_kind: String) -> void:
	var z0 := -float(start) - base_offset
	var z1 := z0 - 8.0
	var z2 := z0 - 16.0
	var y0 := height_at(0.0, z0) + 0.5
	var y1 := height_at(0.0, z1) + 1.1
	var y2 := height_at(0.0, z2) + 0.7
	var x0 := side * 17.8
	var x1 := side * 23.4
	var x2 := side * 19.2
	_sky_block(x0, y0, z0, 5.4, 5.6, true, side)
	_sky_block(x1, y1, z1, 5.4, 5.6, false, side)
	_sky_block(x2, y2, z2, 5.6, 5.6, false, side)
	_star(x1, z1, true, 1.15)
	_item(x2, z2, reward_kind)
	_star(x2, z2 - 1.5, true, 1.15)

func _race_line(start: int,district: int) -> void:
	var mirror := 1 if (variant + district) % 2 == 0 else -1
	_pad(mirror*5,-start-8,"speed")
	_pad(-mirror*5,-start-107,"jump")
	_pad(mirror*5,-start-107,"classroom")
	_star(0,-start-5)
	# Coin route can move at most two lanes per row. Any other blocked lane can be vaulted.
	var path := 2
	for row in range(7):
		var z := -start-21-26*row
		# Leave a cross street from the map arrival point to both mazes.
		if row == 3 and zones[district].kind == "maze":
			z += 4
		var previous := path
		path = _rng.randi_range(maxi(0,path-2),mini(4,path+2))
		if row == 0 and district == 0:
			path = 1
		var gaps := [path]
		var free_lanes := 3 if district < 3 else 2
		while gaps.size() < free_lanes:
			var lane := _rng.randi_range(0,4)
			if lane not in gaps and (row > 0 or district > 0 or lane != 2):
				gaps.append(lane)
		var bonus := row == 2 or row == 5
		for lane in range(5):
			var x := (lane - 2) * 5.0 * mirror
			if lane not in gaps:
				var kind: String = ["crate","hedge","hurdle"][(district + row) % 3]
				_block(x,z,4.65,2.1,1.32 if kind == "crate" else 1.15,kind)
				if bonus:
					_star(x,z,true,2.6)
					bonus = false
		if row > 0:
			_star((0.5*(previous + path)-2) * 5.0 * mirror,z+13)
		_star((path-2) * 5.0 * mirror,z)
		if row == 0:
			_item((path-2) * 5.0 * mirror, z - 6.0, "sword" if district % 2 == 0 else "pickaxe")
		elif row == 1:
			_item((path-2) * 5.0 * mirror, z - 6.0, ["turbo", "aegis", "magnet"][district % 3])
		elif row == 2:
			_item((path-2) * 5.0 * mirror, z - 6.0, "pickaxe" if district % 2 == 0 else "sword")
		elif row == 3:
			_item((path-2) * 5.0 * mirror, z - 6.0, "forge" if district % 3 == 0 else ("bread" if district % 3 == 1 else "apple"))
		elif row == 4:
			_item((path-2) * 5.0 * mirror, z - 6.0, ["aegis", "magnet", "turbo"][district % 3])
		elif row == 5:
			_item((path-2) * 5.0 * mirror, z - 6.0, ["apple", "chicken", "bread"][district % 3])
	_star((path-2)*2.5*mirror,-start-188)
	_star(0,-start-196)

func _build_adventure() -> void:
	# 9 zones x 5 sections = 46 samples. Camps and zone boundaries stay dead flat at 0.0.
	_elevations.push_back(0.0)
	for zi in range(9):
		if zi in CAMP_ZONES:
			for _s in range(5):
				_elevations.push_back(0.0)
		else:
			_elevations.push_back(0.0 if zi == 8 else _rng.randi_range(-2, 3))
			_elevations.push_back(_rng.randi_range(-2, 3))
			_elevations.push_back(_rng.randi_range(-2, 3))
			_elevations.push_back(_rng.randi_range(-2, 3))
			_elevations.push_back(0.0)
	var scout_tips := [
		"Try Willow Woods or Honey Lane! Press M, pick a star and hold Q to walk there. You can also wander off the paths with WASD.",
		"Welcome to The Nether! Watch for Big Piglin guarding the basalt rooms — upgrade Sword & Armor to cleave right through!",
		"Final stage: The End! Raid the obsidian wings for shields and gold before facing Deep Warden and Ender Dragon!",
	]
	var safe_item_a := ["quiver", "turbo", "aegis", "forge", "quiver", "key"]
	var safe_item_b := ["aegis", "forge", "key", "turbo", "aegis", "quiver"]
	var trail_item_a := ["quiver", "forge", "quiver", "turbo", "forge", "quiver"]
	var trail_item_b := ["turbo", "key", "forge", "aegis", "key", "turbo"]
	_surface(0.0, 5.0, 48.0, 10.0, "plaza")
	var d_idx := 0
	for zi in range(9):
		var start := float(zi) * checkpoint_spacing
		var camp_center_z := -start - 100.0
		if has_brook(zi):
			# The rock outcrop whose spring fills one of the brook's pools.
			var pool_x := BROOK_POOL_X * (-1.0 if zi in CAMP_ZONES else -adventure_trail_side(zi))
			_block(pool_x, brook_z(zi, pool_x) - BROOK_POOL_RADIUS - 2.6, 6.5, 5.0, 4.0, "spring")
		if zi in CAMP_ZONES:
			var ci := zi / 3
			for section in range(5):
				_surface(0.0, -start - 20.0 - float(section) * 40.0, 48.0, 40.0, "plaza")
			_pad(-16.0, camp_center_z + 30.0, "classroom")
			_pad(0.0, -start - 182.0, "speed")
			_npc(-12.0, camp_center_z - 12.0, "blacksmith", "Blacksmith", ci, "Spend Run Gold or solve 1 puzzle for a free upgrade!")
			_npc(12.0, camp_center_z - 12.0, "trader", "Arrow Trader", ci, "Stock up on Arrows (R), Hearts and Shields!")
			_npc(9.0, camp_center_z + 10.0, "scout", "Village Scout", ci, scout_tips[ci])
			for z_local in [22.0, 34.0, 46.0, 58.0, 70.0]:
				_star(0.0, -start - z_local)
			_star(-8.0, camp_center_z - 4.0)
			_star(8.0, camp_center_z - 4.0)
			_star(0.0, -start - 148.0)
			_star(0.0, -start - 162.0)
			if ci == 0:
				_item(6.0, -42.0, "quiver")
			# These landmarks are drawn as part of the village hub. Give their
			# stone and timber the same footprints when approached from behind.
			_block(-8.5, camp_center_z + 3.5, 5.8, 5.8, 1.08, "fixture")
			_block(-8.5, camp_center_z + 3.5, 1.42, 1.42, 4.38, "fixture")
			for side_x: float in [-17.2, 17.2]:
				_block(side_x, camp_center_z - 12.0, 6.6, 9.6, 5.0, "fixture")
			_block(-18.6, -start - 188.0, 4.8, 4.8, 11.0, "fixture")
			if ci == 0:
				# Oakhearth's well and market stalls are permanent. Its garden trees
				# have their own removable trunks just like those in the woods.
				for spot: Array in [[12.6, 65.0, 2.6], [17.4, 76.0, 3.4], [-13.6, 131.0, 3.4]]:
					_block(spot[0], -start - spot[1], spot[2], spot[2], 3.4, "fixture")
				for tree: Array in [[20.6, 60.0, 8.6, "blossom"], [-21.2, 48.0, 8.2, "oak"], [21.6, 140.0, 8.4, "birch"], [-21.0, 64.0, 6.8, "blossom"]]:
					_block(tree[0], -start - tree[1], 1.4, 1.4, tree[2], "tree")
					blocks.back().species = tree[3]
			# Village Camp structures, trees & cozy rustic block clusters framing the walkable square
			# while keeping stalls (-17.2/+17.2, _origin-12), fountain (-8.5, _origin+3.5), campfires & brook bridges clear.
			for side_x: float in [-19.5, 19.5]:
				_block(side_x, -start - 26.0, 5.4, 5.4, 6.4, "house")
				_block(side_x, -start - 154.0, 5.4, 5.4, 6.4, "house")
			for side_x: float in [-17.5, 17.5]:
				_block(side_x, -start - 14.0, 1.6, 1.6, 8.0, "tree")
				_block(side_x, -start - 134.0, 1.6, 1.6, 8.0, "tree")
				_block(side_x, -start - 174.0, 1.6, 1.6, 8.0, "tree")
			_block(-7.5, -start - 60.0, 2.4, 2.2, 1.25, "crate")
			_block(7.5, -start - 58.0, 2.8, 1.8, 1.15, "hedge")
			_block(-7.5, -start - 144.0, 2.8, 2.2, 1.15, "rubble")
			_block(7.5, -start - 144.0, 2.4, 2.2, 1.25, "crate")
			_block(-15.0, -start - 134.0, 2.8, 2.2, 1.15, "rubble")
			_block(15.0, -start - 134.0, 2.4, 2.2, 1.25, "crate")
			_block(16.0, -start - 68.0, 2.8, 1.8, 1.15, "hedge")
			_block(-14.0, -start - 68.0, 2.8, 1.8, 1.15, "hedge")
			continue
		var side := adventure_trail_side(zi)
		for section in range(5):
			_surface(0.0, -start - 20.0 - float(section) * 40.0, 36.0, 40.0, "dungeon")
		_pad(-side * 8.0, -start - 100.0, "classroom")
		_pad(-side * 6.0, -start - 18.0, "speed")
		_pad(-side * 6.0, -start - 178.0, "jump")
		# Full-size side builds + carved stone pillars framing the Lookout Alcove & Treasure Wing.
		_block(-side * 15.2, -start - 44.0, 4.6, 4.6, 6.8, "tower")
		_block(-side * 15.2, -start - 156.0, 4.6, 4.6, 6.8, "house")
		_block(side * 14.2, -start - 48.0, 2.6, 2.6, 4.6, "pillar")
		_block(side * 14.2, -start - 152.0, 2.6, 2.6, 4.6, "pillar")
		_block(-side * 14.2, -start - 68.0, 2.6, 2.6, 4.6, "pillar")
		_block(-side * 14.2, -start - 132.0, 2.6, 2.6, 4.6, "pillar")
		# Keep the middle ten metres open, including the bends in the Safe Road.
		# Border ruins and low rubble are solid even when a player has a pickaxe.
		_block(side * 7.5, -start - 44.0, 3.0, 3.0, 3.8, "ruin")
		_block(side * 7.5, -start - 96.0, 3.0, 3.0, 4.0, "ruin")
		_block(-side * 7.5, -start - 148.0, 3.0, 3.0, 3.6, "ruin")
		_block(-side * 7.5, -start - 118.0, 2.6, 2.6, 3.4, "ruin")
		# Blocky biome trees inside and framing the play area.
		for tz_local: float in [70.0, 166.0]:
			_block(side * 7.5, -start - tz_local, 1.6, 1.6, 7.8, "tree")
			_block(-side * 7.5, -start - tz_local, 1.6, 1.6, 7.8, "tree")
		_block(-side * 15.5, -start - 76.0, 1.6, 1.6, 8.2, "tree")
		_block(-side * 15.5, -start - 124.0, 1.6, 1.6, 8.2, "tree")
		_block(side * 15.5, -start - 26.0, 1.6, 1.6, 8.2, "tree")
		_block(side * 15.5, -start - 172.0, 1.6, 1.6, 8.2, "tree")
		# Low climbable & smashable dungeon block clusters (rubble, hedges & crates).
		var rubble_spots := [
			Vector2(-side * 7.5, 58.0), Vector2(side * 7.5, 114.0),
			Vector2(-side * 12.2, 128.0), Vector2(side * 32.0, WING_EXIT + 7.0),
		]
		for rs in rubble_spots:
			_block(rs.x, -start - rs.y, 2.8, 2.2, 1.15, "rubble")
		var hedge_spots := [
			Vector2(-side * 7.5, 128.0), Vector2(side * 7.5, 126.0),
			Vector2(side * 12.8, 66.0), Vector2(-side * 12.8, 86.0),
		]
		for hs in hedge_spots:
			_block(hs.x, -start - hs.y, 2.8, 1.8, 1.15, "hedge")
		var crate_spots := [
			Vector2(-side * 14.0, 34.0), Vector2(-side * 14.0, 37.0),
			Vector2(-side * 14.5, 84.0), Vector2(-side * 14.5, 118.0),
			Vector2(side * 13.8, 158.0), Vector2(-side * 22.0, 74.0),
			Vector2(-side * 22.0, 126.0), Vector2(side * 23.0, 34.0),
			Vector2(side * 7.5, 62.0), Vector2(-side * 7.5, 152.0),
		]
		for cs in crate_spots:
			_block(cs.x, -start - cs.y, 2.4, 2.2, 1.25, "crate")
		_star(0.0, -start - 12.0)
		_star(0.0, -start - 190.0)
		# Divider wall keeps players entering/exiting the Treasure Wing via generous doorways.
		for dz in [62.0, 78.0, 94.0, 110.0, 126.0, 138.0]:
			_block(side * 18.6, -start - dz, 2.0, 14.0, 4.2, "wall")
		# Two breakable cracked-wall doorways squarely across each Treasure Wing.
		for dz in [74.0, 126.0]:
			_block(side * 20.9, -start - dz, 3.6, 2.6, 4.6, "wall")
			_block(side * WING_X, -start - dz, 8.0, 2.2, 3.2, "cracked_wall")
			_block(side * 33.4, -start - dz, 5.6, 2.6, 4.6, "wall")
		# 3 treasure chests per dungeon zone: 2 in the Treasure Wing, 1 in the opposite Lookout Alcove.
		var chest_spots := [Vector2(side * 27.5, 52.0), Vector2(-side * 22.5, 100.0), Vector2(side * 27.5, 148.0)]
		for cpos in chest_spots:
			var loot: String = CHEST_LOOT[chests.size() % CHEST_LOOT.size()]
			var gold := _rng.randi_range(15, 30)
			_chest(cpos.x, -start - cpos.y, gold, loot)
		_oil_puddle(side * 5.0, -start - 84.0, 3.6)
		_oil_puddle(side * 26.0, -start - 40.0, 3.6)
		_oil_puddle(side * WING_X, -start - 106.0, 3.6)
		_item(-side * 6.0, -start - 46.0, safe_item_a[d_idx])
		_item(0.0, -start - 140.0, safe_item_b[d_idx])
		_item(side * 25.0, -start - 28.0, trail_item_a[d_idx])
		_item(side * WING_X, -start - 96.0, trail_item_b[d_idx])
		var trail_stars := [
			Vector2(side * 21.0, 32.0), Vector2(side * 26.0, 46.0), Vector2(side * WING_X, 64.0),
			Vector2(side * WING_X, 86.0), Vector2(side * 28.5, 96.0), Vector2(side * 25.5, 112.0),
			Vector2(side * WING_X, 136.0), Vector2(side * 23.0, 158.0),
			Vector2(-side * 22.5, 84.0), Vector2(-side * 22.5, 116.0),
		]
		for ts in trail_stars:
			_star(ts.x, -start - ts.y, ts.y == 96.0 or ts.y == 136.0)
		d_idx += 1
	_surface(0.0, -adventure_length - 7.5, 36.0, 15.0, "dungeon")
	Country.new().build(self)
