extends SubViewport

## Isolated 3D studio turntable for live try-on previews inside the Outfit Store.
const Kit = preload("res://actors/kit.gd")
const Rig = preload("res://actors/rig.gd")
const Runner = preload("res://runner.gd")

var rig: Rig
var yaw := 0.30
var target_yaw := 0.30
var _root: Node3D
var _camera: Camera3D
var _time := 0.0
var _member_id := -1
var _scarf_index := -1
var _skin_index := -1
var _gear := {"outfit": 0, "hat": 0, "cape": 0}


func _init() -> void:
	own_world_3d = true
	transparent_bg = false
	size = Vector2i(436, 392)
	msaa_3d = Viewport.MSAA_2X
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func _ready() -> void:
	_root = Node3D.new()
	add_child(_root)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0b2458")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("86b3f7")
	env.ambient_light_energy = 0.78
	env_node.environment = env
	_root.add_child(env_node)

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color("fff6e0")
	key_light.light_energy = 1.35
	key_light.transform = Transform3D(Basis.looking_at(Vector3(-0.62, -0.78, 0.85).normalized(), Vector3.UP), Vector3(3.2, 4.4, -4.2))
	_root.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color("7ae8ff")
	rim_light.light_energy = 0.78
	rim_light.transform = Transform3D(Basis.looking_at(Vector3(0.68, -0.35, -0.72).normalized(), Vector3.UP), Vector3(-3.4, 2.8, 3.6))
	_root.add_child(rim_light)

	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 1.04
	base_mesh.bottom_radius = 1.18
	base_mesh.height = 0.18
	base_mesh.radial_segments = 32
	base.mesh = base_mesh
	base.position = Vector3(0.0, -0.11, 0.0)
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color("0c2352")
	base_mat.roughness = 0.42
	base_mat.metallic = 0.25
	base.material_override = base_mat
	_root.add_child(base)

	var ring := MeshInstance3D.new()
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 1.07
	ring_mesh.bottom_radius = 1.07
	ring_mesh.height = 0.035
	ring_mesh.radial_segments = 32
	ring.mesh = ring_mesh
	ring.position = Vector3(0.0, -0.025, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color("228ce8")
	ring_mat.emission_enabled = true
	ring_mat.emission = Color("228ce8")
	ring_mat.emission_energy_multiplier = 0.72
	ring_mat.roughness = 0.26
	ring.material_override = ring_mat
	_root.add_child(ring)

	_camera = Camera3D.new()
	_camera.fov = 41.0
	_camera.near = 0.1
	_camera.far = 40.0
	var cam_pos := Vector3(0.0, 1.66, -5.35)
	_camera.transform = Transform3D(Basis.looking_at((Vector3(0.0, 1.32, 0.0) - cam_pos).normalized(), Vector3.UP), cam_pos)
	_root.add_child(_camera)
	_camera.current = true


func set_active(active: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED


func show_member(member_id: int, scarf_index: int, skin_index: int, gear: Dictionary) -> void:
	if _root == null:
		return
	var clamped_id := clampi(member_id, 0, 3)
	var effective_skin := skin_index if clamped_id == 0 else -1
	var need_rebuild := rig == null or clamped_id != _member_id or (clamped_id == 0 and (scarf_index != _scarf_index or effective_skin != _skin_index))
	_gear = {
		"outfit": clampi(int(gear.get("outfit", 0)), 0, Kit.OUTFITS.size() - 1),
		"hat": clampi(int(gear.get("hat", 0)), 0, Kit.HATS.size() - 1),
		"cape": clampi(int(gear.get("cape", 0)), 0, Kit.CAPES.size() - 1),
	}
	if need_rebuild:
		if rig:
			rig.queue_free()
		_member_id = clamped_id
		_scarf_index = scarf_index
		_skin_index = effective_skin
		var actor := Runner.new(clamped_id)
		var kit: Kit
		if clamped_id == 0:
			kit = Kit.new(1, false, Kit.SCARVES[posmod(scarf_index, Kit.SCARVES.size())], skin_index, 0)
		else:
			kit = Kit.new(1, false, Color("35d8e8"), -1, clamped_id)
		rig = Rig.new()
		_root.add_child(rig)
		rig.build(actor, kit, _gear)
	else:
		rig.apply_gear(_gear)
	rig.pose_preview(_time, yaw)


func face_back(back: bool) -> void:
	target_yaw = (PI - 0.36) if back else 0.30


func spin_by(delta: float) -> void:
	target_yaw += delta


func step(dt: float) -> void:
	_time += dt
	yaw = lerpf(yaw, target_yaw, 1.0 - exp(-10.0 * dt))
	if rig:
		rig.pose_preview(_time, yaw + 0.05 * sin(_time * 1.1))
