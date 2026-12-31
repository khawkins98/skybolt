extends RefCounted

## Apply Rust's course decisions to the current squad. Encounters suspend the
## simulation until the classroom resolves them. A replay gets a new course.
const Match = preload("res://match.gd")
const Track = preload("res://track.gd")
const Race = preload("res://race.gd")

var _course: SkyboltCourse
var _last_giant_era := 0
var _furthest_era := 0

func _init(track: Track, rules: SkyboltRules, has_bosses: bool) -> void:
	var trigger := Vector4(Track.WARDEN_FRONT, Track.WARDEN_BACK, Track.DRAGON_FRONT, Track.BOSS_HALF_WIDTH)
	_course = rules.course(track.checkpoint_spacing, track.warden_gate(), track.finish_gate(),
		PackedInt32Array(Track.BARRIER_GATES), trigger, has_bosses)

static func _adv_act_exit_z(m: Match, z: float) -> float:
	return m.track.gate_z(Track.CAMP_ZONES[m.giant_era(z)] + 1)

static func correct(m: Match) -> Dictionary:
	var res := {"revived_name": "", "boss_defeated": "", "bonus_coins": 0}
	if m.active_encounter.is_empty():
		return res
	var kind: String = m.active_encounter.kind
	var gate: int = m.active_encounter.gate
	var boss: String = m.active_encounter.boss
	m.active_encounter.hp = maxi(0, int(m.active_encounter.hp) - 1)
	if kind == "boss" and m.active_encounter.hp > 0:
		res.revived_name = m.free_jailed_mate()
		m.blast_zombies(m.player.pos, 26.0)
		return res
	match kind:
		"barrier":
			m.unlocked_gates[gate] = true
			m._revive_all_mates()
			m.player.hp = m.player.max_hp
			m.player.safe = maxf(m.player.safe, 3.0)
			m.blast_zombies(m.player.pos, 26.0)
			m.upgrade_armor()
		"boss":
			m.defeated_bosses[boss] = true
			m._revive_all_mates()
			m.player.hp = m.player.max_hp
			res.boss_defeated = boss
			res.bonus_coins = 25 if boss == "warden" else 40
			m.player.safe = maxf(m.player.safe, 4.0)
			m.blast_zombies(m.player.pos, 26.0)
			if boss == "warden":
				if m.mode == "adventure":
					m.run_gold += 40
				m.upgrade_armor()
			elif boss == "dragon":
				res.bonus_coins += _finish_course(m)
		"rescue":
			res.bonus_coins = 5
			m._revive_all_mates()
			m.player.hp = m.player.max_hp
			m.player.safe = maxf(m.player.safe, 3.5)
			m.blast_zombies(m.player.pos, 26.0)
		"jailbreak":
			m.player.revive()
			m.player.hp = m.player.max_hp
			m.player.safe = maxf(m.player.safe, 5.0)
			m.blast_zombies(m.player.pos, 28.0)
		"checkpoint_rally":
			var act_exit_z := _adv_act_exit_z(m, m.player.pos.z)
			var rally_z := minf(m.last_adv_checkpoint_z, m.player.pos.z + 100.0)
			if m.player.pos.z <= act_exit_z:
				rally_z = minf(act_exit_z, rally_z)
			else:
				rally_z = maxf(rally_z, m.player.pos.z)
			rally_z = clampf(rally_z, -m.track.course_length() + 10.0, 0.0)
			m.player.reset_to(m.track.safe_point(rally_z))
			m.player.revive()
			m.player.hp = m.player.max_hp
			m.player.slow_timer = 0.0
			m.player.safe = maxf(m.player.safe, 5.0)
			m._revive_all_mates()
			for i in range(1, mini(m.squad, m.runners.size())):
				m.runners[i].reset_to(m.track.safe_point(rally_z - 2.0 - float(i)))
			m.blast_zombies(m.player.pos, 32.0)
			m.push_zombies_back(24.0)
	m.active_encounter = {}
	return res

static func wrong(m: Match) -> String:
	if m.active_encounter.get("kind", "") != "boss":
		return ""
	for i in range(1, mini(m.squad, m.runners.size())):
		if not m.runners[i].knocked_out:
			m.runners[i].knocked_out = true
			m.runners[i].ko_timer = 0.0
			m.runners[i].velocity = Vector2.ZERO
			return m.runners[i].name
	return ""

## A boss quiz grants its bonus through the classroom. Crossing the line
## without a boss pays the same placement prize directly to the player.
static func _finish_course(m: Match) -> int:
	if m.done:
		return 0
	m.done = true
	return m.race.finish(m) if m.race != null and not m.boss_rush else 0

func _update_stage(m: Match) -> void:
	var era := m.giant_era()
	if m.mode == "adventure":
		m.active_stage = era + 1
	if era != _last_giant_era:
		_last_giant_era = era
		var g := m.giant_zombie()
		if g:
			g.giant_era = era
		# Walking back over the border is not a new arrival.
		if era > _furthest_era and not m.explore:
			_furthest_era = era
			m.player.hp = m.player.max_hp
			var threat := "guards the road" if m.mode == "adventure" else "is chasing you"
			var shift_msg := "Entering %s! %s %s!" % ["the Nether" if era == 1 else "the End", m.giant_name(era), threat]
			m.cue.emit("stage_shift", shift_msg, g)
			if m.race != null:
				# The next dimension's monsters take over straight away.
				for a in m.runners:
					if a.zombie and not a.giant:
						m.race.spawn_flank(m, a)
				m.race.hurry_moment()

static func _update_rally_point(m: Match) -> void:
	if not m.player.knocked_out and m.player.away_from_ground <= 0.0 and not m.track.is_safe_camp(m.player.pos.z):
		var act_exit := _adv_act_exit_z(m, m.player.pos.z)
		if m.player.pos.z <= act_exit and m.last_adv_checkpoint_z > act_exit:
			m.last_adv_checkpoint_z = act_exit
		var step_z := -floorf(-m.player.pos.z / 100.0) * 100.0
		if step_z < m.last_adv_checkpoint_z and not m.track.is_safe_camp(step_z):
			m.last_adv_checkpoint_z = step_z

func advance(m: Match) -> void:
	_update_stage(m)
	if m.mode == "adventure":
		_update_rally_point(m)
	var event: Variant = _course.advance(m.player.pos, m.player.away_from_ground <= 0.0,
		m.checkpoint, m.unlocked_gates, m.defeated_bosses)
	if event == null:
		return
	match event.kind:
		"finish":
			m.coins += _finish_course(m)
		"checkpoint":
			m.checkpoint = event.gate
			var news := "Gate %d of %d!" % [m.checkpoint, m.track.finish_gate() - 1]
			if m.race != null and not m.boss_rush:
				news += " You're %s!" % Race.PLACES[m.race.place(m) - 1]
				m._revive_all_mates()
			m.cue.emit("checkpoint", news, m.player)
		"barrier", "warden", "dragon":
			_start_gate_encounter(m, event.kind, event.gate, event.z)

static func _start_gate_encounter(m: Match, kind: String, gate: int, stop_z: float) -> void:
	m.player.pos.z = stop_z
	m.player.velocity.y = 0.0
	m.blast_zombies(m.player.pos, 26.0)
	if not m.active_encounter.is_empty():
		return
	if m.race != null:
		m._revive_all_mates()
	match kind:
		"barrier":
			m.active_encounter = {"kind": "barrier", "gate": gate, "boss": "", "name": "Gate %d Barrier" % gate, "hp": 1, "max_hp": 1}
			m.cue.emit("barrier", "Gate %d locked! Solve a puzzle to break through!" % gate, m.player)
		"warden":
			m.active_encounter = {"kind": "boss", "gate": gate, "boss": "warden", "name": "Deep Warden", "hp": 3, "max_hp": 3}
			var action := "guards the End Gate" if m.mode == "adventure" else "blocks Gate %d" % gate
			m.cue.emit("boss", "Deep Warden %s! Solve 3 puzzles to defeat it!" % action, m.player)
		"dragon":
			m.active_encounter = {"kind": "boss", "gate": gate, "boss": "dragon", "name": "Ender Dragon", "hp": 4, "max_hp": 4}
			m.cue.emit("boss", "Ender Dragon guards the finish! Solve 4 puzzles to win!", m.player)
