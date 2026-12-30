extends SceneTree

const Match = preload("res://match.gd")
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
	print("Skybolt workshop: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _swing(m: Match, aim: Vector2) -> void:
	m.player.advance_timers(0.5)
	m.tick(STEP, Vector2.ZERO, false, false, true, false, aim)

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
