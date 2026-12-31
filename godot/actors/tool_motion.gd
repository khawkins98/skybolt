extends RefCounted

## One clock drives the body, wrist, first-person hands and trailing edge.
## All angles here are relative to the runner facing forward (-Z).
const TOOL_SCALE := 1.32
const PICK_CONTACT := 0.46
const PICK_LIFT := 0.28
const PICK_END := 0.56
const SWORD_DRAW := 0.17
const SWORD_END := 0.51
const SWORD_TIP := Vector3(0, 1.42, -0.49)
const PICK_TIP := Vector3(0, 0.86, -0.66)

var pick := false
var bow := false
var phase := 1.0
var wind := 0.0
var follow := 0.0
var drive := 0.0

func sample(kind: String, progress: float) -> void:
	pick = kind == "pickaxe"
	bow = kind == "bow"
	phase = progress
	if bow:
		# The arrow leaves at once. Snap the bow up, hold the aim and lower it.
		wind = _raise(phase)
		follow = 0.0
		drive = wind
		return
	# Lift the pick for longer and let its head settle after the chop.
	var ready := PICK_LIFT if pick else SWORD_DRAW
	var release := smoothstep(ready, PICK_END if pick else SWORD_END, phase)
	var recover := smoothstep(0.65 if pick else 0.56, 1.0, phase)
	wind = smoothstep(0.0, ready, phase) * (1.0 - release)
	follow = release * (1.0 - recover)
	drive = wind + follow

static func _raise(at: float) -> float:
	return smoothstep(-0.05, 0.10, at) * (1.0 - smoothstep(0.62, 1.0, at))

func chest() -> Vector3:
	if bow:
		return Vector3(-0.05, 0.52, 0.0) * wind
	if pick:
		return Vector3(0.15 * wind - 0.32 * follow, -0.17 * wind + 0.20 * follow, 0.08 * wind)
	return Vector3(0.07 * wind - 0.14 * follow, -0.46 * wind + 0.56 * follow, 0.09 * wind - 0.11 * follow)

func shoulder(breath: float) -> Vector3:
	var guard := Vector3(0.54 + 0.06 * breath, -0.12, 0.22)
	if bow:
		return guard.lerp(Vector3(1.52, -0.46, 0.10), wind)
	var raised := Vector3(2.18, -0.20, 0.50) if pick else Vector3(1.10, -0.78, 0.56)
	var finish := Vector3(1.34, 0.18, 0.08) if pick else Vector3(1.27, 0.86, -0.12)
	return guard * (1.0 - drive) + raised * wind + finish * follow

func elbow() -> float:
	if bow:
		return lerpf(0.42, 0.04, wind)
	return 0.42 + (0.50 if pick else 0.26) * wind - 0.32 * follow

func tool_basis(at: float) -> Basis:
	if bow:
		# Carried slanted at the side, upright to shoot.
		var up := _raise(at)
		return Basis.from_euler(Vector3(lerpf(-0.42, 0.0, up), lerpf(-0.35, 0.0, up), lerpf(-0.55, -0.10, up)))
	# The authored meshes point up and slightly forward. Rotate the actual
	# striking tip onto the arc, independently of the elbow and torso.
	var tip := PICK_TIP if pick else SWORD_TIP
	var yaw: float
	var pitch: float
	if pick:
		var lift := smoothstep(0.0, PICK_LIFT, at)
		var drop := smoothstep(PICK_LIFT, PICK_END, at)
		var rebound := smoothstep(0.59, 0.72, at)
		yaw = 0.10 + 0.09 * lift - 0.34 * drop + 0.25 * smoothstep(0.66, 1.0, at)
		pitch = 0.68 + 1.04 * lift - 2.08 * drop + 0.16 * rebound + 0.88 * smoothstep(0.71, 1.0, at)
	else:
		var draw := smoothstep(0.0, SWORD_DRAW, at)
		var cut := smoothstep(SWORD_DRAW, SWORD_END, at)
		var return_to_guard := smoothstep(0.56, 1.0, at)
		yaw = 0.23 + 1.12 * draw - 2.66 * cut + 1.54 * return_to_guard
		pitch = 0.94 - 0.39 * draw - 0.76 * cut + 1.15 * smoothstep(0.55, 0.93, at)
	return Basis.from_euler(Vector3(pitch - atan2(tip.y, -tip.z), -yaw, 0.0))

func position_tool(tool: MeshInstance3D, grip: Node3D, root: Node3D) -> void:
	# Keep the hilt attached to the palm. Cancel the inherited rotation only.
	var hand := root.global_basis.inverse() * grip.global_basis
	tool.basis = (hand.inverse() * tool_basis(phase)).scaled(Vector3.ONE * TOOL_SCALE)

## Give a runner's trail its mesh and paint before play. The placeholder strip
## lets warm_up.gd draw one before the first strike.
static func dress_trail(trail: MeshInstance3D) -> void:
	var strip := ImmediateMesh.new()
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 3:
		strip.surface_set_color(Color.TRANSPARENT)
		strip.surface_add_vertex(Vector3.ZERO)
	strip.surface_end()
	trail.mesh = strip
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail.material_override = material
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Sample the path in animation time, so lower frame rates still show a smooth
# crescent. One reusable, unlit strip per armed runner, only during the cut.
func draw_trail(trail: MeshInstance3D, hand: Vector3, tint: Color) -> void:
	var start := PICK_LIFT if pick else SWORD_DRAW
	var stop := PICK_END if pick else SWORD_END
	var head := minf(phase, stop)
	var tail := maxf(start, phase - 0.23)
	trail.visible = head - tail > 0.01 and not bow
	if not trail.visible:
		return
	var strip := trail.mesh as ImmediateMesh
	var tip := PICK_TIP if pick else SWORD_TIP
	var opacity := 1.0 - smoothstep(stop, stop + 0.23, phase)
	strip.clear_surfaces()
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 13:
		var u := float(i) / 12.0
		var point := tool_basis(lerpf(tail, head, u)) * tip * TOOL_SCALE
		strip.surface_set_color(Color(tint, 0.10 * u * opacity))
		strip.surface_add_vertex(hand + point * (1.0 - 0.52 * u))
		strip.surface_set_color(Color(tint.lerp(Color.WHITE, 0.38 * u), sqrt(u) * opacity))
		strip.surface_add_vertex(hand + point)
	strip.surface_end()
