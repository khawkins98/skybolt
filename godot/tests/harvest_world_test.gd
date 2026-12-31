extends SceneTree

## Check both seeded ore progression and the lifetime of batched scenery.
const Track = preload("res://track.gd")
const World = preload("res://world.gd")
const Journal = preload("res://journal.gd")
const Match = preload("res://match.gd")
var checks := 0
var errors := 0

func _initialize() -> void:
	Journal.save_path = "user://harvest_test_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	call_deferred("_exercise")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _exercise() -> void:
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.action("muted")
	app.mode = "adventure"
	app.prefs.route = 1248
	app.preview()
	await app.launch()
	var track: Track = app.track
	_deposits(track)
	_deposits(Track.new("adventure", 1))
	_patrol_spawn(track)
	var tree := _near_spawn(track, "tree")
	var rock := _near_spawn(track, "rubble")
	_check(not tree.is_empty() and not rock.is_empty(), "A tree and a stone are visible at the first crossroads")
	if not tree.is_empty() and not rock.is_empty():
		_streaming(app.arena, tree, rock)
		_clearance(app, rock)
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(Journal.save_path)
	print("Skybolt harvest scenery: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _patrol_spawn(track: Track) -> void:
	var m := Match.new(track, false)
	m.teleport(-5.0, -270.0)
	var tree := m.workshop.target(m, Vector2.LEFT)
	_check(tree.get("kind") == "tree", "A tree stands on the patrol's spawn point")
	if tree.is_empty():
		return
	# On Standard, the first Adventure patrol respawns 68 metres ahead.
	var patrol := m.runners[4]
	var ground := track.ground(tree.x, tree.z)
	m.teleport(0.0, tree.z + 68.0)
	patrol.pos.y = -60.0
	m.tick(Match.STEP, Vector2.ZERO, false, false)
	_check(patrol.pos.y > ground.y, "The patrol respawns above the standing tree")
	m.teleport(-5.0, tree.z)
	m.player.pickaxe_tier = 2
	m.workshop.strike(m, tree)
	m.teleport(0.0, tree.z + 68.0)
	patrol.pos.y = -60.0
	m.tick(Match.STEP, Vector2.ZERO, false, false)
	_check(patrol.pos.is_equal_approx(ground), "The patrol lands on the ground after the tree is felled")

func _clearance(app, rock: Dictionary) -> void:
	var m: Match = app.sim
	var world: World = app.arena
	m.teleport(4.0, rock.z)
	m.player.pickaxe_tier = 2
	m.workshop.strike(m, rock)
	app._show_breaks()
	_check(world._builder._parts.has(rock.id), "A distant rock waits for the pickaxe to land")
	for frame in ceili(m.player.swing / Match.STEP):
		m.tick(Match.STEP, Vector2.RIGHT, false, false)
		app._show_breaks()
		if m._inside(m.player.pos.x, m.player.pos.z, rock):
			break
	_check(m._inside(m.player.pos.x, m.player.pos.z, rock) and m.player.swing_progress() < app.ToolMotion.PICK_CONTACT, "Running reaches the opening during the swing")
	_check(not world._builder._parts.has(rock.id) and app._mine_impact.is_empty(), "Remove the rock before the runner passes through it")

func _near_spawn(track: Track, kind: String) -> Dictionary:
	for block in track.blocks:
		if block.kind == kind and Vector2(block.x, block.z + 30.0).length() < 9.0:
			return block
	return {}

func _deposits(track: Track) -> void:
	for zone in track.zones.size():
		var found := {}
		for block in track.blocks:
			if track.zone_index(block.z) != zone or not block.has("resource"):
				continue
			found[block.resource] = true
		_check(found.has("wood") and found.has("stone"), "District %d provides both starter materials" % zone)
		_check(found.has("copper") == (zone >= 1), "Copper starts in the second district")
		_check(found.has("iron") == (zone >= 3), "Iron starts in the fourth district")

func _streaming(world: World, tree: Dictionary, rock: Dictionary) -> void:
	var builder := world._builder
	world.focus_on(Vector3(0, 0, -30))
	_check(builder._parts.has(tree.id) and builder._parts.has(rock.id), "Both starter props own removable geometry")
	world.focus_harvest(tree)
	world.hit_harvest(tree)
	world._process(0.1)
	var broken := {tree.id: true}
	world.sync_smashed(broken)
	world.focus_harvest({})
	world._process(0.5)
	_check(not builder._parts.has(tree.id) and builder._parts.has(rock.id), "Removing a tree leaves its neighbours")
	# Approach a new district in small steps and break a vein mid-build.
	var ore: Dictionary
	for block in world._track.blocks:
		if block.z == -424.0 and block.get("resource", "") == "copper":
			ore = block
	_check(not ore.is_empty(), "A roadside vein waits inside the third district")
	if not ore.is_empty():
		for i in range(4, 12):
			world.focus_on(Vector3(0, 0, -i * 10))
		_check(not world._work.is_empty(), "The third district is queued")
		broken[ore.id] = true
		world.sync_smashed(broken)
		world._drain()
		_check(not builder._parts.has(ore.id), "The upload cannot revive a broken vein")
	world.focus_on(Vector3(0, 0, -900))
	_check(not builder._parts.has(rock.id), "Unloaded districts release their mesh references")
	world.focus_on(Vector3(0, 0, -30))
	_check(not builder._parts.has(tree.id) and builder._parts.has(rock.id), "The tree stays gone on a return visit")
