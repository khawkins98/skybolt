extends RefCounted

## Adventure materials belong to this trip. Never mutate the shared track,
## the player's bank, or the costs of the Blacksmith's other offers.
const Kit = preload("res://actors/kit.gd")
const Track = preload("res://track.gd")
const Runner = preload("res://runner.gd")
const MAX_XP := 14
const REST_RADIUS := 12
const REACH := 4.6
const XP_NEEDED := [0, 0, 0, 6, MAX_XP]
const METAL := ["", "stone", "stone", "copper", "iron"]
const COLORS := {"wood": Color("f9a456"), "stone": Color("d3def0"), "copper": Color("ff7b46"), "iron": Color("89edff")}
const NAMES := {"tree": "Tree", "house": "Cottage", "ruin": "Ruins", "pillar": "Pillar", "hedge": "Hedge", "crate": "Crate", "cracked_wall": "Cracked wall"}

var materials := {"wood": 0, "stone": 0, "copper": 0, "iron": 0}
var xp := 0
var damage := {}
var last_hit: Dictionary = {}

func can_craft(m) -> bool:
	if m.player.knocked_out or m.done or not m.active_encounter.is_empty():
		return false
	var z: float = m.player.pos.z
	return m.explore or m.track.is_safe_camp(z) or absf(_rest_offset(z)) <= REST_RADIUS

# Negative Z leads down the road. A positive offset means the stop is ahead.
func _rest_offset(z: float) -> float:
	return z - roundf(z / 100.0) * 100.0

func rest_hint(z: float) -> String:
	var offset := _rest_offset(z)
	var distance := ceili(absf(offset)) - REST_RADIUS
	if distance <= 0:
		return "Press C at a checkpoint to craft."
	var direction := "back" if offset < 0.0 else "ahead"
	return "Go %d m %s along the road. Press C when Bag turns to Craft." % [distance, direction]

func recipes(m) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var p: Runner = m.player
	for key: String in ["sword", "pickaxe", "armor"]:
		var tier: int = p.get(key + "_tier")
		var level := mini(tier + 1, 4)
		var price := {"wood": 2 if key != "pickaxe" else 1}
		price[METAL[level]] = 2 if level <= 2 else 3
		if level > 2:
			price["stone"] = 1
		var benefit := "Hit harder + reach farther" if level != 3 else "Longer reach + strong bow"
		if key == "pickaxe":
			benefit = "Mine in fewer swings"
		elif key == "armor":
			benefit = "Block %d hit%s" % [level, "" if level == 1 else "s"]
			if tier >= 4:
				benefit = "%d / %d plates left" % [p.armor_plates, tier]
		list.append({"id": key, "tier": level, "name": "%s %s" % [Kit.ARMOR_TIERS[level].short, key.capitalize()],
			"cost": price, "xp": XP_NEEDED[level], "maxed": tier >= 4, "detail": benefit})
	var refill := mini(8, m.QUIVER - p.arrows)
	var arrows := "1 Arrow" if refill == 1 else ("%d Arrows" % refill if refill > 0 else "Arrows")
	list.append({"id": "arrows", "name": arrows,
		"cost": {"wood": 1, "stone": 1}, "xp": 0, "maxed": refill <= 0, "detail": "Refill your quiver"})
	return list

## Why a recipe cannot be made right now, or nothing when it can.
func blocker(m, recipe: Dictionary) -> String:
	if not can_craft(m):
		return rest_hint(m.player.pos.z)
	if recipe.maxed:
		return "Your quiver is full!" if recipe.id == "arrows" else "Already at the top tier!"
	if xp < recipe.xp:
		return "Gather blocks for %d more Craft XP." % (recipe.xp - xp)
	for mat in recipe.cost:
		var shortfall: int = recipe.cost[mat] - materials[mat]
		if shortfall > 0:
			var tips := {"wood": "Chop a tree.", "stone": "Look for grey rocks.",
				"copper": "Look for orange rocks past the first village.",
				"iron": "Look for blue seams from Emberwatch onwards."}
			return "Collect %d more %s. %s" % [shortfall, mat, tips[mat]]
	return ""

func craft(m, key: String) -> Dictionary:
	for recipe in recipes(m):
		if recipe.id != key:
			continue
		var reason := blocker(m, recipe)
		if reason != "":
			return {"ok": false, "msg": reason}
		# Use the same equipment and combat rules as the Blacksmith.
		if key == "arrows":
			m.player.arrows = mini(m.QUIVER, m.player.arrows + 8)
			m.cue.emit("anvil_buy", "", m.player)
		else:
			var result: Dictionary = m.buy_blacksmith(key, true)
			if not result.ok:
				return result
		for mat in recipe.cost:
			materials[mat] -= recipe.cost[mat]
		xp += 2
		return {"ok": true, "msg": "Made %s!   +2 Craft XP" % recipe.name}
	return {"ok": false, "msg": "Choose a recipe."}

func strength(b: Dictionary) -> int:
	match b.kind:
		"house": return 5
		"crate", "hedge", "cracked_wall": return 1
		"ruin", "pillar": return 3
	return 4 if b.resource == "iron" else (3 if b.resource == "copper" else 2)

func label(b: Dictionary) -> String:
	return NAMES.get(b.kind, str(b.resource).capitalize() + (" ore" if b.resource in ["iron", "copper"] else ""))

func face(b: Dictionary, pos: Vector3) -> Vector3:
	return Vector3(clampf(pos.x, b.x - b.w * 0.5, b.x + b.w * 0.5),
		b.y + minf(b.h * 0.6, 1.25), clampf(pos.z, b.z - b.d * 0.5, b.z + b.d * 0.5))

func _aim_hit(b: Dictionary, origin: Vector3, ray: Vector3) -> Variant:
	var box := AABB(Vector3(b.x - b.w * 0.5, b.y, b.z - b.d * 0.5), Vector3(b.w, b.h, b.d))
	return box.grow(0.35).intersects_ray(origin, ray)

static func pick_reach(actor: Runner) -> float:
	if actor.pickaxe_tier <= 0 and actor.pickaxe <= 0.0:
		return REACH
	return 4.8 + 0.4 * float(maxi(0, actor.pickaxe_tier - 1))

static func breakable(b: Dictionary, mode: String) -> bool:
	if b.kind == "cracked_wall":
		return mode == "adventure" and b.h <= 4.5
	return b.kind in ["crate", "hedge", "hurdle"] and b.h <= 2.2

static func _reach_for(b: Dictionary, mode: String, tool_reach: float) -> float:
	return tool_reach if tool_reach > REACH and breakable(b, mode) else REACH

# Only the HUD needs this hint. Keep distant blocks out of the swing and
# outline paths, and look only in the cells below the pointer up to treetop height.
func distant_label(m, origin: Vector3, cursor: Vector3) -> String:
	var p: Runner = m.player
	var ray := cursor - origin
	if p.knocked_out or p.away_from_ground > 0.0 or ray.y >= -1.0:
		return ""
	var up := ray / ray.y
	var low := cursor - up
	var high := cursor + up * 10.0
	var bin := Track.BIN_SIZE
	var closest := INF
	var hovered := {}
	for col in range(floori(minf(low.x, high.x) / bin), floori(maxf(low.x, high.x) / bin) + 1):
		for row in range(floori(minf(low.z, high.z) / bin), floori(maxf(low.z, high.z) / bin) + 1):
			for b: Dictionary in m.track.blocks_at(col * bin, row * bin):
				if m.smashed_blocks.has(b.id):
					continue
				var hit: Variant = _aim_hit(b, origin, ray)
				if hit != null and origin.distance_squared_to(hit) < closest:
					closest = origin.distance_squared_to(hit)
					hovered = b
	if not hovered.has("resource"):
		return ""
	var edge := face(hovered, p.pos)
	var reach := _reach_for(hovered, m.mode, pick_reach(p))
	return label(hovered) if p.flat().distance_to(Vector2(edge.x, edge.z)) > reach else ""

# Check the few cells within arm's reach. In the overhead view a tree top
# projects onto ground several metres beyond its trunk, so also try the ray.
func target(m, aim: Vector2, origin := Vector3.ZERO, ray := Vector3.ZERO, pointed_id := -1) -> Dictionary:
	var p: Runner = m.player
	if p.knocked_out or p.away_from_ground > 0.0:
		return {}
	var at := p.flat()
	var best := INF
	var chosen := {}
	var mouse := not ray.is_zero_approx()
	var bin := Track.BIN_SIZE
	var reach := pick_reach(p)
	for col in range(floori((at.x - reach) / bin), floori((at.x + reach) / bin) + 1):
		for row in range(floori((at.y - reach) / bin), floori((at.y + reach) / bin) + 1):
			for b: Dictionary in m.track.blocks_at(col * bin, row * bin):
				if not b.has("resource") or m.smashed_blocks.has(b.id) or b.y > p.pos.y + 2.2 or b.y + b.h < p.pos.y - 0.6:
					continue
				var hit := face(b, p.pos)
				var offset := Vector2(hit.x, hit.z) - at
				var gap := offset.length()
				if gap > _reach_for(b, m.mode, reach):
					continue
				var dot := offset.normalized().dot(aim)
				var score := gap + (1.0 - dot) * 3.0
				if mouse:
					if _aim_hit(b, origin, ray) != null:
						score = -10.0 + gap
				elif b.id == pointed_id:
					score = -10.0 + gap
				if score >= best or (score >= 0.0 and dot < 0.45 and not is_zero_approx(gap)):
					continue
				if not m._has_los(at, at + offset):
					continue
				best = score
				chosen = b
	return chosen

func strike(m, b: Dictionary) -> void:
	var p: Runner = m.player
	var amount := maxi(1, p.pickaxe_tier)
	damage[b.id] = int(damage.get(b.id, 0)) + amount
	var hit := face(b, p.pos)
	var aim := Vector2(hit.x, hit.z) - p.flat()
	var tool := p.held_kind()
	if p.pickaxe_tier > 1 or (b.resource != "wood" and (p.pickaxe_tier > 0 or p.pickaxe > 0.0)):
		tool = "pickaxe"
	p.begin_swing(tool, 0.34, aim)
	last_hit = b
	m.cue.emit("mine", "", p)
	if damage[b.id] < strength(b):
		return
	m.smashed_blocks[b.id] = true
	m.smashed_count += 1
	m.recent_smashes.append(hit)
	collect(m, b)

# The existing walk-through pickaxe breaks use this same payout.
func collect(m, b: Dictionary) -> void:
	damage.erase(b.id)
	var count := 4 if b.kind == "house" else (1 if b.kind in ["hedge", "crate"] else 2)
	materials[b.resource] += count
	xp += 1
	last_hit = b
	m.cue.emit("gather", "+%d %s   +1 Craft XP" % [count, b.resource], m.player)
