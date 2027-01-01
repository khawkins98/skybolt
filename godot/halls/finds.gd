extends RefCounted

## The satchel belongs to this run. The shop can spend maze coins and gems
## only. It never sees the learner's profile.
const Plan = preload("plan.gd")
const NAMES := {"chest": "Chest", "trader": "Trader", "sage": "Riddle", "echo": "Back door"}
const ACTIONS := {"chest": "Open chest", "trader": "Trade", "sage": "Try a riddle", "echo": "Go back?"}
const CHARMS := ["Sun", "Moon", "Star"]
const PRICES := [0, 5, 4, 3, 0]

var chest := false
var chest_pos := Vector3.ZERO
var lid := 0.0
var villager := ""
var villager_pos := Vector3.ZERO
var solved := false
var gems := 0
var blade := 1
var armour := 0
var potions := 0
var charms: Array[String] = []
var riddle := 0
var hint := false
var echo := false
var in_echo := false
var used_echo := false
var message := ""
## The last chest prize as a sentence, for the first pickup of its kind.
var story := ""
var nearby := ""
var target := ""
var _home := Vector3.ZERO
var _phase := 0.0
var _loot := 0
var _prize := 0

func enter(halls, returning: bool) -> void:
	var plan: Plan = halls.plan
	var index: int = halls.opened
	target = ""
	nearby = ""
	solved = false
	hint = false
	message = ""
	_phase = 0.0
	lid = 0.0
	chest = false
	villager = ""
	in_echo = returning
	echo = not used_echo and index > 0 and not plan.finale
	if plan.finale:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([plan.seed_value, "satchel"])
	riddle = rng.randi_range(0, 2)
	_prize = rng.randi_range(0, CHARMS.size() - 1)
	chest = returning or index % 2 == 0
	if index % 4 == 2:
		villager = "trader"
	elif returning or (index > 0 and index % 4 == 0):
		villager = "sage"
	if not chest and villager == "":
		return
	_loot = 2 if returning else mini(2, index >> 1)
	# Keep the introductory chest in view, clear of the straight run.
	if index == 0:
		chest_pos = plan.spawn + Vector3(1.48, 0, -plan.cell)
		return
	# Allow room for the merchant to wander without letting the door
	# intercept E. The same applies to the back arch behind the spawn.
	var spots := PackedVector3Array()
	for y in range(1, plan.size - 1):
		for x in range(1, plan.size - 1):
			var tile := Vector2i(x, y)
			var pos := plan.center(tile)
			if plan.walls.has(tile) or plan.treasures.has(pos) or plan.near_door(pos, 3.5):
				continue
			if pos.distance_to(plan.spawn) > plan.cell and pos.distance_to(plan.echo_pos()) >= 8.5:
				spots.append(pos)
	if chest:
		var slot := rng.randi_range(0, spots.size() - 1)
		chest_pos = spots[slot]
		spots.remove_at(slot)
	if villager != "":
		_home = spots[rng.randi_range(0, spots.size() - 1)]
		villager_pos = _home

func targets() -> Array[String]:
	var options: Array[String] = []
	if chest and lid == 0.0:
		options.append("chest")
	if villager != "" and not solved:
		options.append(villager)
	if echo:
		options.append("echo")
	return options

func next_target() -> String:
	var options := targets()
	var i := options.find(target) + 1
	if options.size() > 1:
		return options[i % options.size()]
	return options[i] if i < options.size() else ""

func point(plan: Plan, key: String) -> Vector3:
	match key:
		"echo": return plan.echo_pos()
		"chest": return chest_pos
	return villager_pos

func trail(plan: Plan, pos: Vector3) -> PackedVector3Array:
	var goal := point(plan, target)
	# The arch sits on a wall boundary. Route to the walkable side.
	var path := plan.path_to_point(pos, goal + Vector3.FORWARD if target == "echo" else goal)
	path.append(goal)
	return path

func tick(plan: Plan, pos: Vector3, dt: float) -> void:
	if lid > 0.0:
		lid = minf(1.0, lid + dt * 2.8)
	pos.y = 0.0
	if villager != "" and pos.distance_squared_to(villager_pos) > 16.0:
		_phase += dt
		villager_pos = _home + Vector3(sin(_phase), 0, 0.64 * sin(1.8 * _phase))
	nearby = ""
	var best := 3.15 * 3.15
	if chest and lid == 0.0:
		best = _consider(plan, pos, "chest", best)
	if villager != "" and not solved:
		best = _consider(plan, pos, villager, best)
	if echo:
		_consider(plan, pos, "echo", best)

func _consider(plan: Plan, pos: Vector3, key: String, best: float) -> float:
	var at := point(plan, key)
	var d := pos.distance_squared_to(at)
	if d > best and (key != target or d > 3.15 * 3.15):
		return best
	if key == "echo":
		at += Vector3.FORWARD * 0.1
	if not plan.line_clear(pos, at):
		return best
	nearby = key
	return -1.0 if key == target else d

func open(m) -> void:
	if nearby != "chest" or lid > 0.0 or not chest:
		return
	lid = 0.01
	nearby = ""
	gems += 1
	var prize := ""
	var kind: String = ["sword", "armour", "charm"][_loot]
	match _loot:
		0:
			blade = 2
			m.coins += 5
			prize = "Gold sword   +1 gem   +5 coins"
			story = "You got a gold sword, a gem and 5 coins!"
		1:
			armour += 2
			potions += 1
			prize = "Armour   +1 potion   +1 gem"
			story = "You got armour, a gem and a speed potion!"
		2:
			var held := charms.size()
			prize = "%s   +1 gem" % award_charm(m)
			story = "You got a gem and 5 coins!"
			if charms.size() > held:
				story = "You got the %s charm, a gem and 5 coins!" % charms.back()
	m.cue.emit("hall_chest_" + kind, prize, m.player)

func award_charm(m) -> String:
	m.coins += 5
	for i in CHARMS.size():
		var kind: String = CHARMS[(_prize + i) % CHARMS.size()]
		if not charms.has(kind):
			charms.append(kind)
			return "%s charm!   +5 coins" % kind
	return "Charm set!   +5 coins"

func drink(m) -> void:
	if potions <= 0 or m.halls.plan.finale or m.halls.opening >= 0:
		return
	potions -= 1
	m.player.rush += 12.0
	m.player.slow_timer = 0.0
	m.cue.emit("pad", "Fast feet!", m.player)

func offer(index: int, coins: int) -> String:
	if index == 0 and gems < 1:
		return "Find a gem in a chest"
	if index == 1 and blade >= 3:
		return "Best sword equipped"
	if index == 4:
		if charms.size() == CHARMS.size():
			return "All charms found"
		if gems < 2:
			return "Need 2 gems"
	if coins < PRICES[index]:
		var short: int = PRICES[index] - coins
		return "Need %d more coin%s" % [short, "" if short == 1 else "s"]
	return ""

func trade(m, index: int) -> bool:
	if nearby != "trader" or index < 0 or index >= PRICES.size():
		return false
	message = offer(index, m.coins)
	if message != "":
		return false
	m.coins -= PRICES[index]
	match index:
		0:
			gems -= 1
			m.coins += 5
			message = "Sold a gem for 5 coins"
		1:
			blade += 1
			message = "Stronger sword equipped!"
		2:
			armour += 2
			message = "Armour blocks two hits"
		3:
			potions += 1
			message = "Press R to run faster"
		4:
			gems -= 2
			message = award_charm(m)
	return true
