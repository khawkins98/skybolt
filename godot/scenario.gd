extends RefCounted

## One selection for one launch. Play again starts a fresh instance.
## A variant can reuse a mode's course and rules without becoming a new mode.
const Track = preload("track.gd")
const Match = preload("match.gd")
const BOSS_BATTLE := "boss_battle"

var id: String
var rules: SkyboltRules
var mode: String
var free_roam: bool
var boss_rush: bool

func _init(selection: String, roam: bool) -> void:
	id = selection
	rules = SkyboltRules.choose(id, roam)
	if rules:
		mode = rules.mode()
		free_roam = rules.free_roam()
		boss_rush = rules.boss_rush()

func start(course: Track, rookie: bool) -> Match:
	assert(course.mode == mode)
	var sim := Match.new(course, rookie, rules)
	if free_roam:
		sim.explore = true
		sim.runners.resize(1)
	elif boss_rush:
		sim.boss_rush = true
		sim.player.armor_tier = 3
		sim.player.armor_plates = 3
		for gate in Track.BARRIER_GATES:
			sim.unlocked_gates[gate] = true
		_stage_boss(sim, course.warden_gate(), 46.0, 18.0)
	return sim

## Return true when the camera needs to follow a move to the next fight.
func after_boss(sim: Match, defeated: String) -> bool:
	if not boss_rush or defeated != "warden":
		return false
	_stage_boss(sim, sim.track.finish_gate(), 54.0, 22.0)
	return true

func _stage_boss(sim: Match, gate: int, approach: float, clearance: float) -> void:
	var start_z := sim.track.gate_z(gate) + approach
	sim.checkpoint = gate - 1
	sim.teleport(0.0, start_z)
	for i in range(1, 4):
		sim.runners[i].reset_to(sim.track.safe_point(start_z + 4.0 + i))
	sim.push_zombies_back(clearance)

## Persistence belongs to the controller, including applying the result only once.
func score(sim: Match) -> Dictionary:
	return rules.score(sim.track.variant, sim.coins, sim.tags, sim.player.score, sim.caught)
