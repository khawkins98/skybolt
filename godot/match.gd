extends RefCounted

## Authoritative game clock. Menus stop calling tick, so boosts, AI and pickups
## all wait for the learner. Input and camera belong to the desktop controller.
signal cue(key: String, msg: String, actor)

const Runner = preload("res://runner.gd")
const Track = preload("res://track.gd")
const Mode = preload("res://mode.gd")
const EPS := 0.00001
const STEP := 1.0 / 60.0
const BODY_RADIUS := 0.41
const FALL_GRAVITY := 29.0
const JUMP_SPEED := 11.6
const SUPER_SPEED := 17.6
const CAPTURE_DISTANCE := 3.2
const DASH_COOLDOWN := 2.4
const BOLT_COOLDOWN := 0.55
const BOLT_SPEED := 46.0
const BOLT_LIFE := 0.85
const BOLT_RADIUS := 1.45
const ITEM_RESPAWN := 24.0
const BUFF_KEYS := ["speed", "shield", "jump"]
const TIER_NAMES := ["Shamblers", "Sprinters", "Shadow Pack", "Void Pack"]

var track: Track
var mode: String
var spec: Dictionary
var explore := false
var easy := true
var runners: Array[Runner] = []
var player: Runner
var pad: Vector3
var stars: Array[Dictionary]
var items: Array[Dictionary]
var bolts: Array[Dictionary] = []
var boosts := {"speed": 0.0, "shield": 0.0, "jump": 0.0}
var unlocked_gates: Dictionary = {}
var defeated_bosses: Dictionary = {}
var active_encounter: Dictionary = {}
var elapsed := 0.0
var blue := 0
var red := 0
var tags := 0
var coins := 0
var bonus := 0
var items_collected := 0
var revives := 0
var boss_rush := false
var checkpoint := 0
var caught := 0
var done := false
var _hint_wait := 0.0

func _init(course: Track, rookie: bool = true) -> void:
	track = course
	mode = track.mode
	spec = Mode.of(mode)
	easy = rookie
	pad = track.classroom
	# Multiple replays may share the same procedural geometry, never pickup state.
	stars = track.pickups.duplicate(true)
	items = track.items.duplicate(true)
	for i in range(8):
		var actor := Runner.new(i)
		match mode:
			"flag":
				_place_flag_runner(actor)
			"run":
				_place_racer(actor)
			_:
				push_error("Unknown Skybolt mode: " + mode)
		actor.reset_to(actor.spawn)
		runners.append(actor)
	player = runners[0]

func _place_flag_runner(a: Runner) -> void:
	var mirror := 1.0 if track.variant % 2 == 0 else -1.0
	var bz: float = track.base_z
	var roles := ["player","courier","scout","guard","scout","courier","patrol","guard"]
	var lanes := [0.0,-52.0,52.0,0.0,0.0,52.0,0.0,0.0]
	var starts := [
		Vector2(0, bz - 7.0), Vector2(-4, bz - 6.0), Vector2(4, bz - 6.0), Vector2(2.4, bz - 11.0),
		Vector2(0, 95.0), Vector2(4, -(bz - 6.0)), Vector2(0, -100.0), Vector2(-2, -(bz - 11.0))
	]
	a.role = roles[a.id]
	a.lane = lanes[a.id] * mirror
	var start: Vector2 = starts[a.id]
	a.spawn = track.ground(start.x * mirror, start.y)

func _place_racer(a: Runner) -> void:
	a.zombie = a.id >= 4
	a.heading = 0.0
	a.role = "zombie" if a.zombie else "racer"
	a.flank_side = -1.0 if a.id % 2 == 0 else 1.0
	a.lane = [0.0, -5.0, 5.0, 9.0, -5.0, 5.0, -12.5, 12.5][a.id]
	if a.zombie:
		var start_z: float = (7.5 if a.id == 4 else 9.0) if a.id < 6 else (-56.0 if a.id == 6 else -74.0)
		a.spawn = _lift_above_blocks(track.ground(a.lane, start_z))
	else:
		a.spawn = track.ground(a.lane, 0.0)

func carrier(side: int) -> Runner:
	for a in runners:
		if a.side == side and a.carry:
			return a
	return null

func shield(a: Runner) -> bool:
	return a.safe > 0 or a.dash > 0 or (a.side == 1 and boosts.shield > 0)

func teleport(x: float,z: float) -> void:
	var open := track.height_at(x,z) > Track.VOID
	for b in track.around(z):
		if _inside(x,z,b):
			open = false
			break
	player.reset_to(track.ground(x,z) if open else track.safe_point(z))
	player.safe = 1.2
	player.stun = 0.0
	player.last_pad = Vector2.INF
	player.pad_lock = 0

func tick(dt: float, move: Vector2, jump: bool, dash: bool, fire: bool = false, crouch: bool = false, aim: Vector2 = Vector2.ZERO) -> void:
	# Bounded substeps keep both dashing collision checks and bot steering
	# consistent across different desktop refresh rates.
	while dt > EPS and not done:
		var step := minf(dt, STEP)
		elapsed += step
		_hint_wait = maxf(0.0, _hint_wait - step)
		for key in BUFF_KEYS:
			boosts[key] = maxf(0.0, boosts[key] - step)
		if mode == "flag":
			for item in items:
				if item.taken and float(item.get("respawn", 0.0)) > 0.0:
					item["respawn"] = maxf(0.0, float(item.respawn) - step)
					if float(item.respawn) <= 0.0:
						item.taken = false
		player.advance_timers(step)
		player.crouch = crouch and mode == "flag" and not player.knocked_out and player.dash <= 0.0
		if fire and mode == "flag" and not player.knocked_out and player.stun <= 0.0:
			var fire_dir: Vector2 = aim.normalized() if aim.length_squared() > 0.001 else Vector2(sin(player.heading), -cos(player.heading))
			player.heading = atan2(fire_dir.x, -fire_dir.y)
			_fire_bolt(player, fire_dir)
		if player.knocked_out:
			_move(player, Vector2.ZERO, false, false, 0.0, step)
			if not explore and mode == "run" and player.ko_timer >= 3.0 and active_encounter.get("kind", "") in ["jailbreak", "revive"]:
				encounter_correct()
		else:
			_move(player,move,jump,dash,float(spec.player_pace),step)
		_collect(step)
		_collect_items()
		if mode == "flag":
			_update_stealth()
			_update_bolts(step)
		if not explore:
			for i in range(1,runners.size()):
				var a := runners[i]
				a.advance_timers(step)
				match mode:
					"flag":
						_flag_bot(a,step)
					"run":
						_race_bot(a,step)
					_:
						push_error("Unknown Skybolt mode: " + mode)
			match mode:
				"flag":
					_flags()
				"run":
					_separate_runners()
					_race()
				_:
					push_error("Unknown Skybolt mode: " + mode)
			if done:
				cue.emit("finish","",player)
		jump = false
		dash = false
		fire = false
		dt -= step

func zone_tier(z: float) -> int:
	var d := track.zone_index(z)
	if d < 4:
		return 0
	if d < 9:
		return 1
	if d < 14:
		return 2
	return 3

func _standing_mates() -> Array[Runner]:
	var out: Array[Runner] = []
	for i in range(1, mini(4, runners.size())):
		if not runners[i].knocked_out:
			out.append(runners[i])
	return out

func _nearest_runner(pool: Array[Runner], point: Vector2) -> Runner:
	var best := pool[0]
	var best_d := best.flat().distance_squared_to(point)
	for i in range(1, pool.size()):
		var d := pool[i].flat().distance_squared_to(point)
		if d < best_d:
			best = pool[i]
			best_d = d
	return best

func jailed_names() -> Array[String]:
	var out: Array[String] = []
	for i in range(1, mini(4, runners.size())):
		if runners[i].knocked_out:
			out.append(runners[i].name)
	return out

func free_jailed_mate() -> String:
	for i in range(1, mini(4, runners.size())):
		var mate := runners[i]
		if mate.knocked_out:
			mate.reset_to(track.safe_point(player.pos.z - 3.5))
			mate.revive()
			revives += 1
			return mate.name
	return ""

func _revive_all_mates() -> int:
	var woken := 0
	for i in range(1, mini(4, runners.size())):
		var mate := runners[i]
		if mate.knocked_out:
			mate.reset_to(track.safe_point(player.pos.z - 3.0 - float(i)))
			mate.revive()
			revives += 1
			woken += 1
	return woken

func _lift_above_blocks(pos: Vector3) -> Vector3:
	for b in track.around(pos.z):
		if _inside(pos.x, pos.z, b):
			pos.y = maxf(pos.y, b.y + b.h)
	return pos

func _near_encounter_gate(z: float) -> bool:
	for gate in Track.BARRIER_GATES:
		if absf(z - (-float(gate) * track.checkpoint_spacing)) < 22.0:
			return true
	for gate in Track.BOSS_GATES:
		if absf(z - (-float(gate) * track.checkpoint_spacing)) < 22.0:
			return true
	return false

func _spawn_flank_zombie(a: Runner) -> void:
	var z: float = minf(8.0, player.pos.z + 26.0 + float(a.id - 4) * 8.0)
	if a.id >= 6:
		var ahead_z: float = maxf(-track.race_length + 45.0, player.pos.z - 68.0 - float(a.id - 6) * 16.0)
		if not _near_encounter_gate(ahead_z):
			z = ahead_z
	var pos := _lift_above_blocks(track.ground(a.flank_side * 12.2, z))
	a.reset_to(pos)
	a.spawn_fade = 0.75
	a.heading = 0.0

func blast_zombies(origin: Vector3, radius: float) -> int:
	var blasted := 0
	var radius_sq := radius * radius
	for a in runners:
		if not a.zombie or a.flung > 0.0:
			continue
		var dx := a.pos.x - origin.x
		var dz := a.pos.z - origin.z
		if dx * dx + dz * dz > radius_sq:
			continue
		var side := signf(dx) if absf(dx) > 0.1 else a.flank_side
		a.flung = 1.9
		a.knock_vel = Vector3(side * 25.0, 14.5, 4.0)
		a.velocity = Vector2.ZERO
		a.air = 0.2
		cue.emit("blast", "", a)
		blasted += 1
	return blasted

func _push_zombies_back(distance: float) -> void:
	for zombie in runners:
		if not zombie.zombie:
			continue
		var z := minf(8.0, player.pos.z + maxf(distance, 18.0 + float(zombie.id - 4) * 3.0))
		zombie.reset_to(_lift_above_blocks(track.ground(zombie.flank_side * 11.5, z)))
		zombie.heading = 0.0

func _collect(dt: float) -> void:
	var collect_sq := 30.25 if player.magnet > 0.0 else 2.25
	var span := 12.0 if player.magnet > 0.0 else 0.0
	var start_bin := floori((player.pos.z - span) / 8.0)
	var end_bin := floori((player.pos.z + span) / 8.0)
	for bin in range(start_bin, end_bin + 1):
		for entry in track.stars_near(bin * 8.0):
			if maxi(start_bin, floori((float(entry.pos.z) - 2.0) / 8.0)) != bin:
				continue
			var star := stars[entry.id]
			if star.taken:
				continue
			var point: Vector3 = star.pos
			if player.magnet > 0.0 and player.flat().distance_squared_to(Vector2(point.x, point.z)) <= 144.0:
				point = point.move_toward(player.pos + Vector3.UP, 26.0 * dt)
				star.pos = point
			if absf(player.pos.y + 1.0 - point.y) > (3.5 if player.magnet > 0.0 else 2.25):
				continue
			if player.flat().distance_squared_to(Vector2(point.x, point.z)) > collect_sq:
				continue
			star.taken = true
			coins += 5 if star.bonus else 1
			if star.bonus:
				bonus += 1
			cue.emit("star","+5 coins!" if star.bonus else "",player)

func _collect_items() -> void:
	if player.knocked_out:
		return
	for entry in track.items_near(player.pos.z):
		var item := items[entry.id]
		if item.taken:
			continue
		var point: Vector3 = item.pos
		if absf(player.pos.y + 1.0 - point.y) > 2.4:
			continue
		if player.flat().distance_squared_to(Vector2(point.x, point.z)) > 3.0:
			continue
		item.taken = true
		if mode == "flag":
			item["respawn"] = ITEM_RESPAWN
		items_collected += 1
		match item.kind:
			"turbo":
				player.rush = maxf(player.rush, 4.5)
				if mode == "flag":
					var bumped := _shockwave(player.pos, 9.0, player.side, player)
					cue.emit("pad", "Turbo Cell! Speed burst" + (" + bumped %d!" % bumped if bumped > 0 else "!"), player)
				else:
					var blasted := blast_zombies(player.pos, 14.0)
					cue.emit("pad", "Turbo Cell! Speed burst" + (" + blasted %d!" % blasted if blasted > 0 else "!"), player)
			"cloak":
				player.cloak = maxf(player.cloak, 8.0)
				player.spotted = 0.0
				for other in runners:
					if other.side != player.side:
						other.alert = 0.0
						other.search_timer = 0.0
				cue.emit("cloak", "Stealth Cloak! Invisible for 8s!", player)
			"shockwave":
				var hit := _shockwave(player.pos, 18.0, player.side, player)
				cue.emit("shock", "Shockwave! Blasted %d rivals!" % hit if hit > 0 else "Shockwave pulse!", player)
			"aegis":
				player.safe = maxf(player.safe, 6.0)
				var blasted := blast_zombies(player.pos, 22.0)
				cue.emit("pad", "Blast Shield! Blasted %d zombies!" % blasted if blasted > 0 else "Blast Shield! Protected!", player)
			"magnet":
				player.magnet = maxf(player.magnet, 10.0)
				var woken := _revive_all_mates()
				var blasted := blast_zombies(player.pos, 18.0)
				var msg := "Team Core! Magnet"
				if woken > 0:
					msg += " + freed %d" % woken
				if blasted > 0:
					msg += " + blasted %d" % blasted
				cue.emit("pad", msg + "!", player)
			"key":
				if not jailed_names().is_empty() and active_encounter.is_empty():
					active_encounter = {"kind": "rescue", "gate": checkpoint, "boss": "", "name": "Sky Jail Key", "hp": 1, "max_hp": 1}
					cue.emit("rescue", "Sky Jail Key! Solve 1 puzzle to free everyone!", player)
				else:
					coins += 5
					var blasted := blast_zombies(player.pos, 16.0)
					cue.emit("pad", "Sky Key! +5 coins" + (" + blasted %d!" % blasted if blasted > 0 else "!"), player)

func _move(a: Runner, move: Vector2, jump: bool, dash: bool, pace: float, dt: float) -> void:
	var start := a.flat()
	if a.stun > 0:
		move = Vector2.ZERO
		dash = false
		jump = false
	var direction := move.normalized() if move.length_squared() > 0.001 else Vector2.ZERO
	if a == player and easy and absf(direction.y) > 0.9:
		# Keep a novice aligned at narrow bridge entries. Deliberate strafing
		# overrides this correction. A steady push against a low hurdle helps
		# after the jump prompt has had time to be read.
		var ahead := a.flat() + Vector2(0, signf(direction.y) * 2.0)
		if track.height_at(ahead.x,ahead.y) == Track.VOID:
			var lane := _lane_of(a.pos.x) if spec.has_flags else 0.0
			direction = Vector2(signf(lane-a.pos.x),direction.y).normalized()
		if a.stalled > 1.2 and _approaching_hurdle(a,direction,1.0):
			jump = true
	if direction != Vector2.ZERO:
		a.heading = atan2(direction.x,-direction.y)
	if dash and a.cooldown <= 0:
		a.dash = 0.34
		a.cooldown = DASH_COOLDOWN
		if a == player:
			cue.emit("dash","",a)
	if jump:
		a.jump_buffer = 0.14
	if a.jump_buffer > 0 and a.air < 0.1 and a.vy <= 0:
		a.vy = SUPER_SPEED if a.side == 1 and boosts.jump > 0 else JUMP_SPEED
		a.jump_buffer = 0.0
		a.air = 0.12
		if a == player:
			cue.emit("jumpFX","",a)
	if a.side == 1 and boosts.speed > 0:
		pace *= 1.4
	if a.rush > 0:
		pace *= 1.35
	if a.crouch and a.dash <= 0:
		pace *= 0.62
	if a.dash > 0:
		pace = minf(48.0,pace * 2.05)
		direction = Vector2(sin(a.heading),-cos(a.heading))
	var speed_change := 175.0 if a.air == 0 else 112.0
	if a.dash > 0 or a != player:
		a.velocity = direction * pace
	else:
		a.velocity = a.velocity.move_toward(direction * pace,speed_change * dt)
	var dx := a.velocity.x * dt
	var dz := a.velocity.y * dt
	if absf(dx) > EPS:
		if _can_enter(a,a.pos.x+dx,a.pos.z):
			a.pos.x += dx
		else:
			a.velocity.x = 0
	if absf(dz) > EPS:
		if _can_enter(a,a.pos.x,a.pos.z+dz):
			a.pos.z += dz
		else:
			a.velocity.y = 0
	var moved := a.flat().distance_to(start)
	a.moving = moved > EPS
	a.stride += moved * 1.18
	_land(a,dt)
	_use_pads(a)
	a.stalled = a.stalled + dt if moved < dt and direction != Vector2.ZERO else 0.0
	if a == player and a.stalled > 0.3 and _hint_wait <= 0:
		_hint_wait = 5.0
		var hint := "Steer back onto the path"
		var ahead := a.flat()+direction*0.95
		for b in track.around(ahead.y):
			if _inside(ahead.x,ahead.y,b):
				hint = "Space to jump or steer around" if b.h <= 2 else "Turn or sidestep around the wall"
		cue.emit("notice",hint,a)

func _inside(x: float,z: float,b: Dictionary) -> bool:
	return absf(x - b.x) < b.w*0.5 + BODY_RADIUS and absf(z-b.z) < b.d*0.5 + BODY_RADIUS

func _can_enter(a: Runner,x: float,z: float) -> bool:
	var floor_y := track.height_at(x,z)
	if floor_y == Track.VOID:
		return a == player and not easy
	if a.away_from_ground > 0 and a.pos.y < floor_y - 0.2:
		return false
	for b in track.around(z):
		if a.pos.y < b.y + b.h - 0.02 and _inside(x,z,b):
			return false
	return true

func _land(a: Runner,dt: float) -> void:
	var floor_y := track.height_at(a.pos.x,a.pos.z)
	var top := floor_y
	for b in track.around(a.pos.z):
		if _inside(a.pos.x,a.pos.z,b) and a.pos.y >= b.y + b.h - 0.02:
			top = maxf(top,b.y+b.h)
	var was_grounded := a.air == 0.0
	a.air += dt
	a.vy -= FALL_GRAVITY * dt
	a.pos.y += a.vy * dt
	# Follow a gentle downhill slope without hopping on every physics step.
	if a.vy <= 0 and (a.pos.y <= top or (was_grounded and a.pos.y-top < 0.32)):
		a.pos.y = top
		a.vy = 0
		a.air = 0
		if top == floor_y:
			a.last_safe = a.pos
	if floor_y != Track.VOID:
		a.away_from_ground = 0.0
	else:
		a.away_from_ground += dt
		if a.pos.y < a.last_safe.y - 4.5 or a.away_from_ground > 1.9:
			var spot := a.last_safe
			if spec.checkpoint_rescue and not explore:
				spot = track.safe_point(-checkpoint * track.checkpoint_spacing)
			a.reset_to(spot+Vector3.UP*0.3)
			a.safe = 2.0
			if a == player:
				cue.emit("splash","Jetpack rescue!",a)

func _use_pads(a: Runner) -> void:
	if a.pad_lock > 0 or a.air > 0 or a.stun > 0:
		return
	for p in track.pads_near(a.pos.z):
		var here := Vector2(p.x,p.z)
		if p.kind == "classroom" or here.distance_squared_to(a.flat()) > Track.PAD_RADIUS * Track.PAD_RADIUS:
			continue
		if here == a.last_pad:
			return
		a.last_pad = here
		a.pad_lock = 0.7
		if p.kind == "speed":
			a.rush = 2.4
		else:
			a.vy = 20.0
			a.air = 0.12
		if a == player:
			cue.emit("pad","Speed strip!" if p.kind == "speed" else "Sky spring!",a)
		return
	a.last_pad = Vector2.INF

func _approaching_hurdle(a: Runner, direction: Vector2, ahead: float) -> bool:
	for distance in [ahead, maxf(0.7, ahead-2.0), 0.7]:
		var point: Vector2 = a.flat()+direction*distance
		for b in track.around(point.y):
			if b.h <= 2 and a.pos.y < b.y + b.h and _inside(point.x,point.y,b):
				return true
	return false

func _in_bush(a: Runner) -> bool:
	if a.air > 0.12:
		return false
	for bush in track.bushes_near(a.pos.z):
		var br: float = float(bush.r) + 0.35
		if a.flat().distance_squared_to(Vector2(float(bush.x), float(bush.z))) <= br * br:
			return true
	return false

func _segment_hits_box(p0: Vector2, p1: Vector2, min_x: float, max_x: float, min_z: float, max_z: float) -> bool:
	var dx := p1.x - p0.x
	var dz := p1.y - p0.y
	var tmin := 0.02
	var tmax := 0.98
	if absf(dx) < EPS:
		if p0.x < min_x or p0.x > max_x:
			return false
	else:
		var tx1 := (min_x - p0.x) / dx
		var tx2 := (max_x - p0.x) / dx
		if tx1 > tx2:
			var tmp := tx1
			tx1 = tx2
			tx2 = tmp
		tmin = maxf(tmin, tx1)
		tmax = minf(tmax, tx2)
		if tmin > tmax:
			return false
	if absf(dz) < EPS:
		if p0.y < min_z or p0.y > max_z:
			return false
	else:
		var tz1 := (min_z - p0.y) / dz
		var tz2 := (max_z - p0.y) / dz
		if tz1 > tz2:
			var tmp2 := tz1
			tz1 = tz2
			tz2 = tmp2
		tmin = maxf(tmin, tz1)
		tmax = minf(tmax, tz2)
		if tmin > tmax:
			return false
	return true

func _has_los(from: Vector2, to: Vector2) -> bool:
	var start_bin := floori(minf(from.y, to.y) / 8.0)
	var end_bin := floori(maxf(from.y, to.y) / 8.0)
	for bin in range(start_bin, end_bin + 1):
		for b in track.around(float(bin) * 8.0):
			if float(b.h) < 2.2:
				continue
			var hx := float(b.w) * 0.5
			var hz := float(b.d) * 0.5
			if _segment_hits_box(from, to, float(b.x) - hx, float(b.x) + hx, float(b.z) - hz, float(b.z) + hz):
				return false
	return true

func _can_see(observer: Runner, target: Runner) -> bool:
	if target.cloak > 0.0:
		return false
	var d := observer.flat().distance_to(target.flat())
	if target.hidden:
		if target.carry:
			return d <= 14.0 and _has_los(observer.flat(), target.flat())
		return d <= 4.5 and _has_los(observer.flat(), target.flat())
	var max_range := 28.0 if target.crouch else (84.0 if target.carry else 64.0)
	if d > max_range:
		return false
	return _has_los(observer.flat(), target.flat())

func _update_stealth() -> void:
	for a in runners:
		a.hidden = a.cloak > 0.0 or (_in_bush(a) and a.dash <= 0.0 and a.reveal_timer <= 0.0)

func _push_away(victim: Runner, dir: Vector2, dist: float) -> void:
	var step_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2(0.0, victim.side)
	var step_len := 0.5
	var moved := 0.0
	while moved < dist:
		var chunk := minf(step_len, dist - moved)
		var nx := victim.pos.x + step_dir.x * chunk
		var nz := victim.pos.z + step_dir.y * chunk
		if not _can_enter(victim, nx, nz) or track.height_at(nx, nz) <= Track.VOID:
			break
		victim.pos.x = nx
		victim.pos.z = nz
		victim.pos.y = maxf(victim.pos.y, track.height_at(nx, nz))
		moved += chunk

func _fire_bolt(a: Runner, dir: Vector2) -> bool:
	if a.fire_cd > 0.0 or a.stun > 0.0 or a.knocked_out:
		return false
	var aim_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2(sin(a.heading), -cos(a.heading))
	a.fire_cd = BOLT_COOLDOWN if a == player else (2.2 if (easy and a.side < 0) else 1.8)
	a.reveal_timer = 0.85
	if a == player:
		var best_dot := 0.965
		var assisted := aim_dir
		for rival in runners:
			if rival.side == a.side or rival.cloak > 0.0 or rival.knocked_out or rival.away_from_ground > 0.0:
				continue
			var delta := rival.flat() - a.flat()
			var dist := delta.length()
			if dist < 0.5 or dist > 38.0:
				continue
			var to_rival := delta / dist
			var dot := aim_dir.dot(to_rival)
			if dot >= best_dot and _has_los(a.flat(), rival.flat()):
				best_dot = dot
				assisted = to_rival
		aim_dir = assisted
	bolts.append({
		"pos": a.pos + Vector3(aim_dir.x * 0.9, 1.28, aim_dir.y * 0.9),
		"vel": aim_dir * BOLT_SPEED,
		"side": a.side,
		"owner_id": a.id,
		"life": BOLT_LIFE,
	})
	cue.emit("bolt", "", a)
	return true

func _update_bolts(dt: float) -> void:
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		var life := float(b.life) - dt
		if life <= 0.0:
			bolts.remove_at(i)
			continue
		var vel: Vector2 = b.vel
		var pos: Vector3 = b.pos
		var next_pos := pos + Vector3(vel.x * dt, 0.0, vel.y * dt)
		var blocked := false
		for blk in track.around(next_pos.z):
			if float(blk.h) < 1.5:
				continue
			if absf(next_pos.x - float(blk.x)) < float(blk.w) * 0.5 + 0.15 and absf(next_pos.z - float(blk.z)) < float(blk.d) * 0.5 + 0.15:
				blocked = true
				break
		if blocked:
			bolts.remove_at(i)
			continue
		var b_side: int = int(b.side)
		var b_flat := Vector2(next_pos.x, next_pos.z)
		var hit_rival: Runner = null
		for rival in runners:
			if rival.side == b_side or rival.stun > 0.0 or shield(rival) or rival.away_from_ground > 0.0 or rival.knocked_out:
				continue
			if absf(next_pos.y - (rival.pos.y + 1.0)) > 2.2:
				continue
			if b_flat.distance_to(rival.flat()) <= BOLT_RADIUS:
				hit_rival = rival
				break
		if hit_rival != null:
			var shooter := runners[int(b.owner_id)]
			bolts.remove_at(i)
			_bolt_hit(shooter, hit_rival, vel.normalized())
			continue
		b.pos = next_pos
		b.life = life

func _bolt_hit(shooter: Runner, victim: Runner, dir: Vector2) -> void:
	if easy and victim == player and (player.score == 0 or not player.carry):
		victim.vy = 5.5
		victim.air = 0.08
		victim.safe = maxf(victim.safe, 2.0)
		cue.emit("hit_player", "Zapped! Dash or duck into a bush!", victim)
		return
	var dropped := victim.carry
	victim.carry = false
	victim.cloak = 0.0
	victim.hidden = false
	victim.stun = 0.85 if victim == player else 1.55
	victim.safe = maxf(victim.safe, 2.2)
	victim.vy = 7.2
	victim.air = 0.12
	_push_away(victim, dir, 4.5)
	if dropped:
		victim.resets += 1
		if victim != player:
			if victim.role == "courier" or victim.role == "scout":
				victim.lane = [0.0, -52.0, 52.0][(victim.resets + victim.id) % 3]
			if victim.resets >= 3:
				victim.safe = maxf(victim.safe, 6.0)
				victim.rush = maxf(victim.rush, 4.5)
	if shooter == player:
		tags += 1
		coins += 2
		cue.emit("tag", "Flag saved! +2 coins!" if dropped else "Zapped %s! +2 coins!" % victim.name, victim)
	elif victim == player:
		cue.emit("hit_player", "Zapped by %s!" % shooter.name, victim)
	elif dropped:
		cue.emit("notice", "%s blasted the %s flag free!" % [shooter.name, "blue" if shooter.side == 1 else "red"], victim)
	else:
		cue.emit("blast", "", victim)

func _shockwave(origin: Vector3, radius: float, team_side: int, caster: Runner) -> int:
	var hit := 0
	var origin_2d := Vector2(origin.x, origin.z)
	for a in runners:
		if a.side == team_side or a.away_from_ground > 0.0 or a.knocked_out:
			continue
		var diff := a.flat() - origin_2d
		if diff.length() > radius:
			continue
		var dir := diff.normalized() if diff.length_squared() > 0.01 else Vector2(0.0, float(a.side))
		if a.carry:
			a.carry = false
			a.resets += 1
		a.cloak = 0.0
		a.hidden = false
		a.stun = 1.9
		a.safe = maxf(a.safe, 2.4)
		a.vy = 9.5
		a.air = 0.14
		_push_away(a, dir, 7.5)
		if caster == player:
			tags += 1
			coins += 2
		cue.emit("blast", "", a)
		hit += 1
	return hit

func _tackle(attacker: Runner, victim: Runner) -> void:
	if easy and victim == player and (player.score == 0 or not player.carry):
		victim.safe = maxf(victim.safe, 3.0)
		victim.vy = 6.5
		victim.air = 0.1
		cue.emit("hit_player", "Quick bounce! Keep running!", victim)
		return
	var dropped := victim.carry
	var dir := victim.flat() - attacker.flat()
	var push_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2(sin(attacker.heading), -cos(attacker.heading))
	victim.carry = false
	victim.cloak = 0.0
	victim.hidden = false
	victim.stun = 0.75 if victim == player else 1.6
	victim.safe = maxf(victim.safe, 2.5)
	victim.vy = 8.5
	victim.air = 0.14
	_push_away(victim, push_dir, 6.0)
	if dropped:
		victim.resets += 1
		if victim != player:
			if victim.role == "courier" or victim.role == "scout":
				victim.lane = [0.0, -52.0, 52.0][(victim.resets + victim.id) % 3]
			if victim.resets >= 3:
				victim.safe = maxf(victim.safe, 6.0)
				victim.rush = maxf(victim.rush, 4.5)
	if attacker == player:
		tags += 1
		coins += 2
		cue.emit("tag", "Dash-tackle! Flag saved! +2 coins!" if dropped else "Dash-tackled %s! +2 coins!" % victim.name, victim)
	elif victim == player:
		cue.emit("hit_player", "Tagged! Dash-tackled by %s!" % attacker.name, victim)
	elif dropped:
		cue.emit("notice", "%s tackled the %s flag free!" % [attacker.name, "blue" if attacker.side == 1 else "red"], victim)
	else:
		cue.emit("blast", "", victim)

func _flag_bot(a: Runner, dt: float) -> void:
	var defending := a.role == "guard" or a.role == "patrol"
	var mate := carrier(a.side)
	var bz: float = track.base_z
	var target := Vector2(0, -a.side * bz)
	var danger := false
	var thief: Runner = null
	var thief_dist := INF
	var best := INF
	var wing := -1.0 if a.id % 2 == 0 else 1.0
	var opp_target: Runner = null
	var opp_dist := INF
	for rival in runners:
		if rival.side == a.side or rival.stun > 0:
			continue
		var distance := a.flat().distance_to(rival.flat())
		var seen := _can_see(a, rival)
		var carrier_beacon: bool = rival.carry and rival.cloak <= 0.0 and not rival.hidden and distance <= 120.0
		if seen and a.pos.z * a.side < 0 and distance < 5.2:
			danger = true
		if seen and not shield(rival) and distance >= 5.0 and distance <= 22.0 and distance < opp_dist:
			opp_dist = distance
			opp_target = rival
		if defending:
			var on_guard_turf: bool = rival.pos.z * a.side > -30.0
			if not ((seen and on_guard_turf) or carrier_beacon):
				continue
		else:
			var chase_carrier: bool = rival.carry and distance <= 48.0 and (seen or carrier_beacon)
			var intruding: bool = rival.pos.z * a.side > 0.0 and distance < 18.0 and seen
			if not (chase_carrier or intruding):
				continue
		# Guards predict a carrier's position; couriers stay focused on flags.
		var priority := distance - (90.0 if rival.carry else 0.0)
		if priority < best:
			best = priority
			thief = rival
			thief_dist = distance
	var lane := a.lane
	var sprint := false
	if a.carry:
		target = Vector2(0, a.side * bz)
		lane = 0.0
	elif thief != null:
		a.alert = 1.0
		a.last_seen = thief.flat()
		a.search_timer = 3.5
		if thief == player:
			player.spotted = maxf(player.spotted, 0.35)
		target = thief.flat() + thief.velocity.limit_length(22.0) * 0.17
		lane = _lane_of(target.x)
		if thief_dist >= 6.0 and thief_dist <= 28.0 and a.fire_cd <= 0.0 and not shield(thief) and _has_los(a.flat(), thief.flat()):
			var to_thief := (thief.flat() - a.flat()).normalized()
			var spread := sin(elapsed * 7.3 + float(a.id) * 2.1) * (0.14 if (easy and a.side < 0) else 0.06)
			_fire_bolt(a, to_thief.rotated(spread))
		if thief_dist < 8.5 and a.cooldown <= 0.0 and not shield(thief) and (a.side == 1 or not easy or thief.carry):
			sprint = true
	elif defending and a.search_timer > 0.0:
		a.alert = 0.5
		target = a.last_seen
		lane = _lane_of(target.x)
		if a.flat().distance_to(a.last_seen) < 3.0:
			a.search_timer = maxf(0.0, a.search_timer - dt * 2.5)
	elif defending:
		a.alert = 0.0
		var post := 100.0 if a.role == "patrol" else (bz - 62.0)
		var sweep_x := 18.0 * sin(elapsed * 0.42 + float(a.id)) if a.role == "patrol" else 6.0 * sin(elapsed * 0.52)
		target = Vector2(sweep_x, a.side * (post + 18.0 * sin(elapsed * 0.18)))
		lane = 0.0
	else:
		a.alert = 0.0
		if opp_target != null and a.fire_cd <= 0.0 and _has_los(a.flat(), opp_target.flat()):
			var to_opp := (opp_target.flat() - a.flat()).normalized()
			var spread := sin(elapsed * 7.3 + float(a.id) * 2.1) * (0.14 if (easy and a.side < 0) else 0.06)
			_fire_bolt(a, to_opp.rotated(spread))
		if mate:
			# Screen the route home. A courier near the carrier peels off to escort.
			target = Vector2(mate.pos.x + 2.5 * wing, mate.pos.z + 11.0 * a.side)
			target.y = clampf(target.y, -(bz - 10.0), bz - 10.0)
			lane = _lane_of(mate.pos.x)
	var next := _waypoint(a,target,lane)
	var direction := next-a.flat()
	# Arrive without orbiting a stationary patrol point.
	if direction.length() < 0.42:
		direction = Vector2.ZERO
	else:
		direction = direction.normalized()
		for other in runners:
			if other == a or other.side != a.side or a.carry:
				continue
			var offset := a.flat()-other.flat()
			if offset.length_squared() < 4.0:
				direction.x += (signf(offset.x) if absf(offset.x)>0.01 else wing)*0.63
		direction = direction.normalized()
	a.target = target
	var pace := 12.9 if defending else 15.15
	if easy and a.side < 0:
		pace *= 0.8
	if a.carry:
		pace *= 1.08
	var hurdle := a.air == 0 and _approaching_hurdle(a,direction,4.0)
	var evasive := danger and not shield(a) and not defending
	var leap: bool = hurdle or (evasive and ((a.side == 1 and boosts.jump > 0) or a.resets >= 2))
	# Evenly matched defenders can be beaten with a dash on a return run.
	sprint = sprint or (evasive and (a.carry or a.resets > 0 or not easy))
	_move(a,direction,leap,sprint,pace,dt)
	if a.stalled > 1.5:
		# If a guard chased someone into a side room, regroup at the street.
		var point := track.ground(_lane_of(a.pos.x),a.pos.z)
		a.reset_to(point)
		a.safe = 0.5

func _lane_of(x: float) -> float:
	return clampf(roundf(x/Track.SIDE_LANE),-1.0,1.0)*Track.SIDE_LANE

func _waypoint(a: Runner, goal: Vector2, preferred: float) -> Vector2:
	# All three open lanes meet at each island's transverse street. Keep AI
	# off the cliff edges and choose a crossing before turning towards a rival.
	var bz: float = track.base_z
	var here := a.flat()
	var lane := _lane_of(here.x)
	var direction := signf(goal.y - here.y)
	var street := float(track.zones[track.zone_index(here.y)].z)
	if absf(here.y) > bz - 14.0:
		street = signf(here.y) * (bz - 4.0)
	if absf(here.y) > bz - 12.0 and signf(goal.y) == signf(here.y) and absf(goal.y) >= bz - 5.0:
		return Vector2(goal.x, signf(goal.y) * (bz - 4.0) if absf(here.x) > 2.0 else goal.y)
	if here.distance_squared_to(goal) < 225.0:
		return goal
	if absf(here.y - street) < 2.5 and absf(preferred - here.x) > 0.58:
		return Vector2(preferred,street)
	if absf(goal.y-here.y)<4.0 and absf(goal.x-here.x)>10.0:
		return Vector2(lane,street)
	return Vector2(lane,here.y + direction*12.0)

func _flags() -> void:
	# A team-mate who arrived first can relay the stolen flag to the player.
	# This keeps a slower courier involved without interrupting home defence.
	var courier := carrier(1)
	if courier and courier != player and courier.pos.z < -track.base_z * 0.35 and player.stun <= 0:
		if player.away_from_ground <= 0 and courier.pos.distance_to(player.pos) < 6.0:
			courier.carry = false
			player.carry = true
			player.safe = 3.2
			player.rush = 4.0
			cue.emit("grab",courier.name+" passed you the flag! Head home!",player)
	for a in runners:
		if a.stun > 0 or a.away_from_ground > 0 or absf(a.pos.x) > CAPTURE_DISTANCE:
			continue
		if a.carry and a.flat().distance_to(Vector2(0,a.side*track.base_z)) < CAPTURE_DISTANCE:
			a.carry = false
			a.score += 1
			a.resets = 0
			if a.side == 1:
				blue += 1
			else:
				red += 1
			done = maxi(blue,red) == 2
			if done:
				return
			cue.emit("score" if a.side == 1 else "notice",a.name+" scores for "+("Blue!" if a.side == 1 else "Red!"),a)
		elif not carrier(a.side) and a.flat().distance_to(Vector2(0,-a.side*track.base_z)) < CAPTURE_DISTANCE:
			a.carry = true
			a.safe = 3.2
			a.rush = 4.0
			cue.emit("grab" if a == player else "notice","Flag secured! Head home!" if a == player else a.name+" took the "+("red" if a.side == 1 else "blue")+" flag!",a)
	for a in runners:
		if a.stun > 0 or a.away_from_ground > 0:
			continue
		for rival in runners:
			if a.side == rival.side or rival.stun > 0 or shield(rival) or rival.away_from_ground > 0:
				continue
			if absf(a.pos.y - rival.pos.y) > 1.8:
				continue
			var contact_dist := a.flat().distance_to(rival.flat())
			if a.dash > 0.0 and contact_dist <= (2.3 if a == player else 1.7):
				_tackle(a, rival)
				continue
			if absf(a.pos.y-rival.pos.y) > 1.7 or contact_dist > (1.95 if a == player else 1.4):
				continue
			if rival.pos.z*a.side <= 0 and not (a == player and rival.carry):
				continue
			# Rookie protects the first trip and never takes away forward progress.
			if easy and rival == player and (player.score == 0 or not player.carry):
				continue
			_tag(a,rival)

func _tag(a: Runner, rival: Runner) -> void:
	if a == player:
		tags += 1
		cue.emit("tag","Blue flag saved!" if rival.carry else "Tagged "+rival.name+"!",a)
	elif rival == player:
		cue.emit("hit_player","Tagged! Try a bush or blast with Left-click / F!",rival)
	elif rival.carry:
		cue.emit("notice",a.name+" saved the "+("blue" if a.side == 1 else "red")+" flag!",a)
	rival.resets += 1
	if rival == player and easy:
		rival.safe = 5.0
		rival.stun = 0.25
		rival.vy = 7.0
		rival.air = 0.1
		return
	rival.carry = false
	rival.cloak = 0.0
	rival.hidden = false
	rival.stun = 0.65
	# When a slower courier is repeatedly tagged by one guard, protect
	# their next run long enough to reach another crossing.
	rival.safe = 3.5 if rival.resets < 3 else 9.0
	if rival.resets >= 3 and rival != player:
		rival.rush = 6.0
	rival.heading = 0.0 if rival.side == 1 else PI
	# Relocate to a nearby safe checkpoint instead of making either side
	# repeat the entire adventure. Change routes after each unsuccessful raid.
	var z := clampf(rival.pos.z + rival.side * 40.0, -(track.base_z - 20.0), track.base_z - 20.0)
	if rival == player:
		rival.reset_to(track.safe_point(z))
	else:
		var lane := _lane_of(rival.pos.x)
		if rival.role == "courier" or rival.role == "scout":
			rival.lane = [0.0,-52.0,52.0][(rival.resets+rival.id)%3]
		rival.reset_to(track.ground(lane,z))

func _zombie_pace(a: Runner) -> float:
	# Slow shamblers climb gently across districts and never match player boosts.
	var district := track.zone_index(player.pos.z)
	a.mob_tier = zone_tier(player.pos.z)
	var base := (8.6 if easy else 10.2) + float(district) * 0.20
	return base + (a.id - 5.5) * 0.25

func _race_bot(a: Runner, dt: float) -> void:
	if a.knocked_out:
		return
	var gap := a.pos.z - player.pos.z
	var direction := Vector2.ZERO
	var pace := 15.1 + a.id * 0.7
	if a.zombie:
		if a.flung > 0.0:
			a.pos += a.knock_vel * dt
			a.knock_vel.y -= FALL_GRAVITY * dt
			if a.pos.y < -18.0:
				_spawn_flank_zombie(a)
			return
		if a.knock_vel != Vector3.ZERO:
			_spawn_flank_zombie(a)
			gap = a.pos.z - player.pos.z
		if gap > 48.0 or gap < -92.0:
			_spawn_flank_zombie(a)
			gap = a.pos.z - player.pos.z
		var target_actor: Runner = null
		var best_dist := INF
		var candidates: Array[Runner] = []
		if not player.knocked_out and not shield(player):
			candidates.append(player)
		for i in range(1, mini(4, runners.size())):
			var mate := runners[i]
			if mate.pos.z < -25.0 and not mate.knocked_out and not shield(mate):
				if a.flat().distance_to(mate.flat()) <= 22.0:
					candidates.append(mate)
		for cand in candidates:
			var d := a.flat().distance_to(cand.flat())
			if d < best_dist:
				best_dist = d
				target_actor = cand
		pace = _zombie_pace(a)
		if target_actor == null or best_dist < 1.2:
			direction = Vector2(-a.flank_side * 0.2, -1.0)
		else:
			var tx := clampf(target_actor.pos.x + (a.id - 5.5) * 1.1, -12.5, 12.5)
			direction = Vector2(clampf((tx - a.pos.x) * 0.45, -0.9, 0.9), -1.0)
		for other in runners:
			if other == a or not other.zombie or other.flung > 0.0:
				continue
			var offset := a.flat() - other.flat()
			if offset.length_squared() < 2.25:
				direction.x += (signf(offset.x) if absf(offset.x) > 0.01 else a.flank_side) * 0.85
		direction = direction.normalized()
	else:
		var target_z := player.pos.z - 6.0 - float(a.id) * 2.5
		if a.pos.z <= -track.race_length - 2.0 or a.pos.z < target_z - 12.0:
			direction = Vector2.ZERO
		else:
			if a.pos.z > target_z + 10.0:
				pace = minf(28.0, pace + (a.pos.z - target_z) * 0.35)
			direction = Vector2((a.lane - a.pos.x) * 0.35, -1.0)
			for other in runners:
				if other == a or other.zombie or other.knocked_out or other.id == 0:
					continue
				var offset := a.flat() - other.flat()
				if offset.length_squared() < 2.25:
					direction.x += (signf(offset.x) if absf(offset.x) > 0.01 else (1.0 if a.id % 2 == 0 else -1.0)) * 0.85
			direction = direction.normalized()
	var jump := a.air == 0 and _approaching_hurdle(a, direction, 5.0)
	_move(a, direction, jump, false, pace, dt)
	if not a.zombie:
		return
	if not player.knocked_out and (player.dash > 0.0 or shield(player)):
		if absf(player.pos.y - a.pos.y) <= 1.8 and a.flat().distance_to(player.flat()) < 2.2:
			if blast_zombies(player.pos, 2.8) > 0:
				cue.emit("notice", "Blasted a zombie off the edge!", player)
			return
	for i in range(1, mini(4, runners.size())):
		var mate := runners[i]
		if mate.knocked_out or shield(mate) or mate.pos.z >= -25.0:
			continue
		if absf(mate.pos.y - a.pos.y) <= 1.6 and a.flat().distance_to(mate.flat()) < 1.65:
			mate.knocked_out = true
			mate.ko_timer = 0.0
			mate.velocity = Vector2.ZERO
			cue.emit("jailed", "%s caught in Sky Jail! Press E to free them!" % mate.name, mate)
	if player.knocked_out or shield(player) or absf(player.pos.y - a.pos.y) > 1.6:
		return
	if a.flat().distance_to(player.flat()) < 1.55:
		caught += 1
		player.knocked_out = true
		player.ko_timer = 0.0
		player.velocity = Vector2.ZERO
		active_encounter = {"kind": "jailbreak", "gate": checkpoint, "boss": "", "name": "Sky Jail", "hp": 1, "max_hp": 1}
		cue.emit("jailbreak", "Caught in Sky Jail! Solve 1 puzzle to break free!", player)

func _separate_runners() -> void:
	for i in runners.size():
		var a := runners[i]
		if a.flung > 0.0 or a.knocked_out:
			continue
		for j in range(i + 1, runners.size()):
			var b := runners[j]
			if b.flung > 0.0 or b.knocked_out or absf(a.pos.y - b.pos.y) >= 1.5:
				continue
			var diff := b.flat() - a.flat()
			var dist := diff.length()
			if dist >= 1.15:
				continue
			var dir := (diff / dist) if dist > 0.001 else Vector2(1.0 if (a.id + b.id) % 2 == 0 else -1.0, 0.0)
			var push := (1.15 - dist) * 0.5
			if _can_enter(a, a.pos.x - dir.x * push, a.pos.z - dir.y * push):
				a.pos.x -= dir.x * push
				a.pos.z -= dir.y * push
			if _can_enter(b, b.pos.x + dir.x * push, b.pos.z + dir.y * push):
				b.pos.x += dir.x * push
				b.pos.z += dir.y * push

func encounter_correct() -> Dictionary:
	var res := {"cleared": false, "revived_name": "", "boss_defeated": "", "bonus_coins": 0}
	if active_encounter.is_empty():
		return res
	var kind: String = active_encounter.kind
	var gate: int = active_encounter.gate
	var boss: String = active_encounter.boss
	active_encounter.hp = maxi(0, int(active_encounter.hp) - 1)
	if kind == "boss" and active_encounter.hp > 0:
		res.revived_name = free_jailed_mate()
		blast_zombies(player.pos, 26.0)
		return res
	res.cleared = true
	match kind:
		"barrier":
			unlocked_gates[gate] = true
			_revive_all_mates()
			player.safe = maxf(player.safe, 3.0)
			blast_zombies(player.pos, 26.0)
		"boss":
			defeated_bosses[boss] = true
			_revive_all_mates()
			res.boss_defeated = boss
			res.bonus_coins = 25 if boss == "warden" else 40
			player.safe = maxf(player.safe, 4.0)
			blast_zombies(player.pos, 26.0)
			if boss == "dragon":
				done = true
		"rescue":
			res.bonus_coins = 5
			_revive_all_mates()
			player.safe = maxf(player.safe, 3.5)
			blast_zombies(player.pos, 26.0)
		"jailbreak", "revive":
			player.revive()
			player.safe = maxf(player.safe, 5.0)
			_revive_all_mates()
			blast_zombies(player.pos, 28.0)
	active_encounter = {}
	return res

func encounter_wrong() -> String:
	if active_encounter.get("kind", "") != "boss":
		return ""
	for i in range(1, mini(4, runners.size())):
		if not runners[i].knocked_out:
			runners[i].knocked_out = true
			runners[i].ko_timer = 0.0
			runners[i].velocity = Vector2.ZERO
			return runners[i].name
	return ""

func _race() -> void:
	for gate in Track.BARRIER_GATES:
		var barrier_z := -float(gate) * track.checkpoint_spacing
		if not unlocked_gates.has(gate) and player.pos.z <= barrier_z + 5.0 and player.pos.z >= barrier_z - 12.0:
			player.pos.z = barrier_z + 5.0
			player.velocity.y = 0.0
			blast_zombies(player.pos, 26.0)
			if active_encounter.is_empty():
				active_encounter = {"kind": "barrier", "gate": gate, "boss": "", "name": "Gate %d Barrier" % gate, "hp": 1, "max_hp": 1}
				cue.emit("barrier", "Gate %d locked! Solve a puzzle to break through!" % gate, player)
			return
	if not defeated_bosses.has("warden") and player.pos.z <= -3000.0 + 10.0 and player.pos.z >= -3000.0 - 15.0:
		player.pos.z = -2990.0
		player.velocity.y = 0.0
		blast_zombies(player.pos, 26.0)
		if active_encounter.is_empty():
			active_encounter = {"kind": "boss", "gate": 15, "boss": "warden", "name": "Deep Warden", "hp": 3, "max_hp": 3}
			cue.emit("boss", "Deep Warden blocks Gate 15! Solve 3 puzzles to defeat it!", player)
		return
	if not defeated_bosses.has("dragon") and player.pos.z <= -track.race_length + 12.0:
		player.pos.z = -track.race_length + 12.0
		player.velocity.y = 0.0
		blast_zombies(player.pos, 26.0)
		if active_encounter.is_empty():
			active_encounter = {"kind": "boss", "gate": 18, "boss": "dragon", "name": "Ender Dragon", "hp": 4, "max_hp": 4}
			cue.emit("boss", "Ender Dragon guards the finish! Solve 4 puzzles to win!", player)
		return
	if player.pos.z <= -track.race_length and player.away_from_ground <= 0:
		done = true
		return
	var gate := floori(-player.pos.z/track.checkpoint_spacing)
	if gate > checkpoint and player.away_from_ground <= 0:
		checkpoint = gate
		cue.emit("checkpoint","Gate %d of %d!" % [gate, int(track.race_length / track.checkpoint_spacing)-1],player)
