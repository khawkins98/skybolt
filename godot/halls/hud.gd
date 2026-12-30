extends RefCounted

## No clock or distance display. The player can watch the rooms change instead.
const Plan = preload("plan.gd")
const INK := Color("08213bee")
const BRASS := Color("ffcd64")
const CREAM := Color("fff7de")

static func door_icon(u, center: Vector2) -> void:
	u.slab(Rect2(center - Vector2(39, 39), Vector2(78, 78)), INK, 16, BRASS, 2)
	var arch := center - Vector2(0, 7)
	for i in 3:
		var radius := 22.0 - i * 3.0
		var paint: Color = [BRASS, INK, Color("00988c")][i]
		u.draw_circle(arch, radius, paint, true, -1.0, true)
		u.draw_rect(Rect2(arch - Vector2(radius, 0), Vector2(2 * radius, 33)), paint)
	u.txt("?", center.x - 16, center.y - 22, 32, 46, 37, CREAM)
	u.slab(Rect2(center + Vector2(-28, 24), Vector2(56, 6)), BRASS, 3)

static func _sun(u, center: Vector2) -> void:
	u.draw_circle(center, 10.0, BRASS, true, -1.0, true)
	for i in 8:
		var dir := Vector2.RIGHT.rotated(i * TAU / 8.0)
		u.draw_line(center + dir * 13.0, center + dir * 18.0, BRASS, 3.0, true)

static func render(u) -> void:
	var game = u.g
	var halls = game.sim.halls
	var finale: bool = halls.plan.finale
	if halls.opening < 0:
		u.slab(Rect2(26, 24, 246 if finale else 342, 58), INK, 18)
		if not finale:
			u.txt("Hall %d" % (halls.opened + 1), 254, 24, 98, 58, 22, BRASS)
		_sun(u, Vector2(58, 53))
		u.txt("Step outside!" if finale else "Find daylight", 90, 24, 170, 58, 25, CREAM, u.TITLE, 0)
		if halls.gum_guard and not finale:
			u.slab(Rect2(26, 91, 174, 42), INK, 14)
			u.txt("Gum shield", 34, 91, 158, 42, 22, u.CYAN)
		if game.sim.coins > 0:
			u.slab(Rect2(1292, 24, 122, 54), INK, 18)
			u.sprite(3, 1296, 27, 48)
			u.txt("+%d" % game.sim.coins, 1345, 24, 60, 54, 24, BRASS)
		if halls.slow > 0.0:
			u.slab(Rect2(570, 28, 300, 50), INK, 18)
			u.txt("Sticky shoes    %d s" % ceili(halls.slow), 580, 28, 280, 50, 23, BRASS)
		elif game.announce_left > 0.0:
			u.slab(Rect2(465, 28, 510, 50), INK, 18)
			u.txt(game.announcement, 480, 28, 480, 50, 23, BRASS)
		elif halls.haste > 0.0:
			u.slab(Rect2(634, 28, 172, 50), INK, 18)
			u.txt("Fast feet!", 640, 28, 160, 50, 23, BRASS)
		_prompt(u, halls, finale)
	if halls.fade > 0.0:
		u.draw_rect(Rect2(-u.margin, u.size), Color(CREAM, halls.fade))

static func _prompt(u, halls, finale: bool) -> void:
	if finale:
		u.slab(Rect2(512, 699, 416, 62), INK, 20, BRASS, 2)
		u.txt("Walk through the sunny arch", 526, 699, 388, 62, 25, CREAM)
	elif halls.near_door >= 0:
		var door: Dictionary = halls.plan.doors[halls.near_door]
		var subject: String = u.journal.SUBJECTS[door.subject]
		u.slab(Rect2(534, 708, 372, 70), INK, 20, BRASS, 3)
		u.keycap("E", 562, 728, 48)
		u.txt("or click", 618, 728, 76, 30, 20, CREAM, u.BODY)
		u.txt(subject + " door", 702, 708, 180, 70, 26, u.POWER_COLORS[door.subject])
	elif not u.g.started:
		u.slab(Rect2(418, 700, 604, 88), INK, 22)
		u.txt("W A S D    Move      •      Mouse    Look", 438, 705, 564, 37, 25)
		u.txt(u.Mode.of("halls").intro_hint, 438, 744, 564, 35, 21, CREAM, u.BODY)
	else:
		u.slab(Rect2(556, 708, 328, 56), INK, 18)
		u.keycap("Hold Q", 573, 721, 80)
		u.txt("Follow the trail" if halls.walking else "Walk to a door", 661, 708, 208, 56, 23, BRASS)

## Only the entrance can be mapped ahead of time. Subsequent layouts
## depend on the doors the player chooses.
static func preview(u) -> void:
	var plan := Plan.new(u.data.route, 0, 0, false, "")
	var origin := Vector2(294, 302)
	var tile := 308.0 / plan.size
	u.slab(Rect2(227, 282, 986, 348), INK, 18)
	for y in plan.size:
		for x in plan.size:
			var at := origin + Vector2(x, y) * tile
			var wall := plan.walls.has(Vector2i(x, y))
			u.slab(Rect2(at, Vector2.ONE * (tile - 2.0)), u.OCEAN if wall else CREAM, 5)
	var scale_factor := tile / plan.cell
	var offset := origin + Vector2.ONE * (tile * 0.5 - 1.0)
	var pos := offset + Vector2(plan.spawn.x, plan.spawn.z) * scale_factor
	u.runner_avatar(pos.x, pos.y, 40, 0, false)
	u.txt("Your first room", 644, 316, 506, 54, 35, BRASS)
	u.txt("Each door has its own puzzle.", 644, 376, 506, 42, 24, CREAM, u.BODY)
	for i in plan.doors.size():
		var door := plan.doors[i]
		var point := offset + Vector2(door.pos.x, door.pos.z) * scale_factor
		var paint: Color = u.POWER_COLORS[door.subject]
		u.slab(Rect2(point - Vector2.ONE * 18, Vector2.ONE * 36), paint, 9, u.NAVY, 3)
		u.txt(i + 1, point.x - 18, point.y - 18, 36, 36, 22, u.NAVY, u.TITLE, 1, false)
		var y := 433 + 50 * i
		u.slab(Rect2(796, y, 36, 36), paint, 9)
		u.txt(i + 1, 796, y, 36, 36, 22, u.NAVY, u.TITLE, 1, false)
		u.txt(u.journal.SUBJECTS[door.subject], 852, y, 230, 36, 26, u.WHITE, u.TITLE, 0)
	u.txt("Free roam only affects other games.", 229, 665, 570, 59, 24, u.PALE, u.BODY, 0)
