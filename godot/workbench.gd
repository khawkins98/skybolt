extends RefCounted

## Adventure's backpack doubles as the crafting table at a safe stop.
## The workshop owns the recipes and checks them again when a card is used.
const MATERIALS := ["wood", "stone", "copper", "iron"]
const INK := Color("061944")
const AMBER := Color("ffbf67")
const STEEL := Color("aadaff")

static func render(u) -> void:
	var sim = u.g.sim
	var shop = sim.workshop
	var nearby: bool = shop.can_craft(sim)
	u.panel("Crafting" if nearby else "Backpack", 1200, 734)
	u.txt("Craft XP", 160, 51, 125, 34, 24, u.GOLD, u.TITLE, 0)
	var xp_label := str(shop.xp) if shop.xp >= shop.MAX_XP else "%d / %d" % [shop.xp, shop.MAX_XP]
	u.txt(xp_label, 287, 51, 112, 34, 22, u.WHITE, u.TITLE, 2)
	u.progress(float(shop.xp) / shop.MAX_XP, 160, 88, 239, 18, u.GOLD)
	u.txt("No coins needed" if nearby else "Recipe preview", 975, 56, 233, 58, 24, u.PALE)
	for i in MATERIALS.size():
		var key: String = MATERIALS[i]
		var x := 158.0 + 285.0 * i
		u.slab(Rect2(x, 146, 269, 74), INK, 18)
		block(u, key, Vector2(x + 42, 183), 54)
		u.txt(key.capitalize(), x + 84, 146, 106, 74, 26, u.PALE, u.TITLE, 0)
		u.txt(shop.materials.get(key, 0), x + 184, 146, 65, 74, 32, u.WHITE, u.TITLE, 2)
	var recipes: Array = shop.recipes(sim)
	for i in recipes.size():
		_recipe(u, recipes[i], nearby, 158.0 + 285.0 * i)
	var message: String = u.g.encounter_banner
	if message.is_empty():
		message = "Mine for Craft XP. Gear lasts this run." if nearby else shop.rest_hint(sim.player.pos.z)
	var width := 479 if nearby else 839
	u.slab(Rect2(158, 680, width, 62), INK, 16)
	u.paragraph(message, 170, 681, width - 24, 60, 21, u.PALE if u.g.encounter_banner == "" else u.GOLD)
	if nearby:
		u.confirm_deal(Rect2(653, 680, 344, 62), "Make", "Choose a recipe")
	u.btn("close", "Back", 1013, 680, 269, 62, "blue", 24)

static func _recipe(u, recipe: Dictionary, nearby: bool, x: float) -> void:
	var shop = u.g.sim.workshop
	var locked: bool = shop.xp < recipe.xp
	var missing := false
	var y := 428.0
	var card := Rect2(x, 237, 269, 424)
	u.slab(card, Color("153675"), 22)
	_preview(u, recipe, Vector2(x + 134.5, 304))
	u.txt(recipe.name, x + 9, 365, 251, 36, 28)
	u.txt(recipe.detail, x + 9, 397, 251, 27, 18, u.PALE, u.BODY)
	if not recipe.maxed:
		for key: String in recipe.cost:
			var required: int = recipe.cost[key]
			var short := required - int(shop.materials.get(key, 0))
			var color: Color = AMBER if short > 0 else u.GREEN
			missing = missing or short > 0
			u.slab(Rect2(x + 15, y, 239, 39), INK, 10)
			block(u, key, Vector2(x + 38, y + 20), 29)
			u.txt("%d %s" % [required, key.capitalize()], x + 62, y, 112, 39, 20, u.WHITE, u.TITLE, 0)
			u.txt("%d more" % short if short > 0 else "Got it", x + 172, y, 71, 39, 17, color, u.TITLE, 2)
			y += 45.0
	var ready: bool = nearby and not recipe.maxed and not locked and not missing
	var action := "craft_" + str(recipe.id)
	var focus: bool = u.selected == action or u.pointed == action
	var edge: Color = u.GOLD if ready else Color("3674c6")
	var chosen: bool = u.g.deal == action
	u.slab(card, Color.TRANSPARENT, 22, u.WHITE if focus or chosen else edge, 7 if chosen else 3)
	if recipe.maxed:
		var badge := Vector2(x + 134.5, 499)
		u.draw_circle(badge, 32, INK, true, -1, true)
		u.draw_circle(badge, 30, u.GREEN, false, 3, true)
		u.draw_polyline(PackedVector2Array([badge + Vector2(-14, 0), badge + Vector2(-4, 10), badge + Vector2(15, -10)]), u.GREEN, 6, true)
		if recipe.id == "armor" and not u.g.exploring and u.g.sim.player.armor_plates < recipe.tier:
			u.txt("Press E in game.", x + 12, 562, 245, 34, 22, u.GREEN)
			u.txt("Solve a puzzle to refill.", x + 12, 596, 245, 34, 20, u.PALE, u.BODY)
		else:
			u.txt("Quiver full" if recipe.id == "arrows" else "Best gear", x + 20, 578, 229, 58, 24, u.GREEN)
	else:
		var label := "Craft"
		if locked:
			label = "Unlock at %d Craft XP" % recipe.xp
		elif missing:
			label = "Need blocks"
		elif not nearby:
			label = "At a checkpoint"
		u.btn(action, label, x + 16, 578, 237, 59, "gold" if ready else "dark", 24)

## Draw a block in UI design coordinates, including when used on the live HUD.
static func block(u, key: String, center: Vector2, size: float) -> void:
	u.draw_set_transform(u.margin + center, 0.0, Vector2.ONE * (size / 60.0))
	var wood := key == "wood"
	var side := Color("bb7038") if wood else Color("839abc")
	if key in ["copper", "iron"]:
		side = Color("416597")
	var top := Color("ffda85") if wood else Color("c6d9ed")
	_face(u, side, [-26,-15, 0,-2, 0,29, -26,15])
	_face(u, side.darkened(0.35), [0,-2, 26,-15, 26,15, 0,29])
	_face(u, top, [0,-29, 26,-15, 0,-1, -26,-15])
	if wood:
		_face(u, Color("c58337"), [0,-24, 17,-15, 0,-6, -17,-15])
		_face(u, top, [0,-21, 11,-15, 0,-9, -11,-15])
		_face(u, Color("985226"), [0,-18, 5,-15, 0,-12, -5,-15])
		_face(u, Color("7e4221"), [-20,-11, -15,-9, -15,15, -20,12])
		_face(u, Color("ee9f49"), [-10,2, -6,4, -6,25, -10,22])
		_face(u, side, [9,-6, 14,-9, 14,12, 9,15])
	else:
		var ore := Color("ff873b") if key == "copper" else Color("a1f6ff") if key == "iron" else Color("a4b9d1")
		_face(u, ore, [-21,-7, -9,-1, -9,9, -21,3])
		_face(u, ore, [-12,11, -4,15, -4,22, -12,18])
		_face(u, ore.darkened(0.18), [6,4, 20,-4, 20,8, 6,16])
		_face(u, ore, [-13,-16, 0,-23, 12,-17, -1,-10])
		if key != "stone":
			_face(u, Color.WHITE, [-9,-16, 0,-21, 5,-18, -4,-13])
	u.draw_set_transform(u.margin)

# Local coordinates keep the facets of a tool together when tilted or scaled.
static func _face(u, color: Color, coords: Array) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	u.draw_colored_polygon(points, color)

static func _preview(u, recipe: Dictionary, center: Vector2) -> void:
	var metal: Color = u.Kit.ARMOR_TIERS[recipe.tier].blade if recipe.has("tier") else STEEL
	if metal.get_luminance() < 0.1:
		metal = metal.lightened(0.20)
	var light := metal.lightened(0.65)
	var shade := metal.darkened(0.33)
	u.draw_circle(center, 55, INK, true, -1, true)
	u.draw_circle(center, 53, Color("2a63ae"), false, 2, true)
	for offset: Vector2 in [Vector2(-58,-20), Vector2(59,12), Vector2(35,42)]:
		u.draw_set_transform(u.margin + center + offset)
		_face(u, u.GOLD, [0,-10, 2,-2, 8,0, 2,2, 0,10, -2,2, -8,0, -2,-2])
	u.draw_set_transform(u.margin + center, 0.0 if recipe.id == "armor" else 0.74)
	match recipe.id:
		"sword":
			_face(u, metal, [0,-55, 10,-40, 10,17, -10,17, -10,-40])
			_face(u, light, [0,-55, 0,17, -10,17, -10,-40])
			_face(u, shade, [10,-40, 10,17, 7,17, 7,-30])
			_face(u, Color("a34f23"), [-5,18, 5,18, 5,48, -5,48])
			_face(u, u.GOLD, [-26,23, -22,12, 22,12, 26,23, 16,19, -16,19])
			u.draw_circle(Vector2(0, 16), 8, Color("ff9820"))
			u.draw_circle(Vector2(0, 16), 5, u.CYAN)
			u.draw_circle(Vector2(0, 48), 7, u.GOLD)
		"pickaxe":
			_face(u, Color("9b502d"), [-6,-40, 6,-40, 6,53, -6,53])
			_face(u, AMBER, [-6,-40, -1,-40, -1,48, -6,48])
			_face(u, metal, [-48,0, -35,-26, -15,-35, 15,-35, 35,-26, 48,0, 24,-15, 0,-17, -24,-15])
			_face(u, light, [-48,0, -35,-26, -15,-35, 15,-35, 35,-26, 16,-29, -15,-29, -31,-21])
			_face(u, shade, [22,-21, 32,-22, 48,0, 24,-15])
			_face(u, u.GOLD, [-10,-36, 10,-36, 10,-16, -10,-16])
			u.draw_circle(Vector2(0, -26), 5, Color("b8631b"))
		"armor":
			_face(u, metal, [-46,-12, -38,-33, -19,-39, -10,-26, 10,-26, 19,-39, 38,-33, 46,-12, 29,-7, 26,31, 0,42, -26,31, -29,-7])
			_face(u, shade, [0,-26, 10,-26, 19,-39, 38,-33, 46,-12, 29,-7, 26,31, 0,42])
			_face(u, light, [-46,-12, -38,-33, -19,-39, -27,-14])
			_face(u, light, [19,-39, 38,-33, 46,-12, 27,-14])
			_face(u, u.GOLD, [-28,11, 0,21, 28,11, 27,19, 0,29, -27,19])
			_face(u, INK, [-15,-6, 0,-18, 15,-6, 0,12])
			_face(u, u.CYAN, [-9,-6, 0,-13, 9,-6, 0,6])
		"arrows":
			for i in [-1, 1, 0]:
				u.draw_set_transform(u.margin + center + Vector2(0, 8), 0.62 + i * 0.53, Vector2(0.75, 0.96))
				_face(u, AMBER, [-3,-47, 3,-47, 3,35, -3,35])
				_face(u, light, [0,-62, 12,-38, 0,-42, -12,-38])
				_face(u, metal, [0,-62, 12,-38, 0,-42])
				_face(u, u.GREEN, [0,18, 9,27, 9,44, 0,36, -9,44, -9,27])
	u.draw_set_transform(u.margin)
