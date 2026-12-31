extends RefCounted

## Zombie Run. The player races Pip, Nova and Jet, and every racer has three
## hearts. Monsters, rivals and fireballs all take one heart at a time.
## Each dimension sends its own monsters: zombies and Creepers, then piglins
## and Blazes, then Endermen. The match (m) still owns movement and collisions.
const Runner = preload("res://runner.gd")
const Track = preload("res://track.gd")

const HEARTS := 3
const PLACES := ["1st", "2nd", "3rd", "4th"]
const PRIZES := [30, 20, 10, 5]
const WALKERS := ["zombie", "piglin", "enderman"]
const LOOK_NAMES := {"zombie": "Zombie", "creeper": "Creeper", "piglin": "Piglin", "blaze": "Blaze", "enderman": "Enderman"}

const SLASH_REACH := 3.9
const SLASH_REST := 0.32
const RIVAL_REACH := 3.0
const RIVAL_WARNING := 0.6     # A rival lifts its sword this long before it swings.
const HIT_SAFE := 2.4
const FIRE_WARNING := 0.75     # A Blaze glows this long before it throws.
const FIRE_SPEED := 11.0
const ROD_SPEED := 42.0
const ROD_SHOTS := 5
const ROD_FULL := 10
const DROP_LIFE := 8.0

## The giant catches up now and then. The camera swings round to face the
## player, the giant fills the screen, and the road is kept clear meanwhile.
const MOMENT := 4.6
const SWING := 0.55
const MOMENT_EVERY := 34.0
const FIRST_MOMENT := 9.0
# Metres from the player to the giant's middle. Its face reaches much closer.
const LOOM_GAP: Array[float] = [29.0, 27.0, 50.5]
const RUNWAY := 100.0

var fireballs: Array[Dictionary] = []
var drops: Array[Dictionary] = []
var moment := 0.0
var finish_place := 0
var _next_moment := FIRST_MOMENT
var _line := INF
var _arrived: Array[int] = []
var _speed := 14.0      # The player's pace lately, within what a rival can run.
var _dice := RandomNumberGenerator.new()

func _init(m) -> void:
	_dice.seed = m.track.variant * 17 + 5
	for i in m.squad:
		var racer: Runner = m.runners[i]
		racer.max_hp = HEARTS
		racer.hp = HEARTS
		racer.sword_tier = 1
		racer.strike_cd = 7.0 + 3.0 * i
	for a: Runner in m.runners:
		if a.zombie:
			dress(m, a)

## The place a monster appears decides what it is.
func dress(m, a: Runner) -> void:
	if a.giant:
		return
	var era: int = m.giant_era(a.pos.z)
	var sparky := a.starts_as_creeper
	a.creeper = sparky and era == 0
	a.look = "creeper" if a.creeper else ("blaze" if sparky and era == 1 else WALKERS[era])
	a.name = LOOK_NAMES[a.look]
	a.windup = 0.0
	a.fire_cd = 1.2 + _dice.randf() * 1.6
	a.blink = 1.5 + _dice.randf() * 2.5

func monster_name(m, a: Runner) -> String:
	return m.giant_name() if a.giant else a.name

# --- Every tick ---

func update(m, dt: float) -> void:
	_speed = lerpf(_speed, clampf(-m.player.velocity.y, 10.0, 17.0), 1.0 - exp(-0.6 * dt))
	_update_places(m)
	_update_moment(m, dt)
	_update_fireballs(m, dt)
	_update_drops(m, dt)

func step(m, a: Runner, dt: float) -> void:
	if a.knocked_out:
		return
	if a.giant:
		if moment > 0.0:
			_loom(m, a, dt)
		else:
			_giant(m, a, dt)
	elif a.zombie:
		if moment > 0.0:
			# Below the road and out of the picture until the camera is back.
			a.pos.y = -60.0
			a.flung = 0.0
			a.knock_vel = Vector3.ZERO
		else:
			_monster(m, a, dt)
	else:
		_rival(m, a, dt)

# --- Places ---

# Everyone waits at a locked gate, so the order of arrival counts there.
func _update_places(m) -> void:
	var line: float = m._next_locked_gate_z()
	if line != _line:
		_line = line
		_arrived.clear()
	for i in m.squad:
		var a: Runner = m.runners[i]
		if not a.knocked_out and a.pos.z <= line + 12.5 and a.id not in _arrived:
			_arrived.append(a.id)

func _progress(m, a: Runner) -> float:
	if a.knocked_out and a != m.player:
		return -1000.0 - a.id
	var turn := _arrived.find(a.id)
	return -a.pos.z if turn < 0 else 100000.0 - turn

func standings(m) -> Array[Runner]:
	var out: Array[Runner] = []
	out.assign(m.runners.slice(0, m.squad))
	out.sort_custom(func(a, b): return _progress(m, a) > _progress(m, b))
	return out

func place(m) -> int:
	return standings(m).find(m.player) + 1

func finish(m) -> int:
	finish_place = place(m)
	return PRIZES[finish_place - 1]

# --- Hearts ---

## Racers compete in Zombie Run but fight together throughout Boss Battle.
func _can_target(m, attacker: Runner, target: Runner) -> bool:
	if attacker.zombie:
		return not target.zombie
	return target.zombie or (not m.boss_rush and target != attacker)

## One hit, whoever it came from. Returns whether it landed.
func hurt(m, victim: Runner, source: Runner, what: String) -> bool:
	if source != null and not _can_target(m, source, victim):
		return false
	if victim.knocked_out or m.shield(victim) or moment > 0.0:
		return false
	if victim == m.player:
		m._damage_run_player(source, what)
		if source != null and not source.zombie:
			m.player.safe = maxf(m.player.safe, 3.4)
		return true
	var by_player: bool = source == m.player
	victim.hit_flash = 0.22
	victim.windup = 0.0
	victim.safe = maxf(victim.safe, HIT_SAFE)
	victim.vy = maxf(victim.vy, 7.0)
	victim.air = maxf(victim.air, 0.12)
	if source != null:
		victim.blast_vel = (victim.flat() - source.flat()).normalized() * 11.0
		victim.blast_time = 0.24
	if victim.armor_plates > 0:
		victim.armor_plates -= 1
		m.cue.emit("armor_block", "%s's armor blocked it!" % victim.name if by_player else "", victim)
		return true
	victim.hp = maxi(0, victim.hp - 1)
	if by_player:
		m.tags += 1
		m.coins += 2
	if victim.hp > 0:
		m.cue.emit("rival_hit", "Got %s! %d left!" % [victim.name, victim.hp] if by_player else "", victim)
		return true
	victim.knocked_out = true
	victim.ko_timer = 0.0
	victim.velocity = Vector2.ZERO
	m.cue.emit("rival_out", "%s is out of hearts! Back at the next gate." % victim.name, victim)
	return true

## Small monsters fly off the road. A beaten Blaze leaves its rod behind.
func fling(m, a: Runner, by: Runner) -> void:
	var dx := a.pos.x - by.pos.x
	var side := signf(dx) if absf(dx) > 0.1 else a.flank_side
	a.creeper_fuse = 0.0
	a.windup = 0.0
	a.flung = 1.9
	a.knock_vel = Vector3(side * 28.0, 15.5, 4.0)
	a.velocity = Vector2.ZERO
	a.air = 0.2
	if by == m.player:
		m.coins += 2
		m.tags += 1
		if a.look == "blaze":
			drop_rod(m, a)

func drop_rod(m, a: Runner) -> void:
	var p: Runner = m.player
	var spot: Vector3 = m.track.ground(clampf(lerpf(p.pos.x, a.pos.x, 0.3), -10.0, 10.0), p.pos.z - 9.0)
	drops.append({"pos": m._lift_above_blocks(spot) + Vector3.UP * 1.1, "left": DROP_LIFE})

func _update_drops(m, dt: float) -> void:
	var p: Runner = m.player
	for i in range(drops.size() - 1, -1, -1):
		var drop := drops[i]
		drop.left -= dt
		if drop.left <= 0.0:
			drops.remove_at(i)
			continue
		var goal := p.pos + Vector3.UP
		var gap := goal.distance_to(drop.pos)
		if gap < 7.0:
			drop.pos = (drop.pos as Vector3).move_toward(goal, 16.0 * dt)
		if gap < 1.9 and not p.knocked_out:
			drops.remove_at(i)
			p.rod = mini(ROD_FULL, p.rod + ROD_SHOTS)
			m.cue.emit("rod_get", "Blaze rod! Click to throw fire!", p)

# --- The player's sword and blaze rod ---

func attack(m, a: Runner, aim: Vector2) -> void:
	var forward := aim.normalized() if aim.length_squared() > 0.001 else Vector2(sin(a.heading), -cos(a.heading))
	var reach := 6.8 if a.sword > 0.0 else SLASH_REACH
	var landed := false
	for z: Runner in m.runners:
		if not _can_hit(m, a, z, reach, forward):
			continue
		landed = true
		if z.giant:
			if z.stun <= 0.0:
				m.blast_zombies(a.pos, 7.2)
				m.coins += 2
				m.tags += 1
				m.cue.emit("notice", "Knocked %s back!" % m.giant_name(), z)
		elif z.zombie:
			fling(m, z, a)
		else:
			hurt(m, z, a, a.name)
	if not landed and a.rod > 0:
		_throw_fire(m, a, forward)
		return
	a.begin_swing("sword", SLASH_REST, forward)
	m.cue.emit("slash", "", a)

func _can_hit(m, a: Runner, z: Runner, reach: float, forward: Vector2) -> bool:
	if not _can_target(m, a, z) or z.flung > 0.0 or z.knocked_out or absf(a.pos.y - z.pos.y) > 2.8:
		return false
	if not z.zombie and m.shield(z):
		return false
	var offset := z.flat() - a.flat()
	if offset.length_squared() > reach * reach:
		return false
	return a.sword > 0.0 or offset.length_squared() <= 2.6 * 2.6 or offset.normalized().dot(forward) >= 0.26

func _throw_fire(m, a: Runner, forward: Vector2) -> void:
	a.rod -= 1
	var mark: Runner = null
	var best := INF
	for z: Runner in m.runners:
		if not _can_target(m, a, z) or z.flung > 0.0 or z.knocked_out or z.pos.y < -40.0 or (not z.zombie and m.shield(z)):
			continue
		var offset := z.flat() - a.flat()
		var miss := absf(forward.angle_to(offset))
		if offset.length() > 46.0 or miss > 0.42:
			continue
		var score := offset.length() + miss * 45.0
		if score < best:
			best = score
			mark = z
	var from := a.pos + Vector3(forward.x * 0.9, 1.2, forward.y * 0.9)
	var flight := Vector3(forward.x, 0.0, forward.y)
	if mark != null:
		var ahead := mark.velocity * (a.flat().distance_to(mark.flat()) / ROD_SPEED)
		flight = mark.pos + Vector3(ahead.x, 2.2 if mark.giant else 1.1, ahead.y) - from
	fireballs.append({"pos": from, "vel": flight.normalized() * ROD_SPEED, "owner": a.id, "left": 1.2})
	a.begin_swing("rod", SLASH_REST, forward)
	m.cue.emit("fireball", "", a)

func _update_fireballs(m, dt: float) -> void:
	for i in range(fireballs.size() - 1, -1, -1):
		var ball := fireballs[i]
		ball.left -= dt
		ball.pos += ball.vel * dt
		var point: Vector3 = ball.pos
		var owner: Runner = m.runners[ball.owner]
		if owner.zombie:
			# A Blaze's fireball rolls along at chest height, so it can be jumped.
			var floor_y: float = m.track.height_at(point.x, point.z)
			if floor_y > Track.VOID:
				ball.pos.y = lerpf(point.y, floor_y + 0.9, 1.0 - exp(-6.0 * dt))
		var gone: bool = ball.left <= 0.0
		for b in m.track.blocks_at(point.x, point.z):
			if not m.smashed_blocks.has(b.get("id", -1)) and point.y < b.y + b.h and absf(point.x - b.x) < b.w * 0.5 and absf(point.z - b.z) < b.d * 0.5:
				gone = true
		for z: Runner in m.runners:
			if gone or not _can_target(m, owner, z) or z.flung > 0.0 or z.knocked_out:
				continue
			var reach := 2.4 if z.giant else 1.25
			var middle := z.pos.y + (2.4 if z.giant else 1.0)
			if Vector2(point.x, point.z).distance_to(z.flat()) > reach or absf(point.y - middle) > (3.4 if z.giant else 1.35):
				continue
			gone = true
			m.cue.emit("fire_hit", "", z)
			if z.giant:
				m.blast_zombies(z.pos, 1.0)
			elif z.zombie:
				fling(m, z, owner)
			else:
				hurt(m, z, owner, owner.name)
		if gone:
			fireballs.remove_at(i)

# --- Rivals ---

func _rival(m, a: Runner, dt: float) -> void:
	var player: Runner = m.player
	var lead: float = player.pos.z - a.pos.z
	a.strike_cd = maxf(0.0, a.strike_cd - dt)
	# Rivals run as fast as the player does and drift either side of them, so
	# places keep changing hands. Turbos, short cuts and swords still tell,
	# because a rival has a top speed and loses ground when it is hit.
	var spot := (-4.0 if m.easy else 0.0) + 13.0 * sin(m.elapsed * 0.17 + a.id * 2.3)
	var pace := _speed + clampf((spot - lead) * 0.2, -4.5, 4.0)
	if lead > 34.0:
		pace = 4.0
	elif lead < -34.0:
		pace = 21.0
	var stop: float = m._next_locked_gate_z() + 8.0
	var goal_x := clampf(a.lane + 2.4 * sin(m.elapsed * 0.55 + a.id * 2.1), -11.5, 11.5)
	var forward := -1.0
	var dodge := false
	var foe := _rival_foe(m, a)
	if a.windup > 0.0:
		_rival_swing(m, a, dt)
	elif foe != null and a.stun <= 0.0:
		var gap := a.flat().distance_to(foe.flat())
		if gap <= (RIVAL_REACH if foe.zombie else RIVAL_REACH - 0.3):
			a.windup = 0.12 if foe.zombie else (RIVAL_WARNING if m.easy else RIVAL_WARNING * 0.7)
			a.windup_at = foe.id
			a.begin_swing("sword", a.windup + 0.22, foe.flat() - a.flat())
		elif not foe.zombie:
			goal_x = foe.pos.x
			pace += clampf((a.pos.z - foe.pos.z) * 0.6, -4.0, 4.0)
	if a.pos.z <= -m.track.course_length() - 2.0:
		return
	if a.pos.z <= stop:
		goal_x = clampf(a.lane + 5.5 * sin(m.elapsed * 0.9 + a.id * 2.0), -11.5, 11.5)
		forward = 0.15 if a.pos.z < stop - 1.5 else 0.0
		pace *= 0.8
	elif foe == null or foe.zombie:
		goal_x = _seek_item(m, a, goal_x)
	for z: Runner in m.runners:
		if not z.zombie or z.flung > 0.0 or absf(a.pos.z - z.pos.z) >= 9.5 or m.shield(a):
			continue
		var near := a.flat().distance_to(z.flat())
		if near < 9.5:
			var away := signf(a.pos.x - z.pos.x) if absf(a.pos.x - z.pos.x) > 0.1 else (1.0 if a.id % 2 == 0 else -1.0)
			goal_x = clampf(goal_x + away * (10.5 - near) * 0.7, -12.0, 12.0)
			dodge = dodge or (near < 4.2 and z.windup <= 0.0 and a.cooldown <= 0.0 and a.windup <= 0.0)
	if forward < 0.0:
		goal_x = m._avoid_obstacles(a, goal_x, a.pickaxe > 0.0)
	var steer := clampf((goal_x - a.pos.x) * 0.55, -1.2, 1.2)
	for i in range(1, m.squad):
		var other: Runner = m.runners[i]
		var offset := a.flat() - other.flat()
		if other != a and not other.knocked_out and offset.length_squared() < 2.5:
			steer += (signf(offset.x) if absf(offset.x) > 0.01 else (1.0 if a.id % 2 == 0 else -1.0)) * 0.85
	var direction := Vector2(steer, forward)
	direction = direction.normalized() if direction.length_squared() > 0.01 else Vector2.ZERO
	m._move(a, direction, a.air == 0.0 and m._approaching_hurdle(a, direction, 5.0), dodge, pace, dt)

# A hurt rival heads for food first. Food is only for the hungry, so a rival
# with all three hearts leaves it on the road for the player.
func _seek_item(m, a: Runner, fallback: float) -> float:
	var best := INF
	var goal := fallback
	for probe in [a.pos.z - 6.0, a.pos.z - 15.0]:
		for entry in m.track.items_near(probe):
			var item: Dictionary = m.items[entry.id]
			var food: bool = m.FOOD.has(item.kind)
			if item.taken or (food and a.hp >= a.max_hp):
				continue
			var ahead: float = a.pos.z - item.pos.z
			var across := absf(item.pos.x - a.pos.x)
			if ahead < 1.0 or ahead > 20.0 or across > 9.5:
				continue
			var score := Vector2(across, ahead).length() - (12.0 if food else 0.0)
			if score < best:
				best = score
				goal = clampf(item.pos.x, -12.0, 12.0)
	return goal

# Monsters in reach come first. Otherwise a rival picks a fight now and then
# with whoever is running beside it, and never takes a Rookie's last heart.
func _rival_foe(m, a: Runner) -> Runner:
	if moment > 0.0 or a.stun > 0.0:
		return null
	var best := 10.0
	var foe: Runner = null
	for z: Runner in m.runners:
		if absf(a.pos.z - z.pos.z) >= 10.0:
			continue
		if not _can_target(m, a, z) or z.giant or z.knocked_out or z.flung > 0.0 or z.pos.y < -40.0 or absf(z.pos.y - a.pos.y) > 1.9:
			continue
		var gap := a.flat().distance_to(z.flat())
		if z.zombie:
			if gap <= RIVAL_REACH and a.swing <= 0.0 and a.strike_cd < 100.0:
				return z
			continue
		if a.strike_cd > 0.0 or m.shield(z) or a.pos.z > -40.0 or (m.easy and z == m.player and z.hp <= 1):
			continue
		if gap < best:
			best = gap
			foe = z
	return foe

func _rival_swing(m, a: Runner, dt: float) -> void:
	a.windup = maxf(0.0, a.windup - dt)
	if a.windup > 0.0:
		return
	var foe: Runner = m.runners[a.windup_at]
	m.cue.emit("slash", "", a)
	var hit: bool = foe.flung <= 0.0 and not foe.knocked_out and a.flat().distance_to(foe.flat()) <= RIVAL_REACH + 0.9 and absf(a.pos.y - foe.pos.y) <= 1.9
	if foe.zombie:
		if hit:
			fling(m, foe, a)
		return
	a.strike_cd = _dice.randf_range(8.0, 13.0) if m.easy else _dice.randf_range(4.5, 8.0)
	if hit:
		hurt(m, foe, a, a.name)

# --- Monsters ---

func spawn_flank(m, a: Runner) -> void:
	var track: Track = m.track
	var player_z: float = m.player.pos.z
	var limit := -track.course_length() + 45.0
	var x := a.flank_side * 12.2
	var z := minf(8.0, player_z + 26.0 + float(a.id - 4) * 8.0)
	if a.id >= 9:
		var idx := a.id - 9
		x = [-7.5, 7.5, -3.5, 4.0][idx]
		z = maxf(limit, player_z - 26.0 - float(idx) * 14.0)
		if m._near_encounter_gate(z):
			z = maxf(limit, z - 26.0)
	elif a.id >= 6:
		var ahead_z := maxf(limit, player_z - 68.0 - float(a.id - 6) * 16.0)
		if not m._near_encounter_gate(ahead_z):
			z = ahead_z
	a.reset_to(m._lift_above_blocks(track.ground(x, z)))
	a.spawn_fade = 0.75
	a.heading = 0.0
	dress(m, a)

func _monster(m, a: Runner, dt: float) -> void:
	var player: Runner = m.player
	if a.flung > 0.0:
		a.creeper_fuse = 0.0
		a.pos += a.knock_vel * dt
		a.knock_vel.y -= m.FALL_GRAVITY * dt
		if a.pos.y < -18.0:
			spawn_flank(m, a)
		return
	var gap: float = a.pos.z - player.pos.z
	if a.knock_vel != Vector3.ZERO or a.pos.y < -40.0 or gap > (22.0 if a.id >= 9 else 48.0) or gap < -92.0:
		spawn_flank(m, a)
		gap = a.pos.z - player.pos.z
	if a.creeper and _creep(m, a, dt):
		return
	if a.look == "enderman":
		_teleport(m, a, dt)
	var target: Runner = m._pursuit_target(a)
	var pace: float = m._zombie_pace(a)
	var direction: Vector2
	if a.creeper and a.creeper_fuse > 0.0:
		pace *= 0.35
	if a.look == "blaze":
		direction = Vector2(clampf((player.pos.x + 5.0 * sin(m.elapsed * 0.9 + a.id * 2.0) - a.pos.x) * 0.3, -0.7, 0.7), -1.0)
	elif target == null or a.flat().distance_to(target.flat()) < 1.2:
		direction = Vector2(-a.flank_side * 0.2, -1.0)
	else:
		var goal_x: float = m._avoid_obstacles(a, clampf(target.pos.x + (a.id - 5.5) * 1.1, -12.5, 12.5), true)
		direction = Vector2(clampf((goal_x - a.pos.x) * 0.45, -0.9, 0.9), -1.0)
	for other: Runner in m.runners:
		if other == a or not other.zombie or other.flung > 0.0:
			continue
		var offset := a.flat() - other.flat()
		if offset.length_squared() < 2.25:
			direction.x += (signf(offset.x) if absf(offset.x) > 0.01 else a.flank_side) * 0.85
	direction = direction.normalized()
	m._move(a, direction, a.air == 0.0 and m._approaching_hurdle(a, direction, 5.0), false, pace, dt)
	if a.look == "blaze":
		_burn(m, a, dt)
	_touch(m, a, 1.55, 1.65)

## Dashing or shielded players knock monsters away. Anyone else loses a heart.
func _touch(m, a: Runner, reach: float, mate_reach: float) -> void:
	var player: Runner = m.player
	if a.spawn_fade > 0.0:
		return
	if not player.knocked_out and m.shield(player):
		if absf(player.pos.y - a.pos.y) <= 1.8 and a.flat().distance_to(player.flat()) < (2.65 if a.giant else 2.2):
			if player.dash > 0.0 and a.look == "blaze" and a.flung <= 0.0:
				drop_rod(m, a)
			if m.blast_zombies(player.pos, 3.0) > 0:
				m.cue.emit("notice", ("Knocked %s back!" % m.giant_name()) if a.giant else "Blasted %s %s off the edge!" % ["an" if a.look == "enderman" else "a", a.name], player)
			return
	for i in range(1, m.squad):
		var rival: Runner = m.runners[i]
		if rival.knocked_out or m.shield(rival) or rival.pos.z >= -25.0 or absf(rival.pos.y - a.pos.y) > 1.6:
			continue
		if a.flat().distance_to(rival.flat()) < mate_reach:
			hurt(m, rival, a, monster_name(m, a))
	if a.creeper or player.knocked_out or m.shield(player) or absf(player.pos.y - a.pos.y) > 1.6:
		return
	if a.flat().distance_to(player.flat()) < reach:
		hurt(m, player, a, monster_name(m, a))

func _creep(m, a: Runner, dt: float) -> bool:
	var player: Runner = m.player
	var near := a.flat().distance_to(player.flat())
	if a.creeper_fuse <= 0.0:
		if near <= 5.2 and not player.knocked_out and not m.shield(player) and absf(player.pos.y - a.pos.y) <= 2.2:
			a.creeper_fuse = 0.90
			m.cue.emit("creeper_hiss", "Sss... Creeper! Slash it or run!", a)
		return false
	a.creeper_fuse -= dt
	if near > 7.2 or player.knocked_out:
		a.creeper_fuse = 0.0
		return false
	if a.creeper_fuse > 0.0:
		return false
	m.cue.emit("creeper_boom", "", a)
	var centre := a.pos
	spawn_flank(m, a)
	for i in m.squad:
		var racer: Runner = m.runners[i]
		if absf(racer.pos.y - centre.y) <= 2.5 and racer.flat().distance_to(Vector2(centre.x, centre.z)) <= 6.2:
			hurt(m, racer, a, "Creeper")
	return true

func _burn(m, a: Runner, dt: float) -> void:
	var player: Runner = m.player
	a.heading = lerp_angle(a.heading, atan2(player.pos.x - a.pos.x, a.pos.z - player.pos.z), 1.0 - exp(-10.0 * dt))
	if a.windup > 0.0:
		a.windup = maxf(0.0, a.windup - dt)
		if a.windup <= 0.0:
			var speed := FIRE_SPEED if m.easy else FIRE_SPEED * 1.5
			var reach := a.flat().distance_to(player.flat())
			var closing := maxf(4.0, speed + player.velocity.dot((a.flat() - player.flat()).normalized()))
			var aim := player.flat() + player.velocity * (reach / closing) - a.flat()
			var flight := aim.normalized() * speed
			fireballs.append({"pos": a.pos + Vector3(0.0, 1.7, 0.0), "vel": Vector3(flight.x, 0.0, flight.y), "owner": a.id, "left": 3.2})
			m.cue.emit("fireball", "", a)
		return
	var gap: float = player.pos.z - a.pos.z
	if a.fire_cd <= 0.0 and gap > 8.0 and gap < 36.0 and not player.knocked_out and a.spawn_fade <= 0.0 and player.pos.z < -40.0:
		a.windup = FIRE_WARNING
		a.fire_cd = 4.2 if m.easy else 3.0

# An Enderman steps through nowhere. It comes out beside or ahead of the
# player, never on top of them, and needs a moment before it can grab.
func _teleport(m, a: Runner, dt: float) -> void:
	var player: Runner = m.player
	a.blink = maxf(0.0, a.blink - dt)
	if a.blink > 0.0 or player.knocked_out or player.away_from_ground > 0.0 or absf(a.pos.z - player.pos.z) > 60.0:
		return
	a.blink = _dice.randf_range(2.8, 4.6)
	var ahead := _dice.randf() < 0.5
	var x := clampf(player.pos.x + (_dice.randf_range(-3.5, 3.5) if ahead else a.flank_side * _dice.randf_range(4.0, 7.0)), -12.0, 12.0)
	var z: float = player.pos.z + (-_dice.randf_range(17.0, 24.0) if ahead else _dice.randf_range(5.0, 8.0))
	if m._near_encounter_gate(z):
		return
	m.cue.emit("blink", "", a)
	a.pos = m._lift_above_blocks(m.track.ground(x, minf(8.0, z)))
	a.velocity = Vector2.ZERO
	a.spawn_fade = 0.45
	m.cue.emit("blink", "", a)

# --- The giant ---

func _giant(m, a: Runner, dt: float) -> void:
	var player: Runner = m.player
	var gap: float = a.pos.z - player.pos.z
	var pace: float = (8.6 if m.easy else 10.0) + float(m.track.zone_index(player.pos.z)) * 0.15
	a.mob_tier = m.zone_tier(player.pos.z)
	a.giant_era = m.giant_era()
	if gap > 65.0:
		a.reset_to(m._lift_above_blocks(m.track.ground(clampf(player.pos.x, -6.0, 6.0), minf(9.0, player.pos.z + 28.0))))
		a.spawn_fade = 0.5
		a.heading = 0.0
		gap = a.pos.z - player.pos.z
	elif gap > 30.0:
		pace = minf(28.0, pace + gap - 26.0)
	var target: Runner = player
	if player.knocked_out:
		var standing: Array[Runner] = m._standing_mates()
		target = null if standing.is_empty() else m._nearest_runner(standing, a.flat())
	var off_road: bool = target == player and absf(player.pos.x) > 13.5
	var goal_x := clampf(player.pos.x, -26.0, 26.0)
	if not off_road:
		goal_x = m._avoid_obstacles(a, clampf(target.pos.x if target else 0.0, -10.5, 10.5), true)
	var direction := Vector2(clampf((goal_x - a.pos.x) * 0.55, -0.95, 0.95), 0.25 if gap < -6.0 else -1.0).normalized()
	var jump: bool = a.air == 0.0 and m._approaching_hurdle(a, direction, 5.0)
	if a.air == 0.0 and a.giant_era < 2 and off_road:
		jump = jump or m.track.height_at(a.pos.x + direction.x * 2.4, a.pos.z + direction.y * 2.4) == Track.VOID
	m._move(a, direction, jump, false, pace, dt)
	_touch(m, a, 2.05, 2.15)

func hurry_moment() -> void:
	_next_moment = minf(_next_moment, 6.0)

## How far the camera has swung round, from 0 (behind) to 1 (in front).
func turn() -> float:
	if moment <= 0.0:
		return 0.0
	return smoothstep(0.0, SWING, MOMENT - moment) * smoothstep(0.0, SWING, moment)

func _update_moment(m, dt: float) -> void:
	var player: Runner = m.player
	if moment > 0.0:
		moment = maxf(0.0, moment - dt)
		if moment <= 0.0 or player.knocked_out or not m.active_encounter.is_empty():
			_end_moment(m)
		return
	# Only time spent running counts, so a pause for thought is never punished.
	if player.velocity.y < -6.0 and player.pos.z < -60.0:
		_next_moment -= dt
	if _next_moment <= 0.0 and _runway(m):
		_start_moment(m)

func _runway(m) -> bool:
	var player: Runner = m.player
	if player.knocked_out or player.air > 0.0 or player.stun > 0.0 or absf(player.pos.x) > 11.5 or not m.active_encounter.is_empty():
		return false
	if m.boss_rush or m._next_locked_gate_z() > player.pos.z - RUNWAY:
		return false
	# Caves have a roof and mazes have walls. Neither has room for a giant.
	for ahead in [0.0, RUNWAY]:
		if m.track.zone_kind(player.pos.z - ahead) in ["cave", "maze"]:
			return false
	return m.giant_era(player.pos.z - RUNWAY) == m.giant_era()

func _start_moment(m) -> void:
	var giant: Runner = m.giant_zombie()
	if giant == null:
		return
	moment = MOMENT
	_next_moment = MOMENT_EVERY
	fireballs.clear()
	for a: Runner in m.runners:
		if a.zombie:
			a.stun = 0.0   # A stunned monster would miss its cue to leave the road.
	giant.reset_to(m.track.ground(m.player.pos.x * 0.6, m.player.pos.z + LOOM_GAP[m.giant_era()]))
	giant.stun = 0.0
	m.cue.emit("giant_moment", "RUN! %s is right behind you!" % m.giant_name(), giant)

func _end_moment(m) -> void:
	var giant: Runner = m.giant_zombie()
	moment = 0.0
	if giant == null:
		return
	giant.reset_to(m._lift_above_blocks(m.track.ground(clampf(giant.pos.x, -8.0, 8.0), minf(9.0, m.player.pos.z + 26.0))))
	giant.stun = 1.2
	if not m.player.knocked_out:
		m.player.safe = maxf(m.player.safe, 1.6)
		m.coins += 5
		m.cue.emit("giant_lost", "Phew! You got away! +5 coins", giant)

# The giant thunders along just behind the player for the camera.
func _loom(m, a: Runner, dt: float) -> void:
	var player: Runner = m.player
	a.giant_era = m.giant_era()
	a.mob_tier = m.zone_tier(player.pos.z)
	# It charges in while the camera is still turning.
	var gap: float = LOOM_GAP[m.giant_era()] + 0.9 * sin(m.elapsed * 2.1) + 9.0 * exp(-2.6 * (MOMENT - moment))
	var spot := Vector2(lerpf(a.pos.x, player.pos.x * 0.7, 1.0 - exp(-2.0 * dt)), player.pos.z + gap)
	a.moving = true
	a.stride += maxf(6.0, player.velocity.length()) * dt * 0.62
	a.velocity = Vector2.ZERO
	a.heading = 0.0
	a.stun = 0.0
	a.air = 0.0
	a.pos = m.track.ground(spot.x, spot.y)

## The player cannot see the road while the camera faces them, so the legs
## find their own way: round obstacles, over hurdles and never off the edge.
func autopilot(m) -> Dictionary:
	var player: Runner = m.player
	var goal_x: float = m._avoid_obstacles(player, clampf(player.pos.x, -9.0, 9.0))
	var direction := Vector2(clampf((goal_x - player.pos.x) * 0.55, -0.9, 0.9), -1.0).normalized()
	return {"move": direction, "jump": player.air == 0.0 and m._approaching_hurdle(player, direction, 4.0)}
