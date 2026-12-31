extends RefCounted

## One optional surprise per occupied room. It can cost a moment of speed,
## never health, treasure, or a step back on the puzzle route.
const Runner = preload("../runner.gd")
const Plan = preload("plan.gd")
const REACH := 4.0
const SLOW := 1.35
const RADIUS := 0.53

var kind := ""
var active := false
var seen := false
var in_reach := false
var pos := Vector3.ZERO
var facing := 0.0
var hp := 0
var max_hp := 0
var windup := 0.0
var hurt := 0.0
var vanish := 0.0
var stride := 0.0
var slowed := false
var pace_scale := 1.0
var origin := Vector3.ZERO
var origin_facing := 0.0
var emergence := 0.0
var revealed := false

var _impact := false
var _cooldown := 0.0
var _guide_time := 0.0
var _lost := 0.0
var _path := PackedVector3Array()

func enter(halls) -> void:
	kind = "" if halls.plan.finale or halls.finds.in_echo else ["", "bramble", "", "zombie"][halls.opened % 4]
	max_hp = 0 if kind == "" else (2 if kind == "bramble" else 3)
	hp = max_hp
	revealed = false
	active = false
	seen = false
	in_reach = false
	slowed = false
	pace_scale = 1.0
	emergence = 0.0
	windup = 0.0
	hurt = 0.0
	vanish = 0.0
	stride = 0.0
	_cooldown = 0.0
	_guide_time = 0.0
	_lost = 0.0
	_path.clear()
	_impact = false
	_equip(halls, halls._player)

func _equip(halls, p: Runner) -> void:
	p.sword_tier = halls.finds.blade
	p.armor_tier = 1 if halls.finds.armour > 0 else 0

## Keep follow-up clicks from accidentally opening a door mid-fight.
func click_to_fight() -> bool:
	return in_reach or vanish > 0.0

## Both camera rigs read the runner's swing. Resolve once when the sword
## crosses centre, checking the wall again even if the click had a target.
func swing(halls, m) -> bool:
	var p: Runner = m.player
	if halls.opening >= 0 or halls.plan.finale or p.swing > 0.0:
		return false
	var aim: Vector3 = pos - p.pos if in_reach else halls.forward
	p.begin_swing("sword", 0.32, Vector2(aim.x, aim.z))
	if in_reach and halls.walking:
		_guide_time = maxf(_guide_time, 0.75)
	_impact = true
	m.cue.emit("slash", "", p)
	return true

func tick(halls, m, dt: float) -> void:
	var p: Runner = m.player
	var target := Vector3(p.pos.x, 0, p.pos.z)
	_equip(halls, p)
	pace_scale = 1.0
	if p.slow_timer <= 0.0 or p.slow_timer > SLOW:
		slowed = false
	vanish = maxf(0.0, vanish - dt * 2.4)
	hurt = maxf(0.0, hurt - dt * 4.0)
	if not revealed and hp > 0 and p.moving and halls.near_door < 0:
		_reveal(halls, m, target)
	if not active:
		_impact = false
		return
	emergence = minf(1.0, emergence + dt / 0.6)
	_guide_time = maxf(0.0, _guide_time - dt)
	_cooldown = maxf(0.0, _cooldown - dt)
	var offset := target - pos
	var distance := offset.length()
	seen = distance <= 12.0 and halls.plan.line_clear(pos, target)
	in_reach = seen and distance <= REACH
	if _impact and p.swing_progress() >= 0.34:
		_impact = false
		if seen and distance <= REACH + 0.35:
			_hit(halls, m)
			if not active:
				return
	# Give guided walkers time to see the surprise. Holding Q still
	# carries them past it and steering always restores full control.
	if _guide_time > 0.0 and halls.walking and seen:
		pace_scale = 0.16 if p.swing > 0 else 0.39
	_lost = 0.0 if seen else _lost + dt
	if _lost >= 2.5 or distance > 12.0:
		windup = 0.0
		_path.clear()
		return
	if hurt > 0.0:
		_step(halls, pos - offset, dt * hurt * 5.0)
	elif emergence >= 0.55:
		_pursue(halls, m, target, distance, dt)

## A side of the corridor just ahead of the actual walk works for
## mouse steering and Q alike, even if the trail turns at the first tile.
func _reveal(halls, m, target: Vector3) -> void:
	var plan: Plan = halls.plan
	if target.distance_to(plan.spawn) < 1.25 + 0.08 * (plan.seed_value % 13):
		return
	var v: Vector2 = m.player.velocity
	var ahead := Vector3(v.x, 0, v.y).normalized()
	var side := ahead.cross(Vector3.UP) * (1.45 if plan.seed_value % 2 else -1.45)
	for distance: float in [5.1, 4.2, 3.5]:
		for offset: Vector3 in [side, -side]:
			var spot := target + ahead * distance + offset
			if not halls.clear_at(spot, 0.93) or not plan.line_clear(target, spot):
				continue
			if plan.near_door(spot) or spot.distance_to(plan.treasures[0]) < 2.0:
				continue
			revealed = true
			active = true
			origin = spot
			pos = spot
			facing = atan2(target.x - spot.x, target.z - spot.z)
			origin_facing = facing
			_guide_time = 1.55 if halls.walking else 0.0
			m.cue.emit("notice", "Bramble creeper!" if kind == "bramble" else "Clockwork zombie!", m.player)
			return

func _hit(halls, m) -> void:
	hp = maxi(0, hp - halls.finds.blade)
	hurt = 1.0
	windup = 0.0
	_cooldown = 0.62
	m.cue.emit("hit_mob", "", m.player)
	if hp == 0:
		active = false
		seen = false
		in_reach = false
		vanish = 1.0
		halls.finds.gems += 1
		m.cue.emit("star", ("Bramble" if kind == "bramble" else "Zombie") + " beaten!   +1 gem", m.player)

func _pursue(halls, m, target: Vector3, distance: float, dt: float) -> void:
	var reach := 3.0 if kind == "bramble" else 2.25
	if windup > 0.0:
		windup += dt / (0.95 if kind == "bramble" else 0.74)
		if windup >= 1.0:
			windup = 0.0
			_cooldown = 3.0
			if seen and distance < reach + 0.45 and m.player.pos.y < 0.6:
				_tag(halls, m)
		return
	if seen:
		facing = atan2(target.x - pos.x, target.z - pos.z)
		if distance <= reach:
			_path.clear()
			if distance < 1.45 and _step(halls, pos + (pos - target), dt * 3.0):
				return
			if _cooldown <= 0.0:
				windup = 0.001
			return
		if _path.is_empty() and _step(halls, target, dt * 3.15):
			return
	# Round corners via the same tile centres as Q. Keep the path
	# until the target changes tiles, so a refresh doesn't keep
	# turning the guest back towards its own tile centre.
	var plan: Plan = halls.plan
	if _path.is_empty() or _path[-1] != plan.center(plan.tile_at(target)):
		_path = plan.path_to_point(pos, target)
	while not _path.is_empty() and pos.distance_to(_path[0]) < 0.3:
		_path.remove_at(0)
	if not _path.is_empty():
		facing = atan2(_path[0].x - pos.x, _path[0].z - pos.z)
		_step(halls, _path[0], dt * 3.15)

func _step(halls, target: Vector3, amount: float) -> bool:
	var next := pos.move_toward(target, amount)
	if next == pos or not halls.clear_at(next, RADIUS):
		return false
	stride += next.distance_to(pos) * 3.6
	pos = next
	return true

func _tag(halls, m) -> void:
	var p: Runner = m.player
	if halls.finds.armour > 0:
		halls.finds.armour -= 1
		_equip(halls, p)
		m.cue.emit("shield_bump", "Armour blocked it!", p)
	elif p.slow_timer <= 0.0:
		p.slow_timer = SLOW
		slowed = true
		m.cue.emit("slow_grab", "", p)
