extends RefCounted

## Every runner uses the same locomotion and timing, including autonomous runners.
const NAMES := ["Lucian", "Pip", "Nova", "Jet", "Blaze", "Rex", "Ruby", "Ace", "Goliath", "Chomp", "Moss", "Fang", "Grim"]

var id: int
var name: String
var side: int
var pos := Vector3.ZERO
var heading := 0.0
var velocity := Vector2.ZERO
var vy := 0.0
var moving := false
var stride := 0.0
var air := 0.0
var safe := 0.0
var stun := 0.0
var dash := 0.0
var cooldown := 0.0
var rush := 0.0
var jump_buffer := 0.0
var away_from_ground := 0.0
var pad_lock := 0.0
var last_pad := Vector2.INF
var last_safe := Vector3.ZERO
var spawn := Vector3.ZERO
var respawn := Vector3.ZERO
var score := 0
var resets := 0
var held_flag := 0
var carry: bool:
	get:
		return held_flag != 0
var zapped := 0.0
var max_hp := 4
var hp := 4
var regen_wait := 0.0
var blast_vel := Vector2.ZERO
var blast_time := 0.0
var zombie := false
var giant := false
var starts_as_creeper := false
var creeper := false
var creeper_fuse := 0.0
var giant_era := 0
var lane := 0.0
var role := ""
var stalled := 0.0
var pursuit_id := -1
var route := PackedVector2Array()
var route_step := 0
var route_goal := Vector2.ZERO
var route_retry := 0.0
var knocked_out := false
var ko_timer := 0.0
var magnet := 0.0
var mob_tier := 0
var flung := 0.0
var knock_vel := Vector3.ZERO
var flank_side := 1.0
var spawn_fade := 0.0
var cloak := 0.0
var fire_cd := 0.0
var crouch := false
var hidden := false
var spotted := 0.0
var alert := 0.0
var search_timer := 0.0
var last_seen := Vector2.ZERO
var reveal_timer := 0.0
var sword := 0.0
var pickaxe := 0.0
var swing := 0.0
var swing_kind := ""
var swing_heading := 0.0
var _swing_duration := 0.0
var armor_tier := 0
var armor_plates := 0
var armor_clad := 0.0
var sword_tier := 0
var pickaxe_tier := 0
var arrows := 0
var archer := false
var say := ""
var say_left := 0.0
var oiled := 0.0
var slow_timer := 0.0
var slip_timer := 0.0
var hit_flash := 0.0
var windup := 0.0
var windup_at := 0
## Zombie Run and Capture the Flag.
var look := "zombie"    # What a monster is: zombie, creeper, piglin, blaze or enderman.
var strike_cd := 0.0    # Time before a rival picks another fight.
var blink := 0.0        # Time before an Enderman teleports.
var rod := 0            # Fireballs left on a blaze rod.
var guard := 0.0        # Time left behind a Capture the Flag shield.

func _init(index: int, start: Vector3 = Vector3.ZERO) -> void:
	id = index
	name = NAMES[id]
	side = 1 if id < 4 else -1
	heading = 0.0 if side == 1 else PI
	spawn = start
	respawn = start
	reset_to(start)

func reset_to(spot: Vector3) -> void:
	pos = spot
	last_safe = spot
	dash = 0.0
	vy = 0.0
	velocity = Vector2.ZERO
	air = 0.0
	away_from_ground = 0.0
	jump_buffer = 0.0
	stalled = 0.0
	pursuit_id = -1
	route.clear()
	route_retry = 0.0
	moving = false
	knocked_out = false
	ko_timer = 0.0
	flung = 0.0
	knock_vel = Vector3.ZERO
	spawn_fade = 0.0
	cloak = 0.0
	fire_cd = 0.0
	crouch = false
	hidden = false
	spotted = 0.0
	alert = 0.0
	search_timer = 0.0
	reveal_timer = 0.0
	_end_swing()
	zapped = 0.0
	blast_vel = Vector2.ZERO
	blast_time = 0.0
	creeper_fuse = 0.0
	oiled = 0.0
	slow_timer = 0.0
	slip_timer = 0.0
	windup = 0.0

func revive() -> void:
	knocked_out = false
	ko_timer = 0.0
	flung = 0.0
	knock_vel = Vector3.ZERO
	spawn_fade = 0.0
	cloak = 0.0
	fire_cd = 0.0
	crouch = false
	hidden = false
	spotted = 0.0
	alert = 0.0
	search_timer = 0.0
	reveal_timer = 0.0
	sword = 0.0
	pickaxe = 0.0
	_end_swing()
	armor_clad = 0.0
	creeper_fuse = 0.0
	oiled = 0.0
	slow_timer = 0.0
	slip_timer = 0.0
	hit_flash = 0.0
	stun = 0.0
	safe = maxf(safe, 4.0)
	rush = maxf(rush, 2.5)
	vy = 8.0
	air = 0.12

func flat() -> Vector2:
	return Vector2(pos.x, pos.z)

# Locomotion can turn every tick. A strike keeps the facing and tool it
# started with, including automatic mining while both tools are equipped.
func begin_swing(kind: String, duration: float, aim := Vector2.ZERO) -> void:
	swing_kind = kind
	swing_heading = atan2(aim.x, -aim.y) if aim.length_squared() > 0.001 else heading
	_swing_duration = duration
	swing = duration

func _end_swing() -> void:
	swing = 0.0
	swing_kind = ""
	_swing_duration = 0.0

func swing_progress() -> float:
	return 1.0 - swing / _swing_duration if _swing_duration > 0.0 else 1.0

func held_kind() -> String:
	if swing > 0.0 and not swing_kind.is_empty():
		return swing_kind
	if archer:
		return "bow"
	if rod > 0:
		return "rod"
	if pickaxe > 0.0 and pickaxe_tier == 0 and sword <= 0.0:
		return "pickaxe"
	if sword_tier > 0 or sword > 0.0:
		return "sword"
	return "pickaxe" if pickaxe_tier > 0 or pickaxe > 0.0 else ""

func tool_tier(kind: String) -> int:
	var tier := pickaxe_tier if kind == "pickaxe" else sword_tier
	return clampi(tier if tier > 0 else armor_tier, 0, 4)

func advance_timers(dt: float) -> void:
	stun = maxf(0.0, stun - dt)
	zapped = maxf(0.0, zapped - dt)
	regen_wait = maxf(0.0, regen_wait - dt)
	blast_time = maxf(0.0, blast_time - dt)
	if blast_time <= 0.0:
		blast_vel = Vector2.ZERO
	safe = maxf(0.0, safe - dt)
	cooldown = maxf(0.0, cooldown - dt)
	dash = maxf(0.0, dash - dt)
	rush = maxf(0.0, rush - dt)
	jump_buffer = maxf(0.0, jump_buffer - dt)
	pad_lock = maxf(0.0, pad_lock - dt)
	magnet = maxf(0.0, magnet - dt)
	flung = maxf(0.0, flung - dt)
	spawn_fade = maxf(0.0, spawn_fade - dt)
	cloak = maxf(0.0, cloak - dt)
	fire_cd = maxf(0.0, fire_cd - dt)
	spotted = maxf(0.0, spotted - dt)
	search_timer = maxf(0.0, search_timer - dt)
	reveal_timer = maxf(0.0, reveal_timer - dt)
	sword = maxf(0.0, sword - dt)
	pickaxe = maxf(0.0, pickaxe - dt)
	if swing > 0.0:
		swing -= dt
		if swing <= 0.00001 or knocked_out:
			_end_swing()
	armor_clad = maxf(0.0, armor_clad - dt)
	oiled = maxf(0.0, oiled - dt)
	slow_timer = maxf(0.0, slow_timer - dt)
	slip_timer = maxf(0.0, slip_timer - dt)
	hit_flash = maxf(0.0, hit_flash - dt)
	guard = maxf(0.0, guard - dt)
	say_left = maxf(0.0, say_left - dt)
	ko_timer = ko_timer + dt if knocked_out else 0.0
