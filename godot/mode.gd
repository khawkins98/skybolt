extends RefCounted

## Explicit configuration for each playable game mode. Unknown mode IDs fail
## loudly instead of silently falling through into another mode's rules.
const SPECS := {
	"flag": {
		"id": "flag",
		"title": "Capture the Flag",
		"subtitle": "4v4    •    800 m tactical arena",
		"map_caption": "800 m tactical arena",
		"controls_goal": "Bring the red flag home twice! Blast rivals with Left-click or F, dash-tackle with Shift or Right-click, and hide in glowing bushes or behind cover (C to sneak).",
		"controls_pairs": [
			["W A S D", "Run"], ["Mouse", "Look around"],
			["Space", "Jump"], ["L-click / F", "Bolt Blaster"],
			["Shift / R-click", "Dash-tackle"], ["C", "Sneak / Hide"],
			["V / Q", "View / Turn"], ["E / M", "Classroom / Map"],
			["1  2  3", "Choose answer"], ["Esc", "Pause or close"],
		],
		"intro_hint": "Blast or dash-tackle rivals, hide in glowing bushes, and capture two flags!",
		"districts": 4,
		"player_pace": 14.6,
		"has_flags": true,
		"has_rear_view": false,
		"has_minimap": true,
		"has_auto_turn": true,
		"has_records": false,
		"checkpoint_rescue": false,
	},
	"run": {
		"id": "run",
		"title": "Zombie Run",
		"subtitle": "18 districts    •    3.6 km course",
		"map_caption": "3.6 km obstacle race",
		"controls_goal": "Jump obstacles, blast zombies with Dash or pickups, and break gate barriers and bosses. Solve one puzzle to break out of Sky Jail or free a teammate.",
		"controls_pairs": [
			["W A S D", "Run"], ["Mouse", "Look around"],
			["Space", "Jump"], ["Shift / click", "Dash & blast"],
			["V", "Change view"], ["Q", "Turn around"],
			["E", "Classroom"], ["M", "World map"],
			["1  2  3", "Choose answer"], ["Esc", "Pause or close"],
		],
		"intro_hint": "Get through all 18 districts. Every gate saves your place.",
		"districts": 18,
		"player_pace": 15.0,
		"has_flags": false,
		"has_rear_view": true,
		"has_minimap": false,
		"has_auto_turn": false,
		"has_records": true,
		"checkpoint_rescue": true,
	},
}

static func is_valid(id: String) -> bool:
	return SPECS.has(id)

static func of(id: String) -> Dictionary:
	if SPECS.has(id):
		return SPECS[id]
	push_error("Unknown Skybolt mode: " + id)
	return SPECS["flag"]
