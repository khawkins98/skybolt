extends Node3D

## Third-person and first-person renderers share the same armour and materials.
## All positions are in metres, with Y up and the default runner facing -Z.
const Match = preload("match.gd")
const Kit = preload("actors/kit.gd")
const Rig = preload("actors/rig.gd")
const Creature = preload("actors/creature.gd")
const ShapeBuilder = preload("actors/geometry.gd")
const Mode = preload("mode.gd")
const PAINT = preload("actors/paint.gdshader")
const CLOTH = preload("actors/cloth.gdshader")
const CHUNK := 40.0
const SPARK_LIMIT := 280
const ARROW_LIMIT := 32
const FIRE_LIMIT := 12
const PATROL_LIMIT := 40

var extra_camera: Camera3D
var _sim: Match
var _time := 0.0
var _rigs: Array[Rig] = []
var calm := false
var _flags: Array[Dictionary] = []
var _hands: Node3D
var _fists: Array[Node3D] = []
var _fp_tool: MeshInstance3D
var _fp_tool_key := ""
var _fp_motion := Rig.ToolMotion.new()
var _fp_tool_cache: Dictionary = {}
var _fp_armor_tier := 0
var _coins: MultiMesh
var _sparkles: MultiMesh
var _bolts: MultiMesh
var _item_nodes: Array[Node3D] = []
var _item_center := INF
var _near_items := PackedInt32Array()
var _npc_nodes: Array[Dictionary] = []
var _npc_mesh_cache: Dictionary = {}
var _chest_nodes: Array[Dictionary] = []
var _chest_closed_mesh: ArrayMesh
var _chest_open_mesh: ArrayMesh
var _chest_sparkle_mesh: BoxMesh
var _chest_sparkle_mat: StandardMaterial3D
var _arrows: MultiMesh
var _fire: MultiMesh
var _rods: MultiMesh
var _patrol: Array[MultiMesh] = []
var _bins := {}
var _armour := ShaderMaterial.new()
var _gauntlets := ShaderMaterial.new()
var _random := RandomNumberGenerator.new()
var _sparks: Array[Spark] = []
var _waves: Array[Dictionary] = []
var _next := 0
var _spark_span := 0
var _run := 0.0
var _boost_tick := 0.0


class Spark:
	var pos: Vector3
	var velocity: Vector3
	var time := 0.0
	var radius := 0.0
	var colour: Color
	var gravity := 0.0


func build(sim: Match, scarf_index: int, skin_index := 0, squad_gear: Array = []) -> void:
	_sim = sim
	_armour.shader = PAINT
	_random.seed = 61138
	var player_kit := Kit.new(1, false, Kit.SCARVES[posmod(scarf_index,Kit.SCARVES.size())], skin_index, 0)
	for actor in sim.runners:
		var kit: Kit
		if actor.id == 0:
			kit = player_kit
		elif actor.zombie:
			kit = Kit.new(-1, true, Kit.MOSS, -1, 4 if actor.giant else posmod(actor.id - 4, 4), actor.giant, actor.creeper)
		elif actor.side == 1:
			kit = Kit.new(1, false, Color("35d8e8"), -1, actor.id)
		else:
			kit = Kit.new(-1, false, Kit.ORANGE, -1, actor.id - 4)
		var gear: Dictionary = {}
		if actor.side == 1 and actor.id < 4 and actor.id < squad_gear.size() and squad_gear[actor.id] is Dictionary:
			gear = squad_gear[actor.id]
		var rig := Rig.new()
		add_child(rig)
		rig.build(actor, kit, gear)
		if sim.race != null and actor.zombie and not actor.giant:
			rig.add_forms(["blaze", "enderman"] if actor.creeper else ["piglin", "enderman"])
		if sim.mode == "flag" and actor.id == 0:
			rig.add_guard()
		_rigs.append(rig)
	_build_hands(player_kit)
	if Mode.of(sim.mode).has_flags:
		_build_flag(-1)
		_build_flag(1)
	var item_meshes := {}
	for entry in sim.items:
		var kind: String = entry.kind
		if not item_meshes.has(kind):
			var special := Creature.item_mesh(kind)
			item_meshes[kind] = special if special else Kit.item_mesh(kind)
		var mesh_node := MeshInstance3D.new()
		mesh_node.mesh = item_meshes[kind]
		mesh_node.material_override = _armour
		mesh_node.position = entry.pos
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh_node)
		_item_nodes.append(mesh_node)
	# Bucket the pickup references once. This keeps update and draw costs
	# bounded even over a course several kilometres long.
	for star in sim.stars:
		var key := floori(star.pos.z / CHUNK)
		if not _bins.has(key):
			_bins[key] = []
		_bins[key].append(star)
	var capacity := 1
	for key in _bins:
		var local_count := 0
		for i in range(key, key + 7):
			local_count += _bins.get(i,[]).size()
		capacity = maxi(capacity, local_count)
	_coins = _make_batch(Kit.coin(),_armour,capacity,false)
	var motes := StandardMaterial3D.new()
	motes.vertex_color_use_as_albedo = true
	motes.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sparkles = _make_batch(BoxMesh.new(),motes,SPARK_LIMIT,true)
	_bolts = _make_batch(BoxMesh.new(),motes,64,true)
	_arrows = _make_batch(Kit.arrow_mesh(),_armour,ARROW_LIMIT,false)
	if sim.race != null:
		_fire = _make_batch(BoxMesh.new(), motes, FIRE_LIMIT * 3, true)
		_rods = _make_batch(Creature.item_mesh("rod"), _armour, FIRE_LIMIT, false)
		for stride: float in [-1.0, 1.0]:
			_patrol.append(_make_batch(Creature.patrol_mesh(stride), _armour, PATROL_LIMIT, false))
	for i in SPARK_LIMIT:
		_sparks.append(Spark.new())
	_sync_npcs()
	_sync_chests()
	# warm_up.gd needs one of each effect that otherwise waits for its event.
	_make_wave(Color.WHITE).node.visible = false


func _make_batch(mesh: Mesh, surface: Material, amount: int, colour: bool) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.mesh = mesh
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = colour
	batch.instance_count = amount
	batch.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = surface
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return batch


func _build_hands(kit: Kit) -> void:
	_gauntlets.shader = PAINT
	_hands = Node3D.new()
	add_child(_hands)
	_hands.visible = false
	for hand in [-1,1]:
		var part := kit.make(_hands,&"glove",Vector3.ZERO,_gauntlets,hand)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fists.append(part)
	_fp_tool = MeshInstance3D.new()
	_fp_tool.material_override = _gauntlets
	_fp_tool.visible = false
	_fp_tool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fp_tool.position = Vector3(-0.04, -0.34, -0.06)
	_fp_tool.rotation = Vector3(-1.82, -0.22, 0.24)
	_fp_tool.scale = Vector3(1.18, 1.18, 1.18)
	_fists[1].add_child(_fp_tool)


func _position_hands(dt: float, camera: Camera3D, first: bool) -> void:
	_hands.visible = first
	if not first:
		return
	var p := _sim.player
	# First-person runners can still see the activated boost on their cuffs.
	var a_tier: int = clampi(int(p.armor_tier), 0, Kit.ARMOR_TIERS.size() - 1)
	if a_tier != _fp_armor_tier:
		_fp_armor_tier = a_tier
		var t_spec: Dictionary = Kit.ARMOR_TIERS[a_tier]
		_gauntlets.set_shader_parameter("armor_tint", t_spec.primary)
		_gauntlets.set_shader_parameter("armor_mix", 0.0 if a_tier == 0 else (0.94 if a_tier == 4 else 0.86))
		_gauntlets.set_shader_parameter("armor_metal", float(t_spec.metal))
	if _fp_tool:
		var tool_kind: String = p.held_kind()
		var tool_tier: int = p.tool_tier(tool_kind)
		_fp_motion.sample(tool_kind, p.swing_progress())
		var tool_key := "" if tool_kind.is_empty() else (tool_kind + "_" + str(tool_tier))
		if tool_key != _fp_tool_key:
			_fp_tool_key = tool_key
			if tool_kind.is_empty():
				_fp_tool.visible = false
			else:
				if not _fp_tool_cache.has(tool_key):
					_fp_tool_cache[tool_key] = Creature.part_mesh("held_rod") if tool_kind == "rod" else Kit.held_tool_mesh(tool_kind, tool_tier)
				_fp_tool.mesh = _fp_tool_cache[tool_key]
				_fp_tool.visible = true
	var energized := Color.BLACK
	if p.cloak > 0.0:
		energized = Color("8a44f5")
	elif p.hidden:
		energized = Color("28e8a8")
	elif _sim.shield(p):
		var sh_left := maxf(float(_sim.boosts.shield), float(p.safe))
		if p.dash > 0.0 and sh_left <= 0.0:
			sh_left = 10.0
		if sh_left < 5.0:
			var frac := clampf(sh_left / 5.0, 0.0, 1.0)
			var flick := 0.45 + 0.55 * sin(_time * (26.0 if sh_left < 2.2 else 13.0))
			energized = Kit.CYAN.lerp(Color("ffbe2e"), clampf((3.0 - sh_left) / 3.0, 0.0, 0.72)) * lerpf(0.25, 1.0, frac) * flick
		else:
			energized = Kit.CYAN
	elif _sim.boosts.jump > 0 and p.air > .04:
		energized = Color("7aff8d")
	elif _sim.boosts.speed > 0 or p.rush > 0:
		energized = Kit.LEMON
	elif a_tier > 0 and p.armor_clad > 0.0:
		energized = Kit.ARMOR_TIERS[a_tier].trim * (1.25 * clampf(float(p.armor_clad) / 0.9, 0.0, 1.0))
	elif a_tier > 0:
		energized = Kit.ARMOR_TIERS[a_tier].glow * (0.75 if a_tier == 4 else 0.35)
	var has_active_buff: bool = p.cloak > 0.0 or p.hidden or _sim.shield(p) or (_sim.boosts.jump > 0 and p.air > .04) or _sim.boosts.speed > 0 or p.rush > 0 or (a_tier > 0 and p.armor_clad > 0.0)
	if p.oiled > 0.0:
		var oil_sheen := Color("38e8ff").lerp(Color("c84dff"), 0.5 + 0.5 * sin(_time * 8.0)) * 0.75
		energized = energized.lerp(oil_sheen, 0.70) if has_active_buff else oil_sheen
	elif p.slow_timer > 0.0:
		var slow_tint := Color("9c6a1e") * 0.55
		energized = energized.lerp(slow_tint, 0.70) if has_active_buff else slow_tint
	_gauntlets.set_shader_parameter("charge", energized * (.72 + .18*sin(_time*7.0)))
	var viewport := camera.get_viewport().get_visible_rect().size
	var aspect := clampf(viewport.aspect(),1.15,2.4)
	var height := tan(deg_to_rad(camera.fov)*.5)
	var scale_factor := height * .38
	# Keep the full gauntlet closer than the collision radius. This prevents
	# props from cutting through the glove when the camera brushes a wall.
	_hands.global_transform = camera.global_transform.scaled_local(Vector3.ONE * .52)
	_run = lerpf(_run, float(p.moving),1.0-exp(-dt*12.0))
	var stride := sin(float(p.stride)) * _run
	for k in 2:
		var s := float(k*2-1)
		var carry: bool = p.carry and k == 1
		var pulse: float = stride*s if not carry else .08*stride*s
		var recoil: float = maxf(0.0, (float(p.fire_cd) - 0.35) * 0.42) if k == 1 else 0.0
		var fist := _fists[k]
		var clad_lift := 0.08 * sin(clampf(float(p.armor_clad) / 0.65, 0.0, 1.0) * PI) if p.armor_clad > 0.0 else 0.0
		var reach := .242 if carry else .267
		var lift := -.368 + .033 * pulse + sin(_time*3.0) * .007 + recoil * 0.14 + clad_lift
		fist.position = Vector3(s * aspect * height * reach, lift * height, -.332 - .023 * pulse + recoil * 0.18)
		fist.rotation = Vector3(1.94+.10*pulse-recoil*0.75,s*.24,s*.31)
		fist.scale = Vector3.ONE * scale_factor
		if k == 1 and _fp_tool.visible:
			var wind := _fp_motion.wind
			var follow := _fp_motion.follow
			if _fp_motion.pick:
				fist.position += Vector3(-0.06 * follow, height * (0.26 * wind - 0.02 * follow), -0.16 * follow)
				fist.rotation.x += 0.64 * wind - 1.18 * follow
			else:
				fist.position += Vector3(aspect * height * (0.05 * wind - 0.34 * follow), height * 0.13 * wind, -0.13 * follow)
				fist.rotation += Vector3(0.18 * wind - 0.72 * follow, -0.4 * wind + 0.83 * follow, 0.38 * follow)


func _build_flag(side: int) -> void:
	var flag := Node3D.new()
	add_child(flag)
	var g := ShapeBuilder.new()
	var vertical := Vector3(PI*.5,0,0)
	g.disc(Vector3(0,1.98,0),.060,3.98,Kit.SILVER,vertical,.22)
	g.disc(Vector3(0,3.98,0),.148,.177,Kit.GOLD,vertical,.25,.25,8)
	g.disc(Vector3(0,.655,0),.069,.678,Kit.NAVY,vertical)
	for y in [2.4,3.83]:
		g.disc(Vector3(0,y,0),.083,.076,Kit.GOLD,vertical)
	var pole := MeshInstance3D.new()
	pole.mesh = g.bake()
	pole.material_override = _armour
	flag.add_child(pole)
	var fabric := ShaderMaterial.new()
	fabric.shader = CLOTH
	fabric.set_shader_parameter("tint", Kit.BLUE if side == 1 else Kit.RED)
	fabric.set_shader_parameter("banner",true)
	fabric.set_shader_parameter("phase",float(side))
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = Vector2(2.34,1.49)
	plane.subdivide_width = 23
	plane.subdivide_depth = 4
	var cloth := MeshInstance3D.new()
	cloth.mesh = plane
	cloth.material_override = fabric
	cloth.extra_cull_margin = .5
	cloth.position = Vector3(1.18,3.116,0)
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	flag.add_child(cloth)
	var beam := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.44
	cyl.height = 40.0
	beam.mesh = cyl
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.albedo_color = Color(0.18, 0.68, 1.0, 0.28) if side == 1 else Color(1.0, 0.20, 0.32, 0.32)
	beam.material_override = bmat
	beam.position = Vector3(0.0, 22.0, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.visible = false
	flag.add_child(beam)
	_flags.append({"node":flag,"fabric":fabric,"beam":beam,"side":side})


func _update_flags(camera: Camera3D, first: bool) -> void:
	for data in _flags:
		var flag: Node3D = data.node
		var beam: MeshInstance3D = data.beam
		data.fabric.set_shader_parameter("time",_time)
		var f: Dictionary = _sim.flags[data.side]
		var f_state: String = f.state
		beam.visible = (f_state != "home")
		if beam.visible:
			var bp := 1.0 + 0.22 * sin(_time * 6.0)
			beam.scale = Vector3(bp, 1.0, bp)
		if f_state == "home":
			var p := Vector3(0,0,_sim.track.flag_z * data.side)
			var dx: Vector3 = p - _sim.player.pos
			var out := camera.global_basis.z
			var behind := out.dot(dx)
			var dist: float = camera.global_position.distance_to(_sim.player.pos)
			flag.visible = first or behind < 0 or behind > dist or (dx - out*behind).length() > 2.85
			flag.global_transform = Transform3D(Basis(Vector3.UP, PI if data.side == 1 else 0.0),p)
		elif f_state == "dropped":
			flag.visible = true
			var dp: Vector3 = f.pos + Vector3(0.0, 0.28 + 0.16 * sin(_time * 4.2), 0.0)
			flag.global_transform = Transform3D(Basis(Vector3.UP, _time * 1.6), dp)
		else:
			var owner = f.owner
			if owner != null and owner.id == 0 and first:
				# The held baton sits just outside the clear central view. Its
				# trailing pennant uses the team colour and lightning emblem.
				var hand := _fists[1]
				var grip := hand.global_transform * Vector3(0,-.303,-.028)
				var height := tan(deg_to_rad(camera.fov)*.5)
				var basis := camera.global_basis.orthonormalized().rotated(camera.global_basis.z.normalized(),-.113)
				var size := Vector3(.052,.071,.061) * height
				flag.visible = true
				flag.global_transform = Transform3D(basis.scaled_local(size),grip - basis.y*size.y*.65)
			elif owner != null:
				var rig := _rigs[owner.id]
				flag.visible = rig.visible
				var b_norm := rig.global_basis.orthonormalized()
				var basis := b_norm.rotated(b_norm.z,-.143).rotated(b_norm.x,-.063)
				var size := Vector3.ONE * .665
				var pos := rig.grip.global_position - basis.y * size.y * .65
				flag.global_transform = Transform3D(basis.scaled_local(size), pos)
			else:
				flag.visible = false


# Labels need only items close enough for their models to be visible.
func nearby_item_ids() -> PackedInt32Array:
	return _near_items

func _update_items(camera: Camera3D) -> void:
	var lens := camera.global_position
	# Item positions never move. Refresh the candidate list once per 40 m
	# of camera travel, including on teleports. Pickups still update every frame.
	const RANGE := 160.0
	if absf(lens.z - _item_center) >= CHUNK:
		_item_center = lens.z
		_near_items.clear()
		for i in _item_nodes.size():
			var origin: Vector3 = _sim.items[i].pos
			if absf(origin.z - _item_center) <= RANGE + CHUNK:
				_near_items.append(i)
			else:
				_item_nodes[i].visible = false
	for i in _near_items:
		var data: Dictionary = _sim.items[i]
		var node := _item_nodes[i]
		if data.taken:
			node.visible = false
			continue
		var p: Vector3 = data.pos
		var d2 := lens.distance_squared_to(p)
		node.visible = d2 < RANGE * RANGE
		if not node.visible:
			continue
		var phase := p.z * 0.23 + i * 1.1
		node.position = p + Vector3(0, 0.22 * sin(_time * 3.1 + phase), 0)
		node.rotation = Vector3(0.15 * sin(_time * 2.2 + phase), _time * 1.9 + phase, 0)


func _sync_npcs() -> void:
	var npcs := _sim.track.npcs
	if npcs.size() == _npc_nodes.size():
		return
	while _npc_nodes.size() > npcs.size():
		var extra: Dictionary = _npc_nodes.pop_back()
		var extra_node: MeshInstance3D = extra.node
		if is_instance_valid(extra_node):
			extra_node.queue_free()
	for i in range(_npc_nodes.size(), npcs.size()):
		var npc: Dictionary = npcs[i]
		var kind: String = str(npc.get("kind", "villager"))
		if not _npc_mesh_cache.has(kind):
			_npc_mesh_cache[kind] = Kit.npc_mesh(kind)
		var base_pos: Vector3 = npc.get("pos", Vector3.ZERO)
		var default_yaw := atan2(base_pos.x, -3.5) if absf(base_pos.x) > 1.0 else PI
		var base_yaw: float = float(npc.get("yaw", default_yaw))
		var mesh_node := MeshInstance3D.new()
		mesh_node.mesh = _npc_mesh_cache[kind]
		mesh_node.material_override = _armour
		mesh_node.position = base_pos
		mesh_node.rotation.y = base_yaw
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mesh_node)
		_npc_nodes.append({"node": mesh_node, "base_pos": base_pos, "base_yaw": base_yaw, "phase": base_pos.z * 0.19 + float(i) * 1.37})


func _update_npcs(dt: float, camera: Camera3D) -> void:
	_sync_npcs()
	if _npc_nodes.is_empty():
		return
	var lens := camera.global_position
	var p_pos: Vector3 = _sim.player.pos
	var turn_blend := 1.0 - exp(-dt * 6.5)
	for entry in _npc_nodes:
		var node: MeshInstance3D = entry.node
		var base_pos: Vector3 = entry.base_pos
		node.visible = lens.distance_squared_to(base_pos) < 190.0 * 190.0
		if not node.visible:
			continue
		var breath := sin(_time * 2.6 + float(entry.phase))
		node.position = Vector3(base_pos.x, base_pos.y + 0.045 * (0.5 + 0.5 * breath), base_pos.z)
		node.scale = Vector3(1.0 - 0.014 * breath, 1.0 + 0.024 * breath, 1.0 - 0.014 * breath)
		var dx := p_pos.x - base_pos.x
		var dz := p_pos.z - base_pos.z
		var dist_sq := dx * dx + dz * dz
		var target_yaw: float = float(entry.base_yaw)
		if p_pos.distance_squared_to(base_pos) <= 16.0 * 16.0 and dist_sq > 0.01:
			target_yaw = atan2(-dx, -dz)
		node.rotation.y += angle_difference(node.rotation.y, target_yaw) * turn_blend


func _ensure_chest_assets() -> void:
	if _chest_closed_mesh == null:
		_chest_closed_mesh = Kit.chest_mesh(false)
	if _chest_open_mesh == null:
		_chest_open_mesh = Kit.chest_mesh(true)
	if _chest_sparkle_mesh == null:
		_chest_sparkle_mesh = BoxMesh.new()
		_chest_sparkle_mesh.size = Vector3(0.22, 0.22, 0.22)
	if _chest_sparkle_mat == null:
		_chest_sparkle_mat = StandardMaterial3D.new()
		_chest_sparkle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_chest_sparkle_mat.albedo_color = Kit.GOLD


func _sync_chests() -> void:
	var chests := _sim.chests
	if chests.size() == _chest_nodes.size():
		return
	while _chest_nodes.size() > chests.size():
		var extra: Dictionary = _chest_nodes.pop_back()
		var extra_node: MeshInstance3D = extra.node
		if is_instance_valid(extra_node):
			extra_node.queue_free()
	if chests.is_empty():
		return
	_ensure_chest_assets()
	for i in range(_chest_nodes.size(), chests.size()):
		var data: Dictionary = chests[i]
		var cpos: Vector3 = data.get("pos", Vector3.ZERO)
		var is_open: bool = bool(data.get("opened", false))
		var node := MeshInstance3D.new()
		node.mesh = _chest_open_mesh if is_open else _chest_closed_mesh
		node.material_override = _armour
		node.position = cpos
		node.rotation.y = float(data.get("yaw", 0.0))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(node)
		var sparkle := MeshInstance3D.new()
		sparkle.mesh = _chest_sparkle_mesh
		sparkle.material_override = _chest_sparkle_mat
		sparkle.position = Vector3(0.0, 1.30, 0.0)
		sparkle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sparkle.visible = not is_open
		node.add_child(sparkle)
		_chest_nodes.append({"node": node, "sparkle": sparkle, "opened": is_open, "pos": cpos, "phase": cpos.z * 0.27 + float(i) * 1.13, "spark_cd": _random.randf() * 0.28})


func _update_chests(dt: float, camera: Camera3D) -> void:
	_sync_chests()
	if _chest_nodes.is_empty():
		return
	var chests := _sim.chests
	var lens := camera.global_position
	var p_pos: Vector3 = _sim.player.pos
	for i in mini(chests.size(), _chest_nodes.size()):
		var data: Dictionary = chests[i]
		var rec: Dictionary = _chest_nodes[i]
		var cpos: Vector3 = data.get("pos", rec.pos)
		var now_open: bool = bool(data.get("opened", false))
		var was_open: bool = bool(rec.opened)
		var node: MeshInstance3D = rec.node
		var sparkle: MeshInstance3D = rec.sparkle
		if now_open != was_open:
			rec.opened = now_open
			node.mesh = _chest_open_mesh if now_open else _chest_closed_mesh
			if now_open and not was_open:
				burst_at(cpos + Vector3.UP * 0.7, 28, Kit.GOLD)
		node.position = cpos
		node.visible = lens.distance_squared_to(cpos) < 180.0 * 180.0
		var p_d2 := p_pos.distance_squared_to(cpos)
		var show_sparkle: bool = node.visible and not now_open and p_d2 < 36.0 * 36.0
		sparkle.visible = show_sparkle
		if show_sparkle:
			var phase: float = float(rec.phase)
			var pulse := 0.78 + 0.30 * sin(_time * 4.6 + phase)
			sparkle.position = Vector3(0.0, 1.30 + 0.14 * sin(_time * 2.9 + phase), 0.0)
			sparkle.rotation = Vector3(_time * 1.4 + phase, _time * 2.4 + phase, PI * 0.25)
			sparkle.scale = Vector3.ONE * pulse
			rec.spark_cd = float(rec.spark_cd) - dt
			if p_d2 < 24.0 * 24.0 and float(rec.spark_cd) <= 0.0:
				rec.spark_cd = 0.28 + _random.randf() * 0.18
				var mote_pos := cpos + Vector3(_random.randf_range(-0.42, 0.42), 0.58 + _random.randf() * 0.30, _random.randf_range(-0.32, 0.32))
				var mote_vel := Vector3(_random.randf_range(-0.35, 0.35), 1.35 + _random.randf() * 0.85, _random.randf_range(-0.35, 0.35))
				_spawn(mote_pos, mote_vel, 0.52, 0.075, Kit.GOLD if _random.randf() > 0.35 else Kit.LEMON, 0.8)


## Arrows point along their flight, and stay in whatever they hit for a moment.
func _update_shots() -> void:
	var n := mini(_sim.shots.size(), ARROW_LIMIT)
	for i in n:
		var shot: Dictionary = _sim.shots[i]
		var flight: Vector3 = shot.vel
		var fade := clampf(float(shot.life) * 5.0, 0.05, 1.0) if shot.stuck else 1.0
		_arrows.set_instance_transform(i, Transform3D(Basis.looking_at(flight).scaled(Vector3.ONE * 1.6 * fade), shot.pos))
		if not shot.stuck:
			var tint := Kit.CYAN if int(shot.owner) == 0 else Kit.LEMON
			for step in 2:
				_spawn(shot.pos - flight.normalized() * (1.0 + 0.6 * step), Vector3(_random.randf() - 0.5, _random.randf() * 0.6, _random.randf() - 0.5), 0.26, 0.15, tint, 2.4)
	_arrows.visible_instance_count = n


## Fireballs, dropped blaze rods and the piglins on the floating fortresses.
func _update_race(camera: Camera3D) -> void:
	if _sim.race == null:
		return
	var balls: Array[Dictionary] = _sim.race.fireballs
	var n := mini(balls.size(), FIRE_LIMIT)
	for i in n:
		var at: Vector3 = balls[i].pos
		var flight: Vector3 = balls[i].vel
		for layer in 3:
			var size: float = [0.98, 0.72, 0.40][layer]
			var spin := Basis.from_euler(Vector3(_time * 9.0 + layer, _time * 7.0 + layer * 2.0, 0.0))
			_fire.set_instance_transform(i * 3 + layer, Transform3D(spin.scaled(Vector3.ONE * size), at))
			_fire.set_instance_color(i * 3 + layer, [Color("ff5a12"), Color("ffa41f"), Color("fff3b0")][layer])
		for k in 2:
			_spawn(at - flight.normalized() * 0.4, Vector3(_random.randf() - 0.5, _random.randf() * 1.6, _random.randf() - 0.5) * 1.6, 0.34, 0.20, Color("ff8a1f") if k else Color("ffd84a"), -1.5)
	_fire.visible_instance_count = n * 3
	var drops: Array[Dictionary] = _sim.race.drops
	n = mini(drops.size(), FIRE_LIMIT)
	for i in n:
		var pulse := 1.15 + 0.12 * sin(_time * 7.0)
		_rods.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _time * 3.2).scaled(Vector3.ONE * pulse), drops[i].pos))
		if _random.randf() < 0.5:
			_spawn(drops[i].pos, Vector3(_random.randf() - 0.5, 1.2, _random.randf() - 0.5), 0.4, 0.12, Color("ffd84a"), 1.0)
	_rods.visible_instance_count = n
	_update_patrol(camera)

# Piglins run laps along the battlements. Where each one is follows from the
# clock alone, so they cost nothing until the player is near.
func _update_patrol(camera: Camera3D) -> void:
	var counts := [0, 0]
	for fort in _sim.track.fortresses:
		if absf(fort.z - camera.global_position.z) > 210.0:
			continue
		var along_x: bool = fort.w > fort.d
		var reach: float = maxf(fort.w, fort.d) * 0.5 - 2.6
		for i in 4:
			var phase := fposmod(_time * (0.12 + 0.02 * (i % 3)) * (17.0 / reach) + i * 0.27 + fort.z * 0.013, 1.0)
			var out := phase < 0.5
			var run := lerpf(-reach, reach, phase * 2.0 if out else 2.0 - phase * 2.0)
			var side: float = (minf(fort.w, fort.d) * 0.5 - 1.7) * (1.0 if (i % 2 == 0) == out else -1.0)
			var yaw := (-PI * 0.5 if out else PI * 0.5) if along_x else (PI if out else 0.0)
			var at := Vector3(fort.x, fort.y + 0.10 * absf(sin(_time * 9.0 + i)), fort.z) + (Vector3(run, 0, side) if along_x else Vector3(side, 0, run))
			var which := int(_time * 5.5 + i * 0.7) % 2
			if counts[which] >= PATROL_LIMIT:
				continue
			_patrol[which].set_instance_transform(counts[which], Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.5), at))
			counts[which] += 1
	for which in 2:
		_patrol[which].visible_instance_count = counts[which]


# Godot culls the MultiMesh as a whole. Project each centre into both
# views before animating it. Pad by one metre in world space to retain a
# spinning bonus coin (radius 0.63 m) and its bob at the screen edges.
static func _coin_view(camera: Camera3D) -> Projection:
	var projection := camera.get_camera_projection()
	projection.w.w += 1.0 + maxf(projection.x.x, projection.y.y)
	return projection * Projection(camera.get_camera_transform().affine_inverse())


func _update_coins(camera: Camera3D) -> void:
	# Zombie Run's rear camera and chase camera together cover almost
	# the entire course strip. Keep the cheaper distance-only path there.
	var clip_coins := _sim.mode != "run" and extra_camera != null
	var main := _coin_view(camera) if clip_coins else Projection()
	var extra := _coin_view(extra_camera) if clip_coins else Projection()
	var lens := camera.global_position
	var key := floori(lens.z/CHUNK)
	var n := 0
	for k in range(key-3,key+4):
		if not _bins.has(k):
			continue
		for coin in _bins[k]:
			if coin.taken:
				continue
			var p: Vector3 = coin.pos
			var d2 := lens.distance_squared_to(p)
			if d2 > 140.0*140.0:
				continue
			if clip_coins:
				var point := Vector4(p.x, p.y, p.z, 1.0)
				var clip := main * point
				if absf(clip.x) > clip.w or absf(clip.y) > clip.w:
					clip = extra * point
					if absf(clip.x) > clip.w or absf(clip.y) > clip.w:
						continue
			var phase := p.z*.51+p.x*.18
			p.y += .138*sin(_time*3.6+phase)
			var scale_factor := (1.51 if coin.bonus else 1.0) * (1.0-smoothstep(120.0,140.0,sqrt(d2)))
			var basis := Basis.from_euler(Vector3(.11*sin(_time*3.0+phase),_time*2.35+phase,.09))
			_coins.set_instance_transform(n,Transform3D(basis.scaled(Vector3.ONE*scale_factor),p))
			n += 1
	_coins.visible_instance_count = n


func _spawn(pos: Vector3, velocity: Vector3, lifetime: float, size: float, tint: Color, gravity: float) -> void:
	var spark := _sparks[_next]
	_next = (_next+1)%SPARK_LIMIT
	_spark_span = mini(_spark_span + 1, SPARK_LIMIT)
	spark.pos = pos
	spark.velocity = velocity
	spark.radius = size
	spark.time = lifetime
	spark.colour = tint
	spark.gravity = gravity


func burst_at(pos: Vector3, count: int, tint: Color) -> void:
	if _sparks.is_empty():
		return
	for i in mini(count, SPARK_LIMIT):
		var angle := _random.randf() * TAU
		var spread := 1.4 + _random.randf() * 5.2
		var push := Vector3(cos(angle) * spread, 2.0 + _random.randf() * 7.2, sin(angle) * spread)
		var col := Kit.GOLD if i % 3 == 0 else tint
		_spawn(pos, push, 0.38 + _random.randf() * 0.34, 0.095 + _random.randf() * 0.09, col, 18.0)


func slash_arc(actor) -> void:
	if actor == null or _sparks.is_empty():
		return
	var is_adv: bool = _sim != null and _sim.mode == "adventure"
	var tier_idx: int = actor.tool_tier("sword")
	var col: Color = Kit.ARMOR_TIERS[tier_idx].blade_glow
	var forward := Vector3(sin(float(actor.swing_heading)), 0.0, -cos(float(actor.swing_heading)))
	var right := Vector3(cos(float(actor.swing_heading)), 0.0, sin(float(actor.swing_heading)))
	var spark_count := 14 if is_adv else 10
	var half_span := 1.30 if is_adv else 1.05
	for i in spark_count:
		var u := float(i) / float(spark_count - 1)
		var angle := lerpf(-half_span, half_span, u)
		var arc_dir := forward * cos(angle) + right * sin(angle)
		var rad := (2.9 + 0.7 * float(i % 2)) if is_adv else 2.25
		var pos: Vector3 = actor.pos + Vector3.UP * (1.1 + 0.55 * sin(u * PI)) + arc_dir * rad
		_spawn(pos, arc_dir * (8.0 if is_adv else 6.5) + Vector3.UP * 1.4, 0.28 if is_adv else 0.24, 0.12 if is_adv else 0.10, Kit.GOLD if i % 4 == 0 else col, 4.0)


func clad_burst(actor) -> void:
	if actor == null or _sparks.is_empty():
		return
	var a_tier: int = clampi(int(actor.armor_tier), 0, Kit.ARMOR_TIERS.size() - 1)
	var t_spec: Dictionary = Kit.ARMOR_TIERS[a_tier]
	var c1: Color = t_spec.trim
	var c2: Color = t_spec.blade_glow
	for i in 44:
		var u := float(i) / 43.0
		var angle := u * TAU * 3.0
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var pos: Vector3 = actor.pos + radial * (1.05 + 0.45 * (1.0 - u)) + Vector3.UP * (0.25 + u * 2.15)
		_spawn(pos, radial * (1.6 + _random.randf() * 2.0) + Vector3.UP * (2.6 + u * 3.2), 0.56 + _random.randf() * 0.25, 0.125, c1 if i % 2 == 0 else c2, 5.5)


func zap_burst(actor) -> void:
	if actor == null or _sparks.is_empty():
		return
	for i in 34:
		var u := float(i) / 33.0
		var angle := u * TAU * 3.5
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var pos: Vector3 = actor.pos + radial * (0.85 + 0.35 * sin(u * PI)) + Vector3.UP * (0.4 + u * 2.2)
		var col: Color = Kit.CYAN if i % 2 == 0 else Kit.LEMON
		_spawn(pos, radial * (2.0 + _random.randf() * 2.6) + Vector3.UP * (1.8 + _random.randf() * 2.6), 0.48 + _random.randf() * 0.28, 0.12, col, 4.0)


func _make_wave(tint: Color) -> Dictionary:
	var root_w := Node3D.new()
	add_child(root_w)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.80
	torus.outer_radius = 1.00
	torus.rings = 28
	torus.ring_segments = 10
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.92)
	var ring_mesh := MeshInstance3D.new()
	ring_mesh.mesh = torus
	ring_mesh.material_override = ring_mat
	ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_w.add_child(ring_mesh)
	var dome := SphereMesh.new()
	dome.radius = 0.92
	dome.height = 1.15
	dome.radial_segments = 24
	dome.rings = 10
	var dome_mat := StandardMaterial3D.new()
	dome_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dome_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dome_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dome_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	dome_mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.36)
	var dome_mesh := MeshInstance3D.new()
	dome_mesh.mesh = dome
	dome_mesh.material_override = dome_mat
	dome_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_w.add_child(dome_mesh)
	return {"node": root_w, "ring_mat": ring_mat, "dome_mat": dome_mat, "t": 0.0, "dur": 0.58, "max_r": 1.0, "tint": tint}


func shockwave_ring(origin: Vector3, max_radius: float, tint: Color) -> void:
	var wave := _make_wave(tint)
	wave.node.position = origin + Vector3.UP * 0.45
	wave.max_r = max_radius
	_waves.append(wave)
	for i in 56:
		var ang := TAU * float(i) / 56.0
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		var col: Color = Kit.GOLD if i % 3 == 0 else (Kit.ICE if i % 3 == 1 else tint)
		_spawn(origin + Vector3.UP * 0.55 + radial * 0.9, radial * (18.0 + _random.randf() * 14.0) + Vector3.UP * (1.2 + _random.randf() * 2.8), 0.45 + _random.randf() * 0.24, 0.14, col, 6.0)


func burst(actor, count: int) -> void:
	if actor == null or _sparks.is_empty():
		return
	for i in mini(count,SPARK_LIMIT):
		var angle := _random.randf()*TAU
		var spread := 1.0+_random.randf()*4.1
		var push := Vector3(cos(angle)*spread, _random.randf()*7.8, sin(angle)*spread)
		var tint := Kit.GOLD if i%3 else Kit.ICE
		if count > 15 and i%2:
			tint = Kit.CYAN if actor.side == 1 else Kit.RED
		_spawn(actor.pos + Vector3.UP*.88,push,.42+_random.randf()*.34,.078+_random.randf()*.083,tint,16.0)


func _trail(rig: Rig) -> void:
	var actor = rig.runner
	var player: bool = actor.side == 1
	var speed: bool = actor.rush > 0 or actor.dash > 0 or (player and _sim.boosts.speed > 0 and actor.moving)
	var jump: bool = player and actor.air > .1 and _sim.boosts.jump > 0
	if not speed and not jump and not rig.step:
		return
	var offset := rig.global_basis.z*.21 if rig.visible else Vector3.ZERO
	var p: Vector3 = actor.pos + offset
	var tint := Kit.LEMON if speed else Color("83ffad") if jump else Color("fff3d4")
	var count := 5 if speed else 3
	var stream := rig.global_basis.z * 3.8 if (speed and rig.visible) else Vector3.ZERO
	for i in count:
		var push := Vector3(_random.randf()-.5,_random.randf(),_random.randf()-.5)
		var pos := p + Vector3(_random.randf()*.56-.28,.12,0)
		if speed:
			pos.y += .62*_random.randf()
			var col: Color = [Kit.LEMON, Kit.CYAN, Kit.ICE][i % 3]
			_spawn(pos, push*2.2 + stream,.28,.11,col,5.0)
		elif jump:
			pos.y += .54*_random.randf()
			_spawn(pos, push*2.2,.23,.087,tint,7.0)
		else:
			_spawn(pos,push*1.6,.19,.073,tint,2.0)


func _update_effects(dt: float) -> void:
	var n := 0
	# Slots are reused in turn, so every live spark sits just behind _next.
	# Drop burnt-out ones from the old end and visit the rest in slot order.
	while _spark_span > 0 and _sparks[posmod(_next - _spark_span, SPARK_LIMIT)].time <= 0.0:
		_spark_span -= 1
	var oldest := _next - _spark_span
	var recent: Array[Spark] = _sparks.slice(maxi(oldest, 0), _next)
	if oldest < 0:
		recent.append_array(_sparks.slice(oldest + SPARK_LIMIT))
	for spark in recent:
		if spark.time <= 0.0:
			continue
		spark.time -= dt
		spark.velocity.y -= dt * spark.gravity
		spark.pos += spark.velocity*dt
		var size := spark.radius * minf(1.0,maxf(0.0,spark.time)*6.66)
		var basis := Basis(Vector3(1,1,1).normalized(),_time*6.0+n)
		_sparkles.set_instance_transform(n,Transform3D(basis.scaled(Vector3.ONE*size),spark.pos))
		_sparkles.set_instance_color(n,spark.colour)
		n += 1
	_sparkles.visible_instance_count = n
	for wi in range(_waves.size() - 1, -1, -1):
		var w: Dictionary = _waves[wi]
		w.t = float(w.t) + dt
		var u := clampf(float(w.t) / float(w.dur), 0.0, 1.0)
		var wn: Node3D = w.node
		if u >= 1.0:
			wn.queue_free()
			_waves.remove_at(wi)
			continue
		var r := lerpf(1.0, float(w.max_r), 1.0 - pow(1.0 - u, 2.4))
		wn.scale = Vector3(r, lerpf(1.0, 2.4, u), r)
		var fade := pow(1.0 - u, 2.0)
		var tc: Color = w.tint
		w.ring_mat.albedo_color = Color(tc.r, tc.g, tc.b, 0.92 * fade)
		w.dome_mat.albedo_color = Color(tc.r, tc.g, tc.b, 0.36 * fade)


func _update_bolts() -> void:
	if _bolts == null:
		return
	var active: Array = _sim.bolts
	var n := mini(active.size(), 32)
	var out := 0
	for i in n:
		var b: Dictionary = active[i]
		var b_pos: Vector3 = b.pos + Vector3.UP * 0.13
		var b_vel: Vector2 = b.vel
		var yaw := atan2(b_vel.x, b_vel.y)
		var dir3 := Vector3(b_vel.x, float(b.get("rise", 0.0)), b_vel.y).normalized()
		var tint := Kit.CYAN if int(b.side) == 1 else Color("ff3b63")
		var flare := Kit.ICE if int(b.side) == 1 else Color("fff0a0")
		var tip := Basis(Vector3.UP, yaw).rotated(dir3.cross(Vector3.UP).normalized(), asin(dir3.y))
		var body_basis := tip.scaled_local(Vector3(0.34, 0.34, 2.15))
		_bolts.set_instance_transform(out, Transform3D(body_basis, b_pos))
		_bolts.set_instance_color(out, tint)
		out += 1
		var nose_basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(0.44, 0.44, 0.45))
		_bolts.set_instance_transform(out, Transform3D(nose_basis, b_pos + dir3 * 0.95))
		_bolts.set_instance_color(out, flare)
		out += 1
		for k in 2:
			_spawn(b_pos - dir3 * (0.8 + 0.55 * float(k)), Vector3(_random.randf() - 0.5, _random.randf() * 0.9, _random.randf() - 0.5), 0.22, 0.14, tint, 2.0)
	_bolts.visible_instance_count = out


func update(dt: float, camera: Camera3D, first_person: bool, audio = null) -> void:
	_time += dt
	_boost_tick -= dt
	for rig in _rigs:
		rig.calm = calm
		rig.pose(dt,_time,_sim,camera,first_person)
		if rig.visible and (rig.step or _boost_tick <= 0.0):
			_trail(rig)
		if audio != null:
			if rig.step:
				audio.play_step(_sim, rig.runner, rig.runner.id == 0)
			if rig.landed:
				audio.play_land(_sim, rig.runner, rig.runner.id == 0)
			if rig.wing_beat:
				audio.play_wing(rig.runner)
	if _boost_tick <= 0.0:
		_boost_tick = .029
	_position_hands(dt,camera,first_person)
	_update_flags(camera,first_person)
	_update_coins(camera)
	_update_items(camera)
	_update_npcs(dt, camera)
	_update_chests(dt, camera)
	_update_shots()
	_update_bolts()
	_update_race(camera)
	_update_effects(dt)
