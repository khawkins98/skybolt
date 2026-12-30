extends RefCounted

## Adventure enemies. Match advances each runner's timers before calling step
## and handles movement, shared pursuit targeting and player damage.
const Match = preload("res://match.gd")
const Runner = preload("res://runner.gd")
const BotRoute = preload("res://bot_route.gd")

## A zombie rears up before it strikes, so a blow can be slashed, dodged or outrun.
const WINDUP := 0.5
const WINDUP_BRISK := 0.36
const STRIKE_LUNGE := 1.1

static func strike_reach(a: Runner) -> float:
	return 2.15 if a.giant else 1.55

static func step(m: Match, a: Runner, dt: float) -> void:
	if m.track.is_safe_camp(a.pos.z):
		_wait_outside_camp(m, a, m._adv_camp_north(a.pos.z) - 28.0 - float(a.id % 5) * 12.0)
		return
	if m.track.is_safe_camp(m.player.pos.z):
		var camp_north := m._adv_camp_north(m.player.pos.z)
		if a.pos.z > camp_north - 25.0:
			_wait_outside_camp(m, a, camp_north - 32.0 - float(a.id % 5) * 14.0)
		else:
			a.creeper_fuse = 0.0
			a.velocity = Vector2.ZERO
			a.moving = false
		return
	if a.flung > 0.0:
		a.creeper_fuse = 0.0
		a.windup = 0.0
		a.pos += a.knock_vel * dt
		a.knock_vel.y -= Match.FALL_GRAVITY * dt
		# Out of sight below the valley, a beaten monster waits out its rest.
		if a.pos.y < -18.0:
			a.pos.y = -60.0
			a.knock_vel = Vector3.ZERO
		return
	var distance_ahead := m.player.pos.z - a.pos.z
	if a.pos.y < -18.0 or a.knock_vel != Vector3.ZERO or distance_ahead < -45.0:
		_respawn(m, a, (180.0 if a.hp <= 0 else 64.0) if a.giant else 28.0 + float(a.id % 5) * 10.0)
		return
	# Park far-away sentries until the player reaches their district.
	# Repositioning them every frame cancels their spawn fade and makes
	# the guardian return immediately after a defeat.
	if distance_ahead > 95.0:
		a.velocity = Vector2.ZERO
		a.moving = false
		return
	if a.giant:
		a.giant_era = m.giant_era()
	a.mob_tier = m.zone_tier(m.player.pos.z)
	if a.stun > 0.0 or a.spawn_fade > 0.0:
		# A slash or blast knocks the wind-up out of a zombie.
		a.creeper_fuse = 0.0
		a.windup = 0.0
		m._move(a, Vector2.ZERO, false, false, 0.0, dt)
		return
	if a.creeper and _advance_fuse(m, a, dt):
		return
	_pursue(m, a, dt)
	if not m.player.knocked_out and (m.player.dash > 0.0 or m.shield(m.player)):
		var bdist := 2.65 if a.giant else 2.2
		if absf(m.player.pos.y - a.pos.y) <= 1.8 and a.flat().distance_to(m.player.flat()) < bdist:
			m.blast_zombies(m.player.pos, 3.0)
			return
	if not a.creeper:
		_duel(m, a, dt)

static func _wait_outside_camp(m: Match, a: Runner, z: float) -> void:
	a.creeper_fuse = 0.0
	a.flung = 0.0
	a.knock_vel = Vector3.ZERO
	var wait_z := maxf(-m.track.course_length() + 45.0, z)
	a.reset_to(m._lift_above_blocks(m.track.ground(0.0 if a.giant else a.flank_side * 9.5, wait_z)))
	a.hp = a.max_hp
	a.heading = PI

# When the final boss leaves no room ahead, bring enemies back behind the player.
static func _respawn(m: Match, a: Runner, ahead: float) -> void:
	# Let Rookie players clear a room. Bring the next pack closer as
	# the player gains gear on the way into the Nether and the End.
	if m.easy and not a.giant:
		ahead += 36.0 - 12.0 * float(m.giant_era())
	var z := m.player.pos.z - ahead
	if m.track.is_safe_camp(z):
		z = m._adv_camp_north(z) - (58.0 if a.giant else 32.0 + float(a.id % 5) * 10.0)
	if m._near_encounter_gate(z):
		z -= 44.0
	if z < -m.track.course_length() + 40.0:
		z = m.player.pos.z + 32.0 + float(a.id % 4) * 3.0
	var x := 0.0 if a.giant else clampf(a.lane, -15.0, 15.0)
	a.reset_to(m._lift_above_blocks(m.track.ground(x, z)))
	a.hp = a.max_hp
	a.hit_flash = 0.0
	a.spawn_fade = 0.75
	a.stun = 0.0

# Return true only on detonation. The respawned Creeper skips pursuit this step.
static func _advance_fuse(m: Match, a: Runner, dt: float) -> bool:
	if not m.player.knocked_out and not m.shield(m.player) and absf(m.player.pos.y - a.pos.y) <= 2.4:
		var pdist := a.flat().distance_to(m.player.flat())
		if a.creeper_fuse <= 0.0 and pdist <= 5.2 and m._has_los(a.flat(), m.player.flat()):
			a.creeper_fuse = 0.90
			m.cue.emit("creeper_hiss", "Sss... Creeper! Dodge or slash away!", a)
	if a.creeper_fuse > 0.0:
		a.creeper_fuse -= dt
		if a.flat().distance_to(m.player.flat()) > 7.2 or m.player.knocked_out or not m._has_los(a.flat(), m.player.flat()):
			a.creeper_fuse = 0.0
		elif a.creeper_fuse <= 0.0:
			m.cue.emit("creeper_boom", "", a)
			var hit_player := (not m.player.knocked_out and not m.shield(m.player)
				and absf(m.player.pos.y - a.pos.y) <= 2.6
				and a.flat().distance_to(m.player.flat()) <= 6.2)
			_respawn(m, a, 42.0)
			if hit_player:
				m._damage_run_player(a, "Creeper")
			return true
	return false

static func _pursue(m: Match, a: Runner, dt: float) -> void:
	var target_actor := m._pursuit_target(a)
	var dir := Vector2.ZERO
	var pace := (7.8 if m.easy else 9.0) if a.giant else m._zombie_pace(a) * 0.92
	if a.creeper and a.creeper_fuse > 0.0:
		pace *= 0.35
	if a.slip_timer > 0.0:
		pace *= 0.45
	if a.windup > 0.0:
		pace *= 0.3
	if target_actor != null and a.flat().distance_to(target_actor.flat()) > 1.1:
		dir = (target_actor.flat() - a.flat()).normalized()
	else:
		var ang := m.elapsed * 0.8 + float(a.id) * 1.9
		dir = Vector2(cos(ang), sin(ang))
		pace *= 0.40
	for other in m.runners:
		if other == a or not other.zombie or other.flung > 0.0:
			continue
		var off := a.flat() - other.flat()
		var od_sq := off.length_squared()
		if od_sq < 4.0 and od_sq > 0.001:
			dir += off.normalized() * 0.65
	if dir.length_squared() > 0.01:
		dir = dir.normalized()
	if target_actor and (a.stalled > 0.12 or not a.route.is_empty()):
		dir = BotRoute.steer(m.track, m.smashed_blocks, a, m.elapsed, target_actor.flat(), dir)
	m._move(a, dir, false, false, pace, dt)

static func _can_strike(m: Match, a: Runner, target: Runner) -> bool:
	return (not target.knocked_out and not m.shield(target)
		and not m.track.is_safe_camp(target.pos.z) and absf(target.pos.y - a.pos.y) <= 1.6)

static func _duel(m: Match, a: Runner, dt: float) -> void:
	if a.stun > 0.0 or a.slip_timer > 0.0:
		a.windup = 0.0
		return
	var warning := (WINDUP if m.easy else WINDUP_BRISK) + (0.15 if a.giant else 0.0)
	if a.windup > 0.0:
		a.windup = maxf(0.0, a.windup - dt)
		if a.windup > 0.0:
			return
		var target := m.runners[a.windup_at]
		if (_can_strike(m, a, target)
			and a.flat().distance_to(target.flat()) <= strike_reach(a) + STRIKE_LUNGE
			and m._can_hit_from(a, target)):
			_land_blow(m, a, target)
		a.stun = maxf(a.stun, 0.45)
		return
	var best := INF
	for i in mini(m.squad, m.runners.size()):
		var target := m.runners[i]
		if not _can_strike(m, a, target):
			continue
		var near := a.flat().distance_to(target.flat())
		# Rear up early for someone running straight in, so they still get the warning.
		var soon := a.flat().distance_to(target.flat() + target.velocity * warning) if near < 9.0 else INF
		if minf(near, soon) < strike_reach(a) + 0.8 and near < best and m._can_hit_from(a, target):
			best = near
			a.windup = warning
			a.windup_at = i

static func _land_blow(m: Match, a: Runner, target: Runner) -> void:
	if target == m.player:
		if m.player.oiled > 0.0 and not a.giant:
			a.slip_timer = maxf(a.slip_timer, 2.4)
			a.stun = maxf(a.stun, 1.0)
			m.cue.emit("notice", "The zombie slid right off you!", a)
			return
		m._damage_run_player(a, m.giant_name() if a.giant else "Zombie")
		return
	if target.armor_plates > 0:
		target.armor_plates -= 1
		target.safe = maxf(target.safe, 2.8)
		m.blast_zombies(target.pos, 16.0)
		m.cue.emit("armor_block", "%s's armor blocked a zombie!" % target.name, target)
		return
	target.hp = maxi(0, target.hp - 1)
	if target.hp > 0:
		target.safe = maxf(target.safe, 1.6)
		a.blast_vel = (a.flat() - target.flat()).normalized() * 12.0
		a.blast_time = 0.24
		a.stun = maxf(a.stun, 0.9)
		if m.sidekicks.has(target.id):
			m.sidekicks[target.id].hurt(m, target)
		return
	target.knocked_out = true
	target.ko_timer = 0.0
	target.velocity = Vector2.ZERO
	m.cue.emit("jailed", "%s caught in Sky Jail! Press E to free them!" % target.name, target)
