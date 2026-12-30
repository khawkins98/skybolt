extends RefCounted

## A north-up map of the current district. Trail endpoints, obstacles and
## rewards come from the same world data as movement and the 3D terrain.
const FIELD := Rect2(147, 177, 698, 532)
const ROAD := Color("fbda8d")
const PATH := Color("f6bf72")
const SITE_COLORS := {"grove": Color("61ffbd"), "hamlet": Color("ff8079"), "ruins": Color("ba91ff"), "lookout": Color("5edaff")}

static func render(u) -> void:
	var game = u.g
	var track = game.track
	var player: Vector3 = game.sim.player.pos
	var zone: int = track.zone_index(player.z)
	var origin := Vector2(0, -track.checkpoint_spacing * (zone + 0.5))
	var scale_factor := Vector2(FIELD.size.x / (track.ROAM_HALF_WIDTH * 2.0), FIELD.size.y / track.checkpoint_spacing)
	var hero := _point(Vector2(player.x, player.z), origin, scale_factor)
	hero = hero.clamp(FIELD.position + Vector2.ONE * 17, FIELD.end - Vector2.ONE * 17)
	u.panel("Adventure map    •    " + track.zones[zone].name, 1220, 754)
	_ground(u, zone, origin, scale_factor)
	_icons(u, zone, origin, scale_factor)
	var complete := true
	for place in track.places:
		if place.zone == zone:
			if not game.sim.found_places.has(place.id):
				complete = false
			_pin(u, place, _point(Vector2(place.pos.x, place.pos.z), origin, scale_factor), hero)
	var hint := "Pick a star, then hold Q to follow it"
	var reward := "+5 coins per star" if game.exploring else "+10 Gold per star"
	if complete:
		reward = "All stars here found!"
	if game.map_hint_zone >= 0:
		hint = "Pick a place to revisit" if complete else "Pick a nearby star"
		if game.marked_place >= 0:
			hint = "Pin    •    " + track.places[game.marked_place].name
	elif game.marked_place >= 0:
		hint = "Hold Q for " + track.places[game.marked_place].name
	elif complete:
		if zone + 1 < track.zones.size():
			hint = "Hold Q for " + track.zones[zone + 1].name
		else:
			hint = "Pick a place to visit again" if game.exploring else "Hold Q for the final battles"
	u.txt(hint, 147, 124, 440, 46, 25, u.WHITE, u.TITLE, 0)
	u.txt(reward, 590, 124, 255, 46, 23, u.GOLD, u.TITLE, 2)
	u.draw_circle(hero, 21, u.CYAN)
	u.runner_avatar(hero.x, hero.y, 37, 0, false)
	_legend(u)
	_districts(u, zone)

static func _point(world: Vector2, origin: Vector2, scale_factor: Vector2) -> Vector2:
	return FIELD.get_center() + (world - origin) * scale_factor

static func _ground(u, zone: int, origin: Vector2, scale_factor: Vector2) -> void:
	var track = u.g.track
	var kind: String = track.zones[zone].kind
	var land: Color = {"nether": Color("a5473f"), "end": Color("67539b"),
			"snow": Color("719db7"), "cave": Color("457073")}.get(kind, Color("409266"))
	u.slab(FIELD.grow(6.0), u.NAVY, 14, u.CYAN, 2)
	u.draw_rect(FIELD, land)
	# Faint tile grid in the same proportions as a twenty-metre square.
	for x in range(-120, 121, 20):
		var pos_x := FIELD.get_center().x + float(x) * scale_factor.x
		u.draw_line(Vector2(pos_x, FIELD.position.y), Vector2(pos_x, FIELD.end.y), Color("ffffff18"))
	for z in range(-80, 81, 20):
		var pos_y := FIELD.get_center().y + float(z) * scale_factor.y
		u.draw_line(Vector2(FIELD.position.x, pos_y), Vector2(FIELD.end.x, pos_y), Color("ffffff18"))
	for trail in track.trails:
		if trail.zone != zone:
			continue
		var a := _point(trail.a, origin, scale_factor).clamp(FIELD.position, FIELD.end)
		var b := _point(trail.b, origin, scale_factor).clamp(FIELD.position, FIELD.end)
		var width: float = trail.width * scale_factor.x
		u.draw_line(a, b, PATH, width, true)
		if FIELD.grow(-width * 0.5).has_point(b):
			u.draw_circle(b, width * 0.5, PATH)
	var road := PackedVector2Array()
	for i in 41:
		var z: float = origin.y + (float(i) / 40.0 - 0.5) * track.checkpoint_spacing
		road.push_back(_point(Vector2(track.adventure_road_x(z), z), origin, scale_factor))
	u.draw_polyline(road, ROAD, 25, true)
	for i in [3, 10, 26, 37]:
		var p := road[i]
		var arrow := PackedVector2Array([p + Vector2(-7, 4), p + Vector2(0, -3), p + Vector2(7, 4)])
		u.draw_polyline(arrow, Color("16537b"), 6, true)
		u.draw_polyline(arrow, u.CYAN, 3, true)
	for block in track.blocks:
		if track.zone_index(block.z) != zone or u.g.sim.smashed_blocks.has(block.id):
			continue
		var center := _point(Vector2(block.x, block.z), origin, scale_factor)
		if not FIELD.grow(-7).has_point(center):
			continue
		match block.kind:
			"tree":
				_tree(u, center, land)
			"house", "tower", "windmill":
				_house(u, center, block.kind != "house")
			"wall", "cracked_wall", "ruin", "pillar":
				var extent := Vector2(block.w, block.d) * scale_factor
				u.draw_rect(Rect2(center - extent * 0.5, extent), Color("354558"))
				u.draw_rect(Rect2(center - extent * 0.5, extent).grow(-1), Color("e69665") if block.kind == "cracked_wall" else Color("94a3b6"))

static func _tree(u, p: Vector2, land: Color) -> void:
	# A small conifer silhouette keeps the woods readable at laptop size.
	u.draw_rect(Rect2(p + Vector2(-1, 4), Vector2(3, 5)), u.NAVY)
	var crown := PackedVector2Array([p + Vector2(0, -10), p + Vector2(6, 0), p + Vector2(3, 0),
			p + Vector2(8, 6), p + Vector2(-8, 6), p + Vector2(-3, 0), p + Vector2(-6, 0)])
	u.draw_colored_polygon(crown, land.lightened(0.35))
	u.draw_polyline(crown + PackedVector2Array([crown[0]]), land.darkened(0.65), 1.8, true)
	u.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -7), p + Vector2(0, 5), p + Vector2(-6, 5)]), land.darkened(0.28))

static func _house(u, p: Vector2, tower: bool) -> void:
	var roof := Color("577de3") if tower else Color("e4633e")
	u.draw_rect(Rect2(p - Vector2(8, 6), Vector2(16, 16)), u.NAVY)
	u.draw_rect(Rect2(p - Vector2(6, 3), Vector2(12, 11)), Color("ffedb9"))
	u.draw_rect(Rect2(p + Vector2(-2, 3), Vector2(4, 6)), Color("71412c"))
	var points := PackedVector2Array([p + Vector2(-9, 0), p + Vector2(0, -10), p + Vector2(9, 0)])
	u.draw_colored_polygon(points, roof)
	u.draw_polyline(points + PackedVector2Array([points[0]]), u.NAVY, 1.5, true)

static func _icons(u, zone: int, origin: Vector2, scale_factor: Vector2) -> void:
	var track = u.g.track
	for chest in u.g.sim.chests:
		if chest.opened or track.zone_index(chest.pos.z) != zone:
			continue
		_chest(u, _point(Vector2(chest.pos.x, chest.pos.z), origin, scale_factor))
	for npc in track.npcs:
		if track.zone_index(npc.pos.z) != zone:
			continue
		var center := _point(Vector2(npc.pos.x, npc.pos.z), origin, scale_factor)
		_shop(u, center)

static func _shop(u, p: Vector2) -> void:
	u.slab(Rect2(p.x - 10, p.y - 7, 20, 17), u.NAVY, 3, u.CYAN, 2)
	for i in 4:
		u.draw_rect(Rect2(p.x - 10 + i * 5, p.y - 7, 5, 7), u.CYAN if i % 2 == 0 else u.WHITE)

static func _chest(u, p: Vector2) -> void:
	u.slab(Rect2(p.x - 10, p.y - 8, 20, 16), Color("965026"), 4, u.GOLD, 2)
	u.draw_line(p + Vector2(-9, -1), p + Vector2(9, -1), u.NAVY, 2)
	u.draw_rect(Rect2(p.x - 2, p.y - 3, 4, 6), u.GOLD)

static func star(u, center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 10:
		var length := radius if i % 2 == 0 else radius * 0.49
		points.push_back(center + Vector2.UP.rotated(float(i) * PI / 5.0) * length)
	u.draw_colored_polygon(points, color)

static func _pin(u, place: Dictionary, p: Vector2, hero: Vector2) -> void:
	var found: bool = u.g.sim.found_places.has(place.id)
	var marked: bool = u.g.marked_place == place.id
	var width := clampf(u.TITLE.get_string_size(place.name, 0, -1, 21).x + 25.0, 105, 204)
	var below := p.y + 64.0 < FIELD.end.y
	if absf(p.x - hero.x) < width * 0.55 and hero.y >= p.y and hero.y < p.y + 82 and p.y > FIELD.position.y + 65:
		below = false
	var x := clampf(p.x - width * 0.5, FIELD.position.x + 5.0, FIELD.end.x - width - 5.0)
	var label := Rect2(x, p.y + 24 if below else p.y - 58, width, 34)
	var area := label.merge(Rect2(p - Vector2(21, 21), Vector2(42, 42)))
	var hot: bool = u.interact("pin_" + str(place.id), area)
	var tint: Color = SITE_COLORS[place.kind]
	var color: Color = u.WHITE if hot else u.CYAN if marked else u.GREEN if found else tint
	if marked:
		u.draw_arc(p, 27, 0, TAU, 30, u.CYAN, 3, true)
	u.draw_circle(p, 23 if hot else 21, u.NAVY)
	u.draw_arc(p, 23 if hot else 21, 0, TAU, 30, color, 3, true)
	if found:
		u.draw_polyline(PackedVector2Array([p + Vector2(-10, 0), p + Vector2(-3, 7), p + Vector2(10, -8)]), u.GREEN, 5, true)
	else:
		star(u, p, 16, u.GOLD)
	u.slab(label, u.BLUE if hot or marked else u.NAVY, 11, color, 2)
	u.txt(place.name, x + 7, label.position.y, width - 14, label.size.y, 21)

static func _legend(u) -> void:
	u.runner_avatar(166, 744, 30, 0, false)
	u.txt("You", 189, 725, 65, 38, 21, u.WHITE, u.TITLE, 0)
	star(u, Vector2(274, 744), 14, u.GOLD)
	u.txt("Explore", 296, 725, 101, 38, 21, u.WHITE, u.TITLE, 0)
	_shop(u, Vector2(419, 744))
	u.txt("Shop", 441, 725, 82, 38, 21, u.WHITE, u.TITLE, 0)
	_chest(u, Vector2(543, 744))
	u.txt("Chest", 565, 725, 76, 38, 21, u.WHITE, u.TITLE, 0)
	u.draw_line(Vector2(650, 744), Vector2(677, 744), ROAD, 9)
	u.txt("Main road", 690, 725, 156, 38, 21, u.WHITE, u.TITLE, 0)

# All maps use the same rule. A preview or an undiscovered district
# offers directions without moving the player or replacing a star pin.
static func district_action(game, index: int) -> String:
	if game.sim != null and game.exploring and game.travel_seen.has(game.track.zones[index].name):
		return "warp" + str(index)
	return "directions_" + str(index)

static func travel_badge(u, center: Vector2, visited: bool) -> void:
	if visited:
		u.txt("Travel", center.x - 35, center.y - 16, 70, 32, 19, u.GREEN)
		return
	u.draw_arc(center + Vector2(0, -3), 6, PI, TAU, 12, u.PALE, 3, true)
	u.slab(Rect2(center.x - 10, center.y - 3, 20, 14), u.PALE, 3)
	u.draw_circle(center + Vector2(0, 4), 2.5, u.NAVY)

static func directions(game) -> String:
	var index: int = game.map_hint_zone
	if index < 0:
		if game.sim == null:
			if game.exploring:
				return "No rivals, zombies or timer."
			return "Race your friends." if game.mode == "run" else "Play with your team."
		return "Visit to unlock. Click for directions." if game.exploring else "Pick a district for directions."
	var number := "%02d" % (index + 1)
	if game.sim == null:
		if index == 0:
			return "Choose Explore to start here." if game.exploring else "Choose Play to start here."
		if game.mode == "flag":
			return "Start at Blue. Head towards Red to reach " + number + "."
		return "Start at 01. Follow the road to " + number + "."
	if index == game.active_zone:
		return "You're here!"
	if game.mode == "flag":
		var base := "Red" if index > game.active_zone else "Blue"
		return "Head towards " + base + " to reach " + number + "."
	if index < game.active_zone:
		return "Follow the road back to " + number + "."
	if game.mode == "adventure" and game.exploring:
		if game.marked_place >= 0:
			return "Clear your pin, then hold Q to reach " + number + "."
		return "In play, hold Q to reach " + number + "."
	return "Follow the road ahead to " + number + "."

static func _districts(u, zone: int) -> void:
	var game = u.g
	var track = game.track
	u.txt("Districts", 886, 122, 200, 46, 26, u.WHITE, u.TITLE, 0)
	u.txt("Stars   %d / %d" % [game.sim.found_places.size(), track.places.size()], 1072, 122, 219, 46, 25, u.GOLD, u.TITLE, 2)
	var counts := {}
	var totals := {}
	for place in track.places:
		totals[place.zone] = int(totals.get(place.zone, 0)) + 1
		if game.sim.found_places.has(place.id):
			counts[place.zone] = int(counts.get(place.zone, 0)) + 1
	for i in track.zones.size():
		var district: Dictionary = track.zones[i]
		var visited: bool = game.travel_seen.has(district.name)
		var rect := Rect2(887, 172 + i * 51, 404, 45)
		var hot: bool = u.interact(district_action(game, i), rect)
		var picked: bool = i == game.map_hint_zone
		var fill: Color = u.OCEAN if visited else u.NAVY
		if hot or i == zone or (game.exploring and visited):
			fill = u.BLUE
		var border: Color = u.GREEN if picked else u.GOLD if zone == i else u.CYAN
		u.slab(rect, fill, 12, border, 3 if zone == i or hot or picked else 0)
		var y := rect.position.y
		var color: Color = u.WHITE if visited or hot or picked else u.PALE
		u.txt("%02d" % (i + 1), 898, y, 34, 45, 21, u.GOLD if zone == i else color)
		u.txt(district.name, 938, y, 177 if game.exploring else 245, 45, 21, color, u.TITLE, 0)
		if game.exploring:
			travel_badge(u, Vector2(1158, y + 23), visited)
		star(u, Vector2(1212, y + 23), 11, u.GOLD)
		u.txt("%d / %d" % [counts.get(i, 0), totals.get(i, 0)], 1230, y, 48, 45, 19, color)
	u.txt(directions(game), 887, 636, 404, 49, 21, u.GREEN if game.map_hint_zone >= 0 else u.PALE, u.BODY)
	if game.marked_place >= 0:
		u.btn("pin_-1", "Clear pin", 887, 701, 191, 51, "dark", 22)
		u.btn("resume", "Back", 1090, 701, 201, 51, "gold", 24)
	else:
		u.btn("resume", "Back", 887, 701, 404, 51, "gold", 24)
