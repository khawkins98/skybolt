extends RefCounted

## Flag ownership, pickup timers and scoring. The match keeps both flags for the HUD and actors.
const Match = preload("res://match.gd")
const Runner = preload("res://runner.gd")
const Track = preload("res://track.gd")

const CAPTURE_DISTANCE := 3.2

static func lane_of(x: float) -> float:
	return clampf(roundf(x / Track.SIDE_LANE), -1.0, 1.0) * Track.SIDE_LANE

static func give_flag(m: Match, flag_side: int, a: Runner) -> void:
	if not m.flags.has(flag_side):
		return
	var f: Dictionary = m.flags[flag_side]
	var prev: Runner = f.owner
	if prev != null and prev != a:
		prev.held_flag = 0
	f.state = "carried"
	f.owner = a
	f.pos = a.pos
	f.drop_timer = 0.0
	f.lock_id = -1
	f.lock_timer = 0.0
	a.held_flag = flag_side

static func drop_flag(m: Match, a: Runner, transfer_to: Runner = null) -> int:
	var fside := a.held_flag
	if fside == 0 or not m.flags.has(fside):
		return 0
	a.held_flag = 0
	if transfer_to != null and not transfer_to.carry and transfer_to.stun <= 0.0 and transfer_to.away_from_ground <= 0.0:
		give_flag(m, fside, transfer_to)
		return fside
	var f: Dictionary = m.flags[fside]
	f.state = "dropped"
	f.owner = null
	f.pos = m._safe_landing(m.track.ground(a.pos.x, a.pos.z))
	f.drop_timer = 22.0
	f.lock_id = a.id
	f.lock_timer = 1.25
	return fside

static func return_flag_home(m: Match, flag_side: int) -> void:
	if not m.flags.has(flag_side):
		return
	var f: Dictionary = m.flags[flag_side]
	var prev: Runner = f.owner
	if prev != null:
		prev.held_flag = 0
	f.state = "home"
	f.owner = null
	f.pos = Vector3(0.0, 0.0, float(flag_side) * m.track.flag_z)
	f.drop_timer = 0.0
	f.lock_id = -1
	f.lock_timer = 0.0

static func update(m: Match, step: float) -> void:
	_update_drops(m, step)
	_relay(m)
	_check_bases(m)

static func _update_drops(m: Match, step: float) -> void:
	for fside in [1, -1]:
		var f: Dictionary = m.flags[fside]
		if float(f.lock_timer) > 0.0:
			f.lock_timer = maxf(0.0, float(f.lock_timer) - step)
			if float(f.lock_timer) <= 0.0:
				f.lock_id = -1
		if f.state == "dropped":
			# A flag knocked loose on a block descends when the block expires.
			f.pos = m._safe_landing(m.track.ground(f.pos.x, f.pos.z))
			f.drop_timer = maxf(0.0, float(f.drop_timer) - step)
			if float(f.drop_timer) <= 0.0:
				return_flag_home(m, fside)
			else:
				var fpos2 := Vector2(f.pos.x, f.pos.z)
				for a in m.runners:
					if a.held_flag != 0 or a.away_from_ground > 0.0 or a.stun > 0.0:
						continue
					if a.id == int(f.lock_id) and float(f.lock_timer) > 0.0:
						continue
					if a.flat().distance_to(fpos2) <= 3.0 and absf(a.pos.y - f.pos.y) <= 2.2:
						give_flag(m, fside, a)
						a.safe = 0.65 if a == m.player else 1.2
						var fname := "blue" if fside == 1 else "red"
						m.cue.emit("grab" if a == m.player else "notice", ("Picked up the %s flag! Run to blue base!" % fname) if a == m.player else ("%s picked up the %s flag!" % [a.name, fname]), a)
						break

static func _relay(m: Match) -> void:
	# A team-mate who arrived first can relay the stolen flag to the player.
	# This keeps a slower courier involved without interrupting home defence.
	var courier := m.carrier(1)
	if courier and courier != m.player and not m.player.carry and courier.pos.z < -m.track.flag_z * 0.35 and m.player.stun <= 0:
		if m.player.away_from_ground <= 0 and courier.pos.distance_to(m.player.pos) < 6.0:
			give_flag(m, -1, m.player)
			m.player.safe = 0.85
			m.cue.emit("grab", courier.name + " passed you the flag! Head home!", m.player)

static func _check_bases(m: Match) -> void:
	for a in m.runners:
		if a.stun > 0 or a.away_from_ground > 0 or absf(a.pos.x) > CAPTURE_DISTANCE:
			continue
		if a.held_flag != 0 and a.flat().distance_to(Vector2(0, a.side * m.track.flag_z)) < CAPTURE_DISTANCE:
			if a.held_flag == -a.side:
				return_flag_home(m, -a.side)
				a.score += 1
				a.resets = 0
				if a.side == 1:
					m.blue += 1
				else:
					m.red += 1
				m.done = maxi(m.blue, m.red) == 2
				if m.done:
					return
				m.cue.emit("score" if a.side == 1 else "notice", a.name + " scores for " + ("Blue!" if a.side == 1 else "Red!"), a)
			else:
				return_flag_home(m, a.side)
				if a == m.player:
					m.coins += 5
					m.cue.emit("score", "Blue flag returned! +5 coins!", a)
				else:
					m.cue.emit("notice", "%s returned the %s flag!" % [a.name, "blue" if a.side == 1 else "red"], a)
		elif m.flags[-a.side].state == "home" and a.held_flag == 0 and a.flat().distance_to(Vector2(0, -a.side * m.track.flag_z)) < CAPTURE_DISTANCE:
			give_flag(m, -a.side, a)
			a.safe = 0.65 if a == m.player else 1.5
			if a != m.player:
				a.rush = 2.5
			m.cue.emit("grab" if a == m.player else "notice", "Flag secured! Head home!" if a == m.player else a.name + " took the " + ("red" if a.side == 1 else "blue") + " flag!", a)
