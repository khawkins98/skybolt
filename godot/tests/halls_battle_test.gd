extends SceneTree

const Match = preload("../match.gd")
const Track = preload("../track.gd")

var checks := 0
var errors := 0

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _initialize() -> void:
	for visit in [1, 3]:
		for world in range(1200, 1232):
			_escape(_visit(world, visit), world)
		_fight(_visit(1259, visit))
		_defend(_visit(1248, visit))
		_corner(_visit(1267, visit))
	print("Skybolt hallway battles: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _visit(world: int, visit: int) -> Match:
	var m := Match.new(Track.new("halls", world))
	var h := m.halls
	_check(h.battle.kind == "" and m.player.held_kind() == "sword", "Start quietly with sword in hand")
	for i in visit:
		h.route.answer(true)
	h._enter("jump")
	_check(h.battle.kind == ("bramble" if visit == 1 else "zombie"), "Alternate the two guests")
	m.tick(1.0, Vector2.ZERO, false, false)
	_check(not h.battle.active, "No ambush while reading")
	return m

func _escape(m: Match, world: int) -> void:
	var h := m.halls
	var b := h.battle
	var saw := false
	var crossed := false
	for i in 200:
		h.assist(true, false)
		m.tick(0.1, Vector2.ZERO, false, false)
		saw = saw or b.in_reach
		crossed = crossed or (b.active and not h.clear_at(b.pos, b.RADIUS))
		if h.near_door >= 0:
			break
	_check(saw, "Guided walk gets a chance to fight in %d" % world)
	_check(h.near_door >= 0 and not crossed, "Even a pacifist can escape without clipping walls")
	_check(m.player.hp == m.player.max_hp and h.finds.gems == 0, "No damage or free gem")

func _meet(m: Match) -> void:
	var h := m.halls
	for i in 150:
		h.assist(true, false)
		m.tick(0.05, Vector2.ZERO, false, false)
		if h.battle.in_reach:
			break
	h.assist(false, false)
	m.tick(0.65, Vector2.ZERO, false, false)
	_check(h.battle.in_reach, "Encounter is in reach")

func _fight(m: Match) -> void:
	_meet(m)
	var h := m.halls
	var b := h.battle
	var coins := m.coins
	_check(b.swing(h, m) and m.player.swing_kind == "sword", "Play the same swing in both cameras")
	_check(not b.swing(h, m), "Click spam cannot stack attacks")
	m.tick(0.05, Vector2.ZERO, false, false)
	_check(b.hp == b.max_hp, "Sword is drawing back")
	m.tick(0.1, Vector2.ZERO, false, false)
	_check(b.hp == b.max_hp - 1 and b.hurt > 0 and b.windup == 0, "One contact interrupts the attack")
	m.tick(0.2, Vector2.ZERO, false, false)
	h.finds.blade = 3
	b.swing(h, m)
	m.tick(0.2, Vector2.ZERO, false, false)
	_check(not b.active and b.vanish > 0 and h.finds.gems == 1 and m.coins == coins, "One gem for a win")
	m.tick(1.0, Vector2.UP, false, false)
	_check(b.vanish == 0 and not b.active and h.finds.gems == 1, "The same guest never respawns")

func _defend(m: Match) -> void:
	m.halls.finds.armour = 1
	_meet(m)
	var h := m.halls
	for i in 100:
		m.tick(0.05, Vector2.ZERO, false, false)
		if h.finds.armour == 0:
			break
	_check(h.finds.armour == 0 and h.slow == 0, "Armour blocks a hit")
	for i in 100:
		m.tick(0.05, Vector2.ZERO, false, false)
		if h.battle.slowed:
			break
	_check(h.battle.slowed and h.slow > 0, "Without armour a tag briefly slows you")
	m.tick(1.5, Vector2.ZERO, false, false)
	_check(not h.battle.slowed and h.slow == 0 and m.player.hp == m.player.max_hp, "Speed fully recovers")

func _corner(m: Match) -> void:
	_meet(m)
	var h := m.halls
	var b := h.battle
	for wall in h.plan.walls:
		var corner := h.plan.center(wall) + Vector3(2.5, 0, 2.5)
		if not h.clear_at(corner + Vector3(1, 0, 1), 0.7):
			continue
		var a := corner + Vector3(0.75, 0, -1.5)
		var c := corner + Vector3(-1.5, 0, 0.75)
		if not h.clear_at(a, 0.7) or not h.clear_at(c, 0.7) or h.plan.line_clear(a, c):
			continue
		m.player.pos = a
		b.pos = c
		b.windup = 0.96
		b.swing(h, m)
		m.tick(0.15, Vector2.ZERO, false, false)
		_check(b.hp == b.max_hp and not b.slowed and not b.in_reach, "Neither can hit through a corner")
		m.tick(3.0, Vector2.ZERO, false, false)
		_check(b.seen and b.in_reach, "Guest can actually round a corner")
		return
	_check(false, "Test needs an accessible corner")
