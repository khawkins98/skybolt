extends RefCounted

## What the stalls, crafting table and Classroom forge sell, in words. A click selects
## an offer and reads it. Only the confirm button spends gold or materials.
const Kit = preload("actors/kit.gd")
const TIER_KEYS := {"armor": "armor_tier", "sword": "sword_tier", "pickaxe": "pickaxe_tier"}

static func is_offer(id: String) -> bool:
	return id.begins_with("buy_bs_") or id.begins_with("buy_tr_") or id.begins_with("craft_") or id == "forge_armor"

## The screen that shows an offer.
static func page(id: String) -> String:
	if id == "forge_armor":
		return "classroom"
	return "craft" if id.begins_with("craft_") else "stall"

static func _gear(sim, kind: String) -> String:
	var tier := mini(4, int(sim.player.get(TIER_KEYS[kind])) + 1)
	return "%s %s" % [Kit.ARMOR_TIERS[tier].short, kind.capitalize()]

static func _recipe(sim, id: String) -> Dictionary:
	for recipe in sim.workshop.recipes(sim):
		if recipe.id == id.trim_prefix("craft_"):
			return recipe
	return {}

static func name(sim, id: String) -> String:
	if id.begins_with("craft_"):
		return _recipe(sim, id).name
	match id:
		"buy_tr_arrows":
			var count: int = sim.camp.arrow_refill()
			return "%d Arrow%s" % [count, "" if count == 1 else "s"]
		"buy_tr_heart": return "Mended Armor"
		"buy_tr_shield": return "Shield"
		"forge_armor": return _gear(sim, "armor")
	return _gear(sim, id.trim_prefix("buy_bs_"))

static func price(sim, id: String) -> int:
	if id == "forge_armor":
		return sim.camp.blacksmith_price("armor") if sim.mode == "adventure" else sim.FORGE_COST
	if id.begins_with("buy_bs_"):
		return sim.camp.blacksmith_price(id.trim_prefix("buy_bs_"))
	return sim.camp.trader_price(id.trim_prefix("buy_tr_"))

## Anything that cannot be paid for explains itself on the first click.
static func ready(sim, id: String, bank := 0) -> bool:
	if id.begins_with("craft_"):
		return sim.workshop.blocker(sim, _recipe(sim, id)) == ""
	var purse: int = bank if id == "forge_armor" and sim.mode != "adventure" else sim.run_gold
	return purse >= price(sim, id)

## A result without the counts that only make sense on screen.
static func spoken(message: String) -> String:
	return message.get_slice(" (", 0).replace("35s", "35 seconds")

## The words for a button under the pointer. Empty for anything else.
static func speech(sim, id: String) -> String:
	if id.begins_with("quiz_bs_"):
		return "Solve a puzzle to forge %s." % _gear(sim, id.trim_prefix("quiz_bs_"))
	if id == "quiz_tr_arrows":
		return "Solve a puzzle for arrows."
	if id == "quiz_scout_riddle":
		return "Solve a riddle for 25 gold."
	if not is_offer(id):
		return ""
	if not id.begins_with("craft_"):
		var money := "coins" if id == "forge_armor" and sim.mode != "adventure" else "gold"
		return "%s, for %d %s." % [name(sim, id), price(sim, id), money]
	var cost: Dictionary = _recipe(sim, id).cost
	var parts: Array[String] = []
	for material in cost:
		parts.append("%d %s" % [cost[material], material])
	return "%s, for %s." % [name(sim, id), " and ".join(parts)]
