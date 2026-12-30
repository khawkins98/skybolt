extends RefCounted

## Explicit configuration for each playable game mode. Unknown mode IDs fail
## loudly instead of silently falling through into another mode's rules.
const SPECS := {
	"flag": {
		"id": "flag",
		"title": "Capture the Flag",
		"subtitle": "4v4    •    520 m tactical arena",
		"explore_subtitle": "Explore  •  520 m arena",
		"map_caption": "520 m tactical arena",
		"controls_goal": "Bring the red flag home twice! You have 3 lives. Lose them all and you start again at the castle without your gear. Climb the little mountains for a sword, a bow or a shield, and eat food to heal. Blast rivals to make them drop a flag, or hide in glowing bushes.",
		"controls_pairs": [
			["W A S D", "Run"], ["Mouse", "Look around"],
			["Space", "Jump"], ["L-click / F", "Bolt Blaster"],
			["Shift / R-click", "Dash-tackle"], ["C", "Sneak / Hide"],
			["R", "Shoot your bow"], ["V / Q", "View / Turn"],
			["E / M", "Classroom / Map"], ["Esc", "Pause or close"],
		],
		"intro_hint": "Climb the mountains for a sword and bow, then capture two flags!",
		"districts": 3,
		"player_pace": 14.6,
		"has_flags": true,
		"has_rear_view": false,
		"has_minimap": true,
		"has_auto_turn": true,
		"has_bosses": false,
		"checkpoint_rescue": false,
		"isometric": false,
		"world_style": "arcade_islands",
		"open_ceilings": false,
	},
	"run": {
		"id": "run",
		"title": "Zombie Run",
		"subtitle": "Overworld • Nether • The End",
		"explore_subtitle": "Explore  •  3.6 km course",
		"map_caption": "3.6 km obstacle race",
		"controls_goal": "Race Pip, Nova and Jet through the Overworld, the Nether and the End. Everyone has 3 hearts. Swing at rivals and monsters, dodge anything that swings at you, and eat food to heal. When the giant catches up, enjoy the view: you keep running by yourself!",
		"controls_pairs": [
			["W A S D", "Run"], ["Mouse", "Look around"],
			["Space", "Jump"], ["Shift / RMB", "Dash & blast"],
			["V / Q", "View / Turn"], ["Click / F", "Swing or throw fire"],
			["E", "Classroom"], ["M", "World map"],
			["1  2  3", "Choose answer"], ["Esc", "Pause or close"],
		],
		"intro_hint": "Race Pip, Nova and Jet! Click to swing, and grab food to heal!",
		"districts": 18,
		"player_pace": 15.0,
		"has_flags": false,
		"has_rear_view": true,
		"has_minimap": false,
		"has_auto_turn": false,
		"has_bosses": true,
		"checkpoint_rescue": true,
		"isometric": false,
		"world_style": "dungeons",
		"open_ceilings": false,
	},
	"adventure": {
		"id": "adventure",
		"title": "Adventure Mode",
		"subtitle": "Explore • Fight • Bosses",
		"explore_subtitle": "Explore  •  1.8 km quest",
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
		"has_bosses": true,
		"checkpoint_rescue": true,
		"isometric": true,
		"world_style": "dungeons",
		"open_ceilings": true,
	},
}

static func of(id: String) -> Dictionary:
	if SPECS.has(id):
		return SPECS[id]
	push_error("Unknown Skybolt mode: " + id)
	return {}
