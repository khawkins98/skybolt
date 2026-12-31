extends RefCounted

## Draws a speck of every look in a match behind the loading screen. Graphics
## drivers compile a shader when something first needs it, which would freeze
## play for a moment. Anything that can appear later needs a hidden sample
## under the stage at launch, so looks() can find it.

const SPECK := 0.0001

# Holding one paint per look keeps its compiled shader for the next match.
static var _kept: Dictionary[String, Material] = {}
static var _paint_switches := PackedStringArray()

## Each distinct way of drawing found under a stage, with a node that uses it.
static func looks(stage: Node) -> Dictionary[String, GeometryInstance3D]:
	var found: Dictionary[String, GeometryInstance3D] = {}
	for node: GeometryInstance3D in stage.find_children("*", "GeometryInstance3D", true, false):
		for look in looks_of(node):
			if not found.has(look):
				found[look] = node
	return found

static func looks_of(node: GeometryInstance3D) -> PackedStringArray:
	var names := PackedStringArray()
	var mesh := _mesh_of(node)
	if mesh == null:
		return names
	var how := "one"
	if node is MultiMeshInstance3D:
		how = "batch%d%d" % [int(node.multimesh.use_colors), int(node.multimesh.use_custom_data)]
	if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		how += "+shadow"
	for i in mesh.get_surface_count():
		var shape: String = str(mesh.surface_get_format(i)) if mesh is ArrayMesh else ("strip" if mesh is ImmediateMesh else "primitive")
		names.append("%s %s %s" % [how, shape, _paint_name(_paint_of(node, mesh, i))])
	return names

## Put the specks in front of each camera. Free the returned trays once drawn.
## Shaders that move vertices can enlarge a speck, so cover the views meanwhile.
static func rehearse(stage: Node3D, cameras: Array[Camera3D], local_lights := true) -> Array[Node3D]:
	var nodes: Dictionary[GeometryInstance3D, bool] = {}
	var found := looks(stage)
	for look in found:
		var node := found[look]
		nodes[node] = true
		if not _kept.has(look):
			_kept[look] = _paint_of(node, _mesh_of(node), looks_of(node).find(look))
	var trays: Array[Node3D] = []
	for camera in cameras:
		var tray := Node3D.new()
		tray.position.z = -3.0
		# Compile the extra lighting variant only where local lamps can
		# actually reach the player. The maze uses a single directional sun.
		var samples := [-0.5]
		if local_lights:
			var lamp := OmniLight3D.new()
			lamp.omni_range = 0.3
			lamp.position.x = 0.5
			tray.add_child(lamp)
			samples.append(0.5)
		for node in nodes:
			for x in samples:
				var speck := _speck(node)
				speck.position.x = x
				speck.scale = Vector3.ONE * SPECK
				tray.add_child(speck)
		camera.add_child(tray)
		trays.append(tray)
	return trays

static func _speck(node: GeometryInstance3D) -> GeometryInstance3D:
	var speck: GeometryInstance3D
	if node is MultiMeshInstance3D:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = node.multimesh.use_colors
		batch.use_custom_data = node.multimesh.use_custom_data
		batch.mesh = node.multimesh.mesh
		batch.instance_count = 1
		batch.set_instance_transform(0, Transform3D.IDENTITY)
		speck = MultiMeshInstance3D.new()
		speck.multimesh = batch
	else:
		speck = MeshInstance3D.new()
		speck.mesh = node.mesh
		for i in node.get_surface_override_material_count():
			speck.set_surface_override_material(i, node.get_surface_override_material(i))
	speck.material_override = node.material_override
	speck.cast_shadow = node.cast_shadow
	return speck

static func _mesh_of(node: GeometryInstance3D) -> Mesh:
	if node is MultiMeshInstance3D:
		return node.multimesh.mesh if node.multimesh else null
	return node.mesh if node is MeshInstance3D else null

static func _paint_of(node: GeometryInstance3D, mesh: Mesh, surface: int) -> Material:
	if node.material_override:
		return node.material_override
	if node is MeshInstance3D and node.get_surface_override_material(surface):
		return node.get_surface_override_material(surface)
	return mesh.surface_get_material(surface)

# Standard materials share a shader when all their switches match.
static func _paint_name(paint: Material) -> String:
	if paint is ShaderMaterial:
		return paint.shader.resource_path if paint.shader.resource_path else str(paint.shader.get_rid().get_id())
	if paint is not BaseMaterial3D:
		return "none"
	if _paint_switches.is_empty():
		for entry in paint.get_property_list():
			if entry.type in [TYPE_BOOL, TYPE_INT] and entry.usage & PROPERTY_USAGE_STORAGE:
				_paint_switches.append(entry.name)
	var values := PackedStringArray()
	for switch in _paint_switches:
		values.append(str(int(paint.get(switch))))
	return "standard" + ",".join(values)
