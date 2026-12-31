extends RefCounted

## Authoritative game clock. Menus stop calling tick, so boosts, AI and pickups
## all wait for the learner. Input and camera belong to the desktop controller.
signal cue(key: String, msg: String, actor)

const AdventureMobs = preload("res://adventure_mobs.gd")
const Runner = preload("res://runner.gd")
const Track = preload("res://track.gd")
const Mode = preload("res://mode.gd")
const Kit = preload("res://actors/kit.gd")
const Sidekick = preload("res://sidekick.gd")
const Workshop = preload("res://workshop.gd")
const Race = preload("res://race.gd")
const AdventureCamp = preload("res://adventure_camp.gd")
const CourseEvents = preload("res://course_events.gd")
const FlagRound = preload("res://flag_round.gd")
const FlagCombat = preload("res://flag_combat.gd")
const FlagBots = preload("res://flag_bots.gd")
const Halls = preload("res://halls/round.gd")
const FieldCover = preload("res://field_cover.gd")
const EPS := 0.00001
const STEP := 1.0 / 60.0
const BODY_RADIUS := 0.41
const FALL_GRAVITY := 29.0
const JUMP_SPEED := 11.6
const SUPER_SPEED := 17.6
const DASH_COOLDOWN := 2.4
const ITEM_RESPAWN := 24.0
const FORGE_COST := 15
## The Adventure Mode bow. Arrows fly straight, so speed and life set the range.
const QUIVER := 30
const FULL_START := 12
const BOW_REST := 0.5
const ARROW_SPEED := 44.0
const ARROW_LIFE := 0.8
## Flag rivals weave as they run, so an arrow there flies further and bends
## towards the rival it was aimed at (radians a second).
const FLAG_ARROW_LIFE := 1.5
const FLAG_ARROW_TURN := 2.2
const ARROW_STUCK := 1.4
## A beaten zombie stays gone this long, so a clearing can be won for a while.
const BEATEN_REST := 7.0
const GIANT_REST := 14.0
const MATE_HEARTS := 3
## Food heals this many hearts, or lives in Capture the Flag.
const FOOD := {"apple": 1, "bread": 1, "chicken": 2}
const FOOD_NAMES := {"apple": "Apple", "bread": "Bread", "chicken": "Roast chicken"}
## Capture the Flag gear. It is kept until all three lives are gone.
const LIVES := 3
const FLAG_ARROWS := 8
const GUARD_TIME := 10.0
const BUFF_KEYS := ["speed", "shield", "jump"]
const TIER_NAMES := ["Overworld", "Overworld II", "The Nether", "The End"]

var track: Track
var mode: String
var spec: Dictionary
var explore := false
var easy := true
var runners: Array[Runner] = []
var player: Runner
## The player plus the friends who take part. Adventure Mode has two sidekicks.
var squad := 4
var sidekicks: Dictionary[int, Sidekick] = {}
## Only the selected mode allocates its local state.
var camp: AdventureCamp
var workshop: Workshop
var course_events: CourseEvents
var race: Race
var halls: Halls
var cover: FieldCover
var stars: Array[Dictionary]
var items: Array[Dictionary]
var bolts: Array[Dictionary] = []
var flags: Dictionary = {}
var boosts := {"speed": 0.0, "shield": 0.0, "jump": 0.0}
var unlocked_gates: Dictionary = {}
var defeated_bosses: Dictionary = {}
var active_encounter: Dictionary = {}
var smashed_blocks: Dictionary = {}
var smashed_count := 0
var recent_smashes: Array[Vector3] = []
var elapsed := 0.0
var blue := 0
var red := 0
var tags := 0
var coins := 0
var bonus := 0
var items_collected := 0
var boss_rush := false
var checkpoint := 0
var caught := 0
var done := false
var run_gold := 0
var chests: Array[Dictionary] = []
var found_places: Dictionary = {}
var shots: Array[Dictionary] = []
var active_stall: Dictionary = {}
var last_adv_checkpoint_z := 0.0
var active_stage := 0
var _spatial: SkyboltSpatial
var _crowd := SkyboltCrowd.new()
var _positions := PackedVector3Array()
var _motions := PackedByteArray()
var _hint_wait := 0.0

func _init(course: Track, rookie: bool = true, selection: SkyboltRules = null) -> void:
	track = course
	mode = track.mode
	spec = Mode.of(mode)
	var rules := selection if selection else SkyboltRules.choose(mode, false)
	assert(rules != null and rules.mode() == mode)
	boss_rush = rules.boss_rush()
	if mode in ["run", "adventure"]:
		course_events = CourseEvents.new(track, rules, has_bosses())
	easy = rookie
	# Multiple replays may share the same procedural geometry, never pickup state.
	stars = track.pickups.duplicate(true)
	items = track.items.duplicate(true)
	chests = track.chests.duplicate(true)
	_spawn_team(rules)
	player = runners[0]
	if mode == "halls":
		squad = 1
		halls = Halls.new(track.variant, player)
		return
	_spatial = track.create_spatial(smashed_blocks, BODY_RADIUS)
	if mode == "flag":
		cover = FieldCover.new()
		cover.layout_changed.connect(_spatial.set_cover)
		track.block_added.connect(_on_track_block_added)
		player.max_hp = LIVES
		player.hp = LIVES
		for i in range(1, runners.size()):
			runners[i].max_hp = 3
			runners[i].hp = 3
	elif mode in ["run", "adventure"]:
		player.max_hp = 3
		player.hp = 3
		if mode == "adventure":
			workshop = Workshop.new()
			camp = AdventureCamp.new(player)
			player.sword_tier = 1
			player.pickaxe_tier = 1
			player.arrows = FULL_START
			run_gold = 15
			squad = 3
			runners[3].knocked_out = true
			for i in range(1, squad):
				sidekicks[i] = Sidekick.new(runners[i], track.variant)
			last_adv_checkpoint_z = -30.0
			active_stage = 1
			for i in range(1, runners.size()):
				var ar := runners[i]
				if i < 4:
					ar.sword_tier = 1
					ar.max_hp = MATE_HEARTS
					ar.hp = MATE_HEARTS
				elif ar.giant:
					ar.max_hp = 6
					ar.hp = 6
				elif ar.creeper:
					ar.max_hp = 1
					ar.hp = 1
				else:
					ar.max_hp = 2
					ar.hp = 2
	if mode == "run":
		race = Race.new(self)
	for fside in [1, -1]:
		flags[fside] = {
			"state": "home",
			"owner": null,
			"pos": Vector3(0.0, 0.0, float(fside) * track.flag_z),
			"drop_timer": 0.0,
			"lock_id": -1,
			"lock_timer": 0.0,
		}

## The native roster describes roles and horizontal positions. Godot places
## the actors on the seeded ground, clear of any scenery at their starts.
func _spawn_team(rules: SkyboltRules) -> void:
	var wing := track.adventure_trail_side(1) if mode == "adventure" else 0.0
	for entry in rules.roster(track.variant, track.respawn_z, Track.SIDE_LANE, wing):
		var actor := Runner.new(runners.size())
		actor.role = entry.role
		actor.lane = entry.lane
		actor.flank_side = entry.flank
		actor.heading = PI if entry.faces_back else 0.0
		actor.zombie = entry.zombie
		actor.giant = entry.giant
		actor.starts_as_creeper = entry.creeper
		actor.creeper = actor.starts_as_creeper
		if actor.creeper:
			actor.name = "Creeper"
		actor.spawn = track.ground(entry.start.x, entry.start.y)
		if entry.has("respawn"):
			actor.respawn = track.ground(entry.respawn.x, entry.respawn.y)
		elif actor.zombie or mode == "adventure":
			actor.spawn = _lift_above_blocks(actor.spawn)
		actor.reset_to(actor.spawn)
		runners.append(actor)

func has_bosses() -> bool:
	return boss_rush or spec.has_bosses

func giant_zombie() -> Runner:
	for actor in runners:
		if actor.giant:
			return actor
	return null

func giant_era(z_pos: float = NAN) -> int:
	var z_val := player.pos.z if is_nan(z_pos) else z_pos
	return track.giant_era(z_val)

## How far the camera has turned to show the giant, from 0 to 1.
func giant_turn() -> float:
	return race.turn() if race != null else 0.0

func giant_moment() -> bool:
	return race != null and race.moment > 0.0

func giant_name(era: int = -1) -> String:
	var idx := giant_era() if era < 0 else era
	return ["Big Zombie", "Big Piglin", "Ender Dragon"][clampi(idx, 0, 2)]

func _adv_camp_north(z: float) -> float:
	return -float(track.zone_index(z) + 1) * track.checkpoint_spacing

## Loose one arrow for the player. The nearest monster close to the aim is the
## mark, so a rough click still counts.
func shoot(aim: Vector2) -> bool:
	if mode not in ["adventure", "flag"] or player.knocked_out or player.stun > 0.0 or player.fire_cd > 0.0 or player.swing > 0.0:
		return false
	player.fire_cd = BOW_REST
	if player.arrows <= 0:
		cue.emit("bow_empty", "No arrows! Press C to craft more or find a quiver." if mode == "adventure" else "No bow yet! Look on the mountains.", player)
		return false
	player.arrows -= 1
	var dir := aim.normalized() if aim.length_squared() > 0.001 else Vector2(sin(player.heading), -cos(player.heading))
	player.heading = atan2(dir.x, -dir.y)
	loose(player, dir, _arrow_mark(dir))
	return true

func _arrow_mark(dir: Vector2) -> Runner:
	var mark: Runner = null
	var best := INF
	for z in runners:
		if not _is_mark(z) or absf(z.pos.y - player.pos.y) > (6.0 if mode == "adventure" else 12.0):
			continue
		var offset := z.flat() - player.flat()
		var distance := offset.length()
		var miss := absf(dir.angle_to(offset))
		if distance > ARROW_SPEED * _arrow_life() or (miss > 0.24 and distance * sin(minf(miss, PI * 0.5)) > 1.6):
			continue
		var score := distance + miss * 40.0
		if score < best and _can_hit_from(player, z):
			best = score
			mark = z
	return mark

func _arrow_life() -> float:
	return FLAG_ARROW_LIFE if mode == "flag" else ARROW_LIFE

## What an arrow from the player can hit in this mode.
func _is_mark(z: Runner) -> bool:
	if mode == "flag":
		return z.side != player.side and z.cloak <= 0.0 and z.stun <= 0.0 and not shield(z) and not z.knocked_out and z.away_from_ground <= 0.0
	return z.zombie and z.flung <= 0.0 and z.spawn_fade <= 0.0

func loose(a: Runner, dir: Vector2, mark: Runner = null) -> void:
	var from := a.pos + Vector3(dir.x * 0.7, 1.15, dir.y * 0.7)
	var flight := Vector3(dir.x, 0.0, dir.y)
	if mark != null:
		# Lead a moving monster and aim for its middle.
		var ahead := mark.velocity * (a.flat().distance_to(mark.flat()) / ARROW_SPEED)
		flight = mark.pos + Vector3(ahead.x, 2.4 if mark.giant else 1.0, ahead.y) - from
	else:
		# Without a mark, follow the lie of the land.
		var end := a.flat() + dir * 16.0
		var rise := track.height_at(end.x, end.y) - a.pos.y
		if absf(rise) < 6.0:
			flight.y = rise / 16.0
	var damage := 2 if a == player and player.sword_tier >= 3 else 1
	var shot := {"pos": from, "vel": flight.normalized() * ARROW_SPEED, "owner": a.id, "damage": damage, "life": _arrow_life(), "stuck": false, "mark": mark.id if mark != null and mode == "flag" else -1}
	_stick_to_cover(shot, a.pos + Vector3.UP * 1.15, from)
	shots.append(shot)
	a.begin_swing("bow", 0.34, Vector2(flight.x, flight.z))
	cue.emit("bow", "", a)

func _stick_to_cover(shot: Dictionary, from: Vector3, to: Vector3) -> bool:
	if cover == null or cover.blocks.is_empty():
		return false
	var hit := cover.intercept(from, to)
	if hit.is_empty():
		return false
	shot.pos = hit.pos
	shot.stuck = true
	shot.life = minf(ARROW_STUCK, hit.left)
	return true

func _update_shots(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var shot := shots[i]
		shot.life -= dt
		if shot.life <= EPS or (shot.stuck and smashed_blocks.has(shot.get("stuck_id", -1))):
			shots.remove_at(i)
			continue
		if shot.stuck:
			continue
		var from: Vector3 = shot.pos
		if shot.mark >= 0 and _is_mark(runners[shot.mark]):
			var wanted := runners[shot.mark].pos + Vector3.UP - from
			var heading_now: Vector3 = shot.vel.normalized()
			var off := heading_now.angle_to(wanted)
			if off > 0.001 and off < 1.2:
				shot.vel = heading_now.slerp(wanted.normalized(), minf(1.0, FLAG_ARROW_TURN * dt / off)) * ARROW_SPEED
		var to: Vector3 = from + shot.vel * dt
		if _stick_to_cover(shot, from, to):
			continue
		var hit := _shot_target(Vector2(from.x, from.z), Vector2(to.x, to.z), to.y)
		if hit != null:
			var flight: Vector3 = shot.vel
			shots.remove_at(i)
			var heading := Vector2(flight.x, flight.z).normalized()
			if mode == "flag":
				FlagCombat.bolt_hit(self, runners[shot.owner], hit, heading, "Arrow hit")
			else:
				_adventure_strike(runners[shot.owner], hit, heading, shot.damage, 0.5)
			continue
		shot.pos = to
		var wall := to.y <= track.height_at(to.x, to.z)
		for b in track.blocks_at(to.x, to.z):
			if smashed_blocks.has(b.get("id", -1)) or to.y > b.y + b.h:
				continue
			if absf(to.x - b.x) < b.w * 0.5 and absf(to.z - b.z) < b.d * 0.5:
				wall = true
				shot.stuck_id = b.id
				break
		if wall:
			shot.stuck = true
			shot.life = ARROW_STUCK

func _shot_target(from: Vector2, to: Vector2, y: float) -> Runner:
	for z in runners:
		if not _is_mark(z) or y < z.pos.y - 0.4 or y > z.pos.y + (5.4 if z.giant else 2.5):
			continue
		var nearest := Geometry2D.get_closest_point_to_segment(z.flat(), from, to)
		if nearest.distance_to(z.flat()) > (1.7 if z.giant else 0.95):
			continue
		# A target's hit radius can overlap a trunk at point-blank range.
		if mode == "adventure" and not _has_los(from, z.flat(), y, y):
			continue
		if cover == null or not cover.protects(z, Vector3(nearest.x, y, nearest.y)):
			return z
	return null

func close_stall() -> void:
	active_stall = {}

## Crafting and classroom rewards use the same purchases as the village UI.
func buy_blacksmith(kind: String, free_from_puzzle := false) -> Dictionary:
	if not camp:
		return {"ok": false, "reason": "unavailable"}
	return camp.buy_blacksmith(self, kind, free_from_puzzle)

func buy_trader(kind: String, free_from_puzzle := false) -> Dictionary:
	if not camp:
		return {"ok": false, "reason": "unavailable"}
	return camp.buy_trader(self, kind, free_from_puzzle)

func complete_scout_riddle(camp_id: int) -> int:
	return camp.complete_scout_riddle(self, camp_id) if camp else 0

func _oil_spot_at(a: Runner) -> Dictionary:
	var flat_pos := a.flat()
	for puddle in track.puddles_near(a.pos.z):
		var py := float(puddle.get("y", 0.0))
		if absf(a.pos.y - py) > 2.2:
			continue
		var pr := float(puddle.get("r", 3.5))
		var px := float(puddle.get("x", 0.0))
		var pz := float(puddle.get("z", 0.0))
		if flat_pos.distance_squared_to(Vector2(px, pz)) <= pr * pr:
			return puddle
	return {}

func _update_oil(dt: float) -> void:
	if not player.knocked_out and not _oil_spot_at(player).is_empty():
		player.oiled = maxf(player.oiled, 1.8)
		player.slow_timer = 0.0
	for a in runners:
		if not a.zombie or a.giant or a.flung > 0.0:
			continue
		var spot := _oil_spot_at(a)
		if spot.is_empty():
			continue
		a.slip_timer = maxf(a.slip_timer, 2.4)
		a.stun = maxf(a.stun, 0.55)
		a.creeper_fuse = 0.0
		var sx := float(spot.get("x", a.pos.x))
		var slide_dir := signf(a.pos.x - sx)
		if absf(slide_dir) < 0.1:
			slide_dir = a.flank_side
		var nx := a.pos.x + slide_dir * 4.5 * dt
		if _can_enter(a, nx, a.pos.z):
			a.pos.x = nx

func _damage_run_player(attacker: Runner, source_name: String) -> void:
	if player.armor_plates > 0:
		player.armor_plates -= 1
		player.safe = maxf(player.safe, 2.8)
		blast_zombies(player.pos, 24.0 if player.armor_tier == 4 else 16.0)
		var tier_name: String = Kit.ARMOR_TIERS[clampi(player.armor_tier, 0, 4)].name
		cue.emit("armor_block", "%s blocked %s! (%d left)" % [tier_name, source_name, player.armor_plates], player)
		return
	if player.hp > 1:
		player.hp -= 1
		player.safe = maxf(player.safe, 2.8)
		blast_zombies(player.pos, 22.0)
		player.vy = maxf(player.vy, 7.5)
		player.air = maxf(player.air, 0.12)
		if mode == "adventure" and player.oiled <= 0.0 and attacker != null and attacker.zombie and not attacker.creeper:
			player.slow_timer = maxf(player.slow_timer, 1.8)
			cue.emit("heart_lost", "%s grabbed you! Press Shift to break free! (%d/%d left)" % [source_name, player.hp, player.max_hp], player)
			cue.emit("slow_grab", "", player)
		else:
			cue.emit("heart_lost", "%s got you! Lost 1 heart (%d/%d left)" % [source_name, player.hp, player.max_hp], player)
		return
	player.hp = 0
	caught += 1
	player.knocked_out = true
	player.ko_timer = 0.0
	player.velocity = Vector2.ZERO
	if attacker != null and attacker.giant:
		blast_zombies(player.pos, 24.0)
	if mode == "adventure":
		active_encounter = {"kind": "checkpoint_rally", "gate": checkpoint, "boss": "", "name": "Regroup & Push On!", "hp": 1, "max_hp": 1}
		cue.emit("checkpoint_rally", "Out of hearts! Solve 1 puzzle to rally ~100 m back with all your gear!", player)
		return
	active_encounter = {"kind": "jailbreak", "gate": checkpoint, "boss": "", "name": "Sky Jail", "hp": 1, "max_hp": 1}
	cue.emit("jailbreak", "Out of hearts! Caught by %s! Solve 1 puzzle to break free!" % source_name, player)

func flag_world_pos(flag_side: int) -> Vector3:
	if not flags.has(flag_side):
		return Vector3(0.0, 0.0, float(flag_side) * track.flag_z)
	var f: Dictionary = flags[flag_side]
	if f.state == "carried" and f.owner != null:
		return f.owner.pos
	if f.state == "dropped":
		return f.pos
	return Vector3(0.0, 0.0, float(flag_side) * track.flag_z)

func carrier(side: int) -> Runner:
	if not flags.has(-side):
		return null
	var owner: Runner = flags[-side].owner
	return owner if owner != null and owner.side == side else null

func shield(a: Runner) -> bool:
	return a.safe > 0.0 or a.dash > 0.0 or a.guard > 0.0 or (boosts.shield > 0.0 and has_boosts(a))

## Classroom powers help the whole team. Zombie Run is a race, so there they
## belong to the player alone.
func has_boosts(a: Runner) -> bool:
	return a == player if mode == "run" else a.side == 1

func shield_bubble(a: Runner) -> bool:
	return a.side == 1 and boosts.shield > 0.0

func teleport(x: float,z: float) -> void:
	var open := track.height_at(x,z) > Track.VOID
	for b in track.blocks_at(x, z):
		if not smashed_blocks.has(b.get("id", -1)) and _inside(x,z,b):
			open = false
			break
	var spot := track.ground(x,z) if open else track.safe_point(z)
	player.reset_to(_safe_landing(spot))
	player.safe = 1.2
	player.stun = 0.0
	player.last_pad = Vector2.INF
	player.pad_lock = 0

func tick(dt: float, move: Vector2, jump: bool, dash: bool, fire: bool = false, crouch: bool = false, aim: Vector2 = Vector2.ZERO, harvest_id := -1) -> void:
	# Bounded substeps keep both dashing collision checks and bot steering
	# consistent across different desktop refresh rates.
	while dt > EPS and not done:
		var step := minf(dt, STEP)
		elapsed += step
		if halls:
			halls.tick(self, step, move, jump)
			jump = false
			dt -= step
			continue
		_hint_wait = maxf(0.0, _hint_wait - step)
		for key in BUFF_KEYS:
			boosts[key] = maxf(0.0, boosts[key] - step)
		if cover:
			_advance_arena(step)
		_step_player(step, move, jump, dash, fire, crouch, aim, harvest_id)
		_collect(step)
		_collect_items()
		# Dispatch once per step. Keep each mode's actor and contact order
		# together so a new rule cannot change another game's timing.
		match mode:
			"flag":
				_step_flag(step)
			"run":
				_step_run(step)
			"adventure":
				_step_adventure(step)
			_:
				push_error("Missing simulation step for " + mode)
				return
		if done and not explore:
			cue.emit("finish", "", player)
		jump = false
		dash = false
		fire = false
		dt -= step

func _on_track_block_added(_block: Dictionary) -> void:
	if not cover.blocks.is_empty():
		cover.refresh_index(track)

func _advance_arena(step: float) -> void:
	if not cover.blocks.is_empty():
		cover.advance(track, step)
	for item in items:
		if item.taken and float(item.get("respawn", 0.0)) > 0.0:
			item["respawn"] = maxf(0.0, float(item.respawn) - step)
			if float(item.respawn) <= 0.0:
				item.taken = false

func _step_player(step: float, move: Vector2, jump: bool, dash: bool, fire: bool, crouch: bool,
		aim: Vector2, harvest_id: int) -> void:
	player.advance_timers(step)
	player.crouch = crouch and mode == "flag" and not player.knocked_out and player.dash <= 0.0
	if fire and mode == "flag" and not player.knocked_out and player.stun <= 0.0:
		var fire_dir: Vector2 = aim.normalized() if aim.length_squared() > 0.001 else Vector2(sin(player.heading), -cos(player.heading))
		player.heading = atan2(fire_dir.x, -fire_dir.y)
		if not FlagCombat.slash(self, fire_dir):
			FlagCombat.fire_bolt(self, player, fire_dir)
	elif fire and mode == "run" and not player.knocked_out and player.stun <= 0.0 and player.swing <= 0.0:
		_manual_swing(player, aim)
	elif mode == "adventure" and (fire or harvest_id >= 0) and not player.knocked_out and player.stun <= 0.0 and player.swing <= 0.0:
		_manual_swing(player, aim, harvest_id, not fire)
	if player.knocked_out:
		_move(player, Vector2.ZERO, false, false, 0.0, step)
		if not explore and mode == "run" and player.ko_timer >= 3.0 and active_encounter.get("kind", "") == "jailbreak":
			encounter_correct()
	elif race != null and race.moment > 0.0:
		var lead := race.autopilot(self)
		_move(player, lead.move, lead.jump or jump, false, float(spec.player_pace), step)
	else:
		_move(player,move,jump,dash,float(spec.player_pace),step)

func _step_flag(step: float) -> void:
	FlagBots.update_stealth(self)
	FlagCombat.update_bolts(self, step)
	_update_shots(step)
	if explore:
		return
	for i in range(1, runners.size()):
		var actor := runners[i]
		actor.advance_timers(step)
		FlagBots.step(self, actor, step)
	FlagRound.update(self, step)
	if not done:
		FlagCombat.contacts(self)
	_separate_runners()
	FlagCombat.heal_bots(self)

func _step_run(step: float) -> void:
	_run_tools()
	if explore:
		return
	race.update(self, step)
	for i in range(1, runners.size()):
		var actor := runners[i]
		actor.advance_timers(step)
		race.step(self, actor, step)
	_separate_runners()
	course_events.advance(self)

func _step_adventure(step: float) -> void:
	_collect_chests()
	_update_oil(step)
	_update_shots(step)
	camp.update(self)
	_run_tools()
	if explore:
		return
	for i in range(1, runners.size()):
		var actor := runners[i]
		actor.advance_timers(step)
		_adventure_bot(actor, step)
	_separate_runners()
	course_events.advance(self)

func zone_tier(z: float) -> int:
	return track.monster_tier(z)

func _standing_mates() -> Array[Runner]:
	var out: Array[Runner] = []
	for i in range(1, mini(squad, runners.size())):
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

## Friends who need freeing. A rival out of hearts in Zombie Run waits for the
## next gate instead, except when everyone is up against a boss together.
func jailed_names() -> Array[String]:
	var out: Array[String] = []
	if race != null and active_encounter.get("kind", "") != "boss":
		return out
	for i in range(1, mini(squad, runners.size())):
		if runners[i].knocked_out:
			out.append(runners[i].name)
	return out

func free_jailed_mate() -> String:
	for i in range(1, mini(squad, runners.size())):
		var mate := runners[i]
		if mate.knocked_out:
			mate.reset_to(track.safe_point(player.pos.z - 3.5))
			mate.revive()
			mate.hp = mate.max_hp
			return mate.name
	return ""

func _revive_all_mates() -> int:
	var woken := 0
	for i in range(1, mini(squad, runners.size())):
		var mate := runners[i]
		if mate.knocked_out:
			mate.reset_to(track.safe_point(player.pos.z - 3.0 - float(i)))
			mate.revive()
			mate.hp = mate.max_hp
			woken += 1
	return woken

func _lift_above_blocks(pos: Vector3) -> Vector3:
	for b in track.blocks_at(pos.x, pos.z):
		if not smashed_blocks.has(b.id) and _inside(pos.x, pos.z, b):
			pos.y = maxf(pos.y, b.y + b.h)
	return pos

func _near_encounter_gate(z: float) -> bool:
	if mode == "run":
		for gate in Track.BARRIER_GATES:
			if absf(z - track.gate_z(gate)) < 22.0:
				return true
	return has_bosses() and (absf(z - track.gate_z(track.warden_gate())) < 22.0 or absf(z - track.gate_z(track.finish_gate())) < 22.0)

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
		if a.giant:
			# The towering pursuer staggers and gets shoved back down the road instead of falling off.
			a.stun = maxf(a.stun, 0.75)
			if mode == "adventure":
				var away := Vector2(dx, dz)
				a.blast_vel = (away.normalized() if away.length_squared() > 0.01 else Vector2(0.0, 1.0)) * 30.0
				a.blast_time = 0.42
				cue.emit("blast", "", a)
				blasted += 1
				continue
			var back_z := minf(9.0, maxf(a.pos.z + 10.0, origin.z + 18.0))
			a.pos = _lift_above_blocks(track.ground(clampf(a.pos.x, -8.0, 8.0), back_z))
			a.velocity = Vector2.ZERO
			a.air = 0.0
			cue.emit("blast", "", a)
			blasted += 1
			continue
		var side := signf(dx) if absf(dx) > 0.1 else a.flank_side
		a.creeper_fuse = 0.0
		a.flung = 1.9
		a.knock_vel = Vector3(side * 25.0, 14.5, 4.0)
		a.velocity = Vector2.ZERO
		a.air = 0.2
		cue.emit("blast", "", a)
		blasted += 1
	return blasted

func push_zombies_back(distance: float) -> void:
	var course_len := track.course_length()
	for zombie in runners:
		if not zombie.zombie:
			continue
		# A rally can interrupt a defeated mob's launch before normal respawn.
		if mode == "adventure" and zombie.hp <= 0:
			zombie.hp = zombie.max_hp
			zombie.hit_flash = 0.0
			zombie.stun = 0.0
		if zombie.giant:
			var gz := minf(9.0, player.pos.z + maxf(distance, 22.0))
			if mode == "adventure" and track.is_safe_camp(gz):
				gz = maxf(-course_len + 45.0, _adv_camp_north(gz) - 28.0)
			zombie.reset_to(_lift_above_blocks(track.ground(0.0, gz)))
			zombie.heading = 0.0
			continue
		var z := minf(8.0, player.pos.z + maxf(distance, 18.0 + float(zombie.id - 4) * 3.0))
		if mode == "adventure" and track.is_safe_camp(z):
			z = maxf(-course_len + 45.0, _adv_camp_north(z) - 28.0 - float(zombie.id % 5) * 10.0)
		var flank_x: float = zombie.flank_side * (7.2 if mode == "run" else 11.5)
		zombie.reset_to(_lift_above_blocks(track.ground(flank_x, z)))
		zombie.heading = 0.0
		if race != null:
			race.dress(self, zombie)

func _collect(dt: float) -> void:
	var collect_sq := 30.25 if player.magnet > 0.0 else 2.25
	var span := 12.0 if player.magnet > 0.0 else 0.0
	var start_bin := floori((player.pos.z - span) / Track.BIN_SIZE)
	var end_bin := floori((player.pos.z + span) / Track.BIN_SIZE)
	for bin in range(start_bin, end_bin + 1):
		for entry in track.stars_near(bin * Track.BIN_SIZE):
			var site_id := int(entry.get("place_id", -1))
			var span_z := Track.SITE_RADIUS if site_id >= 0 else 2.0
			if maxi(start_bin, floori((float(entry.pos.z) - span_z) / Track.BIN_SIZE)) != bin:
				continue
			var star := stars[entry.id]
			if star.taken:
				continue
			var point: Vector3 = star.pos
			if site_id < 0 and player.magnet > 0.0 and player.flat().distance_squared_to(Vector2(point.x, point.z)) <= 144.0:
				point = point.move_toward(player.pos + Vector3.UP, 26.0 * dt)
				star.pos = point
			if absf(player.pos.y + 1.0 - point.y) > (3.5 if player.magnet > 0.0 else 2.25):
				continue
			var reach_sq := Track.SITE_RADIUS * Track.SITE_RADIUS if site_id >= 0 else collect_sq
			if player.flat().distance_squared_to(Vector2(point.x, point.z)) > reach_sq:
				continue
			_take_star(star)
			if site_id >= 0:
				found_places[site_id] = true
				var prize := "+5 coins" if explore else "+10 Gold"
				cue.emit("discovery", "%s    •    %s" % [track.places[site_id].name, prize], player)
			else:
				cue.emit("star","+5 coins!" if star.bonus else "",player)

func _take_star(star: Dictionary) -> void:
	star.taken = true
	coins += 5 if star.bonus else 1
	if mode == "adventure":
		run_gold += 10 if star.bonus else 3
	if star.bonus:
		bonus += 1

# Sidekicks pick up coins they walk through and share the gold. Places, chests
# and supplies stay with the player.
func _sidekick_coins(a: Runner) -> void:
	for entry in track.stars_near(a.pos.z):
		var star := stars[entry.id]
		if star.taken or int(entry.get("place_id", -1)) >= 0 or absf(a.pos.y + 1.0 - star.pos.y) > 2.25:
			continue
		if a.flat().distance_squared_to(Vector2(star.pos.x, star.pos.z)) <= 2.25:
			_take_star(star)
			cue.emit("star", "", a)
			sidekicks[a.id].gathered(self, a)

func _collect_chests() -> void:
	if mode != "adventure" or player.knocked_out or player.away_from_ground > 0.0:
		return
	for entry in track.chests_near(player.pos.z):
		var chest := chests[entry.id]
		if bool(chest.get("opened", false)):
			continue
		var cpos: Vector3 = chest.get("pos", Vector3.ZERO)
		if absf(player.pos.z - cpos.z) > 3.5:
			continue
		if absf(player.pos.y + 1.0 - cpos.y) > 3.0:
			continue
		if player.flat().distance_squared_to(Vector2(cpos.x, cpos.z)) > 2.7 * 2.7:
			continue
		chest["opened"] = true
		var gold := int(chest.get("gold", 0))
		var loot := str(chest.get("loot", "gold"))
		var extra := ""
		# Free roam has no shops or monsters. Pay coins, and keep picks for mining.
		if explore:
			coins += 5
			if loot == "pickaxe" and player.pickaxe_tier < 4:
				player.pickaxe_tier += 1
				extra = " + %s Pickaxe!" % str(Kit.ARMOR_TIERS[player.pickaxe_tier].short)
			cue.emit("chest_open", "Treasure chest! +5 coins" + extra, player)
			continue
		run_gold += gold
		match loot:
			"arrows":
				if player.arrows < QUIVER:
					var amount := mini(6, QUIVER - player.arrows)
					player.arrows += amount
					extra = " + %d Arrow%s!" % [amount, "" if amount == 1 else "s"]
				else:
					run_gold += 5
					extra = " + 5 Gold for a full quiver!"
			"heart":
				if player.hp < player.max_hp:
					player.hp += 1
					extra = " + 1 Heart!"
				else:
					run_gold += 5
					extra = " + 5 Gold for full hearts!"
			"sword":
				if player.sword_tier < 4:
					player.sword_tier += 1
					extra = " + %s Sword!" % str(Kit.ARMOR_TIERS[clampi(player.sword_tier, 0, 4)].short)
				else:
					run_gold += 15
					extra = " + 15 bonus Gold!"
			"pickaxe":
				if player.pickaxe_tier < 4:
					player.pickaxe_tier += 1
					extra = " + %s Pickaxe!" % str(Kit.ARMOR_TIERS[clampi(player.pickaxe_tier, 0, 4)].short)
				else:
					run_gold += 15
					extra = " + 15 bonus Gold!"
			"forge":
				if player.armor_tier < 4:
					var res := upgrade_runner_armor(player)
					extra = " + %s!" % str(res.name)
				else:
					run_gold += 15
					player.armor_plates = 4
					extra = " + 15 bonus Gold!"
		cue.emit("chest_open", "Treasure chest! +%d Gold%s" % [gold, extra], player)

func _collect_items() -> void:
	# Only racers compete for loot. Adventure supplies belong to the player.
	var limit := mini(squad, runners.size()) if mode == "run" else 1
	for i in limit:
		var actor := runners[i]
		if actor.side != 1 or actor.knocked_out or actor.away_from_ground > 0.0:
			continue
		var radius_sq := 3.0 if actor == player else 2.5
		for entry in track.items_near(actor.pos.z):
			var item := items[entry.id]
			if item.taken or (actor != player and actor.hp >= actor.max_hp and FOOD.has(item.kind)):
				continue
			if actor.arrows >= QUIVER and item.kind in ["quiver", "bow"]:
				continue
			var point: Vector3 = item.pos
			if absf(actor.pos.y + 1.0 - point.y) > (2.4 if mode != "flag" else 1.9):
				continue
			if actor.flat().distance_squared_to(Vector2(point.x, point.z)) > radius_sq:
				continue
			_collect_item_for(actor, item)

func _collect_item_for(actor: Runner, item: Dictionary) -> void:
	item.taken = true
	if mode == "flag":
		item["respawn"] = ITEM_RESPAWN
	if actor == player:
		items_collected += 1
	var is_p := actor == player
	if FOOD.has(item.kind):
		_eat(actor, item.kind)
		return
	match item.kind:
		"turbo":
			actor.rush = maxf(actor.rush, 4.5)
			if mode == "flag":
				var bumped := FlagCombat.shockwave(self, actor.pos, 9.0, actor.side, actor)
				cue.emit("turbo", ("Turbo Cell! Speed burst" + (" + bumped %d!" % bumped if bumped > 0 else "!")) if is_p else ("%s grabbed Turbo Cell!" % actor.name), actor)
			else:
				var blasted := blast_zombies(actor.pos, 14.0)
				cue.emit("turbo", ("Turbo Cell! Speed burst" + (" + blasted %d!" % blasted if blasted > 0 else "!")) if is_p else ("%s grabbed Turbo Cell!" % actor.name), actor)
		"cloak":
			actor.cloak = maxf(actor.cloak, 8.0)
			if is_p:
				player.spotted = 0.0
				for other in runners:
					if other.side != player.side:
						other.alert = 0.0
						other.search_timer = 0.0
			cue.emit("cloak", "Stealth Cloak! Invisible for 8s!" if is_p else ("%s grabbed Stealth Cloak!" % actor.name), actor)
		"shockwave":
			var hit := FlagCombat.shockwave(self, actor.pos, 18.0, actor.side, actor)
			cue.emit("shock", ("BLAST WAVE! Blasted %d rivals away!" % hit if hit > 0 else "BLAST WAVE! Pushes rivals back 18 m!") if is_p else ("%s triggered Blast Wave!" % actor.name), actor)
		"aegis":
			actor.safe = maxf(actor.safe, 6.0)
			var blasted := blast_zombies(actor.pos, 22.0)
			cue.emit("aegis", ("Blast Shield! Blasted %d zombies!" % blasted if blasted > 0 else "Blast Shield! Protected!") if is_p else ("%s grabbed Blast Shield!" % actor.name), actor)
		"magnet":
			actor.magnet = maxf(actor.magnet, 10.0)
			if is_p and mode in ["run", "adventure"]:
				player.hp = mini(player.max_hp, player.hp + 1)
			var woken := 0 if race != null else _revive_all_mates()
			var blasted := blast_zombies(actor.pos, 18.0)
			if is_p:
				var msg := "Coin Magnet! +1 heart" if race != null else "Team Core! Magnet"
				if woken > 0:
					msg += " + freed %d" % woken
				if blasted > 0:
					msg += " + blasted %d" % blasted
				cue.emit("pad", msg + "!", actor)
			else:
				cue.emit("pad", "%s grabbed a %s!" % [actor.name, "Coin Magnet" if race != null else "Team Core"] + (" Freed %d!" % woken if woken > 0 else ""), actor)
		"key":
			if is_p:
				if not jailed_names().is_empty() and active_encounter.is_empty():
					active_encounter = {"kind": "rescue", "gate": checkpoint, "boss": "", "name": "Sky Jail Key", "hp": 1, "max_hp": 1}
					cue.emit("rescue", "Sky Jail Key! Solve 1 puzzle to free everyone!", actor)
				else:
					coins += 5
					var blasted := blast_zombies(actor.pos, 16.0)
					cue.emit("pad", "Sky Key! +5 coins" + (" + blasted %d!" % blasted if blasted > 0 else "!"), actor)
			else:
				var freed := free_jailed_mate()
				if freed != "":
					blast_zombies(actor.pos, 16.0)
					cue.emit("revive", "%s used a Sky Key to free %s!" % [actor.name, freed], actor)
				else:
					coins += 5
					blast_zombies(actor.pos, 16.0)
					cue.emit("pad", "%s found a Sky Key! +5 coins!" % actor.name, actor)
		"sword" when mode == "flag":
			actor.sword_tier = 2
			cue.emit("sword_get", "Sword! Get close and click to knock rivals flying!", actor)
		"bow", "quiver":
			var amount := mini(FLAG_ARROWS if item.kind == "bow" else 8, QUIVER - actor.arrows)
			actor.arrows += amount
			var label := "Bow" if item.kind == "bow" else "Quiver"
			cue.emit("quiver", "%s! +%d arrow%s. Press R to shoot!" % [label, amount, "" if amount == 1 else "s"], actor)
		"guard":
			actor.guard = GUARD_TIME
			cue.emit("guard_get", "Shield! Hits bounce off you for %d seconds!" % int(GUARD_TIME), actor)
		"sword":
			actor.sword = maxf(actor.sword, 16.0)
			var s_tier: String = Kit.ARMOR_TIERS[clampi(actor.armor_tier, 0, 4)].short
			var s_name := "Sky Sword" if actor.armor_tier == 0 else (s_tier + " Sword")
			blast_zombies(actor.pos, 4.0)
			cue.emit("sword_get", ("%s ready! Click or F to slash!" % s_name) if is_p else ("%s grabbed a Sword!" % actor.name), actor)
		"pickaxe":
			actor.pickaxe = maxf(actor.pickaxe, 16.0)
			var p_tier: String = Kit.ARMOR_TIERS[clampi(actor.armor_tier, 0, 4)].short
			var p_name := "Sky Pickaxe" if actor.armor_tier == 0 else (p_tier + " Pickaxe")
			cue.emit("pickaxe_get", ("%s ready! Click or F to smash!" % p_name) if is_p else ("%s grabbed a Pickaxe!" % actor.name), actor)
		"forge":
			upgrade_runner_armor(actor)
			blast_zombies(actor.pos, 18.0)

func _eat(actor: Runner, kind: String) -> void:
	var before := actor.hp
	actor.hp = mini(actor.max_hp, actor.hp + int(FOOD[kind]))
	var healed := actor.hp - before
	if actor != player:
		cue.emit("eat", "", actor)
	elif healed > 0:
		var what := ("life" if healed == 1 else "lives") if mode == "flag" else ("heart" if healed == 1 else "hearts")
		cue.emit("eat", "%s! +%d %s!" % [FOOD_NAMES[kind], healed, what], actor)
	else:
		coins += 3
		cue.emit("eat", "%s! Yum! +3 coins" % FOOD_NAMES[kind], actor)

func upgrade_armor() -> Dictionary:
	return upgrade_runner_armor(player)

func upgrade_runner_armor(actor: Runner) -> Dictionary:
	var is_p := actor == player
	if actor.armor_tier < 4:
		actor.armor_tier += 1
		actor.armor_plates = actor.armor_tier
		if race != null:
			actor.sword_tier = maxi(1, actor.armor_tier)
		actor.armor_clad = 1.25
		actor.safe = maxf(actor.safe, 3.0)
		var tier_name: String = Kit.ARMOR_TIERS[actor.armor_tier].name
		var msg := ("%s forged! (%d armor %s)" % [tier_name, actor.armor_plates, "plate" if actor.armor_plates == 1 else "plates"]) if is_p else ("%s forged %s!" % [actor.name, tier_name])
		cue.emit("forge", msg, actor)
		return {"upgraded": true, "tier": actor.armor_tier, "name": tier_name, "maxed": actor.armor_tier == 4}
	actor.armor_plates = 4
	actor.armor_clad = 0.85
	coins += 5
	cue.emit("forge", "Netherite Armor recharged! +5 coins!" if is_p else ("%s recharged Netherite! +5 coins!" % actor.name), actor)
	return {"upgraded": false, "tier": 4, "name": "Netherite Armor", "maxed": true}

func _try_smash_blocks(actor: Runner, reach: float, forward := Vector2.ZERO, target_id := -1) -> int:
	var checked := {}
	var smashed := 0
	var start_bin := floori((actor.pos.z - (reach + 2.0)) / Track.BIN_SIZE)
	var end_bin := floori((actor.pos.z + (reach + 2.0)) / Track.BIN_SIZE)
	var px := actor.pos.x
	var pz := actor.pos.z
	for bin in range(start_bin, end_bin + 1):
		for b in track.around(float(bin) * Track.BIN_SIZE):
			# This runs every step, and a row spans the whole valley.
			# Leave the lookups until a block is close enough to reach.
			var bx := float(b.get("x", 0.0))
			var hw := float(b.get("w", 0.0)) * 0.5
			# The pick and debris land on the near face of a wide wall.
			var dx := clampf(px, bx - hw, bx + hw) - px
			if dx * dx > reach * reach or not b.has("id"):
				continue
			var bid := int(b.id)
			if (target_id >= 0 and bid != target_id) or checked.has(bid) or smashed_blocks.has(bid):
				continue
			checked[bid] = true
			var bkind := str(b.get("kind", ""))
			var bh := float(b.get("h", 0.0))
			if not Workshop.breakable(b, mode):
				continue
			var by := float(b.get("y", 0.0))
			var bz := float(b.get("z", 0.0))
			var hd := float(b.get("d", 0.0)) * 0.5
			var dz := clampf(pz, bz - hd, bz + hd) - pz
			if dx * dx + dz * dz <= reach * reach:
				var offset := Vector2(dx, dz)
				if target_id < 0 and offset.dot(forward) < 0.0:
					continue
				if not _has_los(actor.flat(), actor.flat() + offset):
					continue
				smashed_blocks[bid] = true
				smashed_count += 1
				coins += 2
				run_gold += 6 if bkind == "cracked_wall" else 2
				if workshop and b.has("resource"):
					workshop.collect(self, b)
				recent_smashes.append(Vector3(px + dx, by + bh * 0.5, pz + dz))
				smashed += 1
	return smashed

# Only consider walls broken by this action. The effects queue can contain
# debris from earlier physics steps when the renderer is catching up.
func _smash_direction(actor: Runner, count: int) -> Vector2:
	var closest := Vector2.ZERO
	for i in range(recent_smashes.size() - count, recent_smashes.size()):
		var point := recent_smashes[i]
		var offset := Vector2(point.x, point.z) - actor.flat()
		if closest == Vector2.ZERO or offset.length_squared() < closest.length_squared():
			closest = offset
	return closest

# Player cleaves and single-target assists share damage and knockback. An ally
# cannot finish the player's target during its stagger, leaves the second half
# of a giant's health alone and earns no gold, so fighting stays worthwhile.
func _adventure_strike(actor: Runner, z: Runner, hit_dir: Vector2, damage: int, push := 1.0) -> void:
	z.hit_flash = 0.22
	z.creeper_fuse = 0.0
	var least := 0
	if actor != player:
		least = z.max_hp / 2 if z.giant else int(z.stun > 0.0)
	z.hp = mini(z.hp, maxi(least, z.hp - damage))
	if z.hp > 0:
		z.blast_vel = hit_dir * push * (11.0 if z.giant else (18.0 if actor == player else 13.0))
		z.blast_time = 0.26
		z.stun = maxf(z.stun, 0.42)
		if actor == player:
			cue.emit("hit_mob", "", z)
		return
	z.flung = GIANT_REST if z.giant else BEATEN_REST
	z.knock_vel = Vector3(hit_dir.x * 24.0, 14.5, hit_dir.y * 24.0)
	z.velocity = Vector2.ZERO
	z.air = 0.2
	if actor != player:
		return
	tags += 1
	player.arrows = mini(QUIVER, player.arrows + 2)
	if z.giant:
		coins += 10
		run_gold += 20
		cue.emit("ko_rival", "Defeated %s! +20 Gold!" % giant_name(), z)
		cue.emit("shock", "", actor)
	else:
		coins += 2
		run_gold += 3
		cue.emit("ko_mob", "", z)

# The targeting cue and the strike use the same height, reach and arc.
# Point-blank swings connect even if the player is still turning around.
func sword_can_hit(actor: Runner, z: Runner, forward: Vector2) -> bool:
	if not z.zombie or z.flung > 0.0 or absf(actor.pos.y - z.pos.y) > 2.8:
		return false
	var offset := z.flat() - actor.flat()
	var reach := 6.2 + 0.65 * float(maxi(0, actor.sword_tier - 1))
	if offset.length_squared() > reach * reach:
		return false
	if offset.length_squared() > 2.8 * 2.8 and offset.normalized().dot(forward) < cos(deg_to_rad(75.0)):
		return false
	return _can_hit_from(actor, z)

func _manual_swing(actor: Runner, aim: Vector2 = Vector2.ZERO, harvest_id := -1, mining_only := false) -> void:
	if mode == "adventure":
		var fwd := aim.normalized() if aim.length_squared() > 0.001 else Vector2(sin(actor.heading), -cos(actor.heading))
		if not mining_only:
			actor.heading = atan2(fwd.x, -fwd.y)
		var did_slash := false
		if actor.sword_tier > 0 or actor.sword > 0.0:
			var s_tier := maxi(1, int(actor.sword_tier))
			var damage := 1 if s_tier <= 1 else (2 if s_tier <= 3 else 3)
			for z in runners:
				if sword_can_hit(actor, z, fwd):
					if mining_only:
						return
					_adventure_strike(actor, z, (z.flat() - actor.flat()).normalized(), damage)
					did_slash = true
		# Check the highlighted resource again at contact. An expired hold
		# cannot turn into a swing at a different block or an auto-attack.
		var target := {} if did_slash else workshop.target(self, fwd, Vector3.ZERO, Vector3.ZERO, harvest_id)
		var target_id: int = target.get("id", -1)
		if mining_only and target_id != harvest_id:
			return
		var smashed := 0
		if actor.pickaxe_tier > 0 or actor.pickaxe > 0.0:
			smashed = _try_smash_blocks(actor, Workshop.pick_reach(actor), fwd, target_id)
		# Combat takes priority. Walking past a tree never spends a swing.
		if not did_slash and smashed == 0:
			if not target.is_empty():
				workshop.strike(self, target)
				return
			if actor.held_kind().is_empty():
				return
		# A cleave can also break nearby blocks. Keep both rewards and the
		# debris, but play one motion and one sound for a single button press.
		if not did_slash and (smashed > 0 or actor.held_kind() == "pickaxe"):
			actor.begin_swing("pickaxe", 0.32, _smash_direction(actor, smashed))
			cue.emit("smash", "", actor)
		else:
			actor.begin_swing("sword", 0.32, fwd)
			cue.emit("slash", "", actor)
		return
	race.attack(self, actor, aim)
	if actor.pickaxe > 0.0 and actor.sword <= 0.0:
		actor.begin_swing("pickaxe", 0.32)
		var checked := {}
		for probe_z in [actor.pos.z, actor.pos.z - 2.6, actor.pos.z - 4.4]:
			for b in track.around(probe_z):
				if not b.has("id"):
					continue
				var bid: int = int(b.id)
				if checked.has(bid) or smashed_blocks.has(bid):
					continue
				checked[bid] = true
				if b.kind not in ["crate", "hedge", "hurdle"] or float(b.h) > 2.2:
					continue
				if absf(actor.pos.x - float(b.x)) < float(b.w) * 0.5 + 1.35 and absf(actor.pos.z - float(b.z)) < float(b.d) * 0.5 + 4.4:
					smashed_blocks[bid] = true
					smashed_count += 1
					coins += 2
					recent_smashes.append(Vector3(float(b.x), float(b.y) + float(b.h) * 0.5, float(b.z)))
		var pursuer := giant_zombie()
		var shoved := pursuer != null and pursuer.flat().distance_to(actor.flat()) <= 5.0
		var hit_z := blast_zombies(actor.pos, 5.0)
		if hit_z > 0:
			coins += hit_z * 2
			tags += hit_z
			if shoved:
				cue.emit("notice", "Knocked %s back!" % giant_name(), pursuer)
		cue.emit("smash", "", actor)

# Automatic pickups may hit several targets on consecutive physics ticks.
# Resolve all hits, but let the current swing play through once.
func _auto_swing(actor: Runner, kind: String, aim: Vector2) -> void:
	if actor.swing <= 0.0:
		actor.begin_swing(kind, 0.30, aim)
		cue.emit("slash" if kind == "sword" else "smash", "", actor)

func _run_tools() -> void:
	if mode == "adventure":
		# Allies attack once via _adventure_bot. Never sweep the entire pack
		# a second time here using the race's instant-launch rules.
		if player.knocked_out or player.away_from_ground > 0.0 or track.is_safe_camp(player.pos.z):
			return
		if player.pickaxe_tier > 0 or player.pickaxe > 0.0:
			var smashed := _try_smash_blocks(player, 1.85)
			if smashed > 0:
				_auto_swing(player, "pickaxe", _smash_direction(player, smashed))
		return
	for i in mini(squad, runners.size()):
		var actor := runners[i]
		if actor.side != 1 or actor.knocked_out or actor.away_from_ground > 0.0:
			continue
		if actor.sword > 0.0:
			for z in runners:
				if not z.zombie or z.flung > 0.0:
					continue
				if absf(actor.pos.y - z.pos.y) > 2.4:
					continue
				var dx := z.pos.x - actor.pos.x
				var dz := z.pos.z - actor.pos.z
				if dx * dx + dz * dz <= 4.8 * 4.8:
					if z.giant:
						if z.stun <= 0.0:
							blast_zombies(actor.pos, 5.5)
							_auto_swing(actor, "sword", Vector2(dx, dz))
							coins += 2
							tags += 1
					else:
						race.fling(self, z, actor)
						_auto_swing(actor, "sword", Vector2(dx, dz))
		if actor.pickaxe > 0.0:
			var checked := {}
			for probe_z in [actor.pos.z, actor.pos.z - 2.5]:
				for b in track.around(probe_z):
					if not b.has("id"):
						continue
					var bid: int = int(b.id)
					if checked.has(bid) or smashed_blocks.has(bid):
						continue
					checked[bid] = true
					if b.kind not in ["crate", "hedge", "hurdle"] or float(b.h) > 2.2:
						continue
					if absf(actor.pos.x - float(b.x)) < float(b.w) * 0.5 + 1.15 and absf(actor.pos.z - float(b.z)) < float(b.d) * 0.5 + 2.4:
						smashed_blocks[bid] = true
						smashed_count += 1
						coins += 2
						_auto_swing(actor, "pickaxe", Vector2(float(b.x), float(b.z)) - actor.flat())
						recent_smashes.append(Vector3(float(b.x), float(b.y) + float(b.h) * 0.5, float(b.z)))
			var hit_z := blast_zombies(actor.pos, 3.5)
			if hit_z > 0:
				_auto_swing(actor, "pickaxe", Vector2.ZERO)
				coins += hit_z * 2
				tags += hit_z

func _move(a: Runner, move: Vector2, jump: bool, dash: bool, pace: float, dt: float) -> void:
	var start := a.flat()
	if a.stun > 0:
		move = Vector2.ZERO
		dash = false
		jump = false
	var direction := move.normalized() if move.length_squared() > 0.001 else Vector2.ZERO
	if a == player and easy and absf(direction.y) > 0.9 and (not (mode in ["run", "adventure"]) or absf(a.pos.x) <= 14.0):
		# Keep a novice aligned at narrow bridge entries. Deliberate strafing
		# overrides this correction. A steady push against a low hurdle helps
		# after the jump prompt has had time to be read.
		var ahead := a.flat() + Vector2(0, signf(direction.y) * 2.0)
		if track.height_at(ahead.x,ahead.y) == Track.VOID:
			var lane := FlagRound.lane_of(a.pos.x) if spec.has_flags else 0.0
			direction = Vector2(signf(lane-a.pos.x),direction.y).normalized()
		if a.stalled > 1.2 and _approaching_hurdle(a,direction,1.0):
			jump = true
	if direction != Vector2.ZERO:
		a.heading = atan2(direction.x,-direction.y)
	if dash and a.cooldown <= 0:
		a.dash = 0.34
		a.cooldown = DASH_COOLDOWN
		if a == player:
			a.slow_timer = 0.0
		if a == player or (not a.zombie and a.pos.distance_squared_to(player.pos) <= 42.0 * 42.0):
			cue.emit("dash","",a)
	if jump:
		a.jump_buffer = 0.14
	if a.jump_buffer > 0 and a.air < 0.1 and a.vy <= 0:
		a.vy = SUPER_SPEED if boosts.jump > 0 and has_boosts(a) else JUMP_SPEED
		a.jump_buffer = 0.0
		a.air = 0.12
		if a == player or (not a.zombie and a.pos.distance_squared_to(player.pos) <= 42.0 * 42.0):
			cue.emit("jumpFX","",a)
	if boosts.speed > 0 and has_boosts(a):
		pace *= 1.55
	if a.rush > 0:
		pace *= 1.58
	if a == player and mode in ["run", "adventure"] and a.armor_tier > 0:
		pace *= float(Kit.ARMOR_TIERS[clampi(a.armor_tier, 0, 4)].pace)
	if a == player and mode == "adventure" and a.oiled > 0.0:
		pace *= 1.12
	if a == player and a.slow_timer > 0.0 and a.oiled <= 0.0:
		pace *= 0.52
	if a == player and mode == "flag" and a.carry:
		pace *= 0.94
	if a.crouch and a.dash <= 0:
		pace *= 0.62
	pace = minf(31.0, pace)
	if a.dash > 0:
		pace = minf(38.0, pace * 2.1)
		direction = Vector2(sin(a.heading),-cos(a.heading))
	var speed_change := 175.0 if a.air == 0 else 112.0
	if a.blast_time > 0.0:
		a.velocity = a.blast_vel * clampf(a.blast_time / 0.42, 0.25, 1.0)
	elif a.dash > 0 or a != player:
		a.velocity = direction * pace
	else:
		a.velocity = a.velocity.move_toward(direction * pace,speed_change * dt)
	# Resolve both axes in one native query. A wall stops only the blocked axis.
	var slide: Vector4 = _spatial.slide(a.pos, a.velocity, dt, _motion(a), player.pos, easy)
	a.pos = Vector3(slide.x, a.pos.y, slide.y)
	a.velocity = Vector2(slide.z, slide.w)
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
		for b in blocks_at(ahead.x, ahead.y):
			if smashed_blocks.has(b.get("id", -1)):
				continue
			if workshop and b.has("resource") and _inside(ahead.x, ahead.y, b):
				hint = "Hold F or left-click to gather " + b.resource
				break
			if _inside(ahead.x,ahead.y,b):
				hint = ("Space to climb!" if b.kind == "mound" else "Space to jump or steer around") if b.h <= 2 or b.kind == "mound" else "Turn or sidestep around the wall"
		cue.emit("notice",hint,a)

func _inside(x: float,z: float,b: Dictionary) -> bool:
	return absf(x - b.x) < b.w*0.5 + BODY_RADIUS and absf(z-b.z) < b.d*0.5 + BODY_RADIUS

func blocks_at(x: float, z: float) -> Array:
	if cover != null and not cover.blocks.is_empty():
		return cover.blocks_at(track, x, z)
	return track.blocks_at(x, z)

## In the flag arena a dropped flag or regrouping runner must land
## on top of both permanent mountain steps and temporary cover.
func _safe_landing(spot: Vector3) -> Vector3:
	if cover != null:
		spot.y = _spatial.support(Vector3(spot.x, INF, spot.z), spot.y)
	return spot

## Wall sliding and crowd separation apply the same movement rules.
func _motion(a: Runner) -> int:
	var bits := SkyboltCrowd.PLAYER if a == player else 0
	if a.giant:
		bits |= SkyboltCrowd.GIANT
	if a.zombie:
		bits |= SkyboltCrowd.ZOMBIE
	if a.away_from_ground > 0.0:
		bits |= SkyboltCrowd.FALLING
	if a.air > 0.0:
		bits |= SkyboltCrowd.AIR
	if a.flung > 0.0 or a.knocked_out:
		bits |= SkyboltCrowd.INACTIVE
	return bits

func _can_enter(a: Runner, x: float, z: float) -> bool:
	return _spatial.can_enter(a.pos.y, x, z, _motion(a), player.pos, easy)

func _land(a: Runner,dt: float) -> void:
	var floor_y := track.height_at(a.pos.x,a.pos.z)
	var top: float = _spatial.support(a.pos, floor_y)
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
		if a.giant and mode in ["run", "adventure"]:
			if giant_era() == 2:
				a.pos.y = maxf(a.pos.y, player.pos.y)
				a.vy = 0.0
				a.away_from_ground = 0.0
				return
			a.away_from_ground += dt
			if a.pos.y < a.last_safe.y - 4.0 or a.away_from_ground > 1.4:
				var rz := minf(9.0, player.pos.z + 16.0)
				if mode == "adventure" and track.is_safe_camp(rz):
					rz = maxf(-track.course_length() + 45.0, _adv_camp_north(rz) - 25.0)
				a.reset_to(_lift_above_blocks(track.ground(clampf(player.pos.x, -10.0, 10.0), rz)))
				a.spawn_fade = 0.4
			return
		a.away_from_ground += dt
		if a.pos.y < a.last_safe.y - 4.5 or a.away_from_ground > 1.9:
			var spot := a.last_safe
			if spec.checkpoint_rescue and not explore:
				spot = track.safe_point(last_adv_checkpoint_z if mode == "adventure" else -checkpoint * track.checkpoint_spacing)
			a.reset_to(_safe_landing(spot)+Vector3.UP*0.3)
			a.safe = 2.0
			if a == player:
				cue.emit("splash","Jetpack rescue! Back to your checkpoint" if spec.checkpoint_rescue and not explore else "Jetpack rescue!",a)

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
			a.rush = maxf(a.rush, 3.0)
		else:
			a.vy = 20.0
			a.air = 0.12
		if a == player:
			cue.emit("pad","Speed strip!" if p.kind == "speed" else "Sky spring!",a)
		return
	a.last_pad = Vector2.INF

func _approaching_hurdle(a: Runner, direction: Vector2, ahead: float) -> bool:
	return _spatial.hurdle(a.pos, direction, ahead)

func _has_los(from: Vector2, to: Vector2, from_y := NAN, to_y := NAN) -> bool:
	return _spatial.visible(from, to, from_y, to_y)

func _can_hit_from(a: Runner, b: Runner) -> bool:
	if mode != "flag":
		return _has_los(a.flat(), b.flat())
	return _has_los(a.flat(), b.flat(), a.pos.y + 1.25, b.pos.y + 1.25)

func _zombie_pace(a: Runner) -> float:
	# Slow shamblers climb gently across districts and never match player boosts.
	var district := track.zone_index(player.pos.z)
	a.mob_tier = zone_tier(player.pos.z)
	var base := (7.4 if easy else 8.8) + float(district) * 0.18
	return base + (a.id - 5.5) * 0.25

func _next_locked_gate_z() -> float:
	var warden_locked: bool = has_bosses() and not defeated_bosses.has("warden")
	var nearest := track.gate_z(track.warden_gate() if warden_locked else track.finish_gate())
	if mode == "run":
		for gate in Track.BARRIER_GATES:
			if not unlocked_gates.has(gate):
				nearest = maxf(nearest, track.gate_z(gate))
	return nearest

func _avoid_obstacles(a: Runner, desired_x: float, ignore_low: bool = false) -> float:
	return _spatial.steer(a.pos, desired_x, ignore_low)

# Hold a chase until a different target is clearly closer. A shield, jail,
# safe village or leaving detection range still ends a pursuit immediately.
func _pursuit_target(a: Runner) -> Runner:
	var target: Runner = null
	var best := INF
	var origin := a.flat()
	for i in mini(squad, runners.size()):
		var candidate := runners[i]
		if candidate.knocked_out or shield(candidate):
			continue
		var distance := origin.distance_to(candidate.flat())
		if mode == "adventure":
			if distance >= (28.0 if a.giant else 24.0) or track.is_safe_camp(candidate.pos.z):
				continue
		elif i != 0 and (candidate.pos.z >= -25.0 or distance > 22.0):
			continue
		var score := distance - (1.25 if candidate.id == a.pursuit_id else 0.0)
		# On the last Rookie heart, let a nearby teammate draw pursuit.
		# This affects target choice only, never reach, damage or speed.
		if easy and candidate == player and player.hp <= 1:
			score += 5.0
		if score < best:
			best = score
			target = candidate
	var picked := target.id if target else -1
	if a.pursuit_id != picked:
		a.pursuit_id = picked
		a.route.clear()
	return target

func _adventure_bot(a: Runner, dt: float) -> void:
	if a.knocked_out:
		return
	if a.zombie:
		AdventureMobs.step(self, a, dt)
		return
	sidekicks[a.id].step(self, a, dt)
	_sidekick_coins(a)

## One call for the whole squad. Preserve roster order for coincident spawns.
func _separate_runners() -> void:
	var count := runners.size()
	if count < 2:
		return
	if _positions.size() != count:
		_positions.resize(count)
		_motions.resize(count)
	for i in count:
		_positions[i] = runners[i].pos
		_motions[i] = _motion(runners[i])
	_positions = _crowd.resolve(_spatial, _positions, _motions, easy)
	for i in count:
		runners[i].pos = _positions[i]

func encounter_correct() -> Dictionary:
	return CourseEvents.correct(self)

func encounter_wrong() -> String:
	return CourseEvents.wrong(self)
