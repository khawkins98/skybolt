extends RefCounted

## An Adventure Mode friend with a mind of its own. It stays in the player's
## neighbourhood, not at their heel, and keeps choosing what to do next: fight,
## gather coins, point out treasure, stroll or stop for a look around.
## The match (m) still owns movement, collisions, damage and rewards.
const AdventureMobs = preload("res://adventure_mobs.gd")
const BotRoute = preload("res://bot_route.gd")
const Runner = preload("res://runner.gd")
const Track = preload("res://track.gd")

const ROAM := 14.0    # A stroll ends within this distance of the player.
const REACH := 23.0   # A fight, coin or chest can lead this far away.
const LEASH := 26.0   # Further out, run back.
const LOST := 38.0    # Off the screen, pop up beside the player instead.
const NOTICE := 14.0
const SWORD_RANGE := 3.3
const BOW_RANGE := 18.0
const HEAL_TIME := 8.0

## Pip charges in and Nova hangs back with a bow and an eye for coins.
const STYLES := {
	1: {"bow": false, "rest": 1.5, "coins": 0.45, "chests": 0.55, "pause": 0.25},
	2: {"bow": true, "rest": 2.1, "coins": 0.75, "chests": 0.80, "pause": 0.35},
}
const LINES := {
	"fight": ["This one's mine!", "I've got it!", "Take that!"],
	"chest": ["Treasure!", "Over here!", "Look, a chest!"],
	"coins": ["Shiny!", "More gold!"],
	"back": ["Wait for me!", "Here I am!"],
	"hurt": ["Ouch!", "I need a rest!"],
}

var plan := "rest"
var goal := Vector2.ZERO
var foe: Runner
var _style: Dictionary
var _left := 0.0       # Time before this plan is given up.
var _look := 0.0       # Time before scanning for monsters again.
var _circle := 1.0
var _heal := 0.0
var _quiet := 6.0      # Time before speaking again.
var _hop := 0.0
var _chest := -1
var _shown := {}
var _dice := RandomNumberGenerator.new()

func _init(a: Runner, layout: int) -> void:
	_style = STYLES[a.id]
	_dice.seed = layout * 31 + a.id
	a.archer = _style.bow

func step(m, a: Runner, dt: float) -> void:
	var player: Runner = m.player
	var gap := a.flat().distance_to(player.flat())
	var calm: bool = m.track.is_safe_camp(player.pos.z)
	_left -= dt
	_look -= dt
	_quiet -= dt
	if (gap > LOST or (gap > 9.0 and a.stalled > 1.6)) and player.away_from_ground <= 0.0:
		_pop_in(m, a)
		return
	if calm:
		foe = null
	elif _look <= 0.0:
		_look = 0.2
		_choose_foe(m, a)
	_mend(a, dt)
	if gap > LEASH:
		plan = "return"
		foe = null
	if not calm and a.spawn_fade <= 0.0 and _rescue(m, a, dt):
		return
	if plan == "return":
		if gap > 9.0:
			_walk(m, a, player.flat(), maxf(18.0, player.velocity.length() + 6.0), dt)
			return
		_left = 0.0
	if foe != null:
		_fight(m, a, dt)
		return
	# Follow a moving player loosely: a plan that falls behind is dropped.
	if _left <= 0.0 or a.stalled > 0.8 or goal.distance_to(_around(player)) > REACH:
		_think(m, a, calm)
	_carry_on(m, a, calm, dt)

## Strolls centre on where the player is heading, so friends run ahead and
## alongside as well as behind.
func _around(player: Runner) -> Vector2:
	return player.flat() + player.velocity.limit_length(14.0) * 0.6

func _think(m, a: Runner, calm: bool) -> void:
	var player: Runner = m.player
	_chest = -1
	if m.easy and a.hp == 1 and not calm:
		# On the last heart, stay close and catch your breath.
		plan = "stroll"
		goal = _open_spot(m, a, player.flat(), 3.0, 6.0)
		_left = 2.0
		return
	if _dice.randf() < _style.chests and _spot_chest(m, a):
		return
	if _dice.randf() < _style.coins and _spot_coin(m, a):
		return
	if player.velocity.length() < 5.0 and _dice.randf() < _style.pause:
		plan = "rest"
		goal = a.flat()
		_left = _dice.randf_range(0.5, 1.5)
		return
	plan = "stroll"
	goal = _open_spot(m, a, _around(player), 4.0, ROAM)
	_left = 4.0

func _carry_on(m, a: Runner, calm: bool, dt: float) -> void:
	var player: Runner = m.player
	var near := a.flat().distance_to(goal)
	var hurry := player.velocity.length()
	# Amble while the player looks around and keep up when they run.
	var pace := maxf(6.5 if calm or plan == "stroll" else 10.5, hurry * 1.08)
	if a.flat().distance_to(player.flat()) > ROAM:
		pace = maxf(pace, hurry + 4.0)
	if plan == "scout" and near < 2.4:
		# Bounce beside the chest until the player comes for it.
		if m.chests[_chest].opened:
			_left = 0.0
		_say(m, a, "chest")
		_hop -= dt
		var up := _hop <= 0.0
		if up:
			_hop = 0.9
		a.heading = _facing(player.flat() - a.flat(), a.heading)
		m._move(a, Vector2.ZERO, up, false, 0.0, dt)
		return
	if near < 0.9:
		_left = minf(_left, 0.0 if plan == "gather" else 0.4)
	_walk(m, a, goal, minf(pace, 21.0), dt)

# --- Fighting -----------------------------------------------------------

func _choose_foe(m, a: Runner) -> void:
	var best := INF
	var pick: Runner = null
	for z: Runner in m.runners:
		if not z.zombie or z.flung > 0.0 or z.spawn_fade > 0.0 or absf(z.pos.y - a.pos.y) > 2.6:
			continue
		var distance := a.flat().distance_to(z.flat())
		var to_player := z.flat().distance_to(m.player.flat())
		var primed: bool = z.creeper_fuse > 0.0
		if distance > NOTICE or to_player > (REACH if a.hp > 1 or not m.easy else 6.0):
			continue
		# Never wake a guardian alone, and leave its second half to the player.
		if z.giant and (to_player > 11.0 or z.hp <= z.max_hp / 2):
			continue
		var score := distance - (8.0 if primed else 0.0) - (2.0 if z == foe else 0.0)
		if to_player < 4.0 and not primed:
			score += 4.0
		for other in m.sidekicks.values():
			if other != self and other.foe == z:
				score += 5.0
		if score < best and m._has_los(a.flat(), z.flat()):
			best = score
			pick = z
	if pick != null and foe == null:
		_circle = 1.0 if _dice.randf() < 0.5 else -1.0
		if _dice.randf() < 0.35:
			_say(m, a, "fight")
	if pick == null and foe != null:
		_left = 0.0
	foe = pick

func _fight(m, a: Runner, dt: float) -> void:
	var to_foe := foe.flat() - a.flat()
	var distance := to_foe.length()
	var ahead := to_foe.normalized()
	var sideways := ahead.rotated(PI * 0.5 * _circle)
	var ready := a.fire_cd <= 0.0 and a.swing <= 0.0 and a.stun <= 0.0 and foe.stun <= 0.0
	var far := a.flat().distance_to(m.player.flat()) > REACH - 2.0
	# Step out of the way of a raised blow.
	if foe.windup > 0.0 and distance < AdventureMobs.strike_reach(foe) + 1.6 and a.cooldown <= 0.0:
		_circle = -_circle
		_walk(m, a, a.flat() + (sideways - ahead) * 6.0, 13.0, dt, true)
		return
	if a.archer:
		if ready and distance <= BOW_RANGE:
			a.fire_cd = _style.rest
			m.loose(a, ahead, foe)
		var drift := sideways * 0.7
		if distance < 6.0:
			drift -= ahead
		elif distance > 13.0:
			drift += ahead
		_walk(m, a, m.player.flat() if far else a.flat() + drift * 4.0, 10.0 if distance < 6.0 else 6.0, dt)
		return
	if ready and distance <= SWORD_RANGE:
		a.fire_cd = _style.rest
		a.begin_swing("sword", 0.48, to_foe)
		m._adventure_strike(a, foe, ahead, 1)
		m.cue.emit("slash", "", a)
	if ready:
		_walk(m, a, foe.flat(), 14.5, dt)
	else:
		# Circle for an opening instead of standing toe to toe.
		_walk(m, a, m.player.flat() if far else a.flat() + (sideways + ahead * (distance - 4.6) * 0.5) * 4.0, 8.0, dt)

## Knock monsters off a player they have grabbed.
func _rescue(m, a: Runner, dt: float) -> bool:
	var player: Runner = m.player
	if player.slow_timer <= 0.0 or player.knocked_out or m._nearest_runner(m._standing_mates(), player.flat()) != a:
		return false
	var to_player := player.flat() - a.flat()
	if to_player.length() > 4.5:
		_walk(m, a, player.flat(), 18.5, dt, a.cooldown <= 0.0)
		return true
	m.blast_zombies(player.pos, 7.0)
	player.slow_timer = 0.0
	a.begin_swing(a.held_kind(), 0.32, to_player)
	m.cue.emit("mate_save", "%s knocked the zombies off you!" % a.name, a)
	return false

func _mend(a: Runner, dt: float) -> void:
	if foe != null or a.hp >= a.max_hp:
		_heal = 0.0
		return
	_heal += dt
	if _heal >= HEAL_TIME:
		_heal = 0.0
		a.hp += 1

# --- Exploring ----------------------------------------------------------

func _spot_chest(m, a: Runner) -> bool:
	for id in m.chests.size():
		var chest: Dictionary = m.chests[id]
		var at := Vector2(chest.pos.x, chest.pos.z)
		var from_player: float = at.distance_to(m.player.flat())
		if chest.opened or _shown.has(id) or from_player > REACH - 3.0 or from_player < 5.0:
			continue
		if absf(chest.pos.y - a.pos.y) > 2.6 or not m._has_los(a.flat(), at):
			continue
		_shown[id] = true
		_chest = id
		plan = "scout"
		goal = at + (a.flat() - at).limit_length(1.7)
		_left = 9.0
		return true
	return false

func _spot_coin(m, a: Runner) -> bool:
	var best := 13.0
	var found := false
	var heading: Vector2 = m.player.velocity.normalized()
	for bin in range(floori((a.pos.z - best) / Track.BIN_SIZE), floori((a.pos.z + best) / Track.BIN_SIZE) + 1):
		for entry in m.track.stars_near(bin * Track.BIN_SIZE):
			var star: Dictionary = m.stars[entry.id]
			# Named places are the player's to discover.
			if star.taken or int(entry.get("place_id", -1)) >= 0 or absf(star.pos.y - a.pos.y) > 2.6:
				continue
			var at := Vector2(star.pos.x, star.pos.z)
			var ahead: Vector2 = at - m.player.flat()
			# Leave coins the player is about to reach.
			if ahead.length() < 5.0 or ahead.length() > REACH - 3.0 or (ahead.length() < 12.0 and ahead.normalized().dot(heading) > 0.8):
				continue
			var distance := a.flat().distance_to(at)
			if distance < best and m._has_los(a.flat(), at):
				best = distance
				goal = at
				found = true
	if found:
		plan = "gather"
		_left = 4.0
	return found

func _open_spot(m, a: Runner, centre: Vector2, near: float, far: float) -> Vector2:
	var calm: bool = m.track.is_safe_camp(m.player.pos.z)
	for attempt in 8:
		var spot := centre + Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(near, far)
		if calm and not m.track.is_safe_camp(spot.y):
			continue
		if _clear(m, a, spot):
			return spot
	return centre if _clear(m, a, centre) else m.player.flat()

func _clear(m, a: Runner, spot: Vector2) -> bool:
	for u in [0.34, 0.67, 1.0]:
		var at := a.flat().lerp(spot, u)
		if absf(m.track.height_at(at.x, at.y) - a.pos.y) > 3.0:
			return false
	return m._can_enter(a, spot.x, spot.y) and m._has_los(a.flat(), spot)

## Left behind, stuck or off the screen: reappear within a few steps.
func _pop_in(m, a: Runner) -> void:
	var player: Runner = m.player
	var back := Vector2(-sin(player.heading), cos(player.heading))
	var side := 1.0 if a.id % 2 == 0 else -1.0
	var spot := player.flat()
	for turn in [0.6, -0.6, 1.4, -1.4, 2.4, PI]:
		var at := player.flat() + back.rotated(turn * side) * 3.8
		if absf(m.track.height_at(at.x, at.y) - player.pos.y) < 1.5 and m._can_enter(player, at.x, at.y):
			spot = at
			break
	a.reset_to(m._lift_above_blocks(m.track.ground(spot.x, spot.y)))
	a.spawn_fade = 0.4
	a.safe = maxf(a.safe, 1.0)
	foe = null
	plan = "rest"
	goal = spot
	_left = 0.6
	_say(m, a, "back")
	m.cue.emit("mate_back", "", a)

# --- Helpers ------------------------------------------------------------

func _walk(m, a: Runner, to: Vector2, pace: float, dt: float, dash := false) -> void:
	var delta := to - a.flat()
	var direction := delta.normalized() if delta.length() > 0.6 else Vector2.ZERO
	if direction == Vector2.ZERO:
		a.route.clear()
	elif a.stalled > 0.12 or not a.route.is_empty():
		direction = BotRoute.steer(m.track, m.smashed_blocks, a, m.elapsed, to, direction)
		dash = false
	m._move(a, direction, false, dash, pace, dt)

func _facing(direction: Vector2, otherwise: float) -> float:
	return atan2(direction.x, -direction.y) if direction.length_squared() > 0.01 else otherwise

func _say(m, a: Runner, key: String) -> void:
	if _quiet > 0.0 or m._standing_mates().any(func(b): return b.say_left > 0.0):
		return
	a.say = LINES[key][_dice.randi() % LINES[key].size()]
	a.say_left = 1.8
	_quiet = 11.0

func gathered(m, a: Runner) -> void:
	if _dice.randf() < 0.3:
		_say(m, a, "coins")

func hurt(m, a: Runner) -> void:
	_left = 0.0
	_say(m, a, "hurt")
