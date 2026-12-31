extends RefCounted

## Capture the Flag weapons, contact and lives. Each call acts on the current match.
const Match = preload("res://match.gd")
const Runner = preload("res://runner.gd")
const Track = preload("res://track.gd")
const FlagRound = preload("res://flag_round.gd")

const BOLT_COOLDOWN := 0.55
const BOLT_SPEED := 68.0
const BOLT_LIFE := 1.45
const BOLT_RADIUS := 1.75
# Protection starts at impact, so allow time to steer or fire after the stun.
const ROOKIE_HIT_RECOVERY := 3.0
# From the third hit since their last capture, a Rookie gets a longer run.
const ROOKIE_REPEAT_RECOVERY := 6.0
const FLAG_SWORD_REACH := 3.8
const ROOKIE_RIVAL_COOLDOWN := 3.0
# Longer than every reach in contacts(), so distant pairs can be skipped cheaply.
const CONTACT_RANGE := 2.4

# The player's lives only come back with food, or all three at once at home
# after the last one goes.
static func heal_bots(m: Match) -> void:
	for a in m.runners:
		if a != m.player and a.hp < a.max_hp:
			if a.pos.z * float(a.side) >= m.track.flag_z + 10.0:
				a.hp = a.max_hp
				a.regen_wait = 0.0
			elif a.regen_wait <= 0.0:
				a.hp = mini(a.max_hp, a.hp + 1)
				a.regen_wait = 5.0

static func _respawn_ko(m: Match, victim: Runner, attacker: Runner, transfer_flag: bool) -> void:
	var snatched := FlagRound.drop_flag(m, victim, attacker if transfer_flag else null)
	if snatched != 0 and attacker != null and attacker.held_flag == snatched:
		attacker.safe = maxf(attacker.safe, 0.8)
	victim.reset_to(victim.respawn)
	victim.hp = victim.max_hp
	victim.regen_wait = 0.0
	victim.stun = 0.0
	victim.zapped = 0.0
	victim.safe = _rookie_recovery(victim) if (m.easy and victim == m.player) else 2.5
	victim.heading = 0.0 if victim.side == 1 else PI
	var att_name := attacker.name if attacker != null else "a rival"
	if victim == m.player:
		victim.sword_tier = 0
		victim.arrows = 0
		victim.archer = false
		victim.guard = 0.0
		m.cue.emit("ko_player", "Out of lives! Start again with 3 new ones!", victim)
	elif attacker == m.player:
		m.tags += 1
		m.coins += 4
		m.cue.emit("ko_rival", "Knocked %s back to Red base! +4 coins!" % victim.name, victim)
	else:
		m.cue.emit("notice", "%s sent %s back to base!" % [att_name, victim.name], victim)

static func _damage(m: Match, victim: Runner, amount: int, attacker: Runner, transfer_flag: bool) -> bool:
	if m.mode != "flag":
		return false
	victim.hp = maxi(0, victim.hp - amount)
	victim.regen_wait = 9.0
	if victim.hp <= 0:
		_respawn_ko(m, victim, attacker, transfer_flag)
		return true
	return false

static func _push_away(m: Match, victim: Runner, dir: Vector2, dist: float) -> void:
	var step_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2(0.0, victim.side)
	var step_len := 0.5
	var moved := 0.0
	while moved < dist:
		var chunk := minf(step_len, dist - moved)
		var nx := victim.pos.x + step_dir.x * chunk
		var nz := victim.pos.z + step_dir.y * chunk
		if not m._can_enter(victim, nx, nz) or m.track.height_at(nx, nz) <= Track.VOID:
			break
		victim.pos.x = nx
		victim.pos.z = nz
		victim.pos.y = maxf(victim.pos.y, m.track.height_at(nx, nz))
		moved += chunk

static func fire_bolt(m: Match, a: Runner, dir: Vector2) -> bool:
	if a.fire_cd > 0.0 or a.stun > 0.0 or a.knocked_out:
		return false
	var aim_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2(sin(a.heading), -cos(a.heading))
	a.fire_cd = BOLT_COOLDOWN if a == m.player else (ROOKIE_RIVAL_COOLDOWN if (m.easy and a.side < 0) else 1.9)
	a.reveal_timer = 0.85
	if a == m.player:
		var best_dot := 0.94
		var assisted := aim_dir
		for rival in m.runners:
			if rival.side == a.side or rival.cloak > 0.0 or rival.knocked_out or rival.away_from_ground > 0.0:
				continue
			var delta := rival.flat() - a.flat()
			var dist := delta.length()
			if dist < 0.5 or dist > 78.0:
				continue
			var to_rival := delta / dist
			var dot := aim_dir.dot(to_rival)
			if dot >= best_dot and m._can_hit_from(a, rival):
				best_dot = dot
				assisted = to_rival
		aim_dir = assisted
	var muzzle := a.pos + Vector3(aim_dir.x * 0.9, 1.15, aim_dir.y * 0.9)
	if m.cover.blocks.is_empty() or m.cover.intercept(a.pos + Vector3.UP * 1.15, muzzle, 0.15).is_empty():
		m.bolts.append({
			"pos": muzzle,
			"vel": aim_dir * BOLT_SPEED,
			"rise": _bolt_rise(m, a, aim_dir),
			"side": a.side,
			"owner_id": a.id,
			"life": BOLT_LIFE,
		})
	m.cue.emit("bolt", "", a)
	return true

static func _on_mountain(m: Match, a: Runner) -> bool:
	for b in m.track.blocks_at(a.pos.x, a.pos.z):
		if b.kind == "mound" and m._inside(a.pos.x, a.pos.z, b):
			return true
	return false

# Tilt a bolt so a mountain top can be shot at and shot from. Elsewhere bolts
# fly level, so a jump still clears them.
static func _bolt_rise(m: Match, a: Runner, aim_dir: Vector2) -> float:
	var best := 0.95
	var rise := 0.0
	var high := _on_mountain(m, a)
	for rival in m.runners:
		if rival.side == a.side or rival.away_from_ground > 0.0 or absf(rival.pos.y - a.pos.y) < 1.0 or not (high or _on_mountain(m, rival)):
			continue
		var offset := rival.flat() - a.flat()
		var distance := offset.length()
		if distance < 1.0 or distance > 60.0 or aim_dir.dot(offset / distance) < best:
			continue
		best = aim_dir.dot(offset / distance)
		rise = clampf((rival.pos.y - a.pos.y) / distance, -0.9, 0.9) * BOLT_SPEED
	return rise

## A sword swing for the player. Without a rival in reach the click still
## fires a bolt.
static func slash(m: Match, aim: Vector2) -> bool:
	if m.player.sword_tier <= 0 or m.player.swing > 0.0:
		return false
	var hit := false
	for rival in m.runners:
		if rival.side == m.player.side or rival.knocked_out or rival.away_from_ground > 0.0 or absf(rival.pos.y - m.player.pos.y) > 2.4:
			continue
		var offset := rival.flat() - m.player.flat()
		if offset.length() > FLAG_SWORD_REACH or (offset.length() > 1.8 and aim.dot(offset.normalized()) < 0.2):
			continue
		if not m._can_hit_from(m.player, rival):
			continue
		hit = true
		if rival.stun <= 0.0 and not m.shield(rival):
			_sword_hit(m, rival, offset.normalized() if offset.length_squared() > 0.001 else aim)
	if hit:
		m.player.begin_swing("sword", 0.32, aim)
		m.cue.emit("slash", "", m.player)
	return hit

static func _sword_hit(m: Match, rival: Runner, dir: Vector2) -> void:
	if _damage(m, rival, 2, m.player, true):
		return
	var snatched := FlagRound.drop_flag(m, rival, m.player)
	if snatched != 0:
		rival.resets += 1
		if m.player.held_flag == snatched:
			m.player.safe = maxf(m.player.safe, 0.8)
	rival.cloak = 0.0
	rival.hidden = false
	rival.stun = 1.5
	rival.safe = maxf(rival.safe, 2.5)
	rival.blast_vel = dir * 30.0
	rival.blast_time = 0.42
	rival.vy = 10.0
	rival.air = 0.14
	m.tags += 1
	m.coins += 2
	m.cue.emit("tag", "Flag snatched! Run it home! +2 coins!" if m.player.held_flag != 0 and snatched != 0 else "Knocked %s flying! +2 coins!" % rival.name, rival)

static func update_bolts(m: Match, dt: float) -> void:
	for i in range(m.bolts.size() - 1, -1, -1):
		var b: Dictionary = m.bolts[i]
		var life := float(b.life) - dt
		if life <= 0.0:
			m.bolts.remove_at(i)
			continue
		var vel: Vector2 = b.vel
		var pos: Vector3 = b.pos
		var next_pos := pos + Vector3(vel.x * dt, float(b.get("rise", 0.0)) * dt, vel.y * dt)
		if not m.cover.blocks.is_empty() and not m.cover.intercept(pos, next_pos, 0.15).is_empty():
			m.bolts.remove_at(i)
			continue
		var blocked := false
		for blk in m.track.blocks_at(next_pos.x, next_pos.z):
			if float(blk.h) < 1.5 or next_pos.y > float(blk.y) + float(blk.h):
				continue
			if absf(next_pos.x - float(blk.x)) < float(blk.w) * 0.5 + 0.15 and absf(next_pos.z - float(blk.z)) < float(blk.d) * 0.5 + 0.15:
				blocked = true
				break
		if blocked:
			m.bolts.remove_at(i)
			continue
		var b_side: int = int(b.side)
		var b_flat := Vector2(next_pos.x, next_pos.z)
		var hit_rival: Runner = null
		for rival in m.runners:
			if rival.side == b_side or rival.stun > 0.0 or m.shield(rival) or rival.away_from_ground > 0.0 or rival.knocked_out:
				continue
			if absf(next_pos.y - (rival.pos.y + 1.0)) > 2.2:
				continue
			if b_flat.distance_to(rival.flat()) <= BOLT_RADIUS and not m.cover.protects(rival, next_pos):
				hit_rival = rival
				break
		if hit_rival != null:
			var shooter := m.runners[int(b.owner_id)]
			m.bolts.remove_at(i)
			bolt_hit(m, shooter, hit_rival, vel.normalized())
			continue
		b.pos = next_pos
		b.life = life

# Every hit counts here, with or without a flag. A capture resets the count.
static func _rookie_recovery(player: Runner) -> float:
	player.resets += 1
	return ROOKIE_HIT_RECOVERY if player.resets < 3 else ROOKIE_REPEAT_RECOVERY

static func _carrier_setback(m: Match, victim: Runner) -> void:
	if m.easy and victim == m.player:
		return # _rookie_recovery has already counted this hit.
	victim.resets += 1
	if victim != m.player:
		if victim.role == "courier" or victim.role == "scout":
			victim.lane = [0.0, -Track.SIDE_LANE, Track.SIDE_LANE][(victim.resets + victim.id) % 3]
		if victim.resets >= 3:
			victim.safe = maxf(victim.safe, 6.0)
			victim.rush = maxf(victim.rush, 4.5)

static func bolt_hit(m: Match, shooter: Runner, victim: Runner, dir: Vector2, verb := "Zapped") -> void:
	if _damage(m, victim, 1, shooter, false):
		return
	var dropped_side := FlagRound.drop_flag(m, victim, null)
	var dropped := dropped_side != 0
	victim.cloak = 0.0
	victim.hidden = false
	victim.stun = (1.05 if m.easy else 1.25) if victim == m.player else 1.8
	victim.zapped = victim.stun
	victim.safe = maxf(victim.safe, _rookie_recovery(victim) if (m.easy and victim == m.player) else 2.0)
	victim.vy = 6.2
	victim.air = 0.10
	_push_away(m, victim, dir, 3.8)
	if dropped:
		_carrier_setback(m, victim)
	if shooter == m.player:
		m.tags += 1
		m.coins += 2
		m.cue.emit("tag", "%s! Flag dropped on the field! +2 coins!" % verb if dropped else "%s %s! +2 coins!" % [verb, victim.name], victim)
	elif victim == m.player:
		m.cue.emit("hit_player", "Zapped by %s! Flag dropped!" % shooter.name if dropped else "Zapped by %s! Hide or blast back!" % shooter.name, victim)
	elif dropped:
		m.cue.emit("notice", "%s blasted the flag free!" % shooter.name, victim)
	else:
		m.cue.emit("blast", "", victim)

static func shockwave(m: Match, origin: Vector3, radius: float, team_side: int, caster: Runner) -> int:
	var hit := 0
	var origin_2d := Vector2(origin.x, origin.z)
	for a in m.runners:
		if a.side == team_side or a.away_from_ground > 0.0 or a.knocked_out:
			continue
		var diff := a.flat() - origin_2d
		if diff.length() > radius:
			continue
		var dir := diff.normalized() if diff.length_squared() > 0.01 else Vector2(0.0, float(a.side))
		if _damage(m, a, 1, caster, false):
			hit += 1
			continue
		if FlagRound.drop_flag(m, a, null) != 0:
			a.resets += 1
		a.cloak = 0.0
		a.hidden = false
		a.stun = 1.9
		a.zapped = maxf(a.zapped, 1.4)
		a.safe = maxf(a.safe, 2.4)
		a.blast_vel = dir * 28.0
		a.blast_time = 0.42
		a.vy = 11.2
		a.air = 0.14
		if caster == m.player:
			m.tags += 1
			m.coins += 2
		m.cue.emit("blast", "", a)
		hit += 1
	return hit

static func tackle(m: Match, attacker: Runner, victim: Runner) -> void:
	if _damage(m, victim, 1, attacker, true):
		return
	var snatched := FlagRound.drop_flag(m, victim, attacker)
	var dropped := snatched != 0
	var gave_to_attacker := dropped and attacker.held_flag == snatched
	if gave_to_attacker:
		attacker.safe = maxf(attacker.safe, 0.8)
	var dir := victim.flat() - attacker.flat()
	var push_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2(sin(attacker.heading), -cos(attacker.heading))
	victim.cloak = 0.0
	victim.hidden = false
	victim.stun = (0.60 if m.easy else 0.80) if victim == m.player else 1.6
	victim.safe = maxf(victim.safe, _rookie_recovery(victim) if (m.easy and victim == m.player) else 2.5)
	victim.vy = 8.5
	victim.air = 0.14
	_push_away(m, victim, push_dir, 6.0)
	if dropped:
		_carrier_setback(m, victim)
	if attacker == m.player:
		m.tags += 1
		m.coins += 2
		m.cue.emit("tag", ("Flag snatched! Run it home! +2 coins!" if gave_to_attacker else "Flag knocked loose! +2 coins!") if dropped else "Dash-tackled %s! +2 coins!" % victim.name, victim)
	elif victim == m.player:
		m.cue.emit("hit_player", "%s took the flag! Chase them down!" % attacker.name if gave_to_attacker else ("Flag knocked loose by %s!" % attacker.name if dropped else "Tackled by %s! Dash or blast back!" % attacker.name), victim)
	elif dropped:
		m.cue.emit("notice", "%s snatched the flag!" % attacker.name if gave_to_attacker else "%s knocked the flag loose!" % attacker.name, victim)
	else:
		m.cue.emit("blast", "", victim)

static func contacts(m: Match) -> void:
	for a in m.runners:
		if a.stun > 0 or a.away_from_ground > 0:
			continue
		for rival in m.runners:
			if a.side == rival.side or absf(a.pos.x - rival.pos.x) > CONTACT_RANGE or absf(a.pos.z - rival.pos.z) > CONTACT_RANGE:
				continue
			if rival.stun > 0 or m.shield(rival) or rival.away_from_ground > 0:
				continue
			if absf(a.pos.y - rival.pos.y) > 1.8:
				continue
			var contact_dist := a.flat().distance_to(rival.flat())
			if a.dash > 0.0 and contact_dist <= (2.35 if a == m.player else 2.1):
				tackle(m, a, rival)
				continue
			if m.shield_bubble(a) and contact_dist <= 2.25:
				_shield_bump(m, a, rival)
				continue
			if a.carry:
				continue
			if absf(a.pos.y - rival.pos.y) > 1.7 or contact_dist > (2.05 if a == m.player else 1.85):
				continue
			if rival.pos.z * a.side <= 0 and not rival.carry:
				continue
			_tag(m, a, rival)

static func _shield_bump(m: Match, owner: Runner, rival: Runner) -> void:
	var diff := rival.flat() - owner.flat()
	var push_dir := diff.normalized() if diff.length_squared() > 0.001 else Vector2(sin(owner.heading), -cos(owner.heading))
	_push_away(m, rival, push_dir, 5.2)
	rival.vy = maxf(rival.vy, 6.2)
	rival.air = maxf(rival.air, 0.12)
	rival.stun = maxf(rival.stun, 0.55)
	m.cue.emit("shield_bump", "Shield bump!" if owner == m.player else "", rival)

static func _tag(m: Match, a: Runner, rival: Runner) -> void:
	if _damage(m, rival, 1, a, true):
		return
	var snatched := FlagRound.drop_flag(m, rival, a)
	var dropped := snatched != 0
	var gave_to_tagger := dropped and a.held_flag == snatched
	if gave_to_tagger:
		a.safe = maxf(a.safe, 0.8)
	if a == m.player:
		m.tags += 1
		m.coins += 2
		if gave_to_tagger:
			m.cue.emit("tag", "Blue flag recovered! Carry it to blue base!" if snatched == 1 else "Flag snatched! Run it home! +2 coins!", a)
		else:
			m.cue.emit("tag", "Flag knocked loose! +2 coins!" if dropped else "Tagged " + rival.name + "! +2 coins!", a)
	elif rival == m.player:
		m.cue.emit("hit_player", "%s took the flag! Chase them down!" % a.name if gave_to_tagger else ("Flag dropped! Chase %s!" % a.name if dropped else "Tagged by %s! Hide in a bush or blast back!" % a.name), rival)
	elif dropped:
		m.cue.emit("notice", "%s snatched the flag!" % a.name if gave_to_tagger else "%s knocked the flag loose!" % a.name, a)
	if rival == m.player and m.easy:
		var push_diff := rival.flat() - a.flat()
		var push_dir := push_diff.normalized() if push_diff.length_squared() > 0.001 else Vector2(0.0, float(rival.side))
		rival.cloak = 0.0
		rival.hidden = false
		_push_away(m, rival, push_dir, 7.5)
		rival.safe = _rookie_recovery(rival)
		rival.stun = 0.65
		rival.vy = 7.5
		rival.air = 0.12
		return
	rival.resets += 1
	rival.cloak = 0.0
	rival.hidden = false
	rival.stun = 0.65
	# When a slower courier is repeatedly tagged by one guard, protect
	# their next run long enough to reach another crossing.
	rival.safe = 3.5 if rival.resets < 3 else 9.0
	if rival.resets >= 3 and rival != m.player:
		rival.rush = 6.0
	rival.heading = 0.0 if rival.side == 1 else PI
	# Relocate to a nearby safe checkpoint instead of making either side
	# repeat the entire adventure. Change routes after each unsuccessful raid.
	var z := clampf(rival.pos.z + rival.side * 40.0, -(m.track.base_z - 20.0), m.track.base_z - 20.0)
	if rival == m.player:
		rival.reset_to(m._safe_landing(m.track.safe_point(z)))
	else:
		var lane := FlagRound.lane_of(rival.pos.x)
		if rival.role == "courier" or rival.role == "scout":
			rival.lane = [0.0, -Track.SIDE_LANE, Track.SIDE_LANE][(rival.resets + rival.id) % 3]
		rival.reset_to(m._safe_landing(m.track.ground(lane, z)))
