extends Node3D

## A runner's pose is derived from the distance travelled and the physics
## state. Waiting, jumping, landing, turning and carrying all blend together.
const Runner = preload("res://runner.gd")
const Match = preload("res://match.gd")
const Track = preload("res://track.gd")
const ToolMotion = preload("tool_motion.gd")
const Kit = preload("kit.gd")
const Creature = preload("creature.gd")
const PAINT = preload("paint.gdshader")
const CLOTH = preload("cloth.gdshader")
const SHADOW = preload("shadow.gdshader")
const BUBBLE = preload("bubble.gdshader")

class Limb:
	var sign: int
	var arm: MeshInstance3D
	var glove: MeshInstance3D
	var thigh: MeshInstance3D
	var boot: MeshInstance3D

	func _init(side: int, upper: MeshInstance3D, hand: MeshInstance3D, leg: MeshInstance3D, foot: MeshInstance3D) -> void:
		sign = side
		arm = upper
		glove = hand
		thigh = leg
		boot = foot


## How much a giant grows when the camera turns to face it.
const LOOM := [8.6, 7.9, 4.6]

var runner: Runner
var torso: MeshInstance3D
var helmet: MeshInstance3D
var eyes: MeshInstance3D
var limbs: Array[Limb] = []
var shadow: MeshInstance3D
var shield: MeshInstance3D
var grip: Node3D
var armor_overlay: MeshInstance3D
var held_tool: MeshInstance3D
var _tool_motion := ToolMotion.new()
var _tool_trail: MeshInstance3D
var outfit_node: MeshInstance3D
var hat_node: MeshInstance3D
var cape_node: MeshInstance3D
var cape_clasp_node: MeshInstance3D
var stun_spiral: Node3D
var armour := ShaderMaterial.new()
var fabric := ShaderMaterial.new()
var cape_fabric := ShaderMaterial.new()
var layer := ShaderMaterial.new()
var tails: Array[Node3D] = []
var running := 0.0
var leap := 0.0
var diving := 0.0
var landing := 0.0
var incoming := 0.0
var wind := 0.0
var _opacity := 1.0
var _lens_gap := 0.0
var _last_tier := -1
var _last_charge := Color(-1, -1, -1)
var _last_armor_tier := 0
var _last_tool_key := ""
var _cape_cloth := false
var _creeper_legs: Array[MeshInstance3D] = []
var _piglin_root: Node3D
var _piglin_torso: MeshInstance3D
var _piglin_head: MeshInstance3D
var _piglin_limbs: Array[Limb] = []
var _dragon_root: Node3D
var _dragon_wings: Array[Node3D] = []
var _dragon_face: MeshInstance3D
var _creeper_base_scale := Vector3.ONE
var _creeper_lit := false
## Calm motion swaps the flicker of a creeper about to pop for a steady glow.
var calm := false
## Bodies for the other dimensions' monsters, by look. Zombie Run only.
var _forms: Dictionary[String, Creature] = {}
var _guard: MeshInstance3D
var _slip_lit := false
var _wind_lit := false
## Eases a giant along the ground when the match shoves it down the road.
var _shoved := Vector3.ZERO
var _last_spot := Vector3.INF
var sneaking := 0.0
var foot_beat := 0
var step := false
var landed := false
var wing_beat := false
var _wing_phase := 0
static var _overlay_cache: Dictionary = {}
static var _tool_cache: Dictionary = {}
static var _outfit_cache: Dictionary = {}
static var _hat_cache: Dictionary = {}
static var _cape_cache: Dictionary = {}
static var _clasp_cache: Dictionary = {}


func build(actor: Runner, kit: Kit, gear: Dictionary = {}) -> void:
	runner = actor
	scale = kit.body_scale
	_creeper_base_scale = kit.body_scale
	position = runner.pos
	rotation.y = -runner.heading
	armour.shader = PAINT
	if runner.creeper:
		torso = kit.make(self, &"body", Vector3(0, .90, 0), armour)
		helmet = kit.make(torso, &"helmet", Vector3(0, .86, 0), armour)
		for sz in [-1.0, 1.0]:
			for sx in [-1.0, 1.0]:
				var leg := kit.make(torso, &"boot", Vector3(sx * .18, -.52, sz * .26), armour, int(sx))
				_creeper_legs.append(leg)
	else:
		torso = kit.make(self, &"body", Vector3(0,.978,0), armour)
		helmet = kit.make(torso, &"helmet", Vector3(0,.733,-.024), armour)
		if not runner.zombie:
			eyes = kit.make(helmet, &"eyes", Vector3(0,-.045,-.538), armour)
			_scarf(kit.trim)
		for hand in [-1,1]:
			var shoulder := kit.make(torso, &"upper_arm", Vector3(.461*hand,.137,0), armour, hand)
			var glove := kit.make(shoulder, &"glove", Vector3(0,-.289,0), armour, hand)
			var thigh := kit.make(torso, &"thigh", Vector3(.191*hand,-.285,0), armour)
			var boot := kit.make(thigh, &"boot", Vector3(0,-.282,0), armour, hand)
			limbs.append(Limb.new(hand, shoulder, glove, thigh, boot))
			if hand == 1:
				grip = Node3D.new()
				glove.add_child(grip)
				grip.position = Vector3(0,-.30,-.04)
				held_tool = MeshInstance3D.new()
				held_tool.material_override = armour
				held_tool.position = Vector3(0.06, -0.02, -0.04)
				held_tool.visible = false
				held_tool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				grip.add_child(held_tool)
				if not runner.zombie:
					_tool_trail = MeshInstance3D.new()
					ToolMotion.dress_trail(_tool_trail)
					_tool_trail.visible = false
					add_child(_tool_trail)
	if runner.giant:
		_build_giant_forms()
	armor_overlay = MeshInstance3D.new()
	armor_overlay.material_override = armour
	armor_overlay.visible = false
	armor_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torso.add_child(armor_overlay)
	if not runner.zombie and runner.side == 1:
		outfit_node = MeshInstance3D.new()
		outfit_node.material_override = armour
		outfit_node.visible = false
		outfit_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso.add_child(outfit_node)
		hat_node = MeshInstance3D.new()
		hat_node.material_override = armour
		hat_node.position = Vector3(0.0, 0.46, 0.0)
		hat_node.visible = false
		hat_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		helmet.add_child(hat_node)
		cape_node = MeshInstance3D.new()
		cape_node.visible = false
		cape_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso.add_child(cape_node)
		cape_clasp_node = MeshInstance3D.new()
		cape_clasp_node.material_override = armour
		cape_clasp_node.visible = false
		cape_clasp_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso.add_child(cape_clasp_node)
		apply_gear(gear)
	shadow = MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(1.72,1.42)
	shadow.mesh = disc
	var mat := ShaderMaterial.new()
	mat.shader = SHADOW
	shadow.material_override = mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	shield = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.08
	sphere.height = 2.58
	sphere.radial_segments = 24
	sphere.rings = 14
	shield.mesh = sphere
	shield.position.y = 1.05
	layer.shader = BUBBLE
	layer.set_shader_parameter("tint", Color("6cfaff") if actor.side == 1 else Color("ffc169"))
	shield.material_override = layer
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield.visible = false
	add_child(shield)
	stun_spiral = Node3D.new()
	stun_spiral.position = Vector3(0.0, 2.32, 0.0)
	stun_spiral.visible = false
	add_child(stun_spiral)
	var swirl_ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.60
	torus.rings = 16
	torus.ring_segments = 8
	swirl_ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(1.0, 0.91, 0.36, 0.85)
	swirl_ring.material_override = ring_mat
	swirl_ring.rotation = Vector3(0.24, 0.0, -0.18)
	swirl_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stun_spiral.add_child(swirl_ring)
	for si in 4:
		var star := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.20, 0.20, 0.20)
		star.mesh = box
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = Color("ffdb27") if si % 2 == 0 else Color("57faff")
		star.material_override = smat
		var ang := float(si) * PI * 0.5
		star.position = Vector3(cos(ang) * 0.58, 0.08 * (1.0 if si % 2 == 0 else -1.0), sin(ang) * 0.58)
		star.rotation = Vector3(0.6, ang, 0.5)
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stun_spiral.add_child(star)


func _scarf(tint: Color) -> void:
	fabric.shader = CLOTH
	fabric.set_shader_parameter("tint", tint)
	fabric.set_shader_parameter("phase", runner.id * 1.9)
	var ribbon := PlaneMesh.new()
	ribbon.size = Vector2(1.0,.222)
	ribbon.subdivide_width = 16
	ribbon.center_offset = Vector3(.5,0,0)
	# Roll the mesh into the XZ plane with U along +Z from the knot.
	var data := ribbon.get_mesh_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] = Vector3(-points[i].z, 0, points[i].x)
	data[Mesh.ARRAY_VERTEX] = points
	var trail := ArrayMesh.new()
	trail.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	for k in 2:
		var tail := MeshInstance3D.new()
		tail.mesh = trail
		tail.material_override = fabric
		tail.position = Vector3(-.12+.043*k, .25-.025*k, .40)
		tail.scale = Vector3.ONE if not k else Vector3(.73,.85,.82)
		tail.extra_cull_margin = 1.0
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		torso.add_child(tail)
		tails.append(tail)


func apply_gear(gear: Dictionary) -> void:
	if runner == null or runner.zombie or runner.side != 1:
		return
	var o_idx := clampi(int(gear.get("outfit", 0)), 0, Kit.OUTFITS.size() - 1)
	var h_idx := clampi(int(gear.get("hat", 0)), 0, Kit.HATS.size() - 1)
	var c_idx := clampi(int(gear.get("cape", 0)), 0, Kit.CAPES.size() - 1)
	if outfit_node:
		if o_idx > 0:
			if not _outfit_cache.has(o_idx):
				_outfit_cache[o_idx] = Kit.outfit_mesh(o_idx)
			outfit_node.mesh = _outfit_cache[o_idx]
			outfit_node.visible = true
		else:
			outfit_node.visible = false
	if hat_node:
		if h_idx > 0:
			if not _hat_cache.has(h_idx):
				_hat_cache[h_idx] = Kit.hat_mesh(h_idx)
			hat_node.mesh = _hat_cache[h_idx]
			hat_node.visible = true
		else:
			hat_node.visible = false
	if cape_node:
		if c_idx > 0:
			var c_spec: Dictionary = Kit.CAPES[c_idx]
			_cape_cloth = bool(c_spec.get("cloth", false))
			if _cape_cloth:
				if not _cape_cache.has("cloth"):
					var ribbon := PlaneMesh.new()
					ribbon.size = Vector2(1.12, 0.86)
					ribbon.subdivide_width = 16
					ribbon.center_offset = Vector3(0.56, 0.0, 0.0)
					var data := ribbon.get_mesh_arrays()
					var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
					for i in pts.size():
						pts[i] = Vector3(-pts[i].z, 0.0, pts[i].x)
					data[Mesh.ARRAY_VERTEX] = pts
					var cloth_mesh := ArrayMesh.new()
					cloth_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
					_cape_cache["cloth"] = cloth_mesh
				cape_fabric.shader = CLOTH
				cape_fabric.set_shader_parameter("tint", c_spec.color)
				cape_fabric.set_shader_parameter("phase", runner.id * 1.4)
				cape_node.mesh = _cape_cache["cloth"]
				cape_node.material_override = cape_fabric
				cape_node.position = Vector3(0.0, 0.24, 0.46)
				cape_node.extra_cull_margin = 1.2
				cape_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			else:
				if not _cape_cache.has(c_idx):
					_cape_cache[c_idx] = Kit.cape_wing_mesh(c_idx)
				cape_node.mesh = _cape_cache[c_idx]
				cape_node.material_override = armour
				cape_node.position = Vector3(0.0, 0.06, 0.46)
				cape_node.extra_cull_margin = 0.4
				cape_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cape_node.visible = true
			if cape_clasp_node:
				if _cape_cloth:
					if not _clasp_cache.has(c_idx):
						_clasp_cache[c_idx] = Kit.cape_clasp_mesh(c_idx)
					cape_clasp_node.mesh = _clasp_cache[c_idx]
					cape_clasp_node.visible = true
				else:
					cape_clasp_node.visible = false
		else:
			_cape_cloth = false
			cape_node.visible = false
			if cape_clasp_node:
				cape_clasp_node.visible = false


func _build_giant_forms() -> void:
	_piglin_root = Node3D.new()
	_piglin_root.visible = false
	add_child(_piglin_root)
	_piglin_torso = MeshInstance3D.new()
	_piglin_torso.mesh = Kit.piglin_part(&"body")
	_piglin_torso.material_override = armour
	_piglin_torso.position = Vector3(0, 1.02, 0)
	_piglin_root.add_child(_piglin_torso)
	_piglin_head = MeshInstance3D.new()
	_piglin_head.mesh = Kit.piglin_part(&"helmet")
	_piglin_head.material_override = armour
	_piglin_head.position = Vector3(0, 0.78, -0.04)
	_piglin_torso.add_child(_piglin_head)
	for hand in [-1, 1]:
		var arm := MeshInstance3D.new()
		arm.mesh = Kit.piglin_part(&"upper_arm", hand)
		arm.material_override = armour
		arm.position = Vector3(0.52 * hand, 0.14, 0)
		_piglin_torso.add_child(arm)
		var glove := MeshInstance3D.new()
		glove.mesh = Kit.piglin_part(&"glove", hand)
		glove.material_override = armour
		glove.position = Vector3(0, -0.30, 0)
		arm.add_child(glove)
		var thigh := MeshInstance3D.new()
		thigh.mesh = Kit.piglin_part(&"thigh", hand)
		thigh.material_override = armour
		thigh.position = Vector3(0.22 * hand, -0.30, 0)
		_piglin_torso.add_child(thigh)
		var boot := MeshInstance3D.new()
		boot.mesh = Kit.piglin_part(&"boot", hand)
		boot.material_override = armour
		boot.position = Vector3(0, -0.28, 0)
		thigh.add_child(boot)
		_piglin_limbs.append(Limb.new(hand, arm, glove, thigh, boot))
	_dragon_root = Node3D.new()
	_dragon_root.visible = false
	_dragon_root.position = Vector3(0, 1.65, 0)
	_dragon_root.scale = Vector3.ONE * 0.42
	add_child(_dragon_root)
	var d_body := MeshInstance3D.new()
	d_body.mesh = Kit.dragon_body_mesh()
	d_body.material_override = armour
	_dragon_root.add_child(d_body)
	for s in [-1, 1]:
		var wp := Node3D.new()
		wp.position = Vector3(float(s) * 1.65, 0.95, -0.8)
		var wing := MeshInstance3D.new()
		wing.mesh = Kit.dragon_wing_mesh(s)
		wing.material_override = armour
		wp.add_child(wing)
		_dragon_root.add_child(wp)
		_dragon_wings.append(wp)
	_dragon_face = MeshInstance3D.new()
	_dragon_face.mesh = Creature.part_mesh("dragon_face")
	_dragon_face.material_override = armour
	_dragon_face.visible = false
	_dragon_root.add_child(_dragon_face)


## A small monster changes with the dimension it appears in.
func add_forms(looks: Array) -> void:
	for kind: String in looks:
		var form := Creature.new()
		add_child(form)
		form.build(kind, armour)
		_forms[kind] = form

## A shield on the left arm for Capture the Flag.
func add_guard() -> void:
	_guard = MeshInstance3D.new()
	_guard.mesh = Creature.part_mesh("held_shield")
	_guard.material_override = armour
	_guard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_guard.visible = false
	torso.add_child(_guard)

func _contact(track: Track, p: Vector3) -> void:
	var y: float = track.height_at(p.x,p.z)
	shadow.visible = y > -80 and p.y >= y-.15
	if not shadow.visible:
		return
	var f: float = track.height_at(p.x,p.z-.6)
	var b: float = track.height_at(p.x,p.z+.6)
	var slope := atan((f-b)/1.2) if absf(f-b) < .75 else 0.0
	var radius := clampf(1.0 - (p.y-y)*.06,.55,1.0)
	shadow.global_transform = Transform3D(Basis(Vector3.RIGHT,slope).scaled(Vector3.ONE*radius), Vector3(p.x,y+.056,p.z))


func pose(dt: float, t: float, sim: Match, camera: Camera3D, first: bool) -> void:
	var p: Vector3 = runner.pos
	var lens := camera.global_position
	var previous := visible
	position = p
	step = false
	landed = false
	wing_beat = false
	var jailed_mate: bool = runner.knocked_out and runner.id > 0
	var dragon_done: bool = runner.giant and sim.defeated_bosses.has("dragon")
	var out_of_sight: bool = runner.zombie and p.y < -40.0
	visible = not jailed_mate and not dragon_done and not out_of_sight and (not first or runner.id > 0) and lens.distance_squared_to(p) < 225.0*225.0
	if runner.id == 0 and first and not runner.knocked_out and runner.flung <= 0.0:
		var fp_rising: bool = runner.air > 0.07
		if incoming < -3.0 and runner.vy >= -0.2 and not fp_rising:
			landed = true
		incoming = runner.vy
		var fp_step_now := floori(runner.stride / PI)
		step = fp_step_now != foot_beat and not fp_rising and runner.moving
		foot_beat = fp_step_now
	if runner.giant:
		if _last_spot != Vector3.INF and runner.stun > 0.0 and runner.flung <= 0.0:
			var jump := _last_spot - p
			if jump.length() > 4.0 and jump.length() < 40.0:
				_shoved = jump
		_last_spot = p
		_shoved = _shoved.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * dt))
		position += _shoved + Vector3.UP * minf(2.2, _shoved.length() * 0.14)
	if not visible:
		return
	var who: int = runner.id
	# A pursuer's long body reaches past the follow camera before it reaches the player.
	var gap := 0.0 if not runner.giant else (1.4 if first else 5.9)
	var looming: float = sim.giant_turn() if sim.race != null else 0.0
	if runner.giant and sim.race != null:
		# Turned to face its victim, the camera should see all of the giant.
		gap = 0.0 if looming > 0.0 else gap
		scale = _creeper_base_scale * lerpf(1.0, LOOM[sim.giant_era()], looming)
	if gap != _lens_gap:
		armour.set_shader_parameter("lens_gap", gap)
		_lens_gap = gap
	var fade := 1.0
	var sight: Vector3 = lens - sim.player.pos - Vector3.UP
	var distance := sight.length()
	# The follow camera shortens on impact with a wall or tower.
	# Fade the local helmet before the short boom enters its shell.
	if not who:
		var head_distance := lens.distance_to(p+Vector3.UP*1.65)
		fade = smoothstep(.91,2.13,head_distance)
	elif distance > .15:
		var offset: Vector3 = p - sim.player.pos
		var dir := sight / distance
		var along := offset.dot(dir)
		# The shader clears a giant from the follow camera and leaves the rear view alone.
		var by_lens: bool = runner.giant and sim.mode != "adventure"
		if along > .0 and along < distance + .45 and not by_lens:
			var side := (offset - dir * along).length()
			fade = .14 + .86 * smoothstep(.49,1.29,side)
		if first:
			fade = maxf(.10, smoothstep(.33,1.1,lens.distance_to(p+Vector3.UP*1.5)))
		elif sim.mode != "adventure" and not runner.zombie:
			fade = minf(fade, smoothstep(1.3, 3.2, lens.distance_to(p + Vector3.UP * 1.4)))
	var spawn_fade: float = runner.spawn_fade
	var emerge := clampf(1.0 - spawn_fade / 0.75, 0.0, 1.0) if spawn_fade > 0.0 else 1.0
	if spawn_fade > 0.0:
		position.y -= (1.0 - emerge) * 0.9
		fade *= emerge
	var z: bool = runner.zombie
	if not z and runner.side != 1:
		if runner.cloak > 0.0:
			visible = false
			return
		if runner.hidden:
			var dist_p: float = p.distance_to(sim.player.pos)
			if dist_p > 14.0:
				visible = false
				return
			fade *= clampf(1.0 - smoothstep(4.0, 14.0, dist_p), 0.12, 1.0)
	elif not z and runner.side == 1:
		if runner.cloak > 0.0:
			fade *= 0.34 + 0.07 * sin(t * 10.0)
		elif runner.hidden:
			fade *= 0.56
	if fade != _opacity:
		armour.set_shader_parameter("opacity", fade)
		_opacity = fade
	var ko: bool = runner.knocked_out
	var flung_now: bool = runner.flung > 0.0
	var rising: bool = runner.air > .07 and not ko and not flung_now
	if z and runner.creeper and runner.creeper_fuse > 0.0:
		var pulse_f := 1.0 - clampf(float(runner.creeper_fuse) / 0.90, 0.0, 1.0)
		scale = _creeper_base_scale * (1.0 + 0.34 * pulse_f)
		var flash_on := calm or int(t * 20.0) % 2 == 0
		_creeper_lit = true
		armour.set_shader_parameter("charge", Color(1.45, 1.45, 1.45) if flash_on else Color("2a6620"))
	elif _creeper_lit:
		_creeper_lit = false
		scale = _creeper_base_scale
		_last_tier = -1
	if z and not _creeper_lit and runner.slip_timer > 0.0:
		_slip_lit = true
		var slip_sheen := Color("2b6cff").lerp(Color("9d3cff"), 0.5 + 0.5 * sin(t * 14.0)) * 0.85
		armour.set_shader_parameter("charge", slip_sheen)
	elif z and _slip_lit:
		_slip_lit = false
		_last_tier = -1
	if z and not _creeper_lit and not _slip_lit and runner.windup > 0.0:
		_wind_lit = true
		var warning := Color(1.5, 0.75, 0.10) if runner.look == "blaze" else Color(1.5, 0.12, 0.08)
		armour.set_shader_parameter("charge", warning * (0.55 + 0.45 * sin(t * 26.0)))
	elif _wind_lit:
		_wind_lit = false
		_last_tier = -1
	if z and not _creeper_lit and not _slip_lit and not _wind_lit:
		if runner.hit_flash > 0.0:
			armour.set_shader_parameter("charge", Color(1.6, 1.45, 1.2) * clampf(runner.hit_flash / 0.22, 0.3, 1.0))
			_last_tier = -1
		elif runner.mob_tier != _last_tier:
			_last_tier = runner.mob_tier
			var tints := [Color.BLACK, Color("201400"), Color("300a14"), Color("220a3a")]
			armour.set_shader_parameter("charge", tints[clampi(runner.mob_tier, 0, tints.size() - 1)])
	elif not z:
		var a_tier: int = clampi(int(runner.armor_tier), 0, Kit.ARMOR_TIERS.size() - 1)
		if a_tier != _last_armor_tier:
			_last_armor_tier = a_tier
			var t_spec: Dictionary = Kit.ARMOR_TIERS[a_tier]
			armour.set_shader_parameter("armor_tint", t_spec.primary)
			armour.set_shader_parameter("armor_mix", 0.0 if a_tier == 0 else (0.94 if a_tier == 4 else 0.86))
			armour.set_shader_parameter("armor_metal", float(t_spec.metal))
			if a_tier > 0:
				if not _overlay_cache.has(a_tier):
					_overlay_cache[a_tier] = Kit.armor_overlay_mesh(a_tier)
				armor_overlay.mesh = _overlay_cache[a_tier]
				armor_overlay.visible = true
			else:
				armor_overlay.visible = false
		if held_tool:
			var tool_kind: String = runner.held_kind()
			var tool_tier: int = runner.tool_tier(tool_kind)
			_tool_motion.sample(tool_kind, runner.swing_progress())
			var tool_key := "" if tool_kind.is_empty() else (tool_kind + "_" + str(tool_tier))
			if tool_key != _last_tool_key:
				_last_tool_key = tool_key
				if tool_kind.is_empty():
					held_tool.visible = false
				else:
					if not _tool_cache.has(tool_key):
						_tool_cache[tool_key] = Creature.part_mesh("held_rod") if tool_kind == "rod" else Kit.held_tool_mesh(tool_kind, tool_tier)
					held_tool.mesh = _tool_cache[tool_key]
					held_tool.visible = true
		if armor_overlay.visible:
			if runner.armor_clad > 0.7:
				var p_clad := clampf((1.25 - float(runner.armor_clad)) / 0.55, 0.0, 1.0)
				var snap := 1.0 + 0.68 * pow(1.0 - p_clad, 2.2) - 0.14 * sin(p_clad * PI) * (1.0 - p_clad)
				armor_overlay.scale = Vector3.ONE * snap
				armor_overlay.position = Vector3(0.0, 0.24 * pow(1.0 - p_clad, 2.0), 0.0)
			else:
				armor_overlay.scale = Vector3.ONE
				armor_overlay.position = Vector3.ZERO
		var armor_glow: Color = (Kit.ARMOR_TIERS[a_tier].glow * (0.75 if a_tier == 4 else 0.35)) if a_tier > 0 else Color.BLACK
		if a_tier > 0 and runner.armor_clad > 0.0:
			var pulse := clampf(float(runner.armor_clad) / 0.9, 0.0, 1.0)
			armor_glow = armor_glow.lerp(Kit.ARMOR_TIERS[a_tier].trim * 1.35, pulse)
		var desired_charge := (Color("4ceeff").lerp(Color("ffe85d"), 0.5 + 0.5 * sin(t * 28.0)) * 1.15) if runner.zapped > 0.0 else (Color("66e0ff") * 0.65 if runner.cloak > 0.0 else (Color("28e8a8") * 0.42 if runner.hidden else armor_glow))
		if runner.oiled > 0.0:
			var oil_sheen := Color("38e8ff").lerp(Color("c84dff"), 0.5 + 0.5 * sin(t * 8.0)) * 0.80
			desired_charge = oil_sheen if desired_charge == Color.BLACK else desired_charge.lerp(oil_sheen, 0.78)
		elif runner.slow_timer > 0.0:
			var slow_tint := Color("b07320") * (0.62 + 0.12 * sin(t * 5.0))
			desired_charge = slow_tint if desired_charge == Color.BLACK else desired_charge.lerp(slow_tint, 0.72)
		if runner.hit_flash > 0.0:
			desired_charge = Color(1.6, 1.45, 1.2) * clampf(runner.hit_flash / 0.22, 0.3, 1.0)
		elif runner.windup > 0.0 and sim.runners[runner.windup_at].side == 1:
			# A rival about to swing at another racer flashes red.
			desired_charge = Color(1.5, 0.12, 0.08) * (0.55 + 0.45 * sin(t * 26.0))
		if desired_charge != _last_charge:
			_last_charge = desired_charge
			armour.set_shader_parameter("charge", desired_charge)
	var blend := 1.0 - exp(-dt * 16.0) if previous else 1.0
	running = lerpf(running, 1.0 if (runner.moving and not ko) else 0.0, blend)
	leap = lerpf(leap, 1.0 if rising else 0.0, blend)
	diving = lerpf(diving, 1.0 if (runner.dash > 0 and not ko) else 0.0, blend)
	sneaking = lerpf(sneaking, 1.0 if (runner.crouch and not ko) else 0.0, blend)
	if incoming < -3.0 and runner.vy >= -.2 and not rising:
		landing = minf(1.0, -incoming*.08)
		landed = true
	incoming = runner.vy
	landing = maxf(0.0, landing - dt*5.45)
	var slipping: bool = z and runner.slip_timer > 0.0 and not flung_now and not ko
	var slow_heavy: bool = not z and not ko and runner.slow_timer > 0.0 and runner.oiled <= 0.0
	var slip_side := 1.0 if who % 2 == 0 else -1.0
	var holding_tool: bool = not z and held_tool.visible
	var striking: bool = holding_tool and runner.swing > 0.0 and not ko and not flung_now
	var facing: float = -runner.heading
	if striking:
		# Commit to the aim during the cut, then blend back into the stride.
		facing = lerp_angle(-runner.swing_heading, facing, smoothstep(0.61, 1.0, _tool_motion.phase))
	if flung_now:
		rotation.x += dt * 7.5
		rotation.z += dt * 5.2
	else:
		var turn: float = angle_difference(rotation.y, facing)
		rotation.y += turn * (1.0 - exp(-dt * (47.0 if striking else 19.0)))
		if slipping:
			rotation.x = -0.10 * sin(t * 11.0 + who)
			rotation.z = 0.28 * sin(t * 15.0)
		else:
			rotation.x = 0.0
			rotation.z = 0.0
	var turn_angle: float = 0.0 if flung_now else angle_difference(rotation.y, facing)
	var phase: float = runner.stride
	var sway := sin(phase) * running
	var step_now := floori(phase/PI)
	step = step_now != foot_beat and not rising and not flung_now and runner.moving and not ko
	foot_beat = step_now
	var breath := sin(t*3.75 + who)
	var bounce := .074*absf(sway) + .015*breath*(1.0-running) - landing*.112
	var tilt := clampf(turn_angle,-.7,.7)
	if ko:
		torso.position.y = .56 + .02 * sin(t * 3.0 + who)
		torso.rotation = Vector3(.46, 0.0, .09 * sin(t * 2.4 + who))
		helmet.rotation = Vector3(.30, .12 * sin(t * 1.9 + who), .08)
	elif runner.creeper:
		torso.position.y = .91 + bounce
		torso.rotation = Vector3(-.05 * running, -.06 * sway, -.05 * sway - .14 * tilt)
		helmet.rotation = Vector3(.04 * breath, .08 * sway + .22 * tilt, .06 * sin(t * 3.8 + who))
		if slipping:
			torso.rotation.z += 0.14 * slip_side
			helmet.rotation.z += 0.22 * sin(t * 18.0 + who)
	else:
		var slow_lean := -0.16 if slow_heavy else 0.0
		torso.position.y = .978 + bounce - .28 * sneaking
		torso.rotation = Vector3(-.024 - .13*running - .29*diving - .18*landing - .24*sneaking + slow_lean, -.088*sway, -.055*sway - .21*tilt)
		helmet.rotation = Vector3(-torso.rotation.x*.79 + .026*breath, .09*sway + .28*tilt, .154*sin(t*4.2+who) if z else .027*sway)
		if slipping:
			torso.rotation.z += 0.14 * slip_side
			helmet.rotation.z += 0.22 * sin(t * 18.0 + who)
	if striking:
		var twist := _tool_motion.chest()
		torso.rotation += twist
		helmet.rotation -= twist * 0.72
		torso.position.y -= (0.105 if _tool_motion.pick else 0.055) * _tool_motion.follow * (1.0 - leap)
	if runner.zapped > 0.0:
		torso.rotation.z += 0.14 * sin(t * 36.0)
		helmet.rotation.z += 0.36 * sin(t * 24.0)
	elif runner.stun > 0:
		helmet.rotation.z += .22 * sin(t*22.0)
	if not z:
		var blink := absf(fposmod(t+who,3.8)-1.9)
		eyes.scale.y = maxf(.08,smoothstep(.02,.085,blink))
		fabric.set_shader_parameter("time",t)
		wind = lerpf(wind, minf(1.0, .13 + .75*running + .48*leap + .41*diving),blend)
		fabric.set_shader_parameter("wind", wind)
		for k in 2:
			tails[k].visible = fade > .33
			tails[k].rotation = Vector3(-torso.rotation.x + .042*k, -.28+.63*k-.26*tilt, .13*sin(t*6.25+k))
		if _cape_cloth and cape_node:
			cape_fabric.set_shader_parameter("time", t)
			cape_fabric.set_shader_parameter("wind", wind)
			cape_node.visible = fade > .33
			cape_node.rotation = Vector3(-torso.rotation.x + 0.08, -0.18 * tilt, 0.05 * sin(t * 5.2 + who))
	for pair in limbs:
		var s: int = pair.sign
		var leg_swing := s*sway
		var knee := -.088 - maxf(0,-leg_swing)*.88 - landing*.39
		var jump_leg := 1.35 if s == 1 else -.56
		if slipping:
			var flail := sin(t * 22.0 + float(who) * 1.3) * float(s)
			pair.thigh.rotation = Vector3(0.85 * flail - 0.15, 0.0, 0.22 * float(s) * (0.5 + 0.5 * sin(t * 19.0)))
			pair.boot.rotation.x = -0.35 - maxf(0.0, -flail) * 0.85
		else:
			var thigh_pitch := lerpf(.045 + .90*leg_swing + landing*.36,jump_leg,leap) - torso.rotation.x*.53 + .32*sneaking
			pair.thigh.rotation = Vector3(thigh_pitch, 0.0, .04*s*(leap+running))
			pair.boot.rotation.x = lerpf(knee,-.95 if s == 1 else -.44,leap) - .55*sneaking
		var arm_swing := -.19 - leg_swing*.84 + .08*breath*(1.0-running)
		var arm_y := .03*s
		var arm_z := ((.9 if flung_now else .092)+.10*running+.16*leap)*s
		var elbow := .36 + .42*running
		if flung_now:
			arm_swing = -1.6 + 0.5 * s
			elbow = 0.2
		elif runner.zapped > 0.0:
			arm_swing = -0.35
			arm_z = 0.55 * s
			elbow = 0.35
		elif slipping:
			arm_swing = 1.15 + 0.95 * sin(t * 20.0 + float(s) * 1.6 + float(who))
			arm_y = 0.28 * float(s) * cos(t * 16.0)
			arm_z = (0.72 + 0.34 * sin(t * 18.0 + float(who))) * float(s)
			elbow = 0.25 + 0.45 * absf(sin(t * 19.0 + float(s)))
		elif z and runner.windup > 0.0:
			# Both arms go up before a blow lands.
			arm_swing = 2.75 + 0.10 * sin(t * 30.0)
			arm_z = 0.30 * s
			elbow = 0.42
		elif z:
			arm_swing = 1.23 + .20*sway + .15*s
			elbow = .15 + .09*sin(t*8.0)
		elif s == 1 and holding_tool:
			var shoulder := _tool_motion.shoulder(breath)
			arm_swing = shoulder.x
			arm_y = shoulder.y
			arm_z = shoulder.z
			elbow = _tool_motion.elbow()
		elif striking and _tool_motion.bow:
			# The free hand draws the string back to the cheek.
			arm_swing = lerpf(arm_swing, 1.18, _tool_motion.wind)
			arm_z -= 0.42 * _tool_motion.wind
			elbow = lerpf(elbow, 1.55, _tool_motion.wind)
		elif striking:
			# The free arm braces for a chop and counterbalances a slash.
			arm_swing = lerpf(arm_swing, 0.54, _tool_motion.wind) - 0.58 * _tool_motion.follow
			arm_z -= 0.36 * _tool_motion.drive
			elbow += 0.56 * _tool_motion.drive
		elif s == 1 and runner.carry:
			arm_swing = .22 + .02*sway
			elbow = 1.16
		else:
			arm_swing = lerpf(arm_swing,-.90 if s == 1 else 1.13,leap)
			elbow = lerpf(elbow,.51,leap)
		pair.arm.rotation = Vector3(arm_swing, arm_y, arm_z)
		pair.glove.rotation.x = elbow
	if holding_tool:
		_tool_motion.position_tool(held_tool, grip, self)
	if striking:
		var tier: int = runner.tool_tier(runner.swing_kind)
		var tint: Color = Kit.ARMOR_TIERS[tier].blade_glow
		if _tool_motion.pick:
			tint = tint.lerp(Kit.GOLD, 0.8)
		_tool_motion.draw_trail(_tool_trail, to_local(held_tool.global_position), tint)
	elif _tool_trail:
		_tool_trail.visible = false
	if runner.creeper and _creeper_legs.size() == 4:
		for li in 4:
			var s_diag := 1.0 if (li == 0 or li == 3) else -1.0
			if slipping:
				_creeper_legs[li].rotation.x = s_diag * sin(t * 24.0 + float(li) * 0.9) * 0.95
				_creeper_legs[li].rotation.z = (0.28 if li % 2 == 1 else -0.28) * (0.5 + 0.5 * sin(t * 18.0 + float(li)))
			else:
				_creeper_legs[li].rotation.x = s_diag * sway * 0.78
				_creeper_legs[li].rotation.z = 0.0
	if not _forms.is_empty():
		var form: Creature = _forms.get(runner.look)
		torso.visible = form == null
		for kind in _forms:
			_forms[kind].visible = _forms[kind] == form
		if form != null:
			form.pose(t, runner, sway, bounce, tilt, breath)
			step = step and runner.look != "blaze"
	if runner.giant and looming > 0.0 and sim.giant_era() == 0:
		_crawl(torso, helmet, limbs, looming, t)
	if _guard != null:
		_guard.visible = runner.guard > 0.0 and fade > 0.3 and (runner.guard > 2.0 or fmod(t, 0.3) < 0.2)
		if _guard.visible:
			_guard.position = Vector3(-0.44, 0.02, -0.52)
			_guard.rotation = Vector3(-torso.rotation.x, 0.24, 0.0)
	if runner.giant and _piglin_root and _dragon_root:
		var era: int = sim.giant_era()
		torso.visible = (era == 0)
		_piglin_root.visible = (era == 1)
		_dragon_root.visible = (era == 2)
		if era == 1:
			_piglin_torso.position.y = 1.02 + bounce
			_piglin_torso.rotation = Vector3(-0.08 * running - 0.06, -0.09 * sway, -0.06 * sway - 0.16 * tilt + (0.14 * slip_side if slipping else 0.0))
			_piglin_head.rotation = Vector3(0.06 * breath, 0.10 * sway + 0.25 * tilt, 0.06 * sin(t * 3.8))
			for pair in _piglin_limbs:
				var s_p: int = pair.sign
				if slipping:
					var p_flail := sin(t * 20.0 + float(who) * 1.1) * float(s_p)
					pair.thigh.rotation.x = 0.85 * p_flail - 0.12
					pair.boot.rotation.x = -0.30 - maxf(0.0, -p_flail) * 0.8
					pair.arm.rotation = Vector3(1.05 + 0.85 * sin(t * 20.0 + float(s_p) * 1.5), 0.22 * float(s_p), 0.65 * float(s_p))
					pair.glove.rotation.x = 0.28 + 0.35 * absf(sin(t * 20.0 + float(s_p)))
				else:
					var l_sw := float(s_p) * sway
					pair.thigh.rotation.x = 0.05 + 0.85 * l_sw
					pair.boot.rotation.x = -0.08 - maxf(0.0, -l_sw) * 0.7
					pair.arm.rotation = Vector3((0.92 + 0.26 * sin(t * 5.2)) if s_p == 1 else (0.75 + 0.20 * l_sw), 0.05 * s_p, 0.14 * s_p)
					pair.glove.rotation.x = 0.25 if s_p == 1 else 0.18
			if looming > 0.0:
				_crawl(_piglin_torso, _piglin_head, _piglin_limbs, looming, t)
		elif era == 2:
			_dragon_root.position.y = 1.65 + 0.34 * sin(t * 2.8)
			_dragon_root.rotation = Vector3(-0.14 + 0.06 * sin(t * 1.9), 0.0, -0.25 * tilt)
			_dragon_root.position.y = lerpf(_dragon_root.position.y, 0.56 + 0.03 * sin(t * 2.8), looming)
			_dragon_face.visible = looming > 0.0
			var flap := 0.54 * sin(t * 4.4)
			for wing in _dragon_wings:
				# Rear up with both wings turned to the camera like sails.
				wing.rotation.x = -1.05 * looming
			_dragon_wings[0].rotation.z = flap
			_dragon_wings[1].rotation.z = -flap
			step = false
			var wing_now := floori((t * 4.4 + PI * 0.5) / TAU)
			if wing_now != _wing_phase:
				wing_beat = previous
				_wing_phase = wing_now
	if flung_now or spawn_fade > 0.35:
		shadow.visible = false
	else:
		_contact(sim.track,p)
	shield.visible = (not flung_now) and (ko or sim.shield(runner)) and fade > .75
	if shield.visible:
		var base_tint := Color("ffca38") if ko else (Color("6cfaff") if runner.side == 1 else Color("ffc169"))
		var sh_strength := 1.0
		var sh_tint := base_tint
		if not ko:
			var left := maxf(float(sim.boosts.shield) if runner.side == 1 else 0.0, float(runner.safe))
			if runner.dash > 0.0 and left <= 0.0:
				left = 10.0
			if left < 5.0:
				var frac := clampf(left / 5.0, 0.0, 1.0)
				var flick := 0.52 + 0.48 * sin(t * (26.0 if left < 2.2 else 13.0))
				sh_strength = clampf(lerpf(0.18, 1.0, frac) * flick, 0.08, 1.0)
				sh_tint = base_tint.lerp(Color("ffbe2e"), clampf((3.0 - left) / 3.0, 0.0, 0.72))
		layer.set_shader_parameter("tint", sh_tint)
		layer.set_shader_parameter("strength", sh_strength)
		layer.set_shader_parameter("time", t * (2.6 if ko else 1.0))
		shield.scale = Vector3.ONE * (1.0 + (.08 if ko else .018) * sin(t * (6.0 if ko else 8.0) + who))
	if stun_spiral:
		stun_spiral.visible = (not flung_now and not ko and runner.stun > 0.0)
		if stun_spiral.visible:
			stun_spiral.rotation = Vector3(0.22 * sin(t * 7.0), t * 9.5, 0.0)
			stun_spiral.position.y = 2.32 + 0.09 * sin(t * 10.0)


## A giant this size only fits the picture on its hands and knees: the face
## comes down behind the player and big hands slam the road on both sides.
func _crawl(chest: Node3D, head: Node3D, pairs: Array, amount: float, t: float) -> void:
	var beat := t * 7.5
	chest.position.y = lerpf(chest.position.y, 0.12 + 0.03 * absf(sin(beat)), amount)
	chest.rotation = chest.rotation.lerp(Vector3(-1.22, 0.10 * sin(beat), 0.09 * sin(beat)), amount)
	head.rotation = head.rotation.lerp(Vector3(1.26 + 0.07 * sin(t * 5.0), 0.12 * sin(t * 2.6), 0.10 * sin(t * 3.4)), amount)
	for pair in pairs:
		var slam := sin(beat + (0.0 if pair.sign == 1 else PI))
		pair.arm.rotation = pair.arm.rotation.lerp(Vector3(1.95 + 0.75 * slam, 0.0, 0.62 * pair.sign), amount)
		pair.glove.rotation.x = lerpf(pair.glove.rotation.x, 0.35 - 0.25 * slam, amount)

func pose_preview(t: float, yaw: float) -> void:
	visible = true
	position = Vector3.ZERO
	rotation = Vector3(0.0, yaw, 0.0)
	if shadow:
		shadow.visible = false
	if shield:
		shield.visible = false
	if stun_spiral:
		stun_spiral.visible = false
	if armor_overlay:
		armor_overlay.visible = false
	if held_tool:
		held_tool.visible = false
	if _opacity != 1.0:
		armour.set_shader_parameter("opacity", 1.0)
		_opacity = 1.0
	if _last_armor_tier != 0:
		armour.set_shader_parameter("armor_mix", 0.0)
		_last_armor_tier = 0
	if _last_charge != Color.BLACK:
		armour.set_shader_parameter("charge", Color.BLACK)
		_last_charge = Color.BLACK
	var who: int = runner.id if runner else 0
	var breath := sin(t * 2.8 + who)
	torso.position.y = 0.978 + 0.018 * breath
	torso.rotation = Vector3(-0.02, 0.04 * sin(t * 1.4), 0.02 * sin(t * 1.1))
	helmet.rotation = Vector3(0.03 * breath, 0.08 * sin(t * 1.05), 0.025 * sin(t * 1.6))
	if eyes:
		var blink := absf(fposmod(t + who * 0.7, 3.8) - 1.9)
		eyes.scale.y = maxf(0.08, smoothstep(0.02, 0.085, blink))
	fabric.set_shader_parameter("time", t)
	fabric.set_shader_parameter("wind", 0.32 + 0.10 * sin(t * 2.1))
	for k in tails.size():
		tails[k].visible = true
		tails[k].rotation = Vector3(0.04 * k, -0.28 + 0.63 * k, 0.10 * sin(t * 4.2 + k))
	if _cape_cloth and cape_node:
		cape_fabric.set_shader_parameter("time", t)
		cape_fabric.set_shader_parameter("wind", 0.36 + 0.12 * sin(t * 2.0))
		cape_node.visible = true
		cape_node.rotation = Vector3(0.06, 0.0, 0.04 * sin(t * 3.8))
	for pair in limbs:
		var s: int = pair.sign
		pair.thigh.rotation = Vector3(0.04 * s, 0.0, 0.03 * s)
		pair.boot.rotation.x = -0.05
		pair.arm.rotation = Vector3(-0.14 + 0.06 * breath, 0.05 * s, 0.14 * s)
		pair.glove.rotation.x = 0.34 + 0.04 * breath
