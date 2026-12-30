extends SceneTree

## Check both seeded ore progression and the lifetime of batched scenery.
const Track = preload("res://track.gd")
const World = preload("res://world.gd")
var checks := 0
var errors := 0

func _initialize() -> void:
	call_deferred("_exercise")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _exercise() -> void:
	var track := Track.new("adventure", 1248)
	_deposits(track)
	_deposits(Track.new("adventure", 1))
	var world := World.new()
	root.add_child(world)
	world.set_process(false)
	world.build(track)
	var tree := _near_spawn(track, "tree")
	var rock := _near_spawn(track, "rubble")
	_check(not tree.is_empty() and not rock.is_empty(), "A tree and a stone are visible at the first crossroads")
	if not tree.is_empty() and not rock.is_empty():
		_streaming(world, tree, rock)
	world.queue_free()
	await process_frame
	print("Skybolt harvest scenery: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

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
