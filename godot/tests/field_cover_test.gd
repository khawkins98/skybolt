extends SceneTree

const Match = preload("res://match.gd")
const FlagRound = preload("res://flag_round.gd")
const FlagCombat = preload("res://flag_combat.gd")
const FlagBots = preload("res://flag_bots.gd")
const Track = preload("res://track.gd")
const Cover = preload("res://field_cover.gd")
const View = preload("res://cover_view.gd")
const STEP := 1.0 / 60.0

var checks := 0
var errors := 0

func _init() -> void:
	var track := Track.new("flag", 1248)
	_placement(track)
	_summit_drop(track)
	_summit_drop(Track.new("flag", 7))
	_live_edit(Track.new("flag", 1248))
	_combat(track)
	_corner_shots(track)
	_roof(track)
	_crossing(track)
	_crossing(Track.new("flag", 7))
	_supply(track)
	print("Skybolt field cover: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _summit_drop(t: Track) -> void:
	var m := Match.new(t)
	var summit := m._lift_above_blocks(t.ground(22.0 if t.variant % 2 == 0 else -22.0, 51.0))
	check(summit.y > t.height_at(summit.x, summit.z) + 5.0, "Test a mountain higher than pickup reach")
	m.player.reset_to(summit)
	FlagRound.give_flag(m, -1, m.player)
	FlagRound.drop_flag(m, m.player)
	check(m.flag_world_pos(-1).is_equal_approx(summit), "A dropped flag rests on the highest permanent step")
	FlagRound.update(m, STEP)
	check(m.flag_world_pos(-1).is_equal_approx(summit), "The dropped flag stays on the summit after updates")
	m.runners[1].reset_to(summit)
	FlagRound.update(m, STEP)
	check(m.runners[1].held_flag == -1, "A teammate on the summit can pick up the flag")

func _placement(t: Track) -> void:
	var m := Match.new(t)
	var p := m.player
	check(m.cover.preview(m, Vector2.UP).reason == "", "The first block clears the starting formation")
	for goal in [Vector2(0, t.flag_z), Vector2(0, -t.flag_z), Vector2(0, t.respawn_z),
			Vector2(-8, 5), Vector2(0, 28), Vector2(0, 85), Vector2(5.5, 76)]:
		p.reset_to(t.ground(goal.x, goal.y + Cover.REACH))
		check(not m.cover.place(m, Vector2.UP), "Protect goals, pads, pickups, walls and edges at %s" % goal)
	m.runners[3].reset_to(t.ground(0, 246))
	p.reset_to(t.ground(0, t.respawn_z - 5.0 - Cover.REACH))
	check(not m.cover.place(m, Vector2.DOWN), "An absent guard's respawn stays clear")
	p.reset_to(t.ground(0, 4.0 + Cover.REACH))
	m.runners[1].reset_to(t.ground(0, 4))
	check(not m.cover.place(m, Vector2.UP), "A block cannot trap a runner")
	m.runners[1].reset_to(m.runners[1].spawn)
	m.flags[-1].state = "dropped"
	m.flags[-1].pos = t.ground(0, 4)
	check(not m.cover.place(m, Vector2.UP), "A dropped flag remains available")
	FlagRound.return_flag_home(m, -1)
	check(m.cover.available() == 3, "Failed attempts are free")
	var plan := m.cover.preview(m, Vector2.UP)
	check(plan.reason == "" and plan.z == 4.0 and m.cover.blocks.is_empty(), "Preview matches aim without placing")
	check(m.cover.place(m, Vector2.UP) and not m.cover.place(m, Vector2.UP), "Place once without stacking")
	var other := Match.new(t)
	check(not m._can_enter(p, 0, 4) and other._can_enter(other.player, 0, 4), "Cover is local to one match")
	m.teleport(0, 4)
	check(is_equal_approx(m.player.pos.y, t.height_at(0, 4) + Cover.HEIGHT), "A warp onto cover lands on its roof")
	FlagRound.give_flag(m, -1, p)
	FlagRound.drop_flag(m, p)
	check(m.flag_world_pos(-1) == p.pos, "A flag dropped up top remains visible")
	m.cover.advance(t, Cover.DURATION)
	FlagRound.update(m, STEP)
	check(m.flag_world_pos(-1) == t.ground(0, 4), "A dropped flag lands safely when its block expires")

func _live_edit(t: Track) -> void:
	var m := Match.new(t)
	m.player.reset_to(t.ground(0, 4.0 + Cover.REACH))
	check(m.cover.place(m, Vector2.UP), "Build cover before editing the same cell")
	t._block(4, 4, 1, 1, 4, "wall")
	var wall: Dictionary = t.blocks.back()
	check(wall in m.blocks_at(4, 4) and not m._can_enter(m.player, 4, 4), "Camera and movement see the new wall")
	check(wall in m.cover.around(t, 4), "Placement checks see the new wall")
	check(not m._can_enter(m.player, 0, 4), "Adding a wall leaves existing cover in place")
	m.cover.advance(t, Cover.DURATION)
	check(m._can_enter(m.player, 0, 4) and not m._can_enter(m.player, 4, 4), "Only temporary cover expires")

func _combat(t: Track) -> void:
	var m := Match.new(t)
	var p := m.player
	var foe := m.runners[4]
	p.reset_to(t.ground(0, 4.0 + Cover.REACH))
	foe.reset_to(t.ground(0, -2))
	check(m._can_hit_from(p, foe), "Open road before building")
	check(m.cover.place(m, Vector2.UP), "Place between rivals")
	check(not m._can_hit_from(p, foe) and not FlagBots.can_see(m, foe, p), "Cover blocks bot vision and auto aim")
	FlagCombat.fire_bolt(m, foe, Vector2.DOWN)
	p.arrows = 1
	m.shoot(Vector2.UP)
	for tick in 9:
		FlagCombat.update_bolts(m, STEP)
		m._update_shots(STEP)
	check(m.bolts.is_empty() and p.hp == 3, "Bolt stops at cover")
	check(m.shots.size() == 1 and m.shots[0].stuck and foe.hp == 3, "Arrow lodges in cover")
	p.sword_tier = 1
	p.swing = 0.0
	p.reset_to(t.ground(0, 5.7))
	foe.reset_to(t.ground(0, 2.3))
	check(not FlagCombat.slash(m, Vector2.UP) and foe.hp == 3, "Sword swings cannot cut through cover")
	p.pos.y += 2.0
	foe.pos.y += 2.0
	check(m._can_hit_from(p, foe), "A clear shot overhead is still possible")

func _corner_shots(t: Track) -> void:
	# Both trajectories clip the corner between consecutive simulation ticks.
	for arrow in [true, false]:
		var m := Match.new(t)
		var p := m.player
		var foe := m.runners[4]
		p.reset_to(t.ground(0, 4.0 + Cover.REACH))
		check(m.cover.place(m, Vector2.UP), "Build corner cover")
		var x := 2.89 if arrow else 3.02
		p.reset_to(t.ground(x, 6.2 - x))
		foe.reset_to(t.ground(x - 5.0, 11.2 - x))
		var aim := (foe.flat() - p.flat()).normalized()
		check(not m._can_hit_from(p, foe), "Diagonal line of sight crosses cover")
		p.arrows = 1
		check(m.shoot(aim) if arrow else FlagCombat.fire_bolt(m, p, aim), "Fire at the corner")
		for i in 15:
			m._update_shots(STEP)
			FlagCombat.update_bolts(m, STEP)
		check(foe.hp == 3, "A diagonal %s cannot slip through a corner" % ("arrow" if arrow else "bolt"))
		# A rival hugging the wall has a hit radius that reaches around it.
		x = 2.74 if arrow else 3.02
		p.reset_to(t.ground(x, 6.2 - x))
		foe.reset_to(t.ground(0.58, 5.62))
		p.arrows = 1
		check(m.shoot(aim) if arrow else FlagCombat.fire_bolt(m, p, aim), "Fire at a rival beside cover")
		for i in 6:
			m._update_shots(STEP)
			FlagCombat.update_bolts(m, STEP)
		check(foe.hp == 3, "The hit radius cannot reach around cover")
		# Stand so close that the weapon itself crosses the corner.
		p.reset_to(t.ground(1.62, 4.76))
		p.arrows = 1
		if arrow:
			check(m.shoot(aim) and m.shots.back().stuck, "An arrow stops between the bow and its launch point")
		else:
			check(FlagCombat.fire_bolt(m, p, aim) and m.bolts.is_empty(), "A bolt cannot emerge beyond cover")

func _roof(t: Track) -> void:
	var m := Match.new(t)
	var p := m.player
	p.reset_to(t.ground(-9.5, 186.0 + Cover.REACH))
	check(m.cover.place(m, Vector2.UP), "Build over a stealth bush")
	m.cover.advance(t, Cover.DURATION - 0.2)
	p.arrows = 1
	m.shoot(Vector2.UP)
	for i in 9:
		m.tick(STEP, Vector2.ZERO, false, false)
	check(m.shots.size() == 1 and m.shots[0].stuck, "An arrow sticks shortly before expiry")
	m.teleport(-9.5, 186.0)
	FlagBots.update_stealth(m)
	check(not p.hidden, "Standing on the roof above a bush leaves the runner visible")
	for i in 3:
		m.tick(STEP, Vector2.ZERO, false, false)
	check(m.cover.blocks.is_empty() and m.shots.is_empty(), "Lodged arrows disappear with their block")
	for i in 25:
		m.tick(STEP, Vector2.ZERO, false, false)
	check(p.hidden and p.air == 0.0, "The bush hides the runner after landing")

func _crossing(t: Track) -> void:
	var m := Match.new(t, false)
	m.player.reset_to(t.ground(0, 4.0 + Cover.REACH))
	check(m.cover.place(m, Vector2.UP), "Build a hurdle")
	for i in 45:
		m._move(m.player, Vector2.UP, false, false, 14.6, STEP)
	check(m.player.pos.z > 5.5, "Running alone stops against the block")
	for i in 55:
		m._move(m.player, Vector2.UP, i == 0, false, 14.6, STEP)
	check(m.player.pos.z < 2.0, "A standing jump clears the obstacle")
	m.player.reset_to(t.ground(0, 160))
	var bot := m.runners[1]
	bot.reset_to(t.ground(0, -6))
	FlagRound.give_flag(m, -1, bot)
	var jumped := false
	for i in 90:
		bot.advance_timers(STEP)
		FlagBots.step(m, bot, STEP)
		jumped = jumped or bot.air > 0.0
	check(jumped and bot.pos.z > 7.0 and bot.carry, "A bot jumps over cover while carrying the flag")

func _supply(t: Track) -> void:
	var m := Match.new(t)
	m.explore = true
	var view := View.new()
	for z in [4.0, 12.0, 20.0]:
		m.player.reset_to(t.ground(0, z + Cover.REACH))
		check(m.cover.place(m, Vector2.UP), "Can build in Free roam at %s" % z)
		m.tick(STEP, Vector2.ZERO, false, false)
	m.player.reset_to(t.ground(0, -4.5))
	check(not m.cover.place(m, Vector2.UP) and m.cover.available() == 0, "Three active blocks exhaust the supply")
	view.sync(m.cover.blocks)
	check(view.get_child_count() == 3 and view.get_child(0).visible, "Three reusable cover visuals")
	m.cover.advance(t, Cover.DURATION - 3.0 * STEP)
	view.sync(m.cover.blocks)
	check(m.cover.available() == 1 and m._can_enter(m.player, 0, 4) and not m._can_enter(m.player, 0, 12), "Oldest block expires first")
	m.tick(3.0 * STEP, Vector2.ZERO, false, false)
	view.sync(m.cover.blocks)
	check(m.cover.available() == 3 and not view.get_child(0).visible and m._can_enter(m.player, 0, 12), "Supply, visible blocks and collision reset together")
	view.free()
