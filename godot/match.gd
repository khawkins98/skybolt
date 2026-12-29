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
const BUFF_KEYS := ["speed", "shield", "jump"]

var track: Track
var mode: String
var spec: Dictionary
var explore := false
var easy := true
var runners: Array[Runner] = []
var player: Runner
var pad: Vector3
var stars: Array[Dictionary]
var boosts := {"speed": 0.0, "shield": 0.0, "jump": 0.0}
var elapsed := 0.0
var blue := 0
var red := 0
var tags := 0
var coins := 0
var bonus := 0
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
	var roles := ["player","courier","scout","guard","scout","courier","patrol","guard"]
	var lanes := [0.0,-52.0,52.0,0.0,0.0,52.0,0.0,0.0]
	var starts := [
		Vector2(0,793),Vector2(-4,794),Vector2(4,794),Vector2(2.4,789),
		Vector2(0,370),Vector2(4,-794),Vector2(0,-195),Vector2(-2,-789)
	]
	a.role = roles[a.id]
	a.lane = lanes[a.id] * mirror
	var start: Vector2 = starts[a.id]
	a.spawn = track.ground(start.x * mirror, start.y)

func _place_racer(a: Runner) -> void:
	a.zombie = a.id >= 4
	a.heading = 0.0
	a.role = "zombie" if a.zombie else "racer"
	a.lane = [0.0,-5.0,5.0,10.0,-4.0,4.0,0.0,2.0][a.id]
	a.spawn = track.ground(a.lane, 7.0 + (a.id % 3) * 0.75 if a.zombie else 0)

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

func tick(dt: float, move: Vector2, jump: bool, dash: bool) -> void:
	# Bounded substeps keep both dashing collision checks and bot steering
	# consistent across different desktop refresh rates.
	while dt > EPS and not done:
		var step := minf(dt, STEP)
		elapsed += step
		_hint_wait = maxf(0.0, _hint_wait - step)
		for key in BUFF_KEYS:
			boosts[key] = maxf(0.0, boosts[key] - step)
		player.advance_timers(step)
		_move(player,move,jump,dash,float(spec.player_pace),step)
		_collect()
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
					_race()
				_:
					push_error("Unknown Skybolt mode: " + mode)
			if done:
				cue.emit("finish","",player)
		jump = false
		dash = false
		dt -= step

func _collect() -> void:
	for entry in track.stars_near(player.pos.z):
		var star := stars[entry.id]
		if star.taken:
			continue
		var point: Vector3 = star.pos
		if absf(player.pos.y + 1.0 - point.y) > 2.25:
			continue
		if player.flat().distance_squared_to(Vector2(point.x,point.z)) > 2.25:
			continue
		star.taken = true
		coins += 5 if star.bonus else 1
		if star.bonus:
			bonus += 1
		cue.emit("star","+5 coins!" if star.bonus else "",player)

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

func _flag_bot(a: Runner, dt: float) -> void:
	var defending := a.role == "guard" or a.role == "patrol"
	var mate := carrier(a.side)
	var target := Vector2(0,-a.side*track.base_z)
	var danger := false
	var thief: Runner
	var best := INF
	var wing := -1.0 if a.id % 2 == 0 else 1.0
	for rival in runners:
		if rival.side == a.side or rival.stun > 0:
			continue
		var distance := a.flat().distance_to(rival.flat())
		if a.pos.z*a.side < 0 and distance < 5.2:
			danger = true
		if rival.pos.z*a.side <= 0 or distance > 145:
			continue
		# Guards predict a carrier's position, couriers only intercept nearby threats.
		var priority := distance - (90.0 if rival.carry else 0.0)
		if priority < best and (defending or distance < 12.0):
			best = priority
			thief = rival
	var lane := a.lane
	if a.carry:
		target = Vector2(0,a.side*track.base_z)
		lane = 0.0
	elif thief:
		target = thief.flat() + thief.velocity.limit_length(22.0) * 0.17
		lane = _lane_of(target.x)
	elif defending:
		var post := 190.0 if a.role == "patrol" else 733.0
		target = Vector2(3.2*sin(elapsed*0.52),a.side*(post + 22.0*sin(elapsed*0.16)))
		lane = 0.0
	elif mate:
		# Screen the route home. A courier near the carrier peels off to escort.
		target = Vector2(mate.pos.x + 2.5*wing, mate.pos.z + 11.0*a.side)
		target.y = clampf(target.y,-790,790)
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
	var sprint := evasive and (a.carry or a.resets > 0 or not easy)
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
	var here := a.flat()
	var lane := _lane_of(here.x)
	var direction := signf(goal.y - here.y)
	var street := float(track.zones[track.zone_index(here.y)].z)
	if absf(here.y)>786.0:
		street = signf(here.y)*796.0
	if absf(here.y) > 788.0 and signf(goal.y) == signf(here.y) and absf(goal.y) >= 795:
		return Vector2(goal.x,signf(goal.y)*796.0 if absf(here.x)>2.0 else goal.y)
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
	if courier and courier != player and courier.pos.z < -300.0 and player.stun <= 0:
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
			if absf(a.pos.y-rival.pos.y) > 1.7 or a.flat().distance_to(rival.flat()) > (1.95 if a == player else 1.4):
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
		cue.emit("notice","Quick bounce! Keep running!" if easy else "Tagged! Dash past guards with Shift.",rival)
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
	rival.stun = 0.75
	# When a slower courier is repeatedly tagged by one guard, protect
	# their next run long enough to reach another crossing.
	rival.safe = 4.5 if rival.resets < 3 else 10.0
	if rival.resets >= 3 and rival != player:
		rival.rush = 6.0
	rival.heading = 0.0 if rival.side == 1 else PI
	# Relocate to a nearby safe checkpoint instead of making either side
	# repeat the entire adventure. Change routes after each unsuccessful raid.
	var z := clampf(rival.pos.z+rival.side*55.0,-780.0,780.0)
	if rival == player:
		rival.reset_to(track.safe_point(z))
	else:
		var lane := _lane_of(rival.pos.x)
		if rival.role == "courier" or rival.role == "scout":
			rival.lane = [0.0,-52.0,52.0][(rival.resets+rival.id)%3]
		rival.reset_to(track.ground(lane,z))

func _zombie_pace(gap: float) -> float:
	# Speed depends on separation, never the number of incorrect answers.
	return clampf((15.0 if easy else 18.0) + (gap-7.5)*0.45,7.0,33.0)

func _race_bot(a: Runner,dt: float) -> void:
	var gap := a.pos.z - player.pos.z
	var tx := a.lane
	var pace := 15.1 + a.id*0.7
	if a.zombie:
		tx = clampf(player.pos.x + (a.id-5.5)*1.8,-12.0,12.0)
		pace = _zombie_pace(gap)
	elif gap > 12.0:
		pace = minf(30.0,pace+gap*0.35)
	var direction := Vector2((tx-a.pos.x)*0.35,1.0 if a.zombie and gap < -0.5 else -1.0).normalized()
	if not a.zombie and (gap < -18.0 or a.pos.z <= -track.race_length-2.0):
		direction = Vector2.ZERO
	var jump := a.air == 0 and _approaching_hurdle(a,direction,5.0)
	_move(a,direction,jump,false,pace,dt)
	if not a.zombie or shield(player) or absf(player.pos.y-a.pos.y) > 1.55:
		return
	if a.flat().distance_to(player.flat()) < 1.55:
		caught += 1
		player.safe = 3.5
		player.vy = JUMP_SPEED
		player.air = 0.12
		cue.emit("notice","Bounce! The pack fell back.",player)
		for zombie in runners:
			if zombie.zombie:
				var pos := track.ground((zombie.id-5.5)*2.5,minf(9.0,player.pos.z+13.0))
				for b in track.around(pos.z):
					if _inside(pos.x,pos.z,b):
						pos.y = maxf(pos.y,b.y+b.h)
				zombie.reset_to(pos)

func _race() -> void:
	if player.pos.z <= -track.race_length and player.away_from_ground <= 0:
		done = true
		return
	var gate := floori(-player.pos.z/track.checkpoint_spacing)
	if gate > checkpoint and player.away_from_ground <= 0:
		checkpoint = gate
		cue.emit("checkpoint","Gate %d of %d!" % [gate, int(track.race_length / track.checkpoint_spacing)-1],player)
