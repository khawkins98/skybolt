extends SceneTree

## Exercise native queries across edits while two matches share the same Track.
const Track = preload("res://track.gd")
const Match = preload("res://match.gd")

var checks := 0
var failures := 0

func _init() -> void:
	var track := Track.new("flag", 1248)
	var old_index := _shared_map(track)
	check(old_index.get_ref() == null, "A shared track releases the previous match's spatial index")
	_course_edges()
	print("Skybolt spatial: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _shared_map(track: Track) -> WeakRef:
	var first := Match.new(track)
	var second := Match.new(track)
	var origin := Vector2(0, -6)
	var end := Vector2(0, -10)
	var ground := track.height_at(0, -8)
	for game: Match in [first, second]:
		game.player.reset_to(track.ground(origin.x, origin.y))
		check(game._can_enter(game.player, 0, -8) and game._has_los(origin, end), "Open before adding a wall")

	# Both adjacent rows must see a footprint added after the initial build.
	track._block(0, -8, 1, 0.2, 4, "wall")
	var id: int = track.blocks.back().id
	check(not first._can_enter(first.player, 0, -7.9), "The nearer edge blocks movement")
	check(not second._can_enter(second.player, 0, -8.1), "The far edge blocks movement in the other match")
	check(not first._has_los(origin, end), "The new wall cuts off sight")
	check(first._has_los(origin, end, ground + 5, ground + 4), "The wall leaves an opening above")

	first.smashed_blocks[id] = true
	var replay := Match.new(track)
	check(not replay._can_enter(replay.player, 0, -8), "A fresh replay sees the new wall even after mining it")
	check(first._can_enter(first.player, 0, -8) and first._has_los(origin, end), "Mining opens both movement and aim")
	check(not second._has_los(origin, end), "Another match still has its own wall")
	first.smashed_blocks.clear()
	check(not first._can_enter(first.player, 0, -8), "Restoring the original layout restores collision")

	return weakref(first._spatial)

func _course_edges() -> void:
	var race := Match.new(Track.new("run", 1248))
	var p := race.player
	check(not race._can_enter(p, 20, -200), "Rookie protection catches a gap while walking")
	p.air = 0.1
	check(race._can_enter(p, 20, -200), "Rookie players can jump across a gap")
	p.air = 0.0
	race.easy = false
	check(race._can_enter(p, 20, -200), "Experienced players can walk off an edge")

	var adventure := Match.new(Track.new("adventure", 1248))
	var zombie := adventure.runners[4]
	check(zombie.zombie and not adventure._can_enter(zombie, 0, -40), "Camp keeps pursuing monsters outside")
	check(adventure._can_enter(adventure.player, 0, -40), "Camp entrance is open to the player")
