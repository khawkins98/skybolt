extends Node3D

## A runner's pose is derived from the distance travelled and the physics
## state. Waiting, jumping, landing, turning and carrying all blend together.
const Kit = preload("kit.gd")
const PAINT = preload("paint.gdshader")
const CLOTH = preload("cloth.gdshader")
const SHADOW = preload("shadow.gdshader")
const BUBBLE = preload("bubble.gdshader")

var runner
var torso: MeshInstance3D
var helmet: MeshInstance3D
var eyes: MeshInstance3D
var limbs := []
var shadow: MeshInstance3D
var shield: MeshInstance3D
var grip: Node3D
var armour := ShaderMaterial.new()
var fabric := ShaderMaterial.new()
var layer := ShaderMaterial.new()
var tails: Array[Node3D] = []
var running := 0.0
var leap := 0.0
var diving := 0.0
var landing := 0.0
var incoming := 0.0
var wind := 0.0
var _opacity := 1.0
var _bubble_ko := false
var _last_tier := -1
var _last_charge := Color(-1, -1, -1)
var sneaking := 0.0
var foot_beat := 0
var step := false


func build(actor, kit: Kit) -> void:
	runner = actor
	scale = kit.body_scale
	position = runner.pos
	rotation.y = -runner.heading
	armour.shader = PAINT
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
		limbs.append({"arm": shoulder, "glove": glove, "thigh": thigh, "boot": boot, "sign": hand})
		if hand == 1:
			grip = Node3D.new()
			glove.add_child(grip)
			grip.position = Vector3(0,-.30,-.04)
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


func _contact(track: RefCounted, p: Vector3) -> void:
	var y: float = track.height_at(p.x,p.z)
	shadow.visible = y > -80 and p.y >= y-.15
	if not shadow.visible:
		return
	var f: float = track.height_at(p.x,p.z-.6)
	var b: float = track.height_at(p.x,p.z+.6)
	var slope := atan((f-b)/1.2) if absf(f-b) < .75 else 0.0
	var radius := clampf(1.0 - (p.y-y)*.06,.55,1.0)
	shadow.global_transform = Transform3D(Basis(Vector3.RIGHT,slope).scaled(Vector3.ONE*radius), Vector3(p.x,y+.056,p.z))


func pose(dt: float, t: float, sim: RefCounted, camera: Camera3D, first: bool) -> void:
	var p: Vector3 = runner.pos
	var lens := camera.global_position
	var previous := visible
	position = p
	step = false
	var jailed_mate: bool = runner.knocked_out and runner.id > 0
	visible = not jailed_mate and (not first or runner.id > 0) and lens.distance_squared_to(p) < 225.0*225.0
	if not visible:
		return
	var who: int = runner.id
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
		if along > .0 and along < distance + .45:
			var side := (offset - dir * along).length()
			fade = .14 + .86 * smoothstep(.49,1.29,side)
		if first:
			fade = maxf(.10, smoothstep(.33,1.1,lens.distance_to(p+Vector3.UP*1.5)))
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
	if z and runner.mob_tier != _last_tier:
		_last_tier = runner.mob_tier
		var tints := [Color.BLACK, Color("6e4a05"), Color("7a184f"), Color("128fa6")]
		armour.set_shader_parameter("charge", tints[clampi(runner.mob_tier, 0, tints.size() - 1)])
	elif not z:
		var desired_charge := Color("66e0ff") * 0.65 if runner.cloak > 0.0 else (Color("28e8a8") * 0.42 if runner.hidden else Color.BLACK)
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
	incoming = runner.vy
	landing = maxf(0.0, landing - dt*5.45)
	if flung_now:
		rotation.x += dt * 7.5
		rotation.z += dt * 5.2
	else:
		rotation.x = 0.0
		rotation.z = 0.0
		var turn: float = angle_difference(rotation.y,-runner.heading)
		rotation.y += turn * (1.0 - exp(-dt*19.0))
	var turn_angle: float = 0.0 if flung_now else angle_difference(rotation.y, -runner.heading)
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
	else:
		torso.position.y = .978 + bounce - .28 * sneaking
		torso.rotation = Vector3(-.024 - .13*running - .29*diving - .18*landing - .24*sneaking, -.088*sway, -.055*sway - .21*tilt)
		helmet.rotation = Vector3(-torso.rotation.x*.79 + .026*breath, .09*sway + .28*tilt, .154*sin(t*4.2+who) if z else .027*sway)
	if runner.stun > 0:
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
	for pair in limbs:
		var s: int = pair.sign
		var leg_swing := s*sway
		var knee := -.088 - maxf(0,-leg_swing)*.88 - landing*.39
		var jump_leg := 1.35 if s == 1 else -.56
		pair.thigh.rotation.x = lerpf(.045 + .90*leg_swing + landing*.36,jump_leg,leap) - torso.rotation.x*.53 + .32*sneaking
		pair.thigh.rotation.z = .04*s*(leap+running)
		pair.boot.rotation.x = lerpf(knee,-.95 if s == 1 else -.44,leap) - .55*sneaking
		var arm_swing := -.19 - leg_swing*.84 + .08*breath*(1.0-running)
		var elbow := .36 + .42*running
		if flung_now:
			arm_swing = -1.6 + 0.5 * s
			elbow = 0.2
		elif z:
			arm_swing = 1.23 + .20*sway + .15*s
			elbow = .15 + .09*sin(t*8.0)
		elif s == 1 and runner.carry:
			arm_swing = .22 + .02*sway
			elbow = 1.16
		else:
			arm_swing = lerpf(arm_swing,-.90 if s == 1 else 1.13,leap)
			elbow = lerpf(elbow,.51,leap)
		pair.arm.rotation = Vector3(arm_swing, .03*s, ((.9 if flung_now else .092)+.10*running+.16*leap)*s)
		pair.glove.rotation.x = elbow
	if flung_now or spawn_fade > 0.35:
		shadow.visible = false
	else:
		_contact(sim.track,p)
	shield.visible = (not flung_now) and (ko or sim.shield(runner)) and fade > .75
	if shield.visible:
		if ko != _bubble_ko:
			_bubble_ko = ko
			layer.set_shader_parameter("tint", Color("ffca38") if ko else (Color("6cfaff") if runner.side == 1 else Color("ffc169")))
		layer.set_shader_parameter("time", t * (2.6 if ko else 1.0))
		shield.scale = Vector3.ONE * (1.0 + (.08 if ko else .018) * sin(t * (6.0 if ko else 8.0) + who))
