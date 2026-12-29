extends RefCounted

## Metres, with up along y. The renderer and simulation consume the same geometry.
const Mode = preload("mode.gd")
const VOID := -100.0
const SIDE_LANE := 52.0
const PAD_RADIUS := 2.4
const BARRIER_GATES := [4, 8, 12]
const BOSS_GATES := {15: "warden", 18: "dragon"}
const THEMES := {
	"castle": ["Sapphire Keep", "Ember Citadel", "Cloud Fortress"],
	"village": ["Lantern Village", "Millstream", "Bell Harbour"],
	"maze": ["The Turning Maze", "Mirror Labyrinth", "Garden Maze"],
	"canyon": ["Copper Canyon", "Redstone Gorge", "Falcon Bluff"],
	"forest": ["Dawnwood", "Emerald Forest", "Mosswood"],
	"cave": ["Echo Cavern", "Moonlit Grotto", "Starfall Caves"],
	"crystal": ["Prism Peaks", "Crystal Hollow", "Quartz Reach"],
	"snow": ["Snowcap Ridge", "Glacier Pass", "Frost Summit"]
}

var base_z := 400.0
var race_length := 3600.0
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
var classroom := Vector3.INF
var _rng := RandomNumberGenerator.new()
var _elevations := PackedFloat32Array()
var _bins: Dictionary = {}
var _pad_bins: Dictionary = {}
var _star_bins: Dictionary = {}
var _item_bins: Dictionary = {}
var _bush_bins: Dictionary = {}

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
		_:
			push_error("Unknown Skybolt mode: " + mode)

func _start_z() -> float:
	match mode:
		"flag":
			return base_z
		"run":
			return 0.0
		_:
			push_error("Unknown Skybolt mode: " + mode)
			return base_z

func _zones() -> void:
	var bag: Array = []
	var visits := {}
	var count: int = Mode.of(mode).districts
	var start_z := _start_z()
	for i in range(count):
		var z := start_z - 100.0 - i * checkpoint_spacing
		var kind: String
		if mode == "flag" and (i == 0 or i == count - 1):
			kind = "castle"
		else:
			if bag.is_empty():
				bag = THEMES.keys()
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
	var distance := _start_z() - z
	return clampi(floori(distance / checkpoint_spacing), 0, zones.size()-1)

func zone_kind(z: float) -> String:
	return zones[zone_index(z)].kind

func zone_at(z: float) -> String:
	return zones[zone_index(z)].name

func height_at(x: float, z: float) -> float:
	var ax := absf(x)
	match mode:
		"run":
			if z > 10 or z < -race_length - 15.0 or ax > 42:
				return VOID
			var district := fposmod(-z, 200.0)
			if ax > 14 and (district < 40 or district > 160):
				return VOID
			if z >= 0 or z <= -race_length:
				return 0.0
			var section := floori(-z / 40.0)
			return lerpf(_elevations[section], _elevations[section+1], -z/40.0 - section)
		"flag":
			if ax > 72 or absf(z) > base_z + 16:
				return VOID
			var i := zone_index(z)
			var offset := z - float(zones[i].z)
			if absf(offset) <= 70 or absf(z) >= base_z - 30:
				return _elevations[i]
			if ax > 6 and absf(ax - SIDE_LANE) > 4.5:
				return VOID
			var adjacent := i - 1 if offset > 0 else i + 1
			return lerpf(_elevations[i], _elevations[adjacent], (absf(offset) - 70.0) / 60.0)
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
		"run":
			target = clampf(z, -race_length, 0)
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
		"y0": height_at(x, z - d * 0.5), "y1": height_at(x, z + d * 0.5),
		"kind": kind
	})

func _index(bins: Dictionary, z: float, radius: float, entry: Dictionary) -> void:
	for i in range(floori((z - radius) / 8.0), floori((z + radius) / 8.0) + 1):
		if not bins.has(i):
			bins[i] = []
		bins[i].append(entry)

func _block(x: float, z: float, w: float, d: float, h: float, kind: String) -> void:
	var b := {"id": blocks.size(), "x": x, "y": height_at(x, z), "z": z, "w": w, "d": d, "h": h, "kind": kind}
	blocks.append(b)
	_index(_bins, z, d * 0.5 + 0.5, b)

func around(z: float) -> Array:
	return _bins.get(floori(z / 8.0), [])

func pads_near(z: float) -> Array:
	return _pad_bins.get(floori(z / 8.0), [])

func stars_near(z: float) -> Array:
	return _star_bins.get(floori(z / 8.0), [])

func items_near(z: float) -> Array:
	return _item_bins.get(floori(z / 8.0), [])

func bushes_near(z: float) -> Array:
	return _bush_bins.get(floori(z / 8.0), [])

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

func _item(x: float, z: float, kind: String) -> void:
	var p := {"pos": ground(x, z) + Vector3.UP * 1.25, "kind": kind, "taken": false, "id": items.size()}
	items.append(p)
	_index(_item_bins, z, 2.0, p)

func _pad(x: float, z: float, kind: String) -> void:
	var p := {"x": x, "y": height_at(x, z), "z": z, "kind": kind}
	pads.append(p)
	_index(_pad_bins, z, PAD_RADIUS, p)
	if kind == "classroom" and classroom == Vector3.INF:
		classroom = ground(x,z)

func _star(x: float, z: float, bonus: bool = false, lift: float = 1.15) -> void:
	var p := {"pos": ground(x,z) + Vector3.UP * lift, "bonus": bonus, "taken": false, "id": pickups.size()}
	pickups.append(p)
	_index(_star_bins, z, 2.0, p)

func _build_islands() -> void:
	var count: int = zones.size()
	for i in range(count):
		_elevations.push_back(0.0 if i == 0 or i == count - 1 else _rng.randi_range(-6,12))
	_pad(-9,base_z - 9.0,"classroom")
	for i in range(count):
		var z: float = zones[i].z
		var home := i == 0 or i == count - 1
		var side := signf(z)
		_surface(0,z + (23*side if home else 0),144,186 if home else 140,"turf")
		if i < count - 1:
			for lane in [0,-52,52]:
				_surface(lane,z-100,12 if lane == 0 else 9,60,"bridge")
		if home:
			for f in [-1,1]:
				_block(f*10,side*(base_z + 12.0),8,8,20,"tower")
				_block(f*56,side*(base_z + 12.0),8,8,20,"tower")
				_block(f*7,side*(base_z - 42.0),3,3,17,"tower")
				_block(f*14,side*(base_z - 42.0),12,2,7,"bastion")
				for tree in [
					Vector2(11, base_z - 14.0), Vector2(14, base_z - 16.0), Vector2(21, base_z - 15.0),
					Vector2(11, base_z - 30.0), Vector2(21, base_z - 28.0), Vector2(23, base_z - 32.0)
				]:
					_block(f*tree.x,side*tree.y,1.5,1.5,8+int(tree.x)%5,"tree")
				_block(f*27,side*(base_z - 20.0),8,8,13,"tower")
				_block(f*43,side*(base_z - 14.0),7,5,1.3,"hedge")
				_block(f*16,side*(base_z - 27.0),4,3,1.5,"crate")
				for x in [9,18,27,36,45]:
					_star(f*x,side*(base_z - 4.0))
				_pad(f*52,side*(base_z - 10.0),"speed")
			for x in [-52,0,52]:
				_star(x,side*(base_z - 20.0))
				_star(x,side*(base_z - 30.0))
		_pad(-8,z+5,"classroom")
		# Open transverse streets give players and bots room to switch bridges.
		for f in [-1,1]:
			for x in [10,20,30,40]:
				_star(f*x,z)
			_pad(52*f,z,"speed")
			_build_poi(32*f,z,40,120,zones[i].kind)
			for offset in [-54,-26,0,26,54]:
				_block(f*_rng.randf_range(61,68),z+offset,1.6,1.6,9,"tree")
			for offset in [-40,40]:
				_star(f*60,z+offset,true)
		var opening := _rng.randi_range(-1,1)
		for f in [-1,1]:
			_block(opening*2.6*f,z+34*f,7.6,1.8,1.32,"hurdle")
			_star(0,z+34*f,true,2.5)
			_pad(0,z+58*f,"speed")
			_pad(52*f,z+60*f,"jump")
		# Strings of coins mark both edges of the long bridges.
		for x in [-52,0,52]:
			for offset in [-66,-48,-22,-11,11,22,48,66]:
				_star(x,z+offset)
			if i < count - 1:
				for offset in [78,89,100,111,122]:
					_star(x,z-offset,offset == 100 and x != 0)
	# CTF tactical gadgets on open cross-streets and bridges.
	for i in range(count):
		var z: float = zones[i].z
		_item(-18.0, z, "shockwave" if i % 2 == 0 else "cloak")
		_item(18.0, z, "cloak" if i % 2 == 0 else "turbo")
		if i < count - 1:
			var bz_mid: float = z - 100.0
			_item(0.0, bz_mid, "shockwave" if is_zero_approx(bz_mid) else "turbo")
			_item(-52.0, bz_mid, "cloak")
			_item(52.0, bz_mid, "cloak" if is_zero_approx(bz_mid) else "turbo")
	# Glowing walkthrough stealth bushes placed after solid blocks and pads.
	for i in range(count):
		var z: float = zones[i].z
		var home := i == 0 or i == count - 1
		var side := signf(z)
		for f in [-1, 1]:
			_bush(f * 10.5, z + 22.0)
			_bush(f * 10.5, z - 22.0)
			_bush(f * 11.0, z + 52.0)
			_bush(f * 11.0, z - 52.0)
			_bush(f * 24.0, z + 7.5)
			_bush(f * 41.0, z - 7.5)
			_bush(f * 44.0, z + 34.0)
			_bush(f * 44.0, z - 34.0)
			if home:
				_bush(f * 11.5, side * (base_z - 19.0))
				_bush(f * 26.0, side * (base_z - 34.0))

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
	var extent := 7.0 if race else 14.0
	if kind == "maze":
		# Four recursive quadrants surrounding the open cross street.
		for s in [-1,1]:
			_divide(centre_x,centre_z + s*depth*0.25,width-4,depth*0.5-12)
		return
	for sign_z in [-1,1]:
		for row in range(3):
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
	_pad(-7,1,"classroom")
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
	_surface(0,-race_length-7.5,28,15,"road")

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
		elif row == 3 and district % 3 == 0:
			_item((path-2) * 5.0 * mirror, z - 6.0, "forge")
		elif row == 4:
			_item((path-2) * 5.0 * mirror, z - 6.0, ["aegis", "magnet", "turbo"][district % 3])
		elif row == 5:
			_item((path-2) * 5.0 * mirror, z - 6.0, "key")
	_star((path-2)*2.5*mirror,-start-188)
	_star(0,-start-196)
