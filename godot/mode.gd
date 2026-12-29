extends RefCounted

## Explicit configuration for each playable game mode. Unknown mode IDs fail
## loudly instead of silently falling through into another mode's rules.
const SPECS := {
	"flag": {
		"id": "flag",
		"title": "Capture the Flag",
		"subtitle": "4v4    •    1.6 km between bases",
		"map_caption": "1.6 km between flags",
		"controls_goal": "Bring the red flag home to blue twice. Touch a rival on your half to tag them. Guard the runner when a teammate has the flag.",
		"intro_hint": "First team to bring two flags home wins.",
		"districts": 8,
		"player_pace": 16.8,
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
		"controls_goal": "Jump obstacles and outrun the pack to the finish. Bumps give you a bounce and a head start.",
		"intro_hint": "Get through all 18 districts. Every gate saves your place.",
		"districts": 18,
		"player_pace": 18.0,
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
