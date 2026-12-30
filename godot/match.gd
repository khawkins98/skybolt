extends RefCounted

## Authoritative game clock. Menus stop calling tick, so boosts, AI and pickups
## all wait for the learner. Input and camera belong to the desktop controller.
signal cue(key: String, msg: String, actor)

const BotRoute = preload("res://bot_route.gd")
const Runner = preload("res://runner.gd")
const Track = preload("res://track.gd")
const Mode = preload("res://mode.gd")
const Kit = preload("res://actors/kit.gd")
const Sidekick = preload("res://sidekick.gd")
const Workshop = preload("res://workshop.gd")
const Race = preload("res://race.gd")
const FieldCover = preload("res://field_cover.gd")
const EPS := 0.00001
const STEP := 1.0 / 60.0
const BODY_RADIUS := 0.41
const FALL_GRAVITY := 29.0
const JUMP_SPEED := 11.6
const SUPER_SPEED := 17.6
const CAPTURE_DISTANCE := 3.2
const DASH_COOLDOWN := 2.4
const BOLT_COOLDOWN := 0.55
const BOLT_SPEED := 68.0
const BOLT_LIFE := 1.45
const BOLT_RADIUS := 1.75
# Protection starts at impact, so allow time to steer or fire after the stun.
const ROOKIE_HIT_RECOVERY := 3.0
const ITEM_RESPAWN := 24.0
const FORGE_COST := 15
## Adventure Mode duels. A zombie rears up before it strikes, so a blow can be
## seen, slashed, dodged or outrun. Teammates swing slowly enough to help
## without finishing every fight for the player.
const WINDUP := 0.5
const WINDUP_BRISK := 0.36
const STRIKE_LUNGE := 1.1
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
const FLAG_SWORD_REACH := 3.8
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
## Zombie Run rules, empty in the other modes.
var race: Race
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
var revives := 0
var boss_rush := false
var checkpoint := 0
var caught := 0
var done := false
var run_gold := 0
var workshop: Workshop
var chests: Array[Dictionary] = []
var found_places: Dictionary = {}
var shots: Array[Dictionary] = []
var active_stall: Dictionary = {}
var scout_riddles_done: Dictionary = {}
var last_adv_checkpoint_z := 0.0
var active_stage := 0
var _stall_cooldown_id := -1
var _hint_wait := 0.0
var _last_giant_era := 0

func _init(course: Track, rookie: bool = true) -> void:
	track = course
	mode = track.mode
	spec = Mode.of(mode)
	easy = rookie
	# Multiple replays may share the same procedural geometry, never pickup state.
	stars = track.pickups.duplicate(true)
	items = track.items.duplicate(true)
	chests = track.chests.duplicate(true)
	var count := 13 if mode in ["run", "adventure"] else 8
	for i in range(count):
		var actor := Runner.new(i)
		match mode:
			"flag":
				_place_flag_runner(actor)
			"run", "adventure":
				_place_racer(actor)
			_:
				push_error("Unknown Skybolt mode: " + mode)
		actor.reset_to(actor.spawn)
		runners.append(actor)
	player = runners[0]
	if mode == "flag":
		cover = FieldCover.new()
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

func _place_flag_runner(a: Runner) -> void:
	var mirror := 1.0 if track.variant % 2 == 0 else -1.0
	var rz: float = track.respawn_z
	var roles := ["player","courier","scout","guard","scout","courier","patrol","guard"]
	var lanes := [0.0,-Track.SIDE_LANE,Track.SIDE_LANE,0.0,0.0,Track.SIDE_LANE,0.0,0.0]
	var respawns := [
		Vector2(0.0, rz), Vector2(-3.5, rz - 1.5), Vector2(3.5, rz - 1.5), Vector2(0.0, rz - 3.5),
		Vector2(0.0, -rz), Vector2(-3.5, -(rz - 1.5)), Vector2(3.5, -(rz - 1.5)), Vector2(0.0, -(rz - 3.5))
	]
	var starts := [
		Vector2(0.0, rz - 2.0), Vector2(-3.5, rz - 3.5), Vector2(3.5, rz - 3.5), Vector2(0.0, rz - 5.5),
		Vector2(0.0, 45.0), Vector2(-3.5, -(rz - 3.5)), Vector2(0.0, -45.0), Vector2(0.0, -(rz - 5.5))
	]
	a.role = roles[a.id]
	a.lane = lanes[a.id] * mirror
	a.respawn = track.ground(respawns[a.id].x * mirror, respawns[a.id].y)
	var start: Vector2 = starts[a.id]
	a.spawn = track.ground(start.x * mirror, start.y)

func _place_racer(a: Runner) -> void:
	if mode == "adventure":
		if a.id == 8:
			a.zombie = true
			a.giant = true
			a.heading = PI
			a.role = "guardian"
			a.flank_side = 0.0
			a.lane = 0.0
			a.spawn = _lift_above_blocks(track.ground(0.0, -310.0))
			return
		if a.id >= 9:
			var idx := a.id - 9
			var wing_side: float = track.adventure_trail_side(1)
			a.zombie = true
			a.creeper = a.id in [10, 12]
			if a.creeper:
				a.name = "Creeper"
			a.heading = PI
			a.role = "zombie"
			a.flank_side = -1.0 if a.id % 2 == 0 else 1.0
			a.lane = [-8.0, 8.0, -4.0, wing_side * 26.0][idx]
			var road_z: float = [-248.0, -272.0, -296.0, -334.0][idx]
			a.spawn = _lift_above_blocks(track.ground(a.lane, road_z))
			return
		if a.id >= 4:
			var idx := a.id - 4
			a.zombie = true
			a.creeper = a.id == 6
			if a.creeper:
				a.name = "Creeper"
			a.heading = PI
			a.role = "zombie"
			a.flank_side = -1.0 if a.id % 2 == 0 else 1.0
			a.lane = [-7.5, 7.5, -13.0, 13.0][idx]
			var start_z: float = [-242.0, -256.0, -278.0, -318.0][idx]
			a.spawn = _lift_above_blocks(track.ground(a.lane, start_z))
			return
		a.zombie = false
		a.heading = 0.0
		a.role = "racer"
		a.flank_side = -1.0 if a.id % 2 == 0 else 1.0
		a.lane = [0.0, -4.0, 4.0, 8.0][a.id]
		a.spawn = _lift_above_blocks(track.ground(a.lane, -30.0))
		return
	if a.id == 8:
		a.zombie = true
		a.giant = true
		a.heading = 0.0
		a.role = "giant"
		a.flank_side = 0.0
		a.lane = 0.0
		a.spawn = _lift_above_blocks(track.ground(0.0, 9.0))
		return
	if a.id >= 9:
		var idx := a.id - 9
		a.zombie = true
		a.creeper = a.id in [10, 12]
		if a.creeper:
			a.name = "Creeper"
		a.heading = 0.0
		a.role = "zombie"
		a.flank_side = -1.0 if a.id % 2 == 0 else 1.0
		a.lane = [-6.5, 6.5, -2.5, 8.5][idx]
		var road_z: float = [-22.0, -34.0, -46.0, -60.0][idx]
		a.spawn = _lift_above_blocks(track.ground(a.lane, road_z))
		return
	a.zombie = a.id >= 4
	a.creeper = a.id == 6
	if a.creeper:
		a.name = "Creeper"
	a.heading = 0.0
	a.role = "zombie" if a.zombie else "racer"
	a.flank_side = -1.0 if a.id % 2 == 0 else 1.0
	a.lane = [0.0, -5.0, 5.0, 9.0, -5.0, 5.0, -12.5, 12.5][a.id]
	if a.zombie:
		var start_z: float = (7.5 if a.id == 4 else 9.0) if a.id < 6 else (-56.0 if a.id == 6 else -74.0)
		a.spawn = _lift_above_blocks(track.ground(a.lane, start_z))
	else:
		a.spawn = track.ground(a.lane, 0.0)

func giant_zombie() -> Runner:
	if runners.size() > 8 and runners[8].giant:
		return runners[8]
	return null

func giant_era(z_pos: float = NAN) -> int:
	var z_val := player.pos.z if is_nan(z_pos) else z_pos
	var d := track.zone_index(z_val)
	if mode == "adventure":
		if d < 3:
			return 0
		if d < 6:
			return 1
		return 2
	if d < 9:
		return 0
	if d < 14:
		return 1
	return 2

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

func _adv_act_exit_z(z: float) -> float:
	return -float(giant_era(z) * 3 + 1) * track.checkpoint_spacing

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
				_bolt_hit(runners[shot.owner], hit, heading, "Arrow hit")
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

func blacksmith_price(kind: String) -> int:
	match kind:
		"armor":
			if player.armor_tier >= 4:
				return 0
			return [15, 25, 40, 60][clampi(player.armor_tier, 0, 3)]
		"sword":
			if player.sword_tier >= 4:
				return 0
			return [20, 35, 55][clampi(maxi(0, player.sword_tier - 1), 0, 2)]
		"pickaxe":
			if player.pickaxe_tier >= 4:
				return 0
			return [15, 30, 50][clampi(maxi(0, player.pickaxe_tier - 1), 0, 2)]
	return 0

func buy_blacksmith(kind: String, free_from_puzzle := false) -> Dictionary:
	if kind not in ["armor", "sword", "pickaxe"]:
		return {"ok": false, "reason": "unknown", "kind": kind, "msg": "Unknown upgrade!"}
	var current_tier := player.armor_tier if kind == "armor" else (player.sword_tier if kind == "sword" else player.pickaxe_tier)
	if current_tier >= 4:
		return {"ok": false, "reason": "maxed", "tier": 4, "kind": kind, "msg": "Already at max tier!"}
	var price := blacksmith_price(kind)
	if not free_from_puzzle and run_gold < price:
		return {"ok": false, "reason": "gold", "price": price, "kind": kind, "msg": "Need %d Run Gold! Or try a Free Forge puzzle." % price}
	if not free_from_puzzle:
		run_gold -= price
	var new_tier := current_tier
	var label := ""
	var msg := ""
	match kind:
		"armor":
			var res := upgrade_runner_armor(player)
			new_tier = player.armor_tier
			label = str(res.name)
			msg = "Forged %s!" % label
		"sword":
			player.sword_tier = mini(4, player.sword_tier + 1)
			new_tier = player.sword_tier
			label = "%s Sword" % str(Kit.ARMOR_TIERS[clampi(new_tier, 0, 4)].short)
			msg = ("Forged %s! Longer reach!" if new_tier == 3 else "Forged %s! Hits harder, reaches further!") % label
		"pickaxe":
			player.pickaxe_tier = mini(4, player.pickaxe_tier + 1)
			new_tier = player.pickaxe_tier
			label = "%s Pickaxe" % str(Kit.ARMOR_TIERS[clampi(new_tier, 0, 4)].short)
			msg = "Forged %s! Smash walls even faster!" % label
	cue.emit("anvil_buy", msg, player)
	return {"ok": true, "tier": new_tier, "kind": kind, "name": label, "msg": msg}

func trader_price(kind: String) -> int:
	match kind:
		"arrows":
			return 12
		"heart":
			return 15
		"shield":
			return 18
	return 0

func buy_trader(kind: String, free_from_puzzle := false) -> Dictionary:
	if kind not in ["arrows", "heart", "shield"]:
		return {"ok": false, "reason": "unknown", "kind": kind, "msg": "Unknown item!"}
	if kind == "arrows" and player.arrows >= QUIVER:
		return {"ok": false, "reason": "full", "msg": "Your quiver is already full!"}
	if kind == "heart" and player.hp >= player.max_hp:
		return {"ok": false, "reason": "full", "msg": "Hearts are already full!"}
	var price := trader_price(kind)
	if not free_from_puzzle and run_gold < price:
		return {"ok": false, "reason": "gold", "price": price, "kind": kind, "msg": "Need %d Run Gold!" % price}
	if not free_from_puzzle:
		run_gold -= price
	var label := ""
	var msg := ""
	match kind:
		"arrows":
			player.arrows = mini(QUIVER, player.arrows + 10)
			label = "Arrows (+10)"
			msg = "Got 10 arrows! (%d/%d)" % [player.arrows, QUIVER]
		"heart":
			player.hp = player.max_hp
			label = "Full Hearts"
			msg = "Hearts restored to %d/%d!" % [player.hp, player.max_hp]
		"shield":
			boosts.shield = maxf(boosts.shield, 35.0)
			label = "Shield Bubble (35s)"
			msg = "Shield Bubble ready for 35s!"
	cue.emit("anvil_buy", msg, player)
	return {"ok": true, "kind": kind, "name": label, "msg": msg}

func complete_scout_riddle(camp: int) -> int:
	if scout_riddles_done.has(camp):
		return 0
	scout_riddles_done[camp] = true
	run_gold += 25
	cue.emit("villager", "Scout riddle solved! +25 Run Gold!", player)
	return 25

func _update_safe_camp() -> void:
	if mode != "adventure":
		return
	if not track.is_safe_camp(player.pos.z):
		_stall_cooldown_id = -1
		return
	player.hp = player.max_hp
	player.slow_timer = 0.0
	player.arrows = maxi(player.arrows, FULL_START)
	_revive_all_mates()
	for i in range(1, mini(squad, runners.size())):
		runners[i].hp = runners[i].max_hp
	if _stall_cooldown_id != -1 and active_stall.is_empty():
		var found := false
		var search_list: Array = track.npcs if not track.npcs.is_empty() else track.npcs_near(player.pos.z)
		for npc in search_list:
			if int(npc.get("id", -1)) == _stall_cooldown_id:
				var npos: Vector3 = npc.get("pos", Vector3.ZERO)
				if player.flat().distance_to(Vector2(npos.x, npos.z)) > 4.5:
					_stall_cooldown_id = -1
				found = true
				break
		if not found:
			_stall_cooldown_id = -1
	if not explore and active_stall.is_empty() and active_encounter.is_empty() and not player.knocked_out:
		for npc in track.npcs_near(player.pos.z):
			var nid := int(npc.get("id", -1))
			if nid == _stall_cooldown_id:
				continue
			var npos: Vector3 = npc.get("pos", Vector3.ZERO)
			if player.flat().distance_squared_to(Vector2(npos.x, npos.z)) <= 3.2 * 3.2:
				active_stall = npc.duplicate(true)
				_stall_cooldown_id = nid
				cue.emit("stall_open", "", player)
				break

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
	if flags.has(-side):
		var owner: Runner = flags[-side].owner
		if owner != null and owner.side == side:
			return owner
	for a in runners:
		if a.side == side and a.carry and (a.held_flag == 0 or a.held_flag == -side):
			return a
	return null

func _sync_flag_compat() -> void:
	for a in runners:
		if a.held_flag != 0 and not a.carry:
			_return_flag_home(a.held_flag)
		elif a.carry and a.held_flag == 0:
			var fside := -a.side
			if flags.has(fside) and flags[fside].owner == null:
				_give_flag(fside, a)

func _give_flag(flag_side: int, a: Runner) -> void:
	if not flags.has(flag_side):
		return
	var f: Dictionary = flags[flag_side]
	var prev: Runner = f.owner
	if prev != null and prev != a:
		prev.held_flag = 0
		prev.carry = false
	f.state = "carried"
	f.owner = a
	f.pos = a.pos
	f.drop_timer = 0.0
	f.lock_id = -1
	f.lock_timer = 0.0
	a.held_flag = flag_side
	a.carry = true

func _drop_flag(a: Runner, transfer_to: Runner = null) -> int:
	var fside := a.held_flag if a.held_flag != 0 else (-a.side if a.carry else 0)
	if fside == 0 or not flags.has(fside):
		return 0
	a.held_flag = 0
	a.carry = false
	if transfer_to != null and transfer_to.held_flag == 0 and not transfer_to.carry and transfer_to.stun <= 0.0 and transfer_to.away_from_ground <= 0.0:
		_give_flag(fside, transfer_to)
		return fside
	var f: Dictionary = flags[fside]
	f.state = "dropped"
	f.owner = null
	f.pos = _safe_landing(track.ground(a.pos.x, a.pos.z))
	f.drop_timer = 22.0
	f.lock_id = a.id
	f.lock_timer = 1.25
	return fside

func _return_flag_home(flag_side: int) -> void:
	if not flags.has(flag_side):
		return
	var f: Dictionary = flags[flag_side]
	var prev: Runner = f.owner
	if prev != null:
		prev.held_flag = 0
		prev.carry = false
	f.state = "home"
	f.owner = null
	f.pos = Vector3(0.0, 0.0, float(flag_side) * track.flag_z)
	f.drop_timer = 0.0
	f.lock_id = -1
	f.lock_timer = 0.0

func shield(a: Runner) -> bool:
	return a.safe > 0.0 or a.dash > 0.0 or a.guard > 0.0 or (boosts.shield > 0.0 and has_boosts(a))

## Classroom powers help the whole team. Zombie Run is a race, so there they
## belong to the player alone.
func has_boosts(a: Runner) -> bool:
	return a == player if mode == "run" else a.side == 1

func shield_bubble(a: Runner) -> bool:
	return a.side == 1 and boosts.shield > 0.0

# The player's lives only come back with food, or all three at once at home
# after the last one goes.
func _ctf_heal_tick() -> void:
	for a in runners:
		if a != player and a.hp < a.max_hp:
			if a.pos.z * float(a.side) >= track.flag_z + 10.0:
				a.hp = a.max_hp
				a.regen_wait = 0.0
			elif a.regen_wait <= 0.0:
				a.hp = mini(a.max_hp, a.hp + 1)
				a.regen_wait = 5.0

func _ctf_respawn_ko(victim: Runner, attacker: Runner, transfer_flag: bool) -> void:
	var snatched := _drop_flag(victim, attacker if transfer_flag else null)
	if snatched != 0 and attacker != null and attacker.held_flag == snatched:
		attacker.safe = maxf(attacker.safe, 0.8)
	victim.reset_to(victim.respawn)
	victim.hp = victim.max_hp
	victim.regen_wait = 0.0
	victim.stun = 0.0
	victim.zapped = 0.0
	victim.safe = 2.5
	victim.heading = 0.0 if victim.side == 1 else PI
	var att_name := attacker.name if attacker != null else "a rival"
	if victim == player:
		victim.sword_tier = 0
		victim.arrows = 0
		victim.archer = false
		victim.guard = 0.0
		cue.emit("ko_player", "Out of lives! Start again with 3 new ones!", victim)
	elif attacker == player:
		tags += 1
		coins += 4
		cue.emit("ko_rival", "Knocked %s back to Red base! +4 coins!" % victim.name, victim)
	else:
		cue.emit("notice", "%s sent %s back to base!" % [att_name, victim.name], victim)

func _damage_ctf(victim: Runner, amount: int, attacker: Runner, transfer_flag: bool) -> bool:
	if mode != "flag":
		return false
	victim.hp = maxi(0, victim.hp - amount)
	victim.regen_wait = 9.0
	if victim.hp <= 0:
		_ctf_respawn_ko(victim, attacker, transfer_flag)
		return true
	return false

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
		_hint_wait = maxf(0.0, _hint_wait - step)
		for key in BUFF_KEYS:
			boosts[key] = maxf(0.0, boosts[key] - step)
		if mode == "flag":
			if not cover.blocks.is_empty():
				cover.advance(track, step)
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
			if not _flag_slash(fire_dir):
				_fire_bolt(player, fire_dir)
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
		_collect(step)
		_collect_items()
		if mode == "adventure":
			_collect_chests()
			_update_oil(step)
			_update_shots(step)
			_update_safe_camp()
		if mode == "flag":
			_update_stealth()
			_update_bolts(step)
			_update_shots(step)
		elif mode in ["run", "adventure"]:
			_run_tools()
		if not explore:
			if race != null:
				race.update(self, step)
			for i in range(1,runners.size()):
				var a := runners[i]
				a.advance_timers(step)
				match mode:
					"flag":
						_flag_bot(a,step)
					"run":
						race.step(self, a, step)
					"adventure":
						_adventure_bot(a,step)
					_:
						push_error("Unknown Skybolt mode: " + mode)
			match mode:
				"flag":
					_flags(step)
					_separate_runners()
					_ctf_heal_tick()
				"run", "adventure":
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
	if mode == "adventure":
		if d < 3:
			return 0
		if d < 6:
			return 2
		return 3
	if d < 4:
		return 0
	if d < 9:
		return 1
	if d < 14:
		return 2
	return 3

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
			revives += 1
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
			revives += 1
			woken += 1
	return woken

func _lift_above_blocks(pos: Vector3) -> Vector3:
	for b in track.blocks_at(pos.x, pos.z):
		if not smashed_blocks.has(b.id) and _inside(pos.x, pos.z, b):
			pos.y = maxf(pos.y, b.y + b.h)
	return pos

func _near_encounter_gate(z: float) -> bool:
	if mode == "adventure":
		return absf(z - (-1600.0)) < 22.0 or absf(z - (-1800.0)) < 22.0
	for gate in Track.BARRIER_GATES:
		if absf(z - (-float(gate) * track.checkpoint_spacing)) < 22.0:
			return true
	for gate in Track.BOSS_GATES:
		if absf(z - (-float(gate) * track.checkpoint_spacing)) < 22.0:
			return true
	return false

func _spawn_flank_zombie(a: Runner) -> void:
	_place_flank_zombie(a)
	if race != null:
		race.dress(self, a)

func _place_flank_zombie(a: Runner) -> void:
	var course_len := track.course_length()
	if mode == "adventure" and track.is_safe_camp(player.pos.z):
		var camp_north := _adv_camp_north(player.pos.z)
		var out_z := maxf(-course_len + 45.0, camp_north - 28.0 - float(a.id % 5) * 10.0)
		a.reset_to(_lift_above_blocks(track.ground(a.flank_side * 10.5, out_z)))
		a.spawn_fade = 0.75
		a.heading = 0.0
		return
	if a.id >= 9:
		var idx := a.id - 9
		var ahead_z: float = maxf(-course_len + 45.0, player.pos.z - 26.0 - float(idx) * 14.0)
		if _near_encounter_gate(ahead_z):
			ahead_z = maxf(-course_len + 45.0, ahead_z - 26.0)
		if mode == "adventure" and track.is_safe_camp(ahead_z):
			ahead_z = maxf(-course_len + 45.0, _adv_camp_north(ahead_z) - 28.0 - float(idx) * 10.0)
		var lane_x: float = [-7.5, 7.5, -3.5, 4.0][idx]
		a.reset_to(_lift_above_blocks(track.ground(lane_x, ahead_z)))
		a.spawn_fade = 0.75
		a.heading = 0.0
		return
	var z: float = minf(8.0, player.pos.z + 26.0 + float(a.id - 4) * 8.0)
	if a.id >= 6:
		var ahead_z: float = maxf(-course_len + 45.0, player.pos.z - 68.0 - float(a.id - 6) * 16.0)
		if not _near_encounter_gate(ahead_z):
			z = ahead_z
	if mode == "adventure" and track.is_safe_camp(z):
		z = maxf(-course_len + 45.0, _adv_camp_north(z) - 28.0 - float(a.id % 5) * 10.0)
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

func _push_zombies_back(distance: float) -> void:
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
		run_gold += gold
		var loot := str(chest.get("loot", "gold"))
		var extra := ""
		match loot:
			"arrows":
				if player.arrows < QUIVER:
					player.arrows = mini(QUIVER, player.arrows + 6)
					extra = " + 6 Arrows!"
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
				var bumped := _shockwave(actor.pos, 9.0, actor.side, actor)
				cue.emit("pad", ("Turbo Cell! Speed burst" + (" + bumped %d!" % bumped if bumped > 0 else "!")) if is_p else ("%s grabbed Turbo Cell!" % actor.name), actor)
			else:
				var blasted := blast_zombies(actor.pos, 14.0)
				cue.emit("pad", ("Turbo Cell! Speed burst" + (" + blasted %d!" % blasted if blasted > 0 else "!")) if is_p else ("%s grabbed Turbo Cell!" % actor.name), actor)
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
			var hit := _shockwave(actor.pos, 18.0, actor.side, actor)
			cue.emit("shock", ("BLAST WAVE! Blasted %d rivals away!" % hit if hit > 0 else "BLAST WAVE! Pushes rivals back 18 m!") if is_p else ("%s triggered Blast Wave!" % actor.name), actor)
		"aegis":
			actor.safe = maxf(actor.safe, 6.0)
			var blasted := blast_zombies(actor.pos, 22.0)
			cue.emit("pad", ("Blast Shield! Blasted %d zombies!" % blasted if blasted > 0 else "Blast Shield! Protected!") if is_p else ("%s grabbed Blast Shield!" % actor.name), actor)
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
		"bow":
			actor.arrows = mini(QUIVER, actor.arrows + FLAG_ARROWS)
			cue.emit("quiver", "Bow and %d arrows! Press R to shoot!" % FLAG_ARROWS, actor)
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
		"quiver":
			actor.arrows = mini(QUIVER, actor.arrows + 8)
			cue.emit("quiver", "Quiver! +8 arrows. Press R to shoot!", actor)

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
			if not b.has("id"):
				continue
			var bid := int(b.id)
			if (target_id >= 0 and bid != target_id) or checked.has(bid) or smashed_blocks.has(bid):
				continue
			checked[bid] = true
			var bkind := str(b.get("kind", ""))
			var bh := float(b.get("h", 0.0))
			var is_cracked := mode == "adventure" and bkind == "cracked_wall" and bh <= 4.5
			var is_small := bkind in ["crate", "hedge", "hurdle"] and bh <= 2.2
			if not (is_cracked or is_small):
				continue
			var bx := float(b.get("x", 0.0))
			var by := float(b.get("y", 0.0))
			var bz := float(b.get("z", 0.0))
			var hw := float(b.get("w", 0.0)) * 0.5
			var hd := float(b.get("d", 0.0)) * 0.5
			# The pick and debris land on the near face of a wide wall.
			var dx := clampf(px, bx - hw, bx + hw) - px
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
				run_gold += 6 if is_cracked else 2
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
			var p_reach := 4.8 + 0.4 * float(maxi(0, maxi(1, actor.pickaxe_tier) - 1))
			smashed = _try_smash_blocks(actor, p_reach, fwd, target_id)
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

## A runner can build on a former rescue or regroup spot.
func _safe_landing(spot: Vector3) -> Vector3:
	if cover != null:
		for b in cover.blocks:
			if _inside(spot.x, spot.z, b):
				spot.y = maxf(spot.y, b.y + b.h)
	return spot

func _can_enter(a: Runner,x: float,z: float) -> bool:
	if mode == "adventure" and a.zombie and track.is_safe_camp(z):
		return false
	var floor_y := track.height_at(x,z)
	if floor_y == Track.VOID:
		if a == player:
			return not easy or (mode in ["run", "adventure"] and a.air > 0.0)
		if a.giant and mode in ["run", "adventure"]:
			return absf(player.pos.x) > 13.5 and absf(x) <= 28.0 and (giant_era() == 2 or a.air > 0.0)
		return false
	if a.away_from_ground > 0 and a.pos.y < floor_y - 0.2:
		return false
	for b in blocks_at(x, z):
		if b.has("id") and smashed_blocks.has(int(b.id)):
			continue
		if a.pos.y < b.y + b.h - 0.02 and _inside(x,z,b):
			return false
	return true

func _land(a: Runner,dt: float) -> void:
	var floor_y := track.height_at(a.pos.x,a.pos.z)
	var top := floor_y
	for b in blocks_at(a.pos.x, a.pos.z):
		if b.has("id") and smashed_blocks.has(int(b.id)):
			continue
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
	for distance in [ahead, maxf(0.7, ahead-2.0), 0.7]:
		var point: Vector2 = a.flat()+direction*distance
		for b in blocks_at(point.x, point.y):
			if b.has("id") and smashed_blocks.has(int(b.id)):
				continue
			# Each step of a mountain is a hurdle for whoever stands on the last.
			var climb: float = b.y + b.h - a.pos.y if b.kind == "mound" else b.h
			if climb <= 2 and a.pos.y < b.y + b.h and _inside(point.x,point.y,b):
				return true
	return false

func _in_bush(a: Runner) -> bool:
	if a.air > 0.12:
		return false
	for bush in track.bushes_near(a.pos.z):
		# A runner on top of a block is above the foliage.
		if a.pos.y > float(bush.y) + 1.2:
			continue
		var br: float = float(bush.r) + 0.35
		if a.flat().distance_squared_to(Vector2(float(bush.x), float(bush.z))) <= br * br:
			return true
	return false

# The part of a sight line that crosses a box, as fractions of its length. The
# first value is larger than the second when they never meet.
func _segment_span(p0: Vector2, p1: Vector2, low: Vector2, high: Vector2) -> Vector2:
	var span := Vector2(0.02, 0.98)
	var delta := p1 - p0
	for axis in 2:
		if absf(delta[axis]) < EPS:
			if p0[axis] < low[axis] or p0[axis] > high[axis]:
				return Vector2(1.0, 0.0)
			continue
		var enter := (low[axis] - p0[axis]) / delta[axis]
		var leave := (high[axis] - p0[axis]) / delta[axis]
		span.x = maxf(span.x, minf(enter, leave))
		span.y = minf(span.y, maxf(enter, leave))
	return span

func _has_los(from: Vector2, to: Vector2, from_y := NAN, to_y := NAN) -> bool:
	var start_bin := floori(minf(from.y, to.y) / Track.BIN_SIZE)
	var end_bin := floori(maxf(from.y, to.y) / Track.BIN_SIZE)
	for bin in range(start_bin, end_bin + 1):
		var z := float(bin) * Track.BIN_SIZE
		var row := cover.around(track, z) if cover != null and not cover.blocks.is_empty() else track.around(z)
		for b in row:
			if (float(b.h) < 2.2 and b.kind != "cover") or smashed_blocks.has(b.id):
				continue
			var half := Vector2(b.w, b.d) * 0.5
			var centre := Vector2(b.x, b.z)
			var span := _segment_span(from, to, centre - half, centre + half)
			if span.x > span.y:
				continue
			# From the top of a mountain the line can pass over its lower steps.
			if not is_nan(from_y) and minf(lerpf(from_y, to_y, span.x), lerpf(from_y, to_y, span.y)) >= b.y + b.h:
				continue
			return false
	return true

func _can_hit_from(a: Runner, b: Runner) -> bool:
	if mode != "flag":
		return _has_los(a.flat(), b.flat())
	return _has_los(a.flat(), b.flat(), a.pos.y + 1.25, b.pos.y + 1.25)

func _can_see(observer: Runner, target: Runner) -> bool:
	if target.cloak > 0.0:
		return false
	var d := observer.flat().distance_to(target.flat())
	if target.hidden:
		if target.carry:
			return d <= 14.0 and _can_hit_from(observer, target)
		return d <= 4.5 and _can_hit_from(observer, target)
	var max_range := 28.0 if target.crouch else (84.0 if target.carry else 64.0)
	if d > max_range:
		return false
	return _can_hit_from(observer, target)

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
	a.fire_cd = BOLT_COOLDOWN if a == player else (2.2 if (easy and a.side < 0) else 1.9)
	a.reveal_timer = 0.85
	if a == player:
		var best_dot := 0.94
		var assisted := aim_dir
		for rival in runners:
			if rival.side == a.side or rival.cloak > 0.0 or rival.knocked_out or rival.away_from_ground > 0.0:
				continue
			var delta := rival.flat() - a.flat()
			var dist := delta.length()
			if dist < 0.5 or dist > 78.0:
				continue
			var to_rival := delta / dist
			var dot := aim_dir.dot(to_rival)
			if dot >= best_dot and _can_hit_from(a, rival):
				best_dot = dot
				assisted = to_rival
		aim_dir = assisted
	var muzzle := a.pos + Vector3(aim_dir.x * 0.9, 1.15, aim_dir.y * 0.9)
	if cover.blocks.is_empty() or cover.intercept(a.pos + Vector3.UP * 1.15, muzzle, 0.15).is_empty():
		bolts.append({
			"pos": muzzle,
			"vel": aim_dir * BOLT_SPEED,
			"rise": _bolt_rise(a, aim_dir),
			"side": a.side,
			"owner_id": a.id,
			"life": BOLT_LIFE,
		})
	cue.emit("bolt", "", a)
	return true

func _on_mountain(a: Runner) -> bool:
	for b in track.blocks_at(a.pos.x, a.pos.z):
		if b.kind == "mound" and _inside(a.pos.x, a.pos.z, b):
			return true
	return false

# Tilt a bolt so a mountain top can be shot at and shot from. Elsewhere bolts
# fly level, so a jump still clears them.
func _bolt_rise(a: Runner, aim_dir: Vector2) -> float:
	var best := 0.95
	var rise := 0.0
	var high := _on_mountain(a)
	for rival in runners:
		if rival.side == a.side or rival.away_from_ground > 0.0 or absf(rival.pos.y - a.pos.y) < 1.0 or not (high or _on_mountain(rival)):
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
func _flag_slash(aim: Vector2) -> bool:
	if player.sword_tier <= 0 or player.swing > 0.0:
		return false
	var hit := false
	for rival in runners:
		if rival.side == player.side or rival.knocked_out or rival.away_from_ground > 0.0 or absf(rival.pos.y - player.pos.y) > 2.4:
			continue
		var offset := rival.flat() - player.flat()
		if offset.length() > FLAG_SWORD_REACH or (offset.length() > 1.8 and aim.dot(offset.normalized()) < 0.2):
			continue
		if not _can_hit_from(player, rival):
			continue
		hit = true
		if rival.stun <= 0.0 and not shield(rival):
			_sword_hit(rival, offset.normalized() if offset.length_squared() > 0.001 else aim)
	if hit:
		player.begin_swing("sword", 0.32, aim)
		cue.emit("slash", "", player)
	return hit

func _sword_hit(rival: Runner, dir: Vector2) -> void:
	if _damage_ctf(rival, 2, player, true):
		return
	var snatched := _drop_flag(rival, player)
	if snatched != 0:
		rival.resets += 1
		if player.held_flag == snatched:
			player.safe = maxf(player.safe, 0.8)
	rival.cloak = 0.0
	rival.hidden = false
	rival.stun = 1.5
	rival.safe = maxf(rival.safe, 2.5)
	rival.blast_vel = dir * 30.0
	rival.blast_time = 0.42
	rival.vy = 10.0
	rival.air = 0.14
	tags += 1
	coins += 2
	cue.emit("tag", "Flag snatched! Run it home! +2 coins!" if player.held_flag != 0 and snatched != 0 else "Knocked %s flying! +2 coins!" % rival.name, rival)

func _update_bolts(dt: float) -> void:
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		var life := float(b.life) - dt
		if life <= 0.0:
			bolts.remove_at(i)
			continue
		var vel: Vector2 = b.vel
		var pos: Vector3 = b.pos
		var next_pos := pos + Vector3(vel.x * dt, float(b.get("rise", 0.0)) * dt, vel.y * dt)
		if not cover.blocks.is_empty() and not cover.intercept(pos, next_pos, 0.15).is_empty():
			bolts.remove_at(i)
			continue
		var blocked := false
		for blk in track.blocks_at(next_pos.x, next_pos.z):
			if float(blk.h) < 1.5 or next_pos.y > float(blk.y) + float(blk.h):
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
			if b_flat.distance_to(rival.flat()) <= BOLT_RADIUS and not cover.protects(rival, next_pos):
				hit_rival = rival
				break
		if hit_rival != null:
			var shooter := runners[int(b.owner_id)]
			bolts.remove_at(i)
			_bolt_hit(shooter, hit_rival, vel.normalized())
			continue
		b.pos = next_pos
		b.life = life

func _bolt_hit(shooter: Runner, victim: Runner, dir: Vector2, verb := "Zapped") -> void:
	if _damage_ctf(victim, 1, shooter, false):
		return
	var dropped_side := _drop_flag(victim, null)
	var dropped := dropped_side != 0
	victim.cloak = 0.0
	victim.hidden = false
	victim.stun = (1.05 if easy else 1.25) if victim == player else 1.8
	victim.zapped = victim.stun
	victim.safe = maxf(victim.safe, ROOKIE_HIT_RECOVERY if (easy and victim == player) else 2.0)
	victim.vy = 6.2
	victim.air = 0.10
	_push_away(victim, dir, 3.8)
	if dropped:
		victim.resets += 1
		if victim != player:
			if victim.role == "courier" or victim.role == "scout":
				victim.lane = [0.0, -Track.SIDE_LANE, Track.SIDE_LANE][(victim.resets + victim.id) % 3]
			if victim.resets >= 3:
				victim.safe = maxf(victim.safe, 6.0)
				victim.rush = maxf(victim.rush, 4.5)
	if shooter == player:
		tags += 1
		coins += 2
		cue.emit("tag", "%s! Flag dropped on the field! +2 coins!" % verb if dropped else "%s %s! +2 coins!" % [verb, victim.name], victim)
	elif victim == player:
		cue.emit("hit_player", "Zapped by %s! Flag dropped!" % shooter.name if dropped else "Zapped by %s! Hide or blast back!" % shooter.name, victim)
	elif dropped:
		cue.emit("notice", "%s blasted the flag free!" % shooter.name, victim)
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
		if _damage_ctf(a, 1, caster, false):
			hit += 1
			continue
		if _drop_flag(a, null) != 0:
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
		if caster == player:
			tags += 1
			coins += 2
		cue.emit("blast", "", a)
		hit += 1
	return hit

func _tackle(attacker: Runner, victim: Runner) -> void:
	if _damage_ctf(victim, 1, attacker, true):
		return
	var snatched := _drop_flag(victim, attacker)
	var dropped := snatched != 0
	var gave_to_attacker := dropped and attacker.held_flag == snatched
	if gave_to_attacker:
		attacker.safe = maxf(attacker.safe, 0.8)
	var dir := victim.flat() - attacker.flat()
	var push_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2(sin(attacker.heading), -cos(attacker.heading))
	victim.cloak = 0.0
	victim.hidden = false
	victim.stun = (0.60 if easy else 0.80) if victim == player else 1.6
	victim.safe = maxf(victim.safe, ROOKIE_HIT_RECOVERY if (easy and victim == player) else 2.5)
	victim.vy = 8.5
	victim.air = 0.14
	_push_away(victim, push_dir, 6.0)
	if dropped:
		victim.resets += 1
		if victim != player:
			if victim.role == "courier" or victim.role == "scout":
				victim.lane = [0.0, -Track.SIDE_LANE, Track.SIDE_LANE][(victim.resets + victim.id) % 3]
			if victim.resets >= 3:
				victim.safe = maxf(victim.safe, 6.0)
				victim.rush = maxf(victim.rush, 4.5)
	if attacker == player:
		tags += 1
		coins += 2
		cue.emit("tag", ("Flag snatched! Run it home! +2 coins!" if gave_to_attacker else "Flag knocked loose! +2 coins!") if dropped else "Dash-tackled %s! +2 coins!" % victim.name, victim)
	elif victim == player:
		cue.emit("hit_player", "%s took the flag! Chase them down!" % attacker.name if gave_to_attacker else ("Flag knocked loose by %s!" % attacker.name if dropped else "Tackled by %s! Dash or blast back!" % attacker.name), victim)
	elif dropped:
		cue.emit("notice", "%s snatched the flag!" % attacker.name if gave_to_attacker else "%s knocked the flag loose!" % attacker.name, victim)
	else:
		cue.emit("blast", "", victim)

# Send one runner after a loose flag. Defenders keep their posts on an
# attack. The home guard leaves distant recoveries to teammates upfield.
func _flag_responder(side: int, drop: Dictionary, own: bool, busy: Runner = null) -> Runner:
	var goal := Vector2(drop.pos.x, drop.pos.z)
	var nearest: Runner = null
	var best := INF
	for bot in runners:
		if bot.side != side or bot == player or bot == busy or bot.carry:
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

func _flag_bot(a: Runner, dt: float) -> void:
	var defending := a.role == "guard" or a.role == "patrol"
	var fz: float = track.flag_z
	var target := Vector2(0, -a.side * fz)
	var danger := false
	var thief: Runner = null
	var thief_dist := INF
	var best := INF
	var wing := -1.0 if a.id % 2 == 0 else 1.0
	var opp_target: Runner = null
	var opp_dist := INF
	var here := a.flat()
	for rival in runners:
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
		if not _can_see(a, rival):
			continue
		if a.pos.z * a.side < 0 and distance < 5.2:
			danger = true
		if a.fire_cd <= 0.0 and distance >= 3.0 and distance <= 34.0 and distance < opp_dist and not shield(rival):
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
	var own_flag: Dictionary = flags[a.side]
	var opp_flag: Dictionary = flags[-a.side]
	var recover := _flag_responder(a.side, own_flag, true) if own_flag.state == "dropped" else null
	if a.held_flag != 0:
		target = Vector2(0, a.side * fz)
		lane = 0.0
	elif recover == a:
		target = Vector2(own_flag.pos.x, own_flag.pos.z)
		lane = _lane_of(target.x)
	elif not defending and opp_flag.state == "dropped" and _flag_responder(a.side, opp_flag, false, recover) == a:
		target = Vector2(opp_flag.pos.x, opp_flag.pos.z)
		lane = _lane_of(target.x)
	elif thief != null:
		a.alert = 1.0
		a.last_seen = thief.flat()
		a.search_timer = 3.5
		if thief == player:
			player.spotted = maxf(player.spotted, 0.35)
		target = thief.flat() + thief.velocity.limit_length(22.0) * 0.17
		lane = _lane_of(target.x)
		if thief_dist >= 3.0 and thief_dist <= 44.0 and a.fire_cd <= 0.0 and not shield(thief):
			var lead_t := clampf(thief_dist / BOLT_SPEED, 0.0, 0.35)
			var aim_pt := thief.flat() + thief.velocity * (lead_t * (0.55 if (easy and a.side < 0) else 0.75))
			var to_thief := (aim_pt - a.flat()).normalized()
			var spread := sin(elapsed * 7.3 + float(a.id) * 2.1) * (0.06 if (easy and a.side < 0) else 0.04)
			_fire_bolt(a, to_thief.rotated(spread))
		if thief_dist < 9.0 and a.cooldown <= 0.0 and not shield(thief):
			sprint = true
	elif defending and a.search_timer > 0.0:
		a.alert = 0.5
		target = a.last_seen
		lane = _lane_of(target.x)
		if a.flat().distance_to(a.last_seen) < 3.0:
			a.search_timer = maxf(0.0, a.search_timer - dt * 2.5)
	elif defending:
		a.alert = 0.0
		var post := 42.0 if a.role == "patrol" else (fz - 22.0)
		# Stay inside the central bridge and castle lanes while patrolling.
		var sweep_x := 5.0 * sin(elapsed * 0.42 + float(a.id)) if a.role == "patrol" else 4.0 * sin(elapsed * 0.52)
		target = Vector2(sweep_x, a.side * (post + 18.0 * sin(elapsed * 0.18)))
		lane = 0.0
	else:
		a.alert = 0.0
		if opp_target != null:
			var opp_lead_t := clampf(opp_dist / BOLT_SPEED, 0.0, 0.35)
			var opp_aim := opp_target.flat() + opp_target.velocity * (opp_lead_t * (0.55 if (easy and a.side < 0) else 0.75))
			var to_opp := (opp_aim - a.flat()).normalized()
			var spread := sin(elapsed * 7.3 + float(a.id) * 2.1) * (0.06 if (easy and a.side < 0) else 0.04)
			_fire_bolt(a, to_opp.rotated(spread))
		var mate: Runner = opp_flag.owner
		if mate and mate.side == a.side:
			# Screen the route home. A courier near the carrier peels off to escort.
			target = Vector2(mate.pos.x + 2.5 * wing, mate.pos.z + 11.0 * a.side)
			target.y = clampf(target.y, -(fz - 10.0), fz - 10.0)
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
	var pace := 11.4 if defending else 13.8
	if thief != null and thief == player:
		pace = 15.2 if thief.carry else 14.2
	if easy and a.side < 0:
		pace *= 0.92
	if a.carry:
		pace *= 1.12
	var hurdle := a.air == 0 and _approaching_hurdle(a,direction,4.0)
	var evasive := danger and not shield(a) and not defending
	var leap: bool = hurdle or (evasive and ((a.side == 1 and boosts.jump > 0) or a.resets >= 2))
	# Evenly matched defenders can be beaten with a dash on a return run.
	sprint = sprint or (evasive and (a.carry or a.resets > 0 or not easy))
	_move(a,direction,leap,sprint,pace,dt)
	if a.stalled > 1.5:
		# If a guard chased someone into a side room, regroup at the street.
		var point := track.ground(_lane_of(a.pos.x),a.pos.z)
		a.reset_to(_safe_landing(point))
		a.safe = 0.5

func _lane_of(x: float) -> float:
	return clampf(roundf(x/Track.SIDE_LANE),-1.0,1.0)*Track.SIDE_LANE

func _waypoint(a: Runner, goal: Vector2, preferred: float) -> Vector2:
	# All three open lanes meet at each island's transverse street. Keep AI
	# off the cliff edges and choose a crossing before turning towards a rival.
	var bz: float = track.base_z
	var fz: float = track.flag_z
	var here := a.flat()
	var lane := _lane_of(here.x)
	var direction := signf(goal.y - here.y)
	var street := float(track.zones[track.zone_index(here.y)].z)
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
		return Vector2(preferred,street)
	# A target on a parallel bridge can be level with us before we reach
	# a junction. Finish the turn via the cross street instead of oscillating.
	if lane != preferred and preferred == _lane_of(goal.x) and track.zone_index(goal.y) == track.zone_index(here.y):
		return Vector2(lane,street)
	if absf(goal.y-here.y)<4.0 and absf(goal.x-here.x)>10.0:
		return Vector2(lane,street)
	return Vector2(lane,here.y + direction*12.0)

func _flags(step: float) -> void:
	_sync_flag_compat()
	for fside in [1, -1]:
		var f: Dictionary = flags[fside]
		if float(f.lock_timer) > 0.0:
			f.lock_timer = maxf(0.0, float(f.lock_timer) - step)
			if float(f.lock_timer) <= 0.0:
				f.lock_id = -1
		if f.state == "dropped":
			# A flag knocked loose on a block descends when the block expires.
			f.pos = _safe_landing(track.ground(f.pos.x, f.pos.z))
			f.drop_timer = maxf(0.0, float(f.drop_timer) - step)
			if float(f.drop_timer) <= 0.0:
				_return_flag_home(fside)
			else:
				var fpos2 := Vector2(f.pos.x, f.pos.z)
				for a in runners:
					if a.held_flag != 0 or a.away_from_ground > 0.0 or a.stun > 0.0:
						continue
					if a.id == int(f.lock_id) and float(f.lock_timer) > 0.0:
						continue
					if a.flat().distance_to(fpos2) <= 3.0 and absf(a.pos.y - f.pos.y) <= 2.2:
						_give_flag(fside, a)
						a.safe = 0.65 if a == player else 1.2
						var fname := "blue" if fside == 1 else "red"
						cue.emit("grab" if a == player else "notice", ("Picked up the %s flag! Run to blue base!" % fname) if a == player else ("%s picked up the %s flag!" % [a.name, fname]), a)
						break
	# A team-mate who arrived first can relay the stolen flag to the player.
	# This keeps a slower courier involved without interrupting home defence.
	var courier := carrier(1)
	if courier and courier != player and courier.held_flag == -1 and player.held_flag == 0 and courier.pos.z < -track.flag_z * 0.35 and player.stun <= 0:
		if player.away_from_ground <= 0 and courier.pos.distance_to(player.pos) < 6.0:
			_give_flag(-1, player)
			player.safe = 0.85
			cue.emit("grab",courier.name+" passed you the flag! Head home!",player)
	for a in runners:
		if a.stun > 0 or a.away_from_ground > 0 or absf(a.pos.x) > CAPTURE_DISTANCE:
			continue
		if a.held_flag != 0 and a.flat().distance_to(Vector2(0, a.side * track.flag_z)) < CAPTURE_DISTANCE:
			if a.held_flag == -a.side:
				_return_flag_home(-a.side)
				a.score += 1
				a.resets = 0
				if a.side == 1:
					blue += 1
				else:
					red += 1
				done = maxi(blue, red) == 2
				if done:
					return
				cue.emit("score" if a.side == 1 else "notice", a.name + " scores for " + ("Blue!" if a.side == 1 else "Red!"), a)
			else:
				_return_flag_home(a.side)
				if a == player:
					coins += 5
					cue.emit("score", "Blue flag returned! +5 coins!", a)
				else:
					cue.emit("notice", "%s returned the %s flag!" % [a.name, "blue" if a.side == 1 else "red"], a)
		elif flags[-a.side].state == "home" and a.held_flag == 0 and a.flat().distance_to(Vector2(0, -a.side * track.flag_z)) < CAPTURE_DISTANCE:
			_give_flag(-a.side, a)
			a.safe = 0.65 if a == player else 1.5
			if a != player:
				a.rush = 2.5
			cue.emit("grab" if a == player else "notice", "Flag secured! Head home!" if a == player else a.name + " took the " + ("red" if a.side == 1 else "blue") + " flag!", a)
	for a in runners:
		if a.stun > 0 or a.away_from_ground > 0:
			continue
		for rival in runners:
			if a.side == rival.side or rival.stun > 0 or shield(rival) or rival.away_from_ground > 0:
				continue
			if absf(a.pos.y - rival.pos.y) > 1.8:
				continue
			var contact_dist := a.flat().distance_to(rival.flat())
			if a.dash > 0.0 and contact_dist <= (2.35 if a == player else 2.1):
				_tackle(a, rival)
				continue
			if shield_bubble(a) and contact_dist <= 2.25:
				_shield_bump(a, rival)
				continue
			if a.carry:
				continue
			if absf(a.pos.y - rival.pos.y) > 1.7 or contact_dist > (2.05 if a == player else 1.85):
				continue
			if rival.pos.z * a.side <= 0 and not rival.carry:
				continue
			_tag(a, rival)

func _shield_bump(owner: Runner, rival: Runner) -> void:
	var diff := rival.flat() - owner.flat()
	var push_dir := diff.normalized() if diff.length_squared() > 0.001 else Vector2(sin(owner.heading), -cos(owner.heading))
	_push_away(rival, push_dir, 5.2)
	rival.vy = maxf(rival.vy, 6.2)
	rival.air = maxf(rival.air, 0.12)
	rival.stun = maxf(rival.stun, 0.55)
	cue.emit("shield_bump", "Shield bump!" if owner == player else "", rival)

func _tag(a: Runner, rival: Runner) -> void:
	if _damage_ctf(rival, 1, a, true):
		return
	var snatched := _drop_flag(rival, a)
	var dropped := snatched != 0
	var gave_to_tagger := dropped and a.held_flag == snatched
	if gave_to_tagger:
		a.safe = maxf(a.safe, 0.8)
	if a == player:
		tags += 1
		if gave_to_tagger:
			cue.emit("tag", "Blue flag recovered! Carry it to blue base!" if snatched == 1 else "Flag snatched! Run it home!", a)
		else:
			cue.emit("tag", "Flag knocked loose!" if dropped else "Tagged " + rival.name + "!", a)
	elif rival == player:
		cue.emit("hit_player", "%s took the flag! Chase them down!" % a.name if gave_to_tagger else ("Flag dropped! Chase %s!" % a.name if dropped else "Tagged by %s! Hide in a bush or blast back!" % a.name), rival)
	elif dropped:
		cue.emit("notice", "%s snatched the flag!" % a.name if gave_to_tagger else "%s knocked the flag loose!" % a.name, a)
	rival.resets += 1
	if rival == player and easy:
		var push_diff := rival.flat() - a.flat()
		var push_dir := push_diff.normalized() if push_diff.length_squared() > 0.001 else Vector2(0.0, float(rival.side))
		rival.cloak = 0.0
		rival.hidden = false
		_push_away(rival, push_dir, 7.5)
		rival.safe = ROOKIE_HIT_RECOVERY
		rival.stun = 0.65
		rival.vy = 7.5
		rival.air = 0.12
		return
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
		rival.reset_to(_safe_landing(track.safe_point(z)))
	else:
		var lane := _lane_of(rival.pos.x)
		if rival.role == "courier" or rival.role == "scout":
			rival.lane = [0.0, -Track.SIDE_LANE, Track.SIDE_LANE][(rival.resets + rival.id) % 3]
		rival.reset_to(_safe_landing(track.ground(lane, z)))

func _zombie_pace(a: Runner) -> float:
	# Slow shamblers climb gently across districts and never match player boosts.
	var district := track.zone_index(player.pos.z)
	a.mob_tier = zone_tier(player.pos.z)
	var base := (7.4 if easy else 8.8) + float(district) * 0.18
	return base + (a.id - 5.5) * 0.25

func _next_locked_gate_z() -> float:
	var nearest := -track.course_length()
	if mode == "adventure":
		if not defeated_bosses.has("warden"):
			nearest = maxf(nearest, -1600.0)
		return nearest
	for gate in Track.BARRIER_GATES:
		if not unlocked_gates.has(gate):
			nearest = maxf(nearest, -float(gate) * track.checkpoint_spacing)
	if not defeated_bosses.has("warden"):
		nearest = maxf(nearest, -3000.0)
	if not defeated_bosses.has("dragon"):
		nearest = maxf(nearest, -track.race_length)
	return nearest

func _avoid_obstacles(a: Runner, desired_x: float, ignore_low: bool = false) -> float:
	var target_x := clampf(desired_x, -12.0, 12.0)
	for probe_dist in [4.0, 9.5]:
		var pz: float = a.pos.z - probe_dist
		for b in track.around(pz):
			if b.has("id") and smashed_blocks.has(int(b.id)):
				continue
			if ignore_low and float(b.h) <= 1.9:
				continue
			if a.pos.y >= float(b.y) + float(b.h) - 0.1:
				continue
			var half_w := float(b.w) * 0.5 + 0.95
			if absf(target_x - float(b.x)) < half_w and absf(a.pos.z - float(b.z)) < 11.5:
				var left_x := clampf(float(b.x) - float(b.w) * 0.5 - 1.35, -12.0, 12.0)
				var right_x := clampf(float(b.x) + float(b.w) * 0.5 + 1.35, -12.0, 12.0)
				var left_ok := track.height_at(left_x, pz) > Track.VOID and absf(left_x - float(b.x)) >= half_w
				var right_ok := track.height_at(right_x, pz) > Track.VOID and absf(right_x - float(b.x)) >= half_w
				if left_ok and right_ok:
					target_x = left_x if absf(left_x - target_x) <= absf(right_x - target_x) else right_x
				elif left_ok:
					target_x = left_x
				elif right_ok:
					target_x = right_x
	return target_x

# Keep a clear approach to the final boss. Clamping a new spawn to the
# last 45 m of the map can put a defeated guardian back on top of the player.
func _respawn_dungeon_mob(a: Runner, ahead: float) -> void:
	# Let Rookie players clear a room. Bring the next pack closer as
	# the player gains gear on the way into the Nether and the End.
	if easy and not a.giant:
		ahead += 36.0 - 12.0 * float(giant_era())
	var z := player.pos.z - ahead
	if track.is_safe_camp(z):
		z = _adv_camp_north(z) - (58.0 if a.giant else 32.0 + float(a.id % 5) * 10.0)
	if _near_encounter_gate(z):
		z -= 44.0
	if z < -track.course_length() + 40.0:
		z = player.pos.z + 32.0 + float(a.id % 4) * 3.0
	var x := 0.0 if a.giant else clampf(a.lane, -15.0, 15.0)
	a.reset_to(_lift_above_blocks(track.ground(x, z)))
	a.hp = a.max_hp
	a.hit_flash = 0.0
	a.spawn_fade = 0.75
	a.stun = 0.0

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

func _strike_reach(a: Runner) -> float:
	return 2.15 if a.giant else 1.55

func _can_strike(a: Runner, target: Runner) -> bool:
	return not target.knocked_out and not shield(target) and not track.is_safe_camp(target.pos.z) and absf(target.pos.y - a.pos.y) <= 1.6

func _duel(a: Runner, dt: float) -> void:
	if a.stun > 0.0 or a.slip_timer > 0.0:
		a.windup = 0.0
		return
	var warning := (WINDUP if easy else WINDUP_BRISK) + (0.15 if a.giant else 0.0)
	if a.windup > 0.0:
		a.windup = maxf(0.0, a.windup - dt)
		if a.windup > 0.0:
			return
		var target := runners[a.windup_at]
		if _can_strike(a, target) and a.flat().distance_to(target.flat()) <= _strike_reach(a) + STRIKE_LUNGE and _can_hit_from(a, target):
			_land_blow(a, target)
		a.stun = maxf(a.stun, 0.45)
		return
	var best := INF
	for i in mini(squad, runners.size()):
		var target := runners[i]
		if not _can_strike(a, target):
			continue
		var near := a.flat().distance_to(target.flat())
		# Rear up early for someone running straight in, so they still get the warning.
		var soon := a.flat().distance_to(target.flat() + target.velocity * warning) if near < 9.0 else INF
		if minf(near, soon) < _strike_reach(a) + 0.8 and near < best and _can_hit_from(a, target):
			best = near
			a.windup = warning
			a.windup_at = i

func _land_blow(a: Runner, target: Runner) -> void:
	if target == player:
		if player.oiled > 0.0 and not a.giant:
			a.slip_timer = maxf(a.slip_timer, 2.4)
			a.stun = maxf(a.stun, 1.0)
			cue.emit("notice", "The zombie slid right off you!", a)
			return
		_damage_run_player(a, giant_name() if a.giant else "Zombie")
		return
	if target.armor_plates > 0:
		target.armor_plates -= 1
		target.safe = maxf(target.safe, 2.8)
		blast_zombies(target.pos, 16.0)
		cue.emit("armor_block", "%s's armor blocked a zombie!" % target.name, target)
		return
	target.hp = maxi(0, target.hp - 1)
	if target.hp > 0:
		target.safe = maxf(target.safe, 1.6)
		a.blast_vel = (a.flat() - target.flat()).normalized() * 12.0
		a.blast_time = 0.24
		a.stun = maxf(a.stun, 0.9)
		if sidekicks.has(target.id):
			sidekicks[target.id].hurt(self, target)
		return
	target.knocked_out = true
	target.ko_timer = 0.0
	target.velocity = Vector2.ZERO
	cue.emit("jailed", "%s caught in Sky Jail! Press E to free them!" % target.name, target)

func _adventure_bot(a: Runner, dt: float) -> void:
	if a.knocked_out:
		return
	var course_len := track.course_length()
	var camp_hold: bool = track.is_safe_camp(player.pos.z)
	if a.zombie:
		if track.is_safe_camp(a.pos.z):
			a.creeper_fuse = 0.0
			a.flung = 0.0
			a.knock_vel = Vector3.ZERO
			var out_z := maxf(-course_len + 45.0, _adv_camp_north(a.pos.z) - 28.0 - float(a.id % 5) * 12.0)
			a.reset_to(_lift_above_blocks(track.ground(0.0 if a.giant else a.flank_side * 9.5, out_z)))
			a.hp = a.max_hp
			a.heading = PI
			return
		if camp_hold:
			a.creeper_fuse = 0.0
			var camp_north := _adv_camp_north(player.pos.z)
			if a.pos.z > camp_north - 25.0:
				a.flung = 0.0
				a.knock_vel = Vector3.ZERO
				var wait_z := maxf(-course_len + 45.0, camp_north - 32.0 - float(a.id % 5) * 14.0)
				a.reset_to(_lift_above_blocks(track.ground(0.0 if a.giant else a.flank_side * 9.5, wait_z)))
				a.hp = a.max_hp
				a.heading = PI
			else:
				a.velocity = Vector2.ZERO
				a.moving = false
			return
		if a.flung > 0.0:
			a.creeper_fuse = 0.0
			a.windup = 0.0
			a.pos += a.knock_vel * dt
			a.knock_vel.y -= FALL_GRAVITY * dt
			# Out of sight below the valley, a beaten monster waits out its rest.
			if a.pos.y < -18.0:
				a.pos.y = -60.0
				a.knock_vel = Vector3.ZERO
			return
		var distance_ahead := player.pos.z - a.pos.z
		if a.pos.y < -18.0 or a.knock_vel != Vector3.ZERO or distance_ahead < -45.0:
			_respawn_dungeon_mob(a, (180.0 if a.hp <= 0 else 64.0) if a.giant else 28.0 + float(a.id % 5) * 10.0)
			return
		# Park far-away sentries until the player reaches their district.
		# Repositioning them every frame cancels their spawn fade and makes
		# the guardian return immediately after a defeat.
		if distance_ahead > 95.0:
			a.velocity = Vector2.ZERO
			a.moving = false
			return
		if a.giant:
			a.giant_era = giant_era()
		a.mob_tier = zone_tier(player.pos.z)
		if a.stun > 0.0 or a.spawn_fade > 0.0:
			# A slash or blast knocks the wind-up out of a zombie.
			a.creeper_fuse = 0.0
			a.windup = 0.0
			_move(a, Vector2.ZERO, false, false, 0.0, dt)
			return
		# Creeper fuse check.
		if a.creeper:
			if not player.knocked_out and not shield(player) and absf(player.pos.y - a.pos.y) <= 2.4:
				var pdist := a.flat().distance_to(player.flat())
				if a.creeper_fuse <= 0.0 and pdist <= 5.2 and _has_los(a.flat(), player.flat()):
					a.creeper_fuse = 0.90
					cue.emit("creeper_hiss", "Sss... Creeper! Dodge or slash away!", a)
			if a.creeper_fuse > 0.0:
				a.creeper_fuse -= dt
				if a.flat().distance_to(player.flat()) > 7.2 or player.knocked_out or not _has_los(a.flat(), player.flat()):
					a.creeper_fuse = 0.0
				elif a.creeper_fuse <= 0.0:
					cue.emit("creeper_boom", "", a)
					var hit_p := (not player.knocked_out and not shield(player) and absf(player.pos.y - a.pos.y) <= 2.6 and a.flat().distance_to(player.flat()) <= 6.2)
					_respawn_dungeon_mob(a, 42.0)
					if hit_p:
						_damage_run_player(a, "Creeper")
					return
		var target_actor := _pursuit_target(a)
		var dir := Vector2.ZERO
		var m_pace := (7.8 if easy else 9.0) if a.giant else _zombie_pace(a) * 0.92
		if a.creeper and a.creeper_fuse > 0.0:
			m_pace *= 0.35
		if a.slip_timer > 0.0:
			m_pace *= 0.45
		if a.windup > 0.0:
			m_pace *= 0.3
		if target_actor != null and a.flat().distance_to(target_actor.flat()) > 1.1:
			dir = (target_actor.flat() - a.flat()).normalized()
		else:
			var ang := elapsed * 0.8 + float(a.id) * 1.9
			dir = Vector2(cos(ang), sin(ang))
			m_pace *= 0.40
		for other in runners:
			if other == a or not other.zombie or other.flung > 0.0:
				continue
			var off := a.flat() - other.flat()
			var od_sq := off.length_squared()
			if od_sq < 4.0 and od_sq > 0.001:
				dir += off.normalized() * 0.65
		if dir.length_squared() > 0.01:
			dir = dir.normalized()
		if target_actor and (a.stalled > 0.12 or not a.route.is_empty()):
			dir = BotRoute.steer(track, smashed_blocks, a, elapsed, target_actor.flat(), dir)
		_move(a, dir, false, false, m_pace, dt)
		# Combat contact checks.
		if not player.knocked_out and (player.dash > 0.0 or shield(player)):
			var bdist := 2.65 if a.giant else 2.2
			if absf(player.pos.y - a.pos.y) <= 1.8 and a.flat().distance_to(player.flat()) < bdist:
				blast_zombies(player.pos, 3.0)
				return
		if not a.creeper:
			_duel(a, dt)
		return
	sidekicks[a.id].step(self, a, dt)
	_sidekick_coins(a)

func _separate_runners() -> void:
	for i in runners.size():
		var a := runners[i]
		if a.flung > 0.0 or a.knocked_out:
			continue
		for j in range(i + 1, runners.size()):
			var b := runners[j]
			if b.flung > 0.0 or b.knocked_out or absf(a.pos.y - b.pos.y) >= 2.15:
				continue
			var diff := b.flat() - a.flat()
			var dist := diff.length()
			var min_dist := 2.05 if (a.giant or b.giant) else 1.32
			if dist >= min_dist:
				continue
			var dir := (diff / dist) if dist > 0.001 else Vector2(1.0 if (a.id + b.id) % 2 == 0 else -1.0, 0.0)
			var total := min_dist - dist
			var half := total * 0.5
			var a_ok := _can_enter(a, a.pos.x - dir.x * half, a.pos.z - dir.y * half)
			var b_ok := _can_enter(b, b.pos.x + dir.x * half, b.pos.z + dir.y * half)
			if a_ok and b_ok:
				a.pos.x -= dir.x * half
				a.pos.z -= dir.y * half
				b.pos.x += dir.x * half
				b.pos.z += dir.y * half
			elif a_ok and _can_enter(a, a.pos.x - dir.x * total, a.pos.z - dir.y * total):
				a.pos.x -= dir.x * total
				a.pos.z -= dir.y * total
			elif b_ok and _can_enter(b, b.pos.x + dir.x * total, b.pos.z + dir.y * total):
				b.pos.x += dir.x * total
				b.pos.z += dir.y * total

func encounter_correct() -> Dictionary:
	var res := {"revived_name": "", "boss_defeated": "", "bonus_coins": 0}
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
	match kind:
		"barrier":
			unlocked_gates[gate] = true
			_revive_all_mates()
			player.hp = player.max_hp
			player.safe = maxf(player.safe, 3.0)
			blast_zombies(player.pos, 26.0)
			upgrade_armor()
		"boss":
			defeated_bosses[boss] = true
			_revive_all_mates()
			player.hp = player.max_hp
			res.boss_defeated = boss
			res.bonus_coins = 25 if boss == "warden" else 40
			player.safe = maxf(player.safe, 4.0)
			blast_zombies(player.pos, 26.0)
			if boss == "warden":
				if mode == "adventure":
					run_gold += 40
				upgrade_armor()
			elif boss == "dragon":
				done = true
				if race != null and not boss_rush:
					res.bonus_coins += race.finish(self)
		"rescue":
			res.bonus_coins = 5
			_revive_all_mates()
			player.hp = player.max_hp
			player.safe = maxf(player.safe, 3.5)
			blast_zombies(player.pos, 26.0)
		"jailbreak":
			player.revive()
			player.hp = player.max_hp
			player.safe = maxf(player.safe, 5.0)
			blast_zombies(player.pos, 28.0)
		"checkpoint_rally":
			var act_exit_z := _adv_act_exit_z(player.pos.z)
			var rally_z := minf(last_adv_checkpoint_z, player.pos.z + 100.0)
			if player.pos.z <= act_exit_z:
				rally_z = minf(act_exit_z, rally_z)
			else:
				rally_z = maxf(rally_z, player.pos.z)
			rally_z = clampf(rally_z, -track.course_length() + 10.0, 0.0)
			player.reset_to(track.safe_point(rally_z))
			player.revive()
			player.hp = player.max_hp
			player.slow_timer = 0.0
			player.safe = maxf(player.safe, 5.0)
			_revive_all_mates()
			for i in range(1, mini(squad, runners.size())):
				runners[i].reset_to(track.safe_point(rally_z - 2.0 - float(i)))
			blast_zombies(player.pos, 32.0)
			_push_zombies_back(24.0)
	active_encounter = {}
	return res

func encounter_wrong() -> String:
	if active_encounter.get("kind", "") != "boss":
		return ""
	for i in range(1, mini(squad, runners.size())):
		if not runners[i].knocked_out:
			runners[i].knocked_out = true
			runners[i].ko_timer = 0.0
			runners[i].velocity = Vector2.ZERO
			return runners[i].name
	return ""

func _race() -> void:
	var course_len := track.course_length()
	var era := giant_era()
	if mode == "adventure":
		active_stage = era + 1
	if era != _last_giant_era:
		_last_giant_era = era
		var g := giant_zombie()
		if g:
			g.giant_era = era
		if era > 0 and not explore:
			player.hp = player.max_hp
			var threat := "guards the road" if mode == "adventure" else "is chasing you"
			var shift_msg := "Entering %s! %s %s!" % ["the Nether" if era == 1 else "the End", giant_name(era), threat]
			cue.emit("stage_shift", shift_msg, g)
			if race != null:
				# The next dimension's monsters take over straight away.
				for a in runners:
					if a.zombie and not a.giant:
						_spawn_flank_zombie(a)
				race.hurry_moment()
	if mode == "adventure" and not player.knocked_out and player.away_from_ground <= 0.0 and not track.is_safe_camp(player.pos.z):
		var act_exit := _adv_act_exit_z(player.pos.z)
		if player.pos.z <= act_exit and last_adv_checkpoint_z > act_exit:
			last_adv_checkpoint_z = act_exit
		var step_z := -floorf(-player.pos.z / 100.0) * 100.0
		if step_z < last_adv_checkpoint_z and not track.is_safe_camp(step_z):
			last_adv_checkpoint_z = step_z
	if mode == "run":
		for gate in Track.BARRIER_GATES:
			var barrier_z := -float(gate) * track.checkpoint_spacing
			if not unlocked_gates.has(gate) and player.pos.z <= barrier_z + 5.0 and player.pos.z >= barrier_z - 12.0:
				player.pos.z = barrier_z + 5.0
				player.velocity.y = 0.0
				blast_zombies(player.pos, 26.0)
				if active_encounter.is_empty():
					_revive_all_mates()
					active_encounter = {"kind": "barrier", "gate": gate, "boss": "", "name": "Gate %d Barrier" % gate, "hp": 1, "max_hp": 1}
					cue.emit("barrier", "Gate %d locked! Solve a puzzle to break through!" % gate, player)
				return
		if not defeated_bosses.has("warden") and player.pos.z <= -3000.0 + 10.0 and player.pos.z >= -3000.0 - 15.0:
			player.pos.z = -2990.0
			player.velocity.y = 0.0
			blast_zombies(player.pos, 26.0)
			if active_encounter.is_empty():
				_revive_all_mates()
				active_encounter = {"kind": "boss", "gate": 15, "boss": "warden", "name": "Deep Warden", "hp": 3, "max_hp": 3}
				cue.emit("boss", "Deep Warden blocks Gate 15! Solve 3 puzzles to defeat it!", player)
			return
		if not defeated_bosses.has("dragon") and player.pos.z <= -track.race_length + 12.0:
			player.pos.z = -track.race_length + 12.0
			player.velocity.y = 0.0
			blast_zombies(player.pos, 26.0)
			if active_encounter.is_empty():
				_revive_all_mates()
				active_encounter = {"kind": "boss", "gate": 18, "boss": "dragon", "name": "Ender Dragon", "hp": 4, "max_hp": 4}
				cue.emit("boss", "Ender Dragon guards the finish! Solve 4 puzzles to win!", player)
			return
	elif mode == "adventure":
		# Enter an encounter at the actual gate. An expedition through the
		# woods can pass alongside either boss and return from the far side.
		var at_gate := absf(player.pos.x) <= 12.0
		if at_gate and not defeated_bosses.has("warden") and player.pos.z <= -1590.0 and player.pos.z >= -1615.0:
			player.pos.z = -1590.0 if player.pos.z >= -1600.0 else -1615.0
			player.velocity.y = 0.0
			blast_zombies(player.pos, 26.0)
			if active_encounter.is_empty():
				active_encounter = {"kind": "boss", "gate": 8, "boss": "warden", "name": "Deep Warden", "hp": 3, "max_hp": 3}
				cue.emit("boss", "Deep Warden guards the End Gate! Solve 3 puzzles to defeat it!", player)
			return
		if at_gate and defeated_bosses.has("warden") and not defeated_bosses.has("dragon") and player.pos.z <= -1788.0:
			player.pos.z = -1788.0
			player.velocity.y = 0.0
			blast_zombies(player.pos, 26.0)
			if active_encounter.is_empty():
				active_encounter = {"kind": "boss", "gate": 9, "boss": "dragon", "name": "Ender Dragon", "hp": 4, "max_hp": 4}
				cue.emit("boss", "Ender Dragon guards the finish! Solve 4 puzzles to win!", player)
			return
	if player.pos.z <= -course_len and player.away_from_ground <= 0:
		if mode == "adventure" and (not defeated_bosses.has("dragon") or absf(player.pos.x) > 12.0):
			return
		done = true
		return
	var gate := floori(-player.pos.z/track.checkpoint_spacing)
	if mode == "adventure":
		gate = mini(gate, 8 if defeated_bosses.has("warden") else 7)
	if gate > checkpoint and player.away_from_ground <= 0:
		checkpoint = gate
		var news := "Gate %d of %d!" % [gate, int(course_len / track.checkpoint_spacing) - 1]
		if race != null and not boss_rush:
			news += " You're %s!" % Race.PLACES[race.place(self) - 1]
			_revive_all_mates()
		cue.emit("checkpoint", news, player)
