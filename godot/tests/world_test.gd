extends SceneTree

## Compare the terrain queue one job at a time against synchronous travel.
## A deliberately expired deadline makes the test independent of CPU speed.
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
	for mode in ["adventure", "run", "flag"]:
		var track := Track.new(mode, 1248)
		var world := World.new()
		root.add_child(world)
		world.set_process(false)
		world.build(track)
		var district: float = track.zones[2].z
		var start := track.base_z - 8.0 if mode == "flag" else 0.0
		# Approach the third district in walking steps so scenery is queued.
		for i in range(1, 15):
			world.focus_on(Vector3(0, 0, start - 10.0 * i))
			if not world._work.is_empty():
				break
		_check(not world._work.is_empty() and world._active.has(district), mode + " queues the next district")
		var section: Node3D = world._active[district]
		var uploads := 0
		while not world._work.is_empty():
			var count := section.get_child_count()
			world._drain(1)
			if section.get_child_count() > count and section.get_child(-1) is MultiMeshInstance3D:
				uploads += 1
		_check(uploads > 1, mode + " can spread uploads across frames")
		var streamed := _geometry(world._active[district])
		# Return to the start, then jump to the same district in one step.
		world.focus_on(Vector3(0, 0, start + 60.0))
		_check(not world._active.has(district), mode + " releases distant scenery")
		world.focus_on(Vector3(0, 0, district))
		_check(world._work.is_empty(), mode + " completes a fast travel immediately")
		_check(not streamed.is_empty() and streamed == _geometry(world._active[district]),
				mode + " preserves mesh counts and order when streaming")
		world.queue_free()
		await process_frame
	print("Skybolt terrain: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _geometry(district: Node3D) -> Array[int]:
	var result: Array[int] = []
	for node in district.find_children("*", "MultiMeshInstance3D", true, false):
		result.append(node.multimesh.instance_count)
	return result
