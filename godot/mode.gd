extends RefCounted

const CHECKPOINT_SPACING := 200.0

## Adventure follows this order. Each "overworld" slot draws a different
## seeded theme. A camp has a scout tip. Dungeons place two supplies along
## the safe road, one on the trail and one in the Treasure Wing.
## Landmarks are in grove, hamlet, ruins, lookout order.
const ADVENTURE_ZONES := [
	{
		"kind": "village", "name": "Oakhearth Village",
		"scout_tip": "Try Willow Woods or Honey Lane! Press M, pick a star and hold Q to walk there. You can also wander off the paths with WASD.",
		"landmarks": ["Willow Woods", "Honey Lane", "Moss Garden", "Windmill Hill"],
	},
	{
		"kind": "overworld",
		"supplies": ["quiver", "aegis", "quiver", "turbo"],
		"landmarks": ["Foxglove Wood", "Brookside", "Lost Chapel", "Pine Watch"],
	},
	{
		"kind": "overworld",
		"supplies": ["turbo", "forge", "forge", "key"],
		"landmarks": ["Fern Hollow", "Acorn Row", "Ivy Court", "High Beacon"],
	},
	{
		"kind": "nether", "name": "Emberwatch Camp",
		"scout_tip": "Welcome to The Nether! Watch for Big Piglin guarding the basalt rooms — upgrade Sword & Armor to cleave right through!",
		"landmarks": ["Cinder Grove", "Coalbend", "Red Kilns", "Ember Peak"],
	},
	{
		"kind": "nether", "name": "Crimson Wastes",
		"supplies": ["aegis", "key", "quiver", "forge"],
		"landmarks": ["Lantern Woods", "Copper Row", "Old Foundry", "Fire Watch"],
	},
	{
		"kind": "nether", "name": "Blaze Fortress",
		"supplies": ["forge", "turbo", "turbo", "aegis"],
		"landmarks": ["Ashwood", "Forge Lane", "Sunken Hall", "Flame Spire"],
	},
	{
		"kind": "end", "name": "Starlight Sanctuary",
		"scout_tip": "Final stage: The End! Raid the obsidian wings for shields and gold before facing Deep Warden and Ender Dragon!",
		"landmarks": ["Moonlit Grove", "Star Market", "Echo Court", "Sky Watch"],
	},
	{
		"kind": "end", "name": "Obsidian Spires",
		"supplies": ["quiver", "aegis", "forge", "key"],
		"landmarks": ["Violet Wood", "Opal Lane", "Broken Arch", "North Star"],
	},
	{
		"kind": "end", "name": "Dragon's Roost",
		"supplies": ["key", "quiver", "quiver", "turbo"],
		"landmarks": ["Dusk Grove", "Last Haven", "Dragon Court", "Dawn Beacon"],
	},
]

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
		"explore_subtitle": "Explore  •  %.1f km quest" % (len(ADVENTURE_ZONES) * CHECKPOINT_SPACING / 1000.0),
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
		"districts": len(ADVENTURE_ZONES),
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
	"halls": {
		"id": "halls",
		"title": "Turning Halls",
		"subtitle": "Solo  •  A maze of puzzle doors",
		"map_caption": "Solo puzzle maze",
		"controls_goal": "Pick any door and try its puzzle. Each answer turns the maze. Each puzzle you solve brings you closer to daylight.",
		"controls_pairs": [
			["W A S D", "Move"], ["Mouse", "Look around"],
			["E / F / Click", "Try a door"], ["1  2  3", "Choose answer"],
			["Hold Q", "Follow the trail"], ["M", "Show the trail"],
			["Space", "Jump"], ["V", "Switch view"],
			["B", "Explore picture"], ["Esc", "Pause or close"],
		],
		"intro_hint": "Pick a door. Help the moths find daylight.",
		"districts": 1,
		"player_pace": 7.0,
		"has_flags": false,
		"has_rear_view": false,
		"has_minimap": false,
		"has_auto_turn": false,
		"has_bosses": false,
		"checkpoint_rescue": false,
		"isometric": false,
		"world_style": "halls",
		"open_ceilings": false,
	},
}

static func of(id: String) -> Dictionary:
	if SPECS.has(id):
		return SPECS[id]
	push_error("Unknown Skybolt mode: " + id)
	return {}
