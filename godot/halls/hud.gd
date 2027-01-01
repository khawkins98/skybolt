extends RefCounted

## No clock or distance display. The player can watch the rooms change instead.
const Plan = preload("plan.gd")
const Villagers = preload("villagers.gd")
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

static func _sun(u, center: Vector2, phase: int = 4) -> void:
	var height := 4 + phase * 4
	var sun := center + Vector2(0, 15 - height)
	u.draw_circle(sun, 10.0, BRASS, true, -1.0, true)
	for i in 8:
		var dir := Vector2.RIGHT.rotated(i * TAU / 8.0)
		if dir.y * 18.0 < height:
			u.draw_line(sun + dir * 13.0, sun + dir * 18.0, BRASS, 3.0, true)
	if phase < 4:
		u.draw_rect(Rect2(center + Vector2(-21, 15), Vector2(42, 9)), Color("08213b"))
		u.draw_line(center + Vector2(-21, 15), center + Vector2(21, 15), CREAM, 3.0, true)

static func loading(u) -> void:
	# Two real stages of loading, including the first draw behind this card.
	var built: bool = u.g.stage != null
	u.slab(Rect2(375, 287, 690, 236), INK, 26, BRASS, 3)
	door_icon(u, Vector2(449, 363))
	u.txt("Turning Halls", 519, 312, 490, 56, 40, CREAM, u.TITLE, 0)
	u.txt("Lighting the halls. First visit may take a moment." if built else "Building the maze...", 520, 368, 500, 40, 26, BRASS, u.BODY, 0)
	u.progress(0.8 if built else 0.3, 411, 425, 618, 12, BRASS)
	u.keycap("Hold Q", 426, 460, 86)
	u.txt("Walk to a door", 523, 448, 192, 54, 24)
	u.keycap("M", 774, 460, 44)
	u.txt("Switch door", 823, 448, 184, 54, 24)

## Several rooms can share a stretch. A rising sun hints at the journey
## without counting answers or giving away the length of a detour.
static func _daylight(u, halls, finale: bool) -> void:
	if finale:
		u.slab(Rect2(26, 24, 246, 58), INK, 18)
		_sun(u, Vector2(58, 53))
		u.txt("Step outside!", 90, 24, 170, 58, 25, CREAM, u.TITLE, 0)
		return
	u.slab(Rect2(26, 24, 356, 58), INK, 18)
	u.txt("Echo" if halls.finds.in_echo else "Hall %d" % (halls.opened + 1), 42, 24, 82, 58, 23, BRASS)
	var phase: int = halls.sunlight
	var hint: String = ["Find daylight", "Getting brighter", "Daylight nearby", "Almost outside!"][phase]
	_sun(u, Vector2(158, 52), phase)
	u.txt(hint, 187, 24, 184, 58, 23, CREAM)

static func subjects(u, visits: Dictionary) -> void:
	var x := 720.0 - 92.0 * visits.size()
	for subject in u.journal.SUBJECTS:
		if visits.has(subject):
			u.slab(Rect2(x + 5, 273, 174, 40), INK, 14)
			u.txt("%s  × %d" % [u.journal.SUBJECTS[subject], visits[subject]], x, 273, 184, 40, 23, u.POWER_COLORS[subject])
			x += 184

static func render(u) -> void:
	var game = u.g
	var halls = game.sim.halls
	var finale: bool = halls.plan.finale
	if halls.opening < 0:
		_daylight(u, halls, finale)
		if halls.gum_guard and not finale:
			u.slab(Rect2(26, 91, 286, 42), INK, 14)
			u.txt("Shield blocks gum once", 34, 91, 270, 42, 22, u.CYAN)
		if game.sim.coins > 0:
			u.slab(Rect2(1292, 24, 122, 54), INK, 18)
			u.sprite(3, 1296, 27, 48)
			u.txt("+%d" % game.sim.coins, 1345, 24, 60, 54, 24, BRASS)
		_greeting(u, halls)
		if not finale:
			_satchel(u, halls)
		if halls.slow > 0.0:
			u.slab(Rect2(570, 28, 300, 50), INK, 18)
			u.txt(("Slowed    %d s" if halls.battle.slowed else "Sticky gum    %d s") % ceili(halls.slow), 580, 28, 280, 50, 23, Color("ffa2c8"))
		elif game.announce_left > 0.0:
			_news(u, game.announcement, game.announcement_tip)
		elif halls.haste > 0.0:
			u.slab(Rect2(634, 28, 172, 50), INK, 18)
			u.txt("Fast feet!", 640, 28, 160, 50, 23, BRASS)
		_prompt(u, halls, finale)
	elif game.announce_left > 0.0:
		# A door says the same thing for either answer while it swings open.
		_news(u, game.announcement)
	if halls.fade > 0.0:
		u.draw_rect(Rect2(-u.margin, u.size), Color(CREAM, halls.fade))

static func _news(u, text: String, bubble := false) -> void:
	if bubble:
		var tail := PackedVector2Array([Vector2(638, 74), Vector2(665, 74), Vector2(653, 89)])
		u.draw_colored_polygon(tail, CREAM)
	u.slab(Rect2(395, 28, 515, 50), CREAM if bubble else INK, 18)
	u.txt(text, 405, 28, 495, 50, 23, INK if bubble else BRASS, u.TITLE, 1, not bubble)

## A villager calls out from across the room, never through a wall.
static func _greeting(u, halls) -> void:
	var finds = halls.finds
	# Within reach, the E prompt takes over.
	if finds.villager == "" or finds.solved or finds.nearby == finds.villager or halls.battle.seen:
		return
	var from: Vector3 = u.g.sim.player.pos
	from.y = 0.0
	if from.distance_to(finds.villager_pos) > 11.0 or not halls.plan.line_clear(from, finds.villager_pos):
		return
	var over: Vector3 = finds.villager_pos + Vector3.UP * 3.75
	if u.g.camera.is_position_behind(over):
		return
	var at: Vector2 = u.g.camera.unproject_position(over) - u.margin
	if absf(at.x - 720.0) > 560.0:
		return
	# Stay below the news and satchel when the player is close.
	at.y = clampf(at.y, 152.0, 620.0)
	var line: String = Villagers.GREETINGS[finds.villager]
	var width: float = u.TITLE.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 40.0
	if halls.gum_guard and at.x - width * 0.5 < 324.0:
		at.y = maxf(at.y, 204.0) # Clear the shield label.
	u.draw_colored_polygon(PackedVector2Array([at + Vector2(-12, -16), at + Vector2(12, -16), at]), CREAM)
	u.slab(Rect2(at.x - width * 0.5, at.y - 60.0, width, 46.0), CREAM, 18)
	u.txt(line, at.x - width * 0.5, at.y - 60.0, width, 46.0, 24, INK, u.TITLE, 1, false)

static func _satchel(u, halls) -> void:
	var bag = halls.finds
	if bag.gems + bag.armour > 0 or bag.blade > 1:
		u.slab(Rect2(927, 24, 353, 54), INK, 18)
		u.txt("Sword %d    Armour %d    Gems %d" % [bag.blade, bag.armour, bag.gems], 933, 24, 340, 54, 22, CREAM)
	if bag.potions > 0:
		u.slab(Rect2(1150, 708, 264, 58), INK, 16)
		u.keycap("R", 1164, 722, 42)
		u.txt("Speed potion ×%d" % bag.potions, 1216, 708, 188, 58, 21, u.CYAN)
	var next: String = bag.next_target()
	if next != "":
		u.slab(Rect2(26, 708, 264, 58), INK, 16)
		u.keycap("T", 40, 722, 42)
		u.txt("Find " + bag.NAMES[next], 90, 708, 190, 58, 23, BRASS)
	var enemy = halls.battle
	if enemy.active and enemy.seen:
		u.slab(Rect2(456, 556, 528, 66), INK, 16)
		u.txt("Bramble" if enemy.kind == "bramble" else "Zombie", 470, 556, 134, 66, 24)
		for i in enemy.max_hp:
			u.slab(Rect2(614 + i * 27, 580, 22, 18), BRASS if i < enemy.hp else u.OCEAN, 5)
		u.txt("Click / F    Swing!" if enemy.in_reach else "Get closer or run", 703, 556, 264, 66, 25, u.CYAN)

static func _prompt(u, halls, finale: bool) -> void:
	if finale:
		u.slab(Rect2(512, 699, 416, 62), INK, 20, BRASS, 2)
		u.txt("W    Walk through the sunny arch", 526, 699, 388, 62, 25, CREAM)
		return
	if not u.g.started:
		u.slab(Rect2(418, 700, 604, 88), INK, 22)
		u.txt("W A S D    Move      •      Mouse    Look", 438, 705, 564, 37, 25)
		u.txt(u.Mode.of("halls").intro_hint, 438, 744, 564, 35, 21, CREAM, u.BODY)
		return
	var here: bool = halls.near_door >= 0
	var bag = halls.finds
	var arrived: bool = here and bag.target == "" and not halls.finding_item and halls.near_door == halls.destination
	var reached: bool = bag.nearby != "" and bag.nearby == bag.target
	var picture: bool = halls.near_picture and not halls.walking
	# E still opens a find you pass on the way to another one. Doors wait.
	if (bag.nearby != "" and not here) or (not halls.seeking() and (here or picture)):
		var y := 709 if arrived or reached else 643
		var text := "Reveal a secret trail"
		if bag.nearby != "":
			text = bag.ACTIONS[bag.nearby]
		var ink := BRASS
		if here:
			var door: Dictionary = halls.plan.doors[halls.near_door]
			text = u.journal.SUBJECTS[door.subject] + " door"
			ink = u.POWER_COLORS[door.subject]
		u.slab(Rect2(456, y, 528, 58), INK, 18, BRASS, 2)
		u.keycap("E", 475, y + 14, 46)
		u.txt("" if halls.battle.click_to_fight() else "or click", 529, y, 78, 58, 20, CREAM, u.BODY)
		u.txt(text, 614, y, 173 if arrived or reached else 338, 58, 25, ink)
		if arrived or reached:
			u.keycap("M", 796, y + 14, 42)
			u.txt("Doors" if reached else "Switch", 850, y, 110, 58, 22, CREAM)
	if not arrived and not reached:
		var power: String = halls.plan.doors[halls.destination].subject
		var goal: String = u.journal.SUBJECTS[power]
		var paint: Color = u.POWER_COLORS[power]
		if bag.target != "":
			goal = bag.NAMES[bag.target]
			paint = BRASS
		elif halls.finding_item:
			goal = "Coin" if halls.treasure == "coin" else "Shield"
			paint = BRASS if halls.treasure == "coin" else u.CYAN
		u.slab(Rect2(456, 709, 528, 58), INK, 18)
		u.keycap("Hold Q", 475, 723, 84)
		u.txt(("Walking to " if halls.walking else "Walk to ") + goal, 570, 709, 196, 58, 23, paint)
		u.keycap("M", 785, 723, 42)
		u.txt("Doors" if halls.finding_item or bag.target != "" else "Switch door", 834, 709, 136, 58, 22, CREAM)

## Only the entrance can be mapped ahead of time. Subsequent layouts
## depend on the doors the player chooses.
static func preview(u) -> void:
	var plan := Plan.new(u.g.track.variant, 0, 0, false, "")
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
	u.txt("Play again gives you a new maze.", 229, 665, 570, 59, 24, u.PALE, u.BODY, 0)
