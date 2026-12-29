extends SceneTree

## Renders all 16 Outfit Store item thumbnails directly from Skybolt's 3D Kit meshes
## so every store card matches the equipped 3D character gear 1-to-1.
const Kit = preload("res://actors/kit.gd")
const ShapeBuilder = preload("res://actors/geometry.gd")
const PAINT = preload("res://actors/paint.gdshader")

var out_dir := OS.get_environment("STORE_TILE_DIR") if OS.get_environment("STORE_TILE_DIR") != "" else ProjectSettings.globalize_path("res://..").path_join(".store_tiles")

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("render_all")

func _mannequin_mesh(tint: Color) -> ArrayMesh:
	var g := ShapeBuilder.new()
	g.box(Vector3.ZERO, Vector3(.66, .59, .46), tint, .074, .42)
	g.box(Vector3(0, -.254, 0), Vector3(.68, .115, .482), Kit.NAVY, .05, .36)
	g.box(Vector3(0, .07, -.236), Vector3(.40, .26, .08), Color("0a1c42"), .03, .38)
	g.box(Vector3(0, -.44, 0), Vector3(.12, .28, .12), Color("283e63"), .02, .28)
	g.disc(Vector3(0, -.58, 0), .28, .06, Color("17315c"), Vector3(PI * .5, 0, 0), .28, 0, 20)
	return g.bake()

func _classic_bust(mat: ShaderMaterial) -> Node3D:
	var node := Node3D.new()
	var k := Kit.new(1, false, Kit.GOLD, 0, 0)
	var torso := k.make(node, &"body", Vector3.ZERO, mat)
	var stand_g := ShapeBuilder.new()
	stand_g.box(Vector3(0, -.44, 0), Vector3(.12, .28, .12), Color("283e63"), .02, .28)
	stand_g.disc(Vector3(0, -.58, 0), .28, .06, Color("17315c"), Vector3(PI * .5, 0, 0), .28, 0, 20)
	var stand := MeshInstance3D.new()
	stand.mesh = stand_g.bake()
	stand.material_override = mat
	torso.add_child(stand)
	return node

func _capture(vp: SubViewport, filename: String) -> void:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	var path := out_dir.path_join(filename)
	var err := img.save_png(path)
	if err != OK:
		printerr("FAILED ", path, " err=", err)
	else:
		print("TILE ", filename, " ", img.get_size())

func render_all() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 360)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.transparent_bg = false
	root.add_child(vp)

	var scene := Node3D.new()
	vp.add_child(scene)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c285d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("96c0ff")
	env.ambient_light_energy = 0.90
	env_node.environment = env
	scene.add_child(env_node)

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color("fff5de")
	key_light.light_energy = 1.45
	key_light.transform = Transform3D(Basis.looking_at(Vector3(-0.62, -0.72, 0.88).normalized(), Vector3.UP), Vector3(3.0, 4.0, -4.0))
	scene.add_child(key_light)

	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color("7be8ff")
	rim_light.light_energy = 0.92
	rim_light.transform = Transform3D(Basis.looking_at(Vector3(0.70, -0.25, -0.72).normalized(), Vector3.UP), Vector3(-3.2, 2.4, 3.6))
	scene.add_child(rim_light)

	var cam := Camera3D.new()
	cam.fov = 38.0
	cam.near = 0.1
	cam.far = 30.0
	scene.add_child(cam)
	cam.current = true

	var mat := ShaderMaterial.new()
	mat.shader = PAINT
	mat.set_shader_parameter("opacity", 1.0)
	mat.set_shader_parameter("armor_mix", 0.0)
	mat.set_shader_parameter("charge", Color.BLACK)

	var stage := Node3D.new()
	scene.add_child(stage)

	var clear_stage := func() -> void:
		for ch in stage.get_children():
			ch.queue_free()

	var frame_cam := func(pos: Vector3, target: Vector3, fov: float = 38.0) -> void:
		cam.fov = fov
		cam.transform = Transform3D(Basis.looking_at((target - pos).normalized(), Vector3.UP), pos)

	# Row 0: Outfits (0..5)
	for i in 6:
		clear_stage.call()
		var holder := Node3D.new()
		stage.add_child(holder)
		if i == 0:
			var bust := _classic_bust(mat)
			holder.add_child(bust)
		else:
			var body_mi := MeshInstance3D.new()
			body_mi.mesh = _mannequin_mesh(Color("193666"))
			body_mi.material_override = mat
			holder.add_child(body_mi)
			var o_mi := MeshInstance3D.new()
			o_mi.mesh = Kit.outfit_mesh(i)
			o_mi.material_override = mat
			holder.add_child(o_mi)
		holder.rotation = Vector3(-0.06, 0.36, 0.0)
		frame_cam.call(Vector3(0.0, 0.22, -2.55), Vector3(0.0, -0.02, 0.0), 36.0)
		await _capture(vp, "outfit_%d.png" % i)

	# Row 1: Hats (1..5)
	var hat_configs := {
		1: [Vector3(0.0, 0.42, -2.25), Vector3(0.0, 0.22, 0.0), Vector3(-0.08, 0.34, 0.0), 37.0],
		2: [Vector3(0.0, 0.56, -2.75), Vector3(0.0, 0.36, 0.04), Vector3(-0.04, 0.32, 0.0), 38.0],
		3: [Vector3(0.0, 0.46, -2.35), Vector3(0.0, 0.28, 0.14), Vector3(-0.04, 1.05, 0.0), 38.0],
		4: [Vector3(0.0, 0.28, -2.75), Vector3(0.0, -0.10, 0.06), Vector3(-0.06, 0.42, 0.0), 39.0],
		5: [Vector3(0.0, 0.50, -2.65), Vector3(0.0, 0.28, 0.04), Vector3(-0.06, 0.32, 0.0), 38.0],
	}
	for i in range(1, 6):
		clear_stage.call()
		var holder := Node3D.new()
		stage.add_child(holder)
		if i == 4:
			# Subtle dark inner shadow shell so Dino Hood's open face mouth reads crisply.
			var inner_g := ShapeBuilder.new()
			inner_g.box(Vector3(0, -.36, .08), Vector3(.92, .72, .70), Color("07152e"), .10, .85)
			var inner_mi := MeshInstance3D.new()
			inner_mi.mesh = inner_g.bake()
			inner_mi.material_override = mat
			holder.add_child(inner_mi)
		var h_mi := MeshInstance3D.new()
		h_mi.mesh = Kit.hat_mesh(i)
		h_mi.material_override = mat
		holder.add_child(h_mi)
		var cfg: Array = hat_configs[i]
		holder.rotation = cfg[2]
		frame_cam.call(cfg[0], cfg[1], cfg[3])
		await _capture(vp, "hat_%d.png" % i)

	# Row 2: Capes & Wings (1..5)
	for i in range(1, 6):
		clear_stage.call()
		var holder := Node3D.new()
		stage.add_child(holder)
		var body_mi := MeshInstance3D.new()
		body_mi.mesh = _mannequin_mesh(Color("193666"))
		body_mi.material_override = mat
		holder.add_child(body_mi)
		var c_spec: Dictionary = Kit.CAPES[i]
		if bool(c_spec.get("cloth", false)):
			var cl := MeshInstance3D.new()
			cl.mesh = Kit.cape_clasp_mesh(i)
			cl.material_override = mat
			holder.add_child(cl)
			var cp := MeshInstance3D.new()
			cp.mesh = Kit.preview_cloth_cape_mesh(i)
			cp.material_override = mat
			cp.position = Vector3(0.0, 0.24, 0.35)
			holder.add_child(cp)
			holder.rotation = Vector3(-0.08, PI - 0.38, 0.0)
			frame_cam.call(Vector3(0.0, 0.14, -2.75), Vector3(0.0, -0.18, 0.08), 39.0)
		else:
			var wm := MeshInstance3D.new()
			wm.mesh = Kit.cape_wing_mesh(i)
			wm.material_override = mat
			wm.position = Vector3(0.0, 0.06, 0.32)
			holder.add_child(wm)
			holder.rotation = Vector3(-0.06, PI - 0.24, 0.0)
			frame_cam.call(Vector3(0.0, 0.46, -3.45 if i == 5 else -3.25), Vector3(0.0, 0.06, 0.18), 42.0)
		await _capture(vp, "cape_%d.png" % i)

	vp.queue_free()
	await process_frame
	quit(0)
