extends RefCounted

## Capture the Flag vision, team decisions and routes. Movement stays with the match.
const Match = preload("res://match.gd")
const Runner = preload("res://runner.gd")
const FlagRound = preload("res://flag_round.gd")
const FlagCombat = preload("res://flag_combat.gd")

static func _in_bush(m: Match, a: Runner) -> bool:
	if a.air > 0.12:
		return false
	for bush in m.track.bushes_near(a.pos.z):
		# A runner on top of a block is above the foliage.
		if a.pos.y > float(bush.y) + 1.2:
			continue
		var br: float = float(bush.r) + 0.35
		if a.flat().distance_squared_to(Vector2(float(bush.x), float(bush.z))) <= br * br:
			return true
	return false

static func can_see(m: Match, observer: Runner, target: Runner) -> bool:
	if target.cloak > 0.0:
		return false
	var d := observer.flat().distance_to(target.flat())
	if target.hidden:
		if target.carry:
			return d <= 14.0 and m._can_hit_from(observer, target)
		return d <= 4.5 and m._can_hit_from(observer, target)
	var max_range := 28.0 if target.crouch else (84.0 if target.carry else 64.0)
	if d > max_range:
		return false
	return m._can_hit_from(observer, target)

static func update_stealth(m: Match) -> void:
	for a in m.runners:
		a.hidden = a.cloak > 0.0 or (_in_bush(m, a) and a.dash <= 0.0 and a.reveal_timer <= 0.0)

# Send one runner after a loose flag. Defenders keep their posts on an
# attack. The home guard leaves distant recoveries to teammates upfield.
static func responder(m: Match, side: int, drop: Dictionary, own: bool, busy: Runner = null) -> Runner:
	var goal := Vector2(drop.pos.x, drop.pos.z)
	var nearest: Runner = null
	var best := INF
	for bot in m.runners:
		if bot.side != side or bot == m.player or bot == busy or bot.carry:
			continue
		if bot.stun > 0.0 or bot.away_from_ground > 0.0 or bot.knocked_out:
			continue
		if bot.id == drop.lock_id and drop.lock_timer > 0.0:
			continue
		var distance := bot.flat().distance_squared_to(goal)
		if bot.role == "guard" or bot.role == "patrol":
			if not own or (bot.role == "guard" and distance > 95.0 * 95.0):
				continue
		if distance < best:
			best = distance
			nearest = bot
	return nearest

static func _fire_at(m: Match, a: Runner, rival: Runner, distance: float) -> void:
	var rookie := m.easy and a.side < 0
	var lead_t := clampf(distance / FlagCombat.BOLT_SPEED, 0.0, 0.35)
	var aim := rival.flat() + rival.velocity * (lead_t * (0.55 if rookie else 0.75))
	var direction := (aim - a.flat()).normalized()
	var spread := sin(m.elapsed * 7.3 + float(a.id) * 2.1) * (0.06 if rookie else 0.04)
	FlagCombat.fire_bolt(m, a, direction.rotated(spread))

static func step(m: Match, a: Runner, dt: float) -> void:
	var defending := a.role == "guard" or a.role == "patrol"
	var fz: float = m.track.flag_z
	var target := Vector2(0, -a.side * fz)
	var danger := false
	var thief: Runner = null
	var thief_dist := INF
	var best := INF
	var wing := -1.0 if a.id % 2 == 0 else 1.0
	var opp_target: Runner = null
	var opp_dist := INF
	var here := a.flat()
	for rival in m.runners:
		if rival.side == a.side or rival.stun > 0.0 or rival.away_from_ground > 0.0:
			continue
		# Attackers do not detour to chase someone returning their own flag.
		# Filter by role and range before a line-of-sight test through scenery.
		var stolen := rival.held_flag == a.side
		if defending and not stolen and rival.pos.z * a.side <= -30.0:
			continue
		var distance := here.distance_to(rival.flat())
		if not defending and not stolen and distance > (34.0 if a.fire_cd <= 0.0 else 18.0):
			continue
		if not can_see(m, a, rival):
			continue
		if a.pos.z * a.side < 0 and distance < 5.2:
			danger = true
		if a.fire_cd <= 0.0 and distance >= 3.0 and distance <= 34.0 and distance < opp_dist and not m.shield(rival):
			opp_dist = distance
			opp_target = rival
		if not defending and not stolen and (rival.pos.z * a.side <= 0.0 or distance >= 18.0):
			continue
		# Guards predict a carrier's position; couriers stay focused on flags.
		var priority := distance - (110.0 if rival.held_flag == a.side else (90.0 if rival.carry else 0.0))
		if priority < best:
			best = priority
			thief = rival
			thief_dist = distance
	var lane := a.lane
	var sprint := false
	var own_flag: Dictionary = m.flags[a.side]
	var opp_flag: Dictionary = m.flags[-a.side]
	var recover := responder(m, a.side, own_flag, true) if own_flag.state == "dropped" else null
	if a.held_flag != 0:
		target = Vector2(0, a.side * fz)
		lane = 0.0
	elif recover == a:
		target = Vector2(own_flag.pos.x, own_flag.pos.z)
		lane = FlagRound.lane_of(target.x)
	elif not defending and opp_flag.state == "dropped" and responder(m, a.side, opp_flag, false, recover) == a:
		target = Vector2(opp_flag.pos.x, opp_flag.pos.z)
		lane = FlagRound.lane_of(target.x)
	elif thief != null:
		a.alert = 1.0
		a.last_seen = thief.flat()
		a.search_timer = 3.5
		if thief == m.player:
			m.player.spotted = maxf(m.player.spotted, 0.35)
		target = thief.flat() + thief.velocity.limit_length(22.0) * 0.17
		lane = FlagRound.lane_of(target.x)
		if thief_dist >= 3.0 and thief_dist <= 44.0 and a.fire_cd <= 0.0 and not m.shield(thief):
			_fire_at(m, a, thief, thief_dist)
		if thief_dist < 9.0 and a.cooldown <= 0.0 and not m.shield(thief):
			sprint = true
	elif defending and a.search_timer > 0.0:
		a.alert = 0.5
		target = a.last_seen
		lane = FlagRound.lane_of(target.x)
		if a.flat().distance_to(a.last_seen) < 3.0:
			a.search_timer = maxf(0.0, a.search_timer - dt * 2.5)
	elif defending:
		a.alert = 0.0
		var post := 42.0 if a.role == "patrol" else (fz - 22.0)
		# Stay inside the central bridge and castle lanes while patrolling.
		var sweep_x := 5.0 * sin(m.elapsed * 0.42 + float(a.id)) if a.role == "patrol" else 4.0 * sin(m.elapsed * 0.52)
		target = Vector2(sweep_x, a.side * (post + 18.0 * sin(m.elapsed * 0.18)))
		lane = 0.0
	else:
		a.alert = 0.0
		if opp_target != null:
			_fire_at(m, a, opp_target, opp_dist)
		var mate: Runner = opp_flag.owner
		if mate and mate.side == a.side:
			# Screen the route home. A courier near the carrier peels off to escort.
			target = Vector2(mate.pos.x + 2.5 * wing, mate.pos.z + 11.0 * a.side)
			target.y = clampf(target.y, -(fz - 10.0), fz - 10.0)
			lane = FlagRound.lane_of(mate.pos.x)
	var next := waypoint(m, a, target, lane)
	var direction := next - a.flat()
	# Arrive without orbiting a stationary patrol point.
	if direction.length() < 0.42:
		direction = Vector2.ZERO
	else:
		direction = direction.normalized()
		for other in m.runners:
			if other == a or other.side != a.side or a.carry:
				continue
			var offset := a.flat() - other.flat()
			if offset.length_squared() < 4.0:
				direction.x += (signf(offset.x) if absf(offset.x) > 0.01 else wing) * 0.63
		direction = direction.normalized()
	var pace := 11.4 if defending else 13.8
	if thief != null and thief == m.player:
		pace = 15.2 if thief.carry else 14.2
		# A new player needs a real chance to get away.
		if m.easy:
			pace = 13.6 if thief.carry else 12.4
	if m.easy and a.side < 0:
		pace *= 0.92
	if a.carry:
		pace *= 1.12
	var hurdle := a.air == 0 and m._approaching_hurdle(a, direction, 4.0)
	var evasive := danger and not m.shield(a) and not defending
	var leap: bool = hurdle or (evasive and ((a.side == 1 and m.boosts.jump > 0) or a.resets >= 2))
	# Evenly matched defenders can be beaten with a dash on a return run.
	sprint = sprint or (evasive and (a.carry or a.resets > 0 or not m.easy))
	m._move(a, direction, leap, sprint, pace, dt)
	if a.stalled > 1.5:
		# If a guard chased someone into a side room, regroup at the street.
		var point := m.track.ground(FlagRound.lane_of(a.pos.x), a.pos.z)
		a.reset_to(m._safe_landing(point))
		a.safe = 0.5

static func waypoint(m: Match, a: Runner, goal: Vector2, preferred: float) -> Vector2:
	# All three open lanes meet at each island's transverse street. Keep AI
	# off the cliff edges and choose a crossing before turning towards a rival.
	var bz: float = m.track.base_z
	var fz: float = m.track.flag_z
	var here := a.flat()
	var lane := FlagRound.lane_of(here.x)
	var direction := signf(goal.y - here.y)
	var street := float(m.track.zones[m.track.zone_index(here.y)].z)
	if absf(here.y) > fz - 14.0:
		street = signf(here.y) * (bz - 4.0)
	if absf(here.y) > fz - 12.0 and signf(goal.y) == signf(here.y) and absf(goal.y) >= fz - 5.0:
		if absf(here.x) <= 8.0:
			return goal
		var walk_z := signf(goal.y) * (bz - 4.0)
		if absf(here.y - walk_z) > 3.5:
			return Vector2(lane, walk_z)
		return Vector2(goal.x, walk_z)
	if here.distance_squared_to(goal) < 225.0:
		return goal
	if absf(here.y - street) < 2.5 and absf(preferred - here.x) > 0.58:
		return Vector2(preferred, street)
	# A target on a parallel bridge can be level with us before we reach
	# a junction. Finish the turn via the cross street instead of oscillating.
	if lane != preferred and preferred == FlagRound.lane_of(goal.x) and m.track.zone_index(goal.y) == m.track.zone_index(here.y):
		return Vector2(lane, street)
	if absf(goal.y - here.y) < 4.0 and absf(goal.x - here.x) > 10.0:
		return Vector2(lane, street)
	return Vector2(lane, here.y + direction * 12.0)
