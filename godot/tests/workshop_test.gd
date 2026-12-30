extends SceneTree

const Match = preload("res://match.gd")
const AdventureMobs = preload("res://adventure_mobs.gd")
const Track = preload("res://track.gd")
const STEP := 1.0 / 60.0
var checks := 0
var errors := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _init() -> void:
	for seed_id in [7, 1248]:
		var t := Track.new("adventure", seed_id)
		_starter(t)
		_upgrades(t)
		_field(t)
		_progression(t)
		if seed_id == 1248:
			_reach_hint(t)
			_targeting(t)
			_trunk_cover(t)
	print("Skybolt workshop: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _swing(m: Match, aim: Vector2) -> void:
	m.player.advance_timers(0.5)
	m.tick(STEP, Vector2.ZERO, false, false, true, false, aim)

func _reach_hint(t: Track) -> void:
	var m := Match.new(t)
	var shop := m.workshop
	# Aiming at the starter canopy puts the ground cursor behind the trunk.
	var camera := Vector3(19.5, 27.4, -3.0)
	var cursor := Vector3(-9.77, 0.5, -35.80)
	var ray := (cursor - camera).normalized()
	check(shop.distant_label(m, camera, cursor) == "Tree", "Explain the first out-of-reach swing over the canopy")
	check(shop.target(m, Vector2.LEFT, camera, ray).is_empty(), "A distant hint cannot extend mining reach")
	check(shop.distant_label(m, camera, Vector3(7.2, 0.5, -33)) == "Stone", "Pointing at the far rock also prompts a step")
	check(shop.distant_label(m, camera, Vector3(0, 0.5, -40)) == "", "No prompt over empty ground")
	check(shop.distant_label(m, camera, Vector3(12.6, 0.5, -65)) == "", "The permanent village well has no harvest prompt")
	m.player.pickaxe_tier = 2
	m.teleport(-1.0, -33)
	check(shop.target(m, Vector2.LEFT, camera, ray).is_empty() and shop.distant_label(m, camera, cursor) == "Tree", "A pick's extra reach does not apply to trees")
	m.teleport(-4.3, -33.0)
	var tree := shop.target(m, Vector2.LEFT, camera, ray)
	check(tree.get("kind") == "tree" and shop.distant_label(m, camera, cursor) == "", "Walking into reach replaces the hint with a harvest target")
	if tree.is_empty():
		return
	m.smashed_blocks[tree.id] = true
	m.teleport(0, -30)
	check(shop.distant_label(m, camera, cursor) == "", "A removed tree no longer prompts a step")
	camera = Vector3(19.5, 27.4, -33)
	cursor = Vector3(-7.5, 0.5, -60)
	ray = (cursor - camera).normalized()
	m.teleport(-1.0, -60)
	check(shop.target(m, Vector2.LEFT, camera, ray).is_empty() and shop.distant_label(m, camera, cursor) == "Crate", "Outside pick reach, step closer")
	m.teleport(-1.3, -60)
	var crate := shop.target(m, Vector2.LEFT, camera, ray)
	check(crate.get("kind") == "crate" and shop.distant_label(m, camera, cursor) == "", "The crate highlights at the pick's longer reach")
	if not crate.is_empty():
		m._manual_swing(m.player, Vector2.LEFT, crate.id, true)
		check(m.smashed_blocks.has(crate.id), "A held swing breaks the highlighted crate")

func _targeting(t: Track) -> void:
	var m := Match.new(t)
	m.teleport(-5.95, -33)
	check(m.workshop.target(m, Vector2.RIGHT).is_empty(), "Even touching a tree, aiming away leaves it alone")
	m.teleport(-8.5, -55)
	var rock := m.workshop.target(m, Vector2.DOWN)
	_swing(m, Vector2.DOWN)
	check(rock.get("kind") == "rubble" and m.workshop.damage.get(rock.id) == 1, "The highlighted rock takes the swing")
	check(m.smashed_blocks.is_empty() and m.workshop.xp == 0, "A crate behind the player stays intact")

	m.teleport(-5.0, -270.0)
	var tree := m.workshop.target(m, Vector2.LEFT)
	check(tree.get("kind") == "tree", "A tree stands between the sword and the enemy")
	if tree.is_empty():
		return
	var mob := m.runners[9]
	mob.reset_to(t.ground(-9.5, -270.0))
	var health := mob.hp
	check(not m.sword_can_hit(m.player, mob, Vector2.LEFT), "A solid tree blocks sword targeting")
	m.player.advance_timers(0.5)
	m._manual_swing(m.player, Vector2.LEFT)
	check(mob.hp == health and m.workshop.damage.get(tree.id) == 1, "A swing against cover hits the tree, not the enemy")
	m.player.advance_timers(0.5)
	m._manual_swing(m.player, Vector2.LEFT, tree.id, true)
	check(m.sword_can_hit(m.player, mob, Vector2.LEFT), "Felling the tree opens the line of attack")
	m.player.advance_timers(0.5)
	m.tick(STEP, Vector2.ZERO, false, false, false, false, Vector2.LEFT, tree.id)
	check(mob.hp == health and m.player.swing <= 0.0, "A mining hold cannot auto-attack a newly exposed enemy")

func _starter(t: Track) -> void:
	var m := Match.new(t)
	var bag := m.workshop
	var p := m.player
	var start_gold := m.run_gold
	check(bag.can_craft(m) and not bag.craft(m, "sword").ok, "The starting village has recipes but no free gear")
	m.teleport(-4.3, -33)
	var tree := bag.target(m, Vector2.LEFT)
	check(tree.get("kind") == "tree" and tree.get("resource") == "wood", "The first tree is within reach")
	if tree.is_empty():
		return
	check(bag.target(m, Vector2.RIGHT).is_empty(), "A swing directed away from the tree misses")
	p.pickaxe_tier = 0
	_swing(m, Vector2.LEFT)
	check(p.swing_kind == "sword" and bag.damage.get(tree.id) == 1, "A sword can start a cut without a pick")
	check(not m._can_enter(p, tree.x, tree.z) and bag.xp == 0, "One swing leaves the tree standing")
	_swing(m, Vector2.LEFT)
	check(m.smashed_blocks.has(tree.id) and bag.materials.wood == 2 and bag.xp == 1, "Felling the tree gives wood and crafting XP once")
	check(m._can_enter(p, tree.x, tree.z), "Felling a tree opens a path")
	m.teleport(tree.x, tree.z)
	check(p.flat().distance_to(Vector2(tree.x, tree.z)) < 0.1, "Travel through the former trunk")
	_swing(m, Vector2.LEFT)
	check(bag.materials.wood == 2 and bag.xp == 1, "The same tree cannot be farmed again")
	m.teleport(4.0, -33)
	p.sword_tier = 0
	for i in 2:
		_swing(m, Vector2.RIGHT)
	check(bag.materials.stone == 2 and bag.xp == 2, "Stone can be mined empty-handed")
	p.sword_tier = 1
	check(bag.craft(m, "sword").ok and p.sword_tier == 2, "Starter materials forge a stronger sword")
	check(bag.xp == 4 and bag.materials.wood == 0 and bag.materials.stone == 0, "Crafting spends the exact ingredients and adds XP")
	check(m.run_gold == start_gold and m.coins == 0, "Materials and coins stay separate")
	var fresh := Match.new(t)
	check(not fresh._can_enter(fresh.player, tree.x, tree.z) and fresh.workshop.xp == 0, "Shared seeded tracks do not share harvesting or XP")

func _trunk_cover(t: Track) -> void:
	# Both runners are in melee range on opposite sides of a narrow trunk.
	var m := Match.new(t)
	m.teleport(85.41, -269.97)
	m.player.safe = 0.0
	var mob := m.runners[9]
	mob.reset_to(t.ground(83.16, -269.97))
	mob.spawn_fade = 0.0
	var tree := m.workshop.target(m, Vector2.LEFT)
	check(tree.get("kind") == "tree" and m._can_enter(mob, mob.pos.x, mob.pos.z), "Reach both sides of the thin tree")
	if tree.is_empty():
		return
	AdventureMobs._duel(m, mob, STEP)
	check(mob.windup == 0.0, "The zombie cannot start a blow through a tree")
	mob.windup = STEP
	mob.windup_at = m.player.id
	AdventureMobs._duel(m, mob, STEP)
	check(m.player.hp == m.player.max_hp, "Duck behind a tree during the wind-up to block a blow")
	var hp := mob.hp
	m.shoot(Vector2.LEFT)
	m._update_shots(STEP)
	check(mob.hp == hp and m.shots.size() == 1 and m.shots[0].stuck, "A point-blank arrow lodges in the tree")
	m.player.advance_timers(0.5)
	m.player.pickaxe_tier = 2
	m._manual_swing(m.player, Vector2.LEFT)
	m._update_shots(STEP)
	check(m.smashed_blocks.has(tree.id) and m.shots.is_empty(), "An embedded arrow disappears with its tree")
	mob.advance_timers(0.5)
	AdventureMobs._duel(m, mob, STEP)
	check(mob.windup > 0.0, "Clearing the trunk lets the zombie start attacking")

func _upgrades(t: Track) -> void:
	var m := Match.new(t)
	var bag := m.workshop
	var p := m.player
	for key in bag.materials:
		bag.materials[key] = 50
	check(bag.craft(m, "pickaxe").ok and p.pickaxe_tier == 2, "Craft a mining upgrade")
	m.teleport(-4.3, -33)
	_swing(m, Vector2.LEFT)
	check(bag.materials.wood == 51, "The upgraded pick takes one swing to fell a tree")
	var stock := bag.materials.duplicate()
	check(not bag.craft(m, "pickaxe").ok and bag.materials == stock, "A locked upgrade spends nothing")
	bag.xp = 6
	check(bag.craft(m, "pickaxe").ok and bag.materials.copper == 47 and p.pickaxe_tier == 3, "Copper makes the next tool")
	check(not bag.craft(m, "pickaxe").ok, "Iron tier awaits the next XP milestone")
	bag.xp = bag.MAX_XP
	check(bag.craft(m, "pickaxe").ok and bag.materials.iron == 47 and p.pickaxe_tier == 4, "Iron makes the top tool")
	check(bag.craft(m, "armor").ok and p.armor_plates == 1, "New armor is equipped")
	p.arrows = m.QUIVER - 1
	check(bag.craft(m, "arrows").ok and p.arrows == m.QUIVER, "Never overfill a quiver")
	stock = bag.materials.duplicate()
	check(not bag.craft(m, "pickaxe").ok and not bag.craft(m, "arrows").ok and not bag.craft(m, "coins").ok and stock == bag.materials, "Full or unknown recipes are safe")
	m.teleport(0.0, -250)
	check(not bag.can_craft(m) and not bag.craft(m, "sword").ok and stock == bag.materials, "Between checkpoints recipes are previews")
	m.teleport(0.0, -301)
	check(bag.can_craft(m), "A rally point allows crafting")
	m.teleport(0.0, -250)
	m.explore = true
	check(bag.can_craft(m), "Free roam allows crafting anywhere")

func _field(t: Track) -> void:
	var m := Match.new(t)
	m.explore = true
	m.runners.resize(1)
	for resource in ["copper", "iron"]:
		var x := -8.2 if resource == "copper" else 8.2
		var z := -224.0 if resource == "copper" else -624.0
		m.teleport(x * 0.65, z)
		var aim := Vector2(signf(x), 0.0)
		var ore := m.workshop.target(m, aim)
		check(ore.get("resource") == resource, "Reach the first " + resource + " from the road")
		for i in 4:
			_swing(m, aim)
		check(m.workshop.materials[resource] == 2, "Mine a vein of " + resource)
	for b: Dictionary in t.blocks:
		if b.kind == "house" and absf(b.x) > 40.0:
			m.teleport(b.x, b.z + b.d * 0.5 + 2.0)
			for i in 5:
				_swing(m, Vector2.UP)
			check(m.smashed_blocks.has(b.id) and m.workshop.materials.wood == 4 and m._can_enter(m.player, b.x, b.z), "Dismantle an unstaffed cottage to open an alley")
			return
	check(false, "Expected at least one cottage")

# Follow the open road on foot, spending only what we actually mine.
func _progression(t: Track) -> void:
	var m := Match.new(t)
	m.runners.resize(1)
	_gather(m, -4, -33, "wood")
	_gather(m, 4, -33, "stone")
	_make_sword(m, 2)
	_gather(m, -4, -50, "stone")
	_gather(m, 4, -50, "wood")
	_gather(m, -4, -224, "copper")
	_gather(m, -4, -270, "wood")
	_gather(m, -4, -424, "copper")
	_walk(m, Vector2(0, -500))
	_make_sword(m, 3)
	_gather(m, -4, -624, "copper")
	_gather(m, 4, -624, "iron")
	_gather(m, 4, -824, "iron")
	_walk(m, Vector2(0, -900))
	_make_sword(m, 4)
	check(m.workshop.xp == 16 and m.player.resets == 0, "Ten harvests and three swords in one trip")

func _walk(m: Match, point: Vector2) -> void:
	for step in 1600:
		var offset := point - m.player.flat()
		if offset.length() < 0.3:
			return
		m.tick(STEP, offset.normalized(), false, false)
		if not m.active_encounter.is_empty():
			m.encounter_correct()
	check(false, "Could not reach %s from %s" % [point, m.player.flat()])

func _gather(m: Match, x: float, z: float, material: String) -> void:
	_walk(m, Vector2(x, z))
	var aim := Vector2(signf(x), 0.0)
	var node := m.workshop.target(m, aim)
	check(node.get("resource") == material, "Find %s at %s on world %d" % [material, m.player.flat(), m.track.variant])
	if node.is_empty():
		return
	for frame in 100:
		m.tick(STEP, Vector2.ZERO, false, false, frame == 0, false, aim, node.id)
		if m.smashed_blocks.has(node.id):
			return
	check(false, "Held mining did not clear %s" % material)

func _make_sword(m: Match, tier: int) -> void:
	var gold := m.run_gold
	var coins := m.coins
	var result := m.workshop.craft(m, "sword")
	check(result.ok and m.player.sword_tier == tier, "Craft tier %d at %s. %s" % [tier, m.player.flat(), result.msg])
	check(m.run_gold == gold and m.coins == coins, "Crafting preserves the player's earnings")
