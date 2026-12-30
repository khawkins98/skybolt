extends SceneTree

## Rendering should retain every visible pickup in either view while avoiding
## duplicate geometry. No frame-rate assertions depend on the host machine.
const Actors = preload("res://actors.gd")
const Bosses = preload("res://bosses.gd")
const Match = preload("res://match.gd")
const Track = preload("res://track.gd")
const Geometry = preload("res://actors/geometry.gd")

var checks := 0
var errors := 0

func _init() -> void:
	call_deferred("_exercise")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(message)

func _exercise() -> void:
	_geometry()
	_pickups()
	_barriers_without_bosses()
	print("Skybolt actors: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _barriers_without_bosses() -> void:
	var track := Track.new("run", 1248)
	var sim := Match.new(track)
	var view := Bosses.new()
	view.build(track, false)
	view.update(0.0, sim)
	check(view._warden == null and view._dragon == null, "A race without bosses omits both models")
	for gate in Track.BARRIER_GATES:
		check(view._barriers[gate].node.visible, "A locked barrier is visible without bosses")
		sim.unlocked_gates[gate] = true
		view.update(0.0, sim)
		check(not view._barriers[gate].node.visible, "The barrier clears when unlocked")
	view.free()

func _geometry() -> void:
	var shape := Geometry.new()
	shape.box(Vector3.ZERO, Vector3.ONE, Color.BLUE)
	shape.box(Vector3.RIGHT * 2.0, Vector3.ONE, Color.GREEN, 0.12)
	shape.disc(Vector3.LEFT * 2.0, 0.4, 0.1, Color.GOLD)
	# Count each directed edge. Matching opposites verify seams, winding
	# and the index offset when appending parts to an existing mesh.
	var edges := {}
	for i in range(0, shape.indices.size(), 3):
		for j in 3:
			var a := shape.indices[i + j]
			var b := shape.indices[i + (j + 1) % 3]
			if shape.vertices[a] == shape.vertices[b] or edges.has(Vector2i(a, b)):
				check(false, "Duplicate edge or collapsed disc cap")
				return
			edges[Vector2i(a, b)] = true
	for edge: Vector2i in edges:
		if not edges.has(Vector2i(edge.y, edge.x)):
			check(false, "Open seam in a rounded box or disc at %s" % edge)
			return
	check(edges.size() == shape.indices.size(), "Every triangle edge is paired")

func _pickups() -> void:
	var camera := Camera3D.new()
	var other := Camera3D.new()
	root.add_child(camera)
	root.add_child(other)
	other.rotation.y = PI
	var sim := Match.new(Track.new("adventure", 1248))
	sim.runners.resize(1)
	sim.stars.clear()
	var edge_y := 12.0 / camera.get_camera_projection().y.y + 0.1
	for point in [Vector3(0, 0, -12), Vector3(0, 0, 12), Vector3(120, 0, 0), Vector3(0, edge_y, -12)]:
		sim.stars.append({"pos": point, "taken": false, "bonus": true})
	sim.items.clear()
	for z in [-10, -190, -1250]:
		sim.items.append({"pos": Vector3(0, 0, z), "taken": false, "kind": "turbo"})
	var party := Actors.new()
	root.add_child(party)
	party.extra_camera = other
	party.build(sim, 0)
	party.update(0.016, camera, false)
	check(party._coins.visible_instance_count == 3, "Include both views and the edge, omit the offscreen coin")
	sim.stars[1].taken = true
	party.update(0.016, camera, false)
	check(party._coins.visible_instance_count == 2, "Remove the collected coin")
	for z in [0, -35, -80, -1250, 0]:
		camera.position.z = z
		party.update(0.016, camera, false)
		for i in sim.items.size():
			var expected := camera.position.distance_to(sim.items[i].pos) < 160.0
			check(party._item_nodes[i].visible == expected, "Item visibility after moving to z=%s" % z)
	sim.items[0].taken = true
	party.update(0.016, camera, false)
	check(not party._item_nodes[0].visible, "Hide collected items without moving the camera")
	sim.items[0].taken = false
	party.update(0.016, camera, false)
	check(party._item_nodes[0].visible, "Restore respawned items without moving the camera")
	party.free()
	other.free()
	camera.free()
