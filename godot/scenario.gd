extends RefCounted

## One selection for one launch. Play again starts a fresh instance.
## A variant can reuse a mode's course and rules without becoming a new mode.
const Mode = preload("mode.gd")
const Track = preload("track.gd")
const Match = preload("match.gd")
const BOSS_BATTLE := "boss_battle"

var id: String
var free_roam: bool
var boss_rush: bool:
	get: return id == BOSS_BATTLE
var mode: String:
	get: return "run" if boss_rush else id

func _init(selection: String, roam: bool) -> void:
	id = selection
	free_roam = roam and not boss_rush

func start(course: Track, rookie: bool) -> Match:
	assert(course.mode == mode)
	var sim := Match.new(course, rookie)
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

## The bare world number and adv_ prefix are existing save keys.
func record_key(route: int) -> String:
	var format: String = Mode.of(mode).record_format
	if free_roam or boss_rush or format.is_empty():
		return ""
	return format % route

class Result:
	var coins := 0
	var tokens := 0
	var record_key := ""

## Compute the payout without writing to the player's profile.
func score(sim: Match) -> Result:
	var result := Result.new()
	result.coins = sim.coins + 2 * sim.tags + 5 * sim.player.score
	if not free_roam:
		result.coins += 10
		result.tokens = sim.spec.round_tokens
		result.record_key = record_key(sim.track.variant)
		if not boss_rush and sim.caught == 0:
			result.coins += sim.spec.uncaught_bonus
	return result
