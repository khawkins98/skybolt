extends RefCounted

## Explicit configuration for each playable game mode. Unknown mode IDs fail
## loudly instead of silently falling through into another mode's rules.
const SPECS := {
	"flag": {
		"id": "flag",
		"title": "Capture the Flag",
		"subtitle": "4v4    •    520 m tactical arena",
		"map_caption": "520 m tactical arena",
		"controls_goal": "Bring the red flag home twice! Blast rivals with Left-click or F to stun and drop flags, dash-tackle with Shift or Right-click to snatch flags back, and hide in glowing bushes or behind cover (C to sneak).",
		"controls_pairs": [
			["W A S D", "Run"], ["Mouse", "Look around"],
			["Space", "Jump"], ["L-click / F", "Bolt Blaster"],
			["Shift / R-click", "Dash-tackle"], ["C", "Sneak / Hide"],
			["V / Q", "View / Turn"], ["E / M", "Classroom / Map"],
			["1  2  3", "Choose answer"], ["Esc", "Pause or close"],
		],
		"intro_hint": "Blast or dash-tackle rivals, hide in glowing bushes, and capture two flags!",
		"districts": 3,
		"player_pace": 14.6,
		"has_flags": true,
		"has_rear_view": false,
		"has_minimap": true,
		"has_auto_turn": true,
		"has_records": false,
		"checkpoint_rescue": false,
		"isometric": false,
		"world_style": "arcade_islands",
		"camera_mode": "chase",
		"open_ceilings": false,
	},
	"run": {
		"id": "run",
		"title": "Zombie Run",
		"subtitle": "Overworld • Nether • The End",
		"map_caption": "3.6 km obstacle race",
		"controls_goal": "Race through Overworld, Nether and The End while dodging Creepers and the giant pursuer (Big Zombie, Big Piglin, Ender Dragon). Jump onto floating side sky-blocks for bonus gear, guard your 3 hearts, and solve one puzzle to break out of Sky Jail or free a teammate.",
		"controls_pairs": [
			["W A S D", "Run"], ["Mouse", "Look around"],
			["Space", "Jump"], ["Shift / RMB", "Dash & blast"],
			["V / Q", "View / Turn"], ["Click / F", "Swing tool"],
			["E", "Classroom"], ["M", "World map"],
			["1  2  3", "Choose answer"], ["Esc", "Pause or close"],
		],
		"intro_hint": "Outrun Big Zombie, Big Piglin & Ender Dragon! Leap onto side sky-blocks for gear!",
		"districts": 18,
		"player_pace": 15.0,
		"has_flags": false,
		"has_rear_view": true,
		"has_minimap": false,
		"has_auto_turn": false,
		"has_records": true,
		"checkpoint_rescue": true,
		"isometric": false,
		"world_style": "dungeons",
		"camera_mode": "chase",
		"open_ceilings": false,
	},
	"adventure": {
		"id": "adventure",
		"title": "Adventure Mode",
		"subtitle": "Explore • Fight • Bosses",
		"map_caption": "Explore the valley",
		"controls_goal": "Roam with WASD. Press M and pick a star, then hold Q to walk there. With no pin, Q takes you back to the road. Aim and click to fight or break walls, or right-click to shoot. Solve puzzles to heal and beat bosses!",
		"controls_pairs": [
			["Hold Q", "Follow pin or road"], ["W A S D", "Explore"],
			["Click / F", "Aim & swing"],
			["R / R-click", "Shoot arrows"], ["Shift", "Dodge Roll"],
			["Space", "Jump"], ["V", "Camera Zoom"],
			["E / M", "Classroom / Map"], ["1  2  3", "Choose answer"],
			["Esc", "Pause or close"],
		],
		"intro_hint": "Click to swing   •   Right-click to shoot",
		"districts": 9,
		"player_pace": 12.8,
		"has_flags": false,
		"has_rear_view": false,
		"has_minimap": true,
		"has_auto_turn": false,
		"has_records": true,
		"checkpoint_rescue": true,
		"isometric": true,
		"world_style": "dungeons",
		"camera_mode": "isometric",
		"open_ceilings": true,
	},
}

static func of(id: String) -> Dictionary:
	if SPECS.has(id):
		return SPECS[id]
	push_error("Unknown Skybolt mode: " + id)
	return SPECS["flag"]
