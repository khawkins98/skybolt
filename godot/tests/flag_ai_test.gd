extends SceneTree

## Exercise team decisions and route choices without opening a player profile.
const Track = preload("res://track.gd")
const Match = preload("res://match.gd")
const FlagRound = preload("res://flag_round.gd")
const FlagBots = preload("res://flag_bots.gd")
const STEP := 1.0 / 60.0

var checks := 0
var errors := 0

func _init() -> void:
	var track := Track.new("flag", 1248)
	_recovery(track)
	_escort(track)
	_vision(track)
	_crossing(track)
	print("Skybolt flag bots: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _recovery(t: Track) -> void:
	var m := Match.new(t)
	var courier := m.runners[1]
	var scout := m.runners[2]
	var guard := m.runners[3]
	m.player.reset_to(t.ground(0, 0))
	courier.reset_to(t.ground(0, 18))
	scout.reset_to(t.ground(0, 35))
	guard.reset_to(t.ground(0, 212))
	var own: Dictionary = m.flags[1]
	own.state = "dropped"
	own.pos = t.ground(0, 0)
	var other: Dictionary = m.flags[-1]
	other.state = "dropped"
	other.pos = t.ground(0, -4)
	var recover := FlagBots.responder(m, 1, own, true)
	check(recover == courier, "The nearest available bot covers the player on a loose flag")
	check(FlagBots.responder(m, 1, other, false, recover) == scout, "Two flags have separate responders")
	own.lock_id = courier.id
	own.lock_timer = 0.8
	check(FlagBots.responder(m, 1, own, true) == scout, "A runner locked out of a pickup yields it")
	scout.stun = 1.0
	check(FlagBots.responder(m, 1, own, true) == null, "A distant loose flag does not empty the castle")
	own.pos = t.ground(0, 205)
	check(FlagBots.responder(m, 1, own, true) == guard, "The guard recovers a nearby home flag")
	check(FlagBots.responder(m, 1, own, false) != guard, "The guard leaves attacking pickups to teammates")

func _escort(t: Track) -> void:
	var m := Match.new(t)
	var courier := m.runners[1]
	var scout := m.runners[2]
	var guard := m.runners[3]
	m.player.reset_to(t.ground(0, -146))
	FlagRound.give_flag(m, -1, m.player)
	courier.reset_to(t.ground(0, -140))
	scout.reset_to(t.ground(0, 115))
	guard.reset_to(t.ground(0, 212))
	m.flags[1].state = "dropped"
	m.flags[1].pos = t.ground(0, 135)
	FlagBots.step(m, courier, STEP)
	FlagBots.step(m, scout, STEP)
	check(courier.pos.z > -140, "A teammate runs ahead of the player on the way home")
	check(scout.pos.z > 115, "The nearby scout handles the loose flag")

func _vision(t: Track) -> void:
	var m := Match.new(t)
	var guard := m.runners[7]
	guard.reset_to(t.ground(0, -222))
	m.player.reset_to(t.ground(22, -222))
	FlagRound.give_flag(m, -1, m.player)
	FlagBots.step(m, guard, STEP)
	check(guard.alert == 0.0 and guard.search_timer == 0.0, "A flag cannot reveal its carrier through castle walls")
	m.player.pos = t.ground(0, -209)
	FlagBots.step(m, guard, STEP)
	check(guard.alert == 1.0, "A guard spots an exposed carrier")
	var last := guard.last_seen
	m.player.cloak = 4.0
	m.player.pos = t.ground(0, -188)
	FlagBots.step(m, guard, STEP)
	check(guard.alert == 0.5 and guard.last_seen == last, "A cloak sends the guard back to the last sighting")

func _crossing(t: Track) -> void:
	for side in [-1, 1]:
		var m := Match.new(t)
		var scout := m.runners[2]
		scout.reset_to(t.ground(0, 70 * side))
		var goal := Vector2(Track.SIDE_LANE, 72 * side)
		for tick in 1100:
			if scout.flat().distance_to(goal) < 1:
				break
			var waypoint := FlagBots.waypoint(m, scout, goal, goal.x)
			var direction := scout.flat().direction_to(waypoint)
			scout.advance_timers(STEP)
			m._move(scout, direction, m._approaching_hurdle(scout, direction, 4.0), false, 13.8, STEP)
		check(scout.flat().distance_to(goal) < 1.0 and scout.resets == 0, "A scout crosses between adjacent bridges via the island")
