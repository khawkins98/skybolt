extends RefCounted

## Each doorway folds the building into another walkable floor. Only the
## current floor exists. Doors and the back arch choose the next seed.
const Plan = preload("plan.gd")
const Match = preload("../match.gd")
const Runner = preload("../runner.gd")
const CROSSING := 1.12
const REACH := 3.25

var route := SkyboltHalls.new()
var plan: Plan
var finds := preload("finds.gd").new()
var battle := preload("battle.gd").new()
var shifts := preload("shifts.gd").new()
var forward := Vector3.FORWARD
var opened: int:
	get: return route.visit()
var near_door := -1
var opening := -1
var amount := 0.0
var fade := 0.0
# The sun and wallpaper keep the brightest stretch reached, so a detour stays a secret.
var sunlight := 0
var solved_topic := ""
var visits_by_subject := {}
var exit_coins := 0
var destination := 0
var finding_item := false
var near_picture := false
var guiding := false
var walking := false
var trail := PackedVector3Array()
var visitor := ""
var visitor_pos := Vector3.ZERO
var treasure := ""
var gum_guard := false
var haste: float:
	get: return _player.rush
var slow: float:
	get: return _player.slow_timer

var _picked := false
var _last_tile := Vector2i(-1, -1)
var _wait_for_release := false
var _hold_delay := 0.0
var _guided_time := 0.0
var _journey_seed: int
var _player: Runner
var _from: Vector3
var _trail_tile := Vector2i(-1, -1)
var _trail_left := 0.0
var _room_time := 0.0

## Choose the entrance once, away from the quiz shuffle. Even different
## maze numbers can have identical walls or the same door straight ahead.
static func fresh_world(previous := 0) -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if previous == 0:
		return rng.randi_range(10000, 99999)
	var last := Plan.new(previous, 0, 0, false, "")
	var candidate := 0
	for attempt in 32:
		candidate = rng.randi_range(10000, 99999)
		if candidate == previous:
			continue
		var entrance := Plan.new(candidate, 0, 0, false, "")
		if entrance.walls != last.walls and entrance.doors[0].subject != last.doors[0].subject:
			return candidate
	return candidate if candidate != previous else previous + 1

func _init(world: int, player: Runner) -> void:
	_journey_seed = world
	_player = player
	_enter("")

func _enter(subject: String, returning := false) -> void:
	sunlight = maxi(sunlight, route.theme())
	plan = Plan.new(_journey_seed, route.visit(), sunlight, route.finale(), subject)
	_picked = false
	_wait_for_release = false
	_hold_delay = 0.0
	finding_item = false
	near_picture = false
	_last_tile = plan.tile_at(plan.spawn)
	destination = plan.nearest_door(plan.spawn)
	_player.spawn = plan.spawn
	_player.reset_to(plan.spawn)
	_player.heading = 0.0
	forward = Vector3.FORWARD
	_room_time = 0.0
	opening = -1
	near_door = -1
	amount = 0.0
	_trail_left = 0.0
	_clear_trail()
	# Leave some rooms empty. Every direct run has quiet stretches and
	# encounters with both sorts of clockwork creature.
	visitor = ""
	treasure = ""
	finds.enter(self, returning)
	shifts.enter(self)
	battle.enter(self)
	if not plan.finale and not returning:
		treasure = ["coin", "coin", "shield", ""][opened % 4]
		if treasure == "shield" and gum_guard:
			treasure = "coin"
		visitor = ["", "moth", "", "gum"][opened % 4]
		visitor_pos = plan.treasures[1]

## A single trip back through the entry arch leads to a changed hall.
## It neither costs nor awards a step on the Rust puzzle route.
func take_echo() -> void:
	if finds.nearby != "echo" or not finds.echo or opening >= 0:
		return
	finds.used_echo = true
	_journey_seed = hash([plan.seed_value, "echo"])
	_enter("", true)
	fade = 1.0

## While following a side trail, E should never open a puzzle on the
## way past it. M releases the trail immediately, as does its timeout.
func seeking() -> bool:
	return finds.target != "" and finds.nearby != finds.target and _trail_left > 0.0

func seek() -> void:
	if opening >= 0 or plan.finale:
		return
	finds.target = finds.next_target()
	_picked = true
	finding_item = false
	show_trail()

func stop_seeking() -> void:
	finds.target = ""
	_wait_for_release = walking
	_trail_left = 0.0
	_clear_trail()

func solve_riddle(m: Match) -> void:
	if finds.solved or finds.nearby != "sage":
		return
	finds.solved = true
	finds.nearby = ""
	stop_seeking()
	var prize := finds.award_charm(m)
	if shifts.shortcut(self):
		destination = shifts.shortcut_door
		_picked = true
		show_trail()
		prize = "New passage!   " + prize
	m.cue.emit("star", prize, _player)

## The named door stays selected until the next hall, even if a different
## door is closer while rounding a corner. Manual movement stays available.
func switch_door() -> void:
	if opening >= 0 or plan.finale:
		return
	if not finding_item and finds.target == "":
		destination = (destination + 1) % plan.doors.size()
	_picked = true
	finds.target = ""
	finding_item = false
	show_trail()

func reveal_item() -> void:
	if not near_picture or walking or opening >= 0:
		return
	# A treasure hunt borrows the trail, keeping the named door for later.
	_picked = true
	finds.target = ""
	finding_item = true
	show_trail()

func press_guide() -> void:
	if opening >= 0:
		return
	show_trail()
	_hold_delay = 0.18

func show_trail() -> void:
	if opening >= 0:
		return
	_wait_for_release = false
	_clear_trail()
	_trail_left = 8.0

func _clear_trail() -> void:
	_guided_time = 0.0
	walking = false
	guiding = false
	trail.clear()

## Hold Q to walk. M or a short tap of Q lights the path without forcing
## movement. Walk to each tile centre before turning to avoid cutting walls.
func assist(held: bool, steering: bool) -> void:
	if opening >= 0:
		return
	if not held:
		_wait_for_release = false
		_hold_delay = 0.0
	if _wait_for_release:
		return
	if held and _hold_delay <= 0.0:
		_trail_left = 1.8
	if _trail_left <= 0.0:
		if guiding:
			_clear_trail()
		return
	var current := plan.tile_at(_player.pos)
	var walk := held and not steering and _hold_delay <= 0.0
	if not guiding or (not walking and (current != _trail_tile or walk)):
		if finds.target != "":
			trail = finds.trail(plan, _player.pos)
		elif finding_item:
			trail = plan.path_to_treasure(_player.pos)
		else:
			trail = plan.path_to_door(_player.pos, destination)
		_skip_passed_center()
		_trail_tile = current
	guiding = true
	walking = walk

## A fresh grid path starts at the centre of the current square. If the
## player has passed that centre already, continue up the clear lane.
## Outside its safe width we still re-centre before rounding a corner.
func _skip_passed_center() -> void:
	if trail.size() < 2:
		return
	var next := trail[1] - trail[0]
	if next.length_squared() < 0.01:
		return
	var offset := _player.pos - trail[0]
	offset.y = 0.0
	var lane := next.normalized()
	if offset.dot(lane) > 0.0 and offset.slide(lane).length() < plan.cell * 0.5 - Match.BODY_RADIUS - 0.15:
		trail.remove_at(0)

func _follow() -> Vector2:
	if finds.target != "" and finds.nearby == finds.target:
		var delta := finds.point(plan, finds.target) - _player.pos
		_player.heading = atan2(delta.x, -delta.z)
		return Vector2.ZERO
	if finds.target == "" and not finding_item and near_door == destination and not plan.finale:
		var door: Dictionary = plan.doors[near_door]
		_player.heading = atan2(-door.normal.x, door.normal.z)
		return Vector2.ZERO
	while not trail.is_empty():
		var offset := Vector2(trail[0].x, trail[0].z) - _player.flat()
		if offset.length() > 0.35:
			return offset.normalized()
		trail.remove_at(0)
	return Vector2.ZERO

func _door_in_reach() -> int:
	for i in plan.doors.size():
		var door: Dictionary = plan.doors[i]
		var offset: Vector3 = _player.pos - door.pos
		offset.y = 0.0
		var forward: float = offset.dot(door.normal)
		if forward > 0.0 and forward <= REACH and offset.slide(door.normal).length() < 1.85:
			return i
	return -1

## Both answers play the same opening, including its timing and sound.
## The exit is already an open arch. It never advances the quiz route.
func enter_door(correct: bool) -> void:
	if opening >= 0 or near_door < 0:
		return
	opening = near_door
	near_door = -1
	_from = _player.pos
	_player.velocity = Vector2.ZERO
	_player.vy = 0.0
	_player.air = 0.0
	_clear_trail()
	if not plan.finale:
		# The same doorway folds into different physical corridors on
		# the two outcomes, even when both floors share a palette.
		_journey_seed = hash([plan.seed_value, opening, correct])
		var subject: String = plan.doors[opening].subject
		visits_by_subject[subject] = visits_by_subject.get(subject, 0) + 1
		route.answer(correct)

func _cross(m: Match, dt: float) -> void:
	var door: Dictionary = plan.doors[opening]
	amount = minf(1.0, amount + dt / CROSSING)
	fade = smoothstep(0.65, 1.0, amount)
	_player.heading = atan2(-door.normal.x, door.normal.z)
	var at := _player.pos
	_player.pos = _from.lerp(door.pos + door.normal * 0.35, smoothstep(0.22, 1.0, amount))
	_stride(at)
	if amount >= 1.0:
		if plan.finale:
			# Gems earned after the trader still have value. The exit
			# converts each once, before the normal unspent-coin payout.
			m.coins += finds.gems
			m.done = true
		else:
			_enter(door.subject)

func tick(m: Match, dt: float, move: Vector2, jump: bool) -> void:
	if opening >= 0:
		_cross(m, dt)
		return
	_room_time += dt
	_hold_delay = maxf(0.0, _hold_delay - dt)
	_trail_left = maxf(0.0, _trail_left - dt)
	fade = maxf(0.0, fade - dt * 2.8)
	_player.advance_timers(dt)
	_move(m, dt, _follow() if walking else move, jump)
	near_door = _door_in_reach()
	if plan.finale:
		if near_door >= 0 and _player.pos.distance_to(plan.doors[near_door].pos) < 1.55:
			enter_door(true)
		return
	shifts.forward = forward
	if shifts.tick(self, m, dt):
		_clear_trail()
		m.cue.emit("notice", "A wall slid away behind you!", _player)
	finds.tick(plan, _player.pos, dt)
	_encounters(m, dt)
	battle.tick(self, m, dt)
	var here := plan.tile_at(_player.pos)
	if not walking and not _picked and not finding_item and _last_tile != here:
		destination = plan.nearest_door(_player.pos)
		_last_tile = here
	near_picture = not treasure.is_empty() and not finding_item and finds.nearby == "" and near_door < 0 and plan.by_picture(_player.pos)

func _move(m: Match, dt: float, move: Vector2, jump: bool) -> void:
	var p := _player
	var at := p.pos
	if not move.is_zero_approx():
		p.heading = atan2(move.x, -move.y)
	var pace: float = m.spec.player_pace * (0.53 if slow > 0 else (1.45 if haste > 0 else 1.0))
	# Build up to a jog on long trails, keeping combat and the last
	# approach at walking speed. Potions and gum retain their own pace.
	if walking and trail.size() > 2 and not battle.seen and slow <= 0.0:
		_guided_time = minf(2.0, _guided_time + dt)
		if haste <= 0.0:
			pace *= 1.0 + 0.40 * smoothstep(0.8, 2.0, _guided_time)
	else:
		_guided_time = 0.0
	pace *= battle.pace_scale
	p.velocity = p.velocity.move_toward(move * pace, dt * 110.0)
	var goal := at + Vector3(p.velocity.x, 0, p.velocity.y) * dt
	if clear_at(Vector3(goal.x, 0, at.z), Match.BODY_RADIUS):
		p.pos.x = goal.x
	else:
		p.velocity.x = 0
	if clear_at(Vector3(p.pos.x, 0, goal.z), Match.BODY_RADIUS):
		p.pos.z = goal.z
	else:
		p.velocity.y = 0
	if jump and p.pos.y <= 0:
		p.vy = 9.4
		m.cue.emit("jumpFX", "", p)
	p.vy -= Match.FALL_GRAVITY * dt
	p.pos.y = maxf(0.0, p.pos.y + dt * p.vy)
	if p.pos.y <= 0:
		p.vy = 0.0
	p.air = p.air + dt if p.pos.y > 0.0 else 0.0
	_stride(at)

func _stride(at: Vector3) -> void:
	var moved := _player.flat().distance_to(Vector2(at.x, at.z))
	_player.moving = moved > 0.0001
	_player.stride += moved * 1.18

## At most four tiles touch the body or camera. A fixed substep is much
## shorter than a wall, even with a speed boost.
func clear_at(at: Vector3, radius: float) -> bool:
	var a := plan.tile_at(at - Vector3(radius, 0, radius))
	var b := plan.tile_at(at + Vector3(radius, 0, radius))
	return not (plan.walls.has(a) or plan.walls.has(b) or
		plan.walls.has(Vector2i(a.x, b.y)) or plan.walls.has(Vector2i(b.x, a.y)))

func _encounters(m: Match, dt: float) -> void:
	var pos := _player.pos
	pos.y = 0.0
	if not treasure.is_empty() and pos.distance_to(plan.treasures[0]) <= 1.55:
		if treasure == "shield":
			gum_guard = true
			m.cue.emit("hall_gum_shield", "Shield blocks gum once!", _player)
		else:
			m.coins += 5
			m.cue.emit("hall_sun_coin", "Sun coin   +5", _player)
		treasure = ""
		if finding_item:
			finding_item = false
			# Don't let a held Q take the player straight past the prize.
			_wait_for_release = walking
			_trail_left = 0.0
			_clear_trail()
	if visitor.is_empty():
		return
	# The moth comes to greet you. Gum bounces around its patch of carpet.
	# Neither can follow through a wall or catch you while you're reading.
	var home := plan.treasures[1]
	var target := home + Vector3(sin(_room_time * 2.5), 0, cos(_room_time * 1.6)) * 1.5
	if visitor == "moth" and pos.distance_to(home) < 8.0:
		target = pos
	var next := visitor_pos.move_toward(target, dt * 3.6)
	if clear_at(next, 0.6):
		visitor_pos = next
	# Keep the gum's contact patch short enough for a single running jump.
	if visitor_pos.distance_to(pos) > (1.45 if visitor == "moth" else 0.9):
		return
	if visitor == "moth":
		_player.rush = maxf(_player.rush, 9.0)
		_player.slow_timer = 0.0
		m.cue.emit("hall_moth", "Moth wings!   Speed up", _player)
	elif _player.pos.y > 0.55:
		return
	elif gum_guard:
		gum_guard = false
		m.cue.emit("star", "Shield bounced the gum!", _player)
	else:
		_player.slow_timer = 2.4
		m.cue.emit("slow_grab", "", _player)
	visitor = ""
