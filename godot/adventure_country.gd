extends RefCounted

## Adventure's outer districts. The same paths, landmarks and solid footprints
## drive the landscape, collision, player map and navigation. X is east, -Z north.
const NAMES := [
	["Willow Woods", "Honey Lane", "Moss Garden", "Windmill Hill"],
	["Foxglove Wood", "Brookside", "Lost Chapel", "Pine Watch"],
	["Fern Hollow", "Acorn Row", "Ivy Court", "High Beacon"],
	["Cinder Grove", "Coalbend", "Red Kilns", "Ember Peak"],
	["Lantern Woods", "Copper Row", "Old Foundry", "Fire Watch"],
	["Ashwood", "Forge Lane", "Sunken Hall", "Flame Spire"],
	["Moonlit Grove", "Star Market", "Echo Court", "Sky Watch"],
	["Violet Wood", "Opal Lane", "Broken Arch", "North Star"],
	["Dusk Grove", "Last Haven", "Dragon Court", "Dawn Beacon"],
]
const KINDS := ["grove", "hamlet", "ruins", "lookout"]
const SIDES := [-1.0, 1.0]
const CROSSINGS := [38.0, 162.0]
const RIDGE := 46.0
var _rng := RandomNumberGenerator.new()
var _track: RefCounted
var _paths: Array[Rect2] = []
var _sites: Array[Vector2] = []

func build(track: RefCounted) -> void:
	_track = track
	# Keep loot and the original course seed independent of the side terrain.
	_rng.seed = int(track.variant) * 1723 + 41
	_ground(24.0, 5.0, 10.0)
	_ground(18.0, -track.adventure_length - 7.5, 15.0)
	for zone in track.zones.size():
		var start: float = -zone * track.checkpoint_spacing
		for section in 5:
			_ground(24.0 if zone in track.CAMP_ZONES else 18.0, start - 20.0 - 40.0 * section, 40.0)
		_district(zone, start)
	# Search for unmarked star clusters away from the mapped trails.
	for zone in track.zones.size():
		for side: float in SIDES:
			_hidden_stars(side, -zone * track.checkpoint_spacing)
	_resources()
	_track = null

## Add the first finds after laying out trails and loot. The central road and
## the crossroads stay clear, even with both newcomers standing side by side.
func _resources() -> void:
	_track._block(-7.2, -33.0, 1.5, 1.5, 5.2, "tree")
	_track._block(7.2, -33.0, 2.5, 2.4, 1.4, "rubble")
	_track._block(8.5, -50.0, 1.5, 1.5, 5.8, "tree")
	_track._block(-8.5, -50.0, 2.5, 2.4, 1.3, "rubble")
	for zone in range(1, _track.zones.size()):
		# Keep the veins beyond the arch's silhouette in the overhead view
		# and short of the crossroads. Additional finds lie out in the woods.
		var z: float = -zone * _track.checkpoint_spacing - 24.0
		_track._block(-8.2, z, 2.6, 2.4, 1.5, "rubble")
		_track.blocks.back().resource = "copper"
		if zone >= 3:
			_track._block(8.2, z, 2.6, 2.4, 1.5, "rubble")
			_track.blocks.back().resource = "iron"
	for block: Dictionary in _track.blocks:
		match block.kind:
			"tree", "house", "crate", "hedge":
				block.resource = "wood"
			"pillar", "ruin", "cracked_wall":
				block.resource = "stone"
			"rubble":
				if block.has("resource"):
					continue
				var zone: int = _track.zone_index(block.z)
				var vein := _rng.randi_range(0, 4)
				block.resource = "stone"
				if zone >= 3 and vein <= 1:
					block.resource = "iron"
				elif zone >= 1 and vein <= 3:
					block.resource = "copper"

func _ground(edge: float, z: float, depth: float) -> void:
	var width: float = _track.ROAM_HALF_WIDTH - edge
	for side: float in SIDES:
		_track._surface(side * (edge + width / 2.0), z, width, depth, "country")

func _path(zone: int, a: Vector2, b: Vector2, width: float) -> void:
	_track.trails.append({"zone": zone, "a": a, "b": b, "width": width})
	_paths.append(Rect2(a, b - a).abs().grow(width / 2.0 + 0.9))

func _district(zone: int, start: float) -> void:
	_paths.clear()
	_sites.clear()
	var kinds := [0, 1, 2, 3]
	if zone > 0:
		for i in range(3, 0, -1):
			var other := _rng.randi_range(0, i)
			var value: int = kinds[other]
			kinds[other] = kinds[i]
			kinds[i] = value
	for index in 2:
		var side: float = SIDES[index]
		var near_x := 60.0 if zone == 0 else _rng.randf_range(58.0, 70.0)
		var far_x := _rng.randf_range(89.0, 108.0)
		var reverse := zone > 0 and _rng.randf() < 0.5
		var first := Vector2(side * (far_x if reverse else near_x), start - CROSSINGS[0])
		var last := Vector2(side * (near_x if reverse else far_x), start - CROSSINGS[1])
		_site(zone, first, kinds[index])
		_site(zone, last, kinds[2 + index])
		# Two ways out to each district, linked both inside and outside.
		# The inner lane joins neighbouring districts without crossing a gate.
		for pt: Vector2 in [first, last]:
			_path(zone, Vector2(side * 4.0, pt.y), pt, 5.0)
			for offset: float in [12.0, 32.0]:
				_track._star(side * offset, pt.y)
		_path(zone, Vector2(side * RIDGE, start), Vector2(side * RIDGE, start - 200.0), 3.8)
		var bend := start - _rng.randf_range(78.0, 118.0)
		_path(zone, first, Vector2(first.x, bend), 3.4)
		_path(zone, Vector2(first.x, bend), Vector2(last.x, bend), 3.4)
		_path(zone, Vector2(last.x, bend), last, 3.4)
		var junction := start - (84.0 if side < 0.0 else 126.0)
		var inner := 4.0 if zone in _track.CAMP_ZONES else RIDGE
		_path(zone, Vector2(side * inner, junction), Vector2(side * far_x, junction), 3.0)
		_track._star(side * RIDGE, start - 15.0)
		_track._star(side * RIDGE, start - 145.0)
		_track._item(side * far_x, junction, ["quiver", "turbo", "aegis", "key"][(zone + index) % 4])
	for i in _sites.size():
		var site: Vector2 = _sites[i]
		var kind: String = _track.places[zone * 4 + i].kind
		_neighbourhood(site, kind)
	_woods(start, zone)

func _site(zone: int, p: Vector2, kind: int) -> void:
	_sites.append(p)
	var id: int = _track.places.size()
	_track.places.append({"id": id, "zone": zone, "pos": _track.ground(p.x, p.y),
			"name": NAMES[zone][kind], "kind": KINDS[kind]})
	_track._star(p.x, p.y, true, 1.4, id)
	if KINDS[kind] in ["grove", "hamlet"]:
		_treasure_trail(p, _track.places[id])

# A short line of coins peels away from the mapped stop. Leave a walkable
# gap through the trees or between two cottages without paving it over.
func _treasure_trail(p: Vector2, place: Dictionary) -> void:
	var turn := p + Vector2(14.5 * signf(p.x), 0.0)
	var end := turn + Vector2(0, -21.0 if place.kind == "hamlet" else 21.0)
	_paths.append(Rect2(p, turn - p).abs().grow(1.6))
	_paths.append(Rect2(turn, end - turn).abs().grow(1.6))
	for t: float in [0.42, 0.71, 1.0]:
		var point := p.lerp(turn, t)
		_track._star(point.x, point.y)
	for t: float in [0.27, 0.58]:
		var point := turn.lerp(end, t)
		_track._star(point.x, point.y)
	place["stash"] = _track.pickups.size()
	_track._star(end.x, end.y, true)

func _neighbourhood(p: Vector2, kind: String) -> void:
	var side := signf(p.x)
	match kind:
		"hamlet":
			# Rows of cottages along both sides of the street with gaps for alleys.
			for dx: float in [-21.0, -10.0, 9.0, 20.0]:
				for dz: float in [-9.0, 10.0]:
					_prop(p + Vector2(dx * side, dz), 6.4, _rng.randf_range(4.0, 5.7), "house")
			for dz: float in [-20.0, 20.0]:
				_prop(p + Vector2(side * 9.0, dz), 3.2, 2.0, "ruin")
		"lookout":
			_prop(p + Vector2(10.0 * side, -9.0), 6.0, 8.5, "windmill" if p.y > -200.0 else "tower")
			for dz: float in [-10.0, 10.0]:
				_prop(p + Vector2(-9.0 * side, dz), 3.0, 2.5, "pillar")
		"ruins":
			for i in 12:
				var pos := p + Vector2.RIGHT.rotated(i * TAU / 12.0) * 15.0
				_prop(pos, 3.0, _rng.randf_range(2.0, 4.2), "pillar" if i % 3 == 1 else "ruin")
		"grove":
			for i in 28:
				var offset := Vector2.RIGHT.rotated(_rng.randf_range(0.0, TAU)) * _rng.randf_range(9.0, 25.0)
				_prop(p + offset, 1.45, _rng.randf_range(5.5, 8.0), "tree")

func _woods(start: float, zone: int) -> void:
	# Leave unmarked clearings and cross-country shortcuts between clusters.
	for side: float in SIDES:
		for cluster in 13:
			var center := Vector2(side * _rng.randf_range(40.0, 119.0), start - _rng.randf_range(12.0, 188.0))
			for j in 12:
				var p := center + Vector2(_rng.randf_range(-15.0, 15.0), _rng.randf_range(-14.0, 14.0))
				if p.y > start - 5.0 or p.y < start - 195.0:
					continue
				var rock := (j + cluster + zone) % 9 == 0
				if rock:
					_prop(p, 2.6, _rng.randf_range(0.7, 1.6), "rubble")
				else:
					_prop(p, 1.4, _rng.randf_range(4.8, 7.2), "tree")

func _prop(p: Vector2, size: float, height: float, kind: String) -> void:
	var r := size * 0.5
	if absf(p.x) < 36.0 + r or absf(p.x) + r > _track.ROAM_HALF_WIDTH - 3.0:
		return
	for site in _sites:
		if p.distance_squared_to(site) < (7.0 + r) ** 2:
			return
	var footprint := Rect2(p - Vector2.ONE * r, Vector2.ONE * size)
	for path in _paths:
		if path.intersects(footprint):
			return
	# around() indexes the local Z bin, so check the adjacent bins too.
	for dz: float in [-8.0, 0.0, 8.0]:
		for b in _track.around(p.y + dz):
			if absf(b.x - p.x) < r + b.w * 0.5 + 3.8 and absf(b.z - p.y) < r + b.d * 0.5 + 3.8:
				return
	_track._block(p.x, p.y, size, size, height, kind)

func _hidden_stars(side: float, start: float) -> void:
	for attempt in 20:
		var x := side * _rng.randf_range(112.0, 122.0)
		var z := start - _rng.randf_range(54.0, 144.0)
		var clear := true
		for block in _track.around(z):
			if absf(x - block.x) < 5.0 + block.w * 0.5:
				clear = false
				break
		if clear:
			for dx: float in [-3.0, 0.0, 3.0]:
				_track._star(x + dx, z, dx == 0.0)
			return
