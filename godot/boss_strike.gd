extends SubViewport

## A close-up of the actual gate model, independent of the player's camera.
## The match has already applied the answer, even on the last heart.
const Bosses = preload("bosses.gd")
const IMPACT := 0.46
const READY := 1.05
const INTRO := "Your answers are your weapons! Each correct answer takes one heart from the boss."
const MISS := "That shot missed. Try a new puzzle!"
const HITS := {
	"dragon": ["Direct hit! The dragon lost a heart!", "Last heart gone! You beat the dragon!"],
	"warden": ["You hit the Warden! One heart down!", "You beat the Warden! The dragon is next!"],
}

var boss: String
var title: String
var before: int
var maximum: int
var hit: bool
var detail: String
var word := ""
var spoken_hint := ""
var elapsed := 0.0
var calm: bool
var _model := Bosses.new()

func _init(enc: Dictionary, landed: bool, message: String, reduced_motion: bool) -> void:
	boss = enc.boss
	title = enc.name
	before = enc.hp
	maximum = enc.max_hp
	hit = landed
	detail = message
	calm = reduced_motion
	own_world_3d = true
	transparent_bg = true
	size = Vector2i(640, 380)
	msaa_3d = Viewport.MSAA_2X

func _ready() -> void:
	add_child(_model)
	_model.build_portrait(boss)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -28, 0)
	light.light_energy = 1.7
	add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 15.0 if boss == "dragon" else 13.0
	camera.position = Vector3(7, 9, 24)
	add_child(camera)
	camera.look_at(Vector3.ZERO)
	_model.pose_portrait(0.0, false, calm)

func hearts() -> int:
	return before - int(hit and elapsed >= IMPACT)

func defeated() -> bool:
	return hit and before == 1

func step(dt: float, audio) -> void:
	var previous := elapsed
	elapsed += dt
	if previous < IMPACT and elapsed >= IMPACT:
		audio.fx("smash" if hit else "retry")
		audio.read(HITS[boss][int(defeated())] if hit else MISS, word, spoken_hint)
	_model.pose_portrait(elapsed - IMPACT, hit, calm)
