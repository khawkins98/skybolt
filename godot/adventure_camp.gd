extends RefCounted

## Adventure stalls, equipment prices and the safe area around each village.
## Each round starts with a new player, a fresh set of riddles and no cooldown.
const Match = preload("res://match.gd")
const Runner = preload("res://runner.gd")
const Kit = preload("res://actors/kit.gd")
const SHIELD_SECONDS := 35.0

var scout_riddles_done: Dictionary = {}
var _stall_cooldown_id := -1
var player: Runner

func _init(hero: Runner) -> void:
	player = hero

func blacksmith_price(kind: String) -> int:
	match kind:
		"armor":
			if player.armor_tier >= 4:
				return 0
			return [15, 25, 40, 60][clampi(player.armor_tier, 0, 3)]
		"sword":
			if player.sword_tier >= 4:
				return 0
			return [20, 35, 55][clampi(maxi(0, player.sword_tier - 1), 0, 2)]
		"pickaxe":
			if player.pickaxe_tier >= 4:
				return 0
			return [15, 30, 50][clampi(maxi(0, player.pickaxe_tier - 1), 0, 2)]
	return 0

func buy_blacksmith(m: Match, kind: String, free_from_puzzle := false) -> Dictionary:
	if kind not in ["armor", "sword", "pickaxe"]:
		return {"ok": false, "reason": "unknown", "kind": kind, "msg": "Unknown upgrade!"}
	var current_tier := player.armor_tier if kind == "armor" else (player.sword_tier if kind == "sword" else player.pickaxe_tier)
	if current_tier >= 4:
		return {"ok": false, "reason": "maxed", "tier": 4, "kind": kind, "msg": "Already at max tier!"}
	var price := blacksmith_price(kind)
	if not free_from_puzzle and m.run_gold < price:
		return {"ok": false, "reason": "gold", "price": price, "kind": kind, "msg": "Need %d Run Gold! Or try a Free Forge puzzle." % price}
	if not free_from_puzzle:
		m.run_gold -= price
	var new_tier := current_tier
	var label := ""
	var msg := ""
	match kind:
		"armor":
			var res := m.upgrade_runner_armor(player)
			new_tier = player.armor_tier
			label = str(res.name)
			msg = "Forged %s!" % label
		"sword":
			player.sword_tier = mini(4, player.sword_tier + 1)
			new_tier = player.sword_tier
			label = "%s Sword" % str(Kit.ARMOR_TIERS[clampi(new_tier, 0, 4)].short)
			msg = ("Forged %s! Longer reach!" if new_tier == 3 else "Forged %s! Hits harder, reaches further!") % label
		"pickaxe":
			player.pickaxe_tier = mini(4, player.pickaxe_tier + 1)
			new_tier = player.pickaxe_tier
			label = "%s Pickaxe" % str(Kit.ARMOR_TIERS[clampi(new_tier, 0, 4)].short)
			msg = "Forged %s! Smash walls even faster!" % label
	m.cue.emit("anvil_buy", msg, player)
	return {"ok": true, "tier": new_tier, "kind": kind, "name": label, "msg": msg}

func trader_price(kind: String) -> int:
	match kind:
		"arrows":
			return 12
		"heart":
			return 15
		"shield":
			return 18
	return 0

func shield_full(m: Match) -> bool:
	return ceili(m.boosts.shield) >= SHIELD_SECONDS

func arrow_refill() -> int:
	return clampi(Match.QUIVER - player.arrows, 0, 10)

func buy_trader(m: Match, kind: String, free_from_puzzle := false) -> Dictionary:
	if kind not in ["arrows", "heart", "shield"]:
		return {"ok": false, "reason": "unknown", "kind": kind, "msg": "Unknown item!"}
	if kind == "arrows" and arrow_refill() == 0:
		return {"ok": false, "reason": "full", "msg": "Your quiver is already full!"}
	# Villages refill hearts for free, so this card mends armor instead.
	if kind == "heart" and player.armor_tier == 0:
		return {"ok": false, "reason": "locked", "msg": "Visit the Blacksmith for some armor first!"}
	if kind == "heart" and player.armor_plates >= player.armor_tier:
		return {"ok": false, "reason": "full", "msg": "Your armor is already as good as new!"}
	if kind == "shield" and shield_full(m):
		return {"ok": false, "reason": "full", "msg": "Your shield is already fully charged!"}
	var price := trader_price(kind)
	if not free_from_puzzle and m.run_gold < price:
		return {"ok": false, "reason": "gold", "price": price, "kind": kind, "msg": "Need %d Run Gold!" % price}
	if not free_from_puzzle:
		m.run_gold -= price
	var label := ""
	var msg := ""
	match kind:
		"arrows":
			var amount := arrow_refill()
			player.arrows += amount
			label = "Arrows (+%d)" % amount
			msg = "Got %d arrow%s! (%d/%d)" % [amount, "" if amount == 1 else "s", player.arrows, Match.QUIVER]
		"heart":
			player.armor_plates = player.armor_tier
			label = "Mended Armor"
			msg = "Armor mended! It blocks %d hit%s." % [player.armor_plates, "" if player.armor_plates == 1 else "s"]
		"shield":
			m.boosts.shield = SHIELD_SECONDS
			label = "Shield Bubble (%ds)" % SHIELD_SECONDS
			msg = "Shield Bubble ready for %ds!" % SHIELD_SECONDS
	m.cue.emit("anvil_buy", msg, player)
	return {"ok": true, "kind": kind, "name": label, "msg": msg}

func complete_scout_riddle(m: Match, camp: int) -> int:
	if scout_riddles_done.has(camp):
		return 0
	scout_riddles_done[camp] = true
	m.run_gold += 25
	m.cue.emit("villager", "Scout riddle solved! +25 Run Gold!", player)
	return 25

func update(m: Match) -> void:
	if not m.track.is_safe_camp(player.pos.z):
		_stall_cooldown_id = -1
		return
	player.hp = player.max_hp
	player.slow_timer = 0.0
	player.arrows = maxi(player.arrows, Match.FULL_START)
	m._revive_all_mates()
	for i in range(1, mini(m.squad, m.runners.size())):
		m.runners[i].hp = m.runners[i].max_hp
	if _stall_cooldown_id != -1 and m.active_stall.is_empty():
		var found := false
		var search_list: Array = m.track.npcs if not m.track.npcs.is_empty() else m.track.npcs_near(player.pos.z)
		for npc in search_list:
			if int(npc.get("id", -1)) == _stall_cooldown_id:
				var npos: Vector3 = npc.get("pos", Vector3.ZERO)
				if player.flat().distance_to(Vector2(npos.x, npos.z)) > 4.5:
					_stall_cooldown_id = -1
				found = true
				break
		if not found:
			_stall_cooldown_id = -1
	if not m.explore and m.active_stall.is_empty() and m.active_encounter.is_empty() and not player.knocked_out:
		for npc in m.track.npcs_near(player.pos.z):
			var nid := int(npc.get("id", -1))
			if nid == _stall_cooldown_id:
				continue
			var npos: Vector3 = npc.get("pos", Vector3.ZERO)
			if player.flat().distance_squared_to(Vector2(npos.x, npos.z)) <= 3.2 * 3.2:
				m.active_stall = npc.duplicate(true)
				_stall_cooldown_id = nid
				m.cue.emit("stall_open", "", player)
				break
