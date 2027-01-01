extends Node

const Journal = preload("journal.gd")
const Track = preload("track.gd")
const Music = preload("sound.gd")
const Overlay = preload("overlay.gd")
const Mode = preload("mode.gd")
const Scenario = preload("scenario.gd")
const Offers = preload("offers.gd")
const Villagers = preload("halls/villagers.gd")
const Halls = preload("halls/round.gd")
const Guide = preload("adventure_guide.gd")
const Kit = preload("actors/kit.gd")
const ToolMotion = preload("actors/tool_motion.gd")
const StorePreview = preload("store_preview.gd")
const WarmUp = preload("warm_up.gd")
const STORE_PREVIEW_RECT := Rect2(88, 200, 436, 392)
const HALL_TURN_MULTIPLIER := 1.65
const ANSWER_HOVER_DELAY := 0.35
const DOOR_LINES := ["The door swings open!", "Another passage is revealed!", "A new hall awaits!",
	"Creak! What is around the corner?", "The walls fold into a new hall!"]
const HALL_PICKUPS := {
	"hall_sun_coin": ["star", "You found a sun coin!"],
	"hall_gum_shield": ["star", "You found a shield! It blocks gum once."],
	"hall_moth": ["pad", "A moth lent you its speed!"],
	# A chest describes its own prize.
	"hall_chest_sword": ["chest_open", ""],
	"hall_chest_armour": ["chest_open", ""],
	"hall_chest_charm": ["chest_open", ""],
}
const STEP := 1.0 / 60.0
## Quiet time after a screen opens by itself mid-play. Clicks meant for a sword
## must not choose a subject or answer a puzzle, and each stray one extends it.
const CALM := 0.7
const CALM_AGAIN := 0.35
const ISO_OFFSET := Vector3(19.5, 26.5, 27.0)
const MAP_PERIOD := 1.0 / 15.0
const REAR_PERIOD := 1.0 / 30.0
const STRIKE_BUFFER := 0.10
const BOW_BUFFER := 0.35
## What a puzzle was opened for, when leaving it returns to that screen.
const ENCOUNTER_KINDS := ["barrier", "boss", "jailbreak", "rescue", "checkpoint_rally"]
const STALL_KINDS := ["blacksmith", "trader", "scout_riddle"]
const ARMOR_CLIPS := ["", "iron_armor", "gold_armor", "diamond_armor", "netherite_armor"]

var journal := Journal.new()
var prefs: Dictionary = journal.data
var audio := Music.new()
var ui := Overlay.new()
var state := "lobby"
var mode := "flag"
## Keep the lobby selection when a solo scenario overrides Free roam.
var exploring := false:
	get: return _scenario.free_roam if _scenario else exploring
var sim
var track
var arena
var cover_view
var harvest_target: Dictionary = {}
var _mouse_mining := false
var _mine_impact: Dictionary = {}
var party
var bosses
var camera: Camera3D
var rear_view: SubViewport
var rear_camera: Camera3D
var map_view: SubViewport
var map_camera: Camera3D
var _inset_delay := 0.0
var show_fps := false
var stage: Node3D
var started := false
var travel_seen: Array = []
var map_hint_zone := -1
var keys := {}
var jump := false
var dash := false
var fire := false
var _queued_strike := Vector2.INF
var _queued_harvest := -1
var bow_held := false
var _bow_press := 0.0   # A press just before the bow is ready still shoots.
var yaw := 0.0
var view := 0.0
var pitch := -0.22
var pitch_view := -0.22
var boom := 6.1
var mouse_settle := 0.0
var danger_flash := 0.0
var shake := 0.0
var timer := 0.0
var accumulator := 0.0
var on_pad := false
var announcement := ""
var announce_left := 0.0
## While this runs, routine news cannot replace the message on screen.
var headline := 0.0
var announcement_tip := false
var _hall_pickups_seen := {}
var _hovered_answer := -1
var _hovered_offer := ""
var riddle_choice := -1
var trade_choice := -1
## The stall or crafting offer waiting for the confirm button.
var deal := ""
var _answer_hover_left := 0.0
var active_zone := -1
var reward := 0
var record := false
var frozen_round := false
## The player switched to another window, perhaps before the round loaded.
var _away := false
var return_page := "lobby"
var topics_from_classroom := false
var last_click_page := ""
var seed_input := ""
# A preview reserves this number until launch. Outdoor games keep their saved world.
var next_maze := Halls.fresh_world()
var _outdoor_mode := "flag"
var practice_count := 0
var drag_slot := -1
var drag_from := Vector2.ZERO
var drag_at := Vector2.ZERO
var quiz_context := {"kind": "boost", "on_correct": Callable()}
const BossStrike = preload("boss_strike.gd")
var boss_strike: BossStrike
var encounter_banner := ""
var _scenario: Scenario
var editing_name := false
var name_input := ""
var freed_mate_name := ""
var forged_armor_name := ""
var healed := false
var store_member := 0
var store_tab := "sets"
var store_return := "lobby"
var quit_return := "lobby"
var store_preview: StorePreview
var store_preview_gear := {"outfit": 0, "hat": 0, "cape": 0}
var store_preview_skin := 0
var store_dragging := false
var store_drag_x := 0.0
var round_tokens := 0
var _starting_bank := Vector2i.ZERO
var marked_place := -1
var _road_guide := Guide.new()
var iso_zoom := false
var _boss_framing := 0.0
var _lookout := 0.0
var iso_mouse_pos := Vector2(720.0, 405.0)
var iso_aim_world := Vector3.ZERO
var iso_aim_valid := false
var iso_aim_direction := Vector2.ZERO
var iso_cam_pos := Vector3.ZERO
var calm := 0.0
## Short rising labels for loot earned by the player, drawn by the HUD.
var floaters: Array[Dictionary] = []

func _reset_quiz_context() -> void:
	quiz_context = {"kind": "boost", "on_correct": Callable()}

func _update_camera_near() -> void:
	if camera:
		camera.near = 0.06 if prefers_first_view() else 0.25

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	add_child(audio)
	audio.setup(prefs)
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(ui)
	ui.setup(self)
	store_preview = StorePreview.new()
	add_child(store_preview)
	apply_preferences()
	preview()

func _notification(what):
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		drag_slot = -1
		_away = true
		if state == "play":
			change("pause")
	if what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_away = false
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()

func request_quit() -> void:
	if state == "confirm_quit":
		return
	journal.write()
	quit_return = "pause" if state == "play" else ("lobby" if state == "loading" else state)
	if state == "loading":
		_dispose()
	change("confirm_quit")

func preview(selection: String = mode) -> void:
	if not Mode.SPECS.has(selection):
		return
	mode = selection
	map_hint_zone = -1
	track = Track.new(mode, next_maze if mode == "halls" else prefs.route)
	if mode == "halls":
		travel_seen = []
		return
	_outdoor_mode = mode
	var key = mode + str(prefs.route)
	if not prefs.discoveries.has(key):
		prefs.discoveries[key] = []
	travel_seen = prefs.discoveries[key]

func apply_preferences():
	get_viewport().msaa_3d = Viewport.MSAA_2X if prefs.quality else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.0 if prefs.quality else 0.7
	if arena and arena.sun:
		arena.sun.shadow_enabled = prefs.quality
	if sim:
		sim.easy = prefs.easy
	if DisplayServer.get_name() != "headless":
		var full = DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if full != prefs.fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if prefs.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	audio.sync(state not in ["lobby","play"] or (sim != null and mode == "halls"))
	journal.write()

func _draw_bow() -> void:
	if mode in ["adventure", "flag"] and sim:
		started = true
		bow_held = true
		_bow_press = BOW_BUFFER

func _rest_bow() -> void:
	bow_held = false
	_bow_press = 0.0

func change(page: String) -> void:
	if state in ["riddle", "trade", "stall", "craft", "classroom"]:
		audio.stop()
	riddle_choice = -1
	trade_choice = -1
	deal = ""
	_hovered_offer = ""
	_hovered_answer = -1
	_answer_hover_left = 0.0
	map_hint_zone = -1
	_road_guide.cancel()
	keys.clear()
	drag_slot = -1
	if page == "play" and state != "loading":
		# A held movement key survives reading, a jump or dash never does.
		for code: Key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			if Input.is_physical_key_pressed(code):
				keys[code] = true
		if mode == "adventure" and Input.is_physical_key_pressed(KEY_Q):
			keys[KEY_Q] = true
	dash = false
	jump = false
	fire = false
	_mouse_mining = false
	_queued_strike = Vector2.INF
	_rest_bow()
	if page != "play":
		if map_view:
			map_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if rear_view:
			rear_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_inset_delay = 0.0
	state = page
	store_dragging = false
	if store_preview:
		store_preview.set_active(page == "store")
	ui.reset()
	if page == "play":
		mouse_settle = 0.15
	if stage:
		stage.process_mode = Node.PROCESS_MODE_INHERIT if state=="play" else Node.PROCESS_MODE_DISABLED
	if DisplayServer.get_name() != "headless":
		var is_iso: bool = bool(Mode.of(mode).get("isometric", false))
		var capture := state == "play" and not is_iso and not OS.has_feature("web")
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
	audio.sync(page not in ["play","lobby"] or (sim != null and mode == "halls"))

func needs_mouse_capture() -> bool:
	return OS.has_feature("web") and state == "play" and not Mode.of(mode).get("isometric", false) and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED

func _dispose():
	if boss_strike:
		boss_strike.queue_free()
		boss_strike = null
	_scenario = null
	_reset_quiz_context()
	audio.unbind_stage()
	if stage:
		stage.queue_free()
	stage = null
	rear_view = null
	rear_camera = null
	map_view = null
	map_camera = null
	party = null
	bosses = null
	arena = null
	cover_view = null
	harvest_target = {}
	_mine_impact = {}
	camera = null
	sim = null
	encounter_banner = ""

func launch(selection: String = mode, roam: bool = exploring) -> void:
	var request := Scenario.new(selection, roam)
	if not request.rules or not Mode.SPECS.has(request.mode):
		return
	_dispose()
	_scenario = request
	mode = request.mode
	if mode == "halls":
		preview()
		next_maze = Halls.fresh_world(track.variant)
	elif not track or track.mode != mode or track.variant != prefs.route:
		preview()
	_away = false
	change("loading")
	# A cancelled load and its replacement can both see state == "loading".
	for frame in 2:
		await get_tree().process_frame
		if _scenario != request:
			return
	_reset_round()
	_build_stage(request)
	apply_preferences()
	align_camera()
	if not await _warm_up(request):
		return
	discover()
	change("pause" if _away else "play")
	if request.boss_rush:
		notify("Deep Warden first!", 3.2)
	elif not exploring:
		audio.say(mode)

func _reset_round() -> void:
	_hall_pickups_seen.clear()
	announcement_tip = false
	started = false
	on_pad = false
	jump = false
	dash = false
	fire = false
	record = false
	frozen_round = false
	announce_left = 0
	headline = 0.0
	active_zone = -1
	accumulator = 0
	practice_count = 0
	forged_armor_name = ""
	healed = false
	floaters.clear()
	calm = 0.0
	round_tokens = 0
	_starting_bank = Vector2i(prefs.coins, prefs.tokens)
	danger_flash = 0.0
	iso_zoom = false
	marked_place = -1
	_boss_framing = 0.0
	iso_aim_valid = false
	iso_aim_direction = Vector2.ZERO
	iso_cam_pos = Vector3.ZERO

func _build_stage(request: Scenario) -> void:
	var spec := Mode.of(request.mode)
	stage = Node3D.new()
	add_child(stage)
	audio.bind_stage(stage)
	camera = Camera3D.new()
	camera.far = 180.0 if spec.isometric else 590.0
	_update_camera_near()
	stage.add_child(camera)
	camera.current = true
	sim = request.start(track, prefs.easy)
	sim.player.name = prefs.player_name
	if not sim.halls:
		sim.boosts = prefs.boosts
	sim.cue.connect(event)
	if sim.halls:
		arena = load("res://halls/stage.gd").new()
		stage.add_child(arena)
		arena.setup(sim.halls)
	else:
		arena = load("res://world.gd").new()
		stage.add_child(arena)
		arena.build(track)
	if sim.cover:
		cover_view = load("res://cover_view.gd").new()
		stage.add_child(cover_view)
	party = load("res://actors.gd").new()
	stage.add_child(party)
	party.build(sim,prefs.scarf,prefs.skin,prefs.squad_gear)
	if not exploring and (sim.has_bosses() or mode == "run"):
		bosses = load("res://bosses.gd").new()
		stage.add_child(bosses)
		bosses.build(track, sim.has_bosses())
	if spec.has_rear_view and not exploring:
		rear_view = SubViewport.new()
		rear_view.size = Vector2i(320,180)
		rear_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		stage.add_child(rear_view)
		rear_camera = Camera3D.new()
		rear_view.add_child(rear_camera)
		rear_camera.far = 110
		rear_camera.fov = 43
		rear_camera.current = true
	if exploring or spec.has_minimap:
		map_view = SubViewport.new()
		map_view.size = Vector2i(360, 360)
		map_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		stage.add_child(map_view)
		map_camera = Camera3D.new()
		map_camera.fov = 52.0
		map_camera.far = 160.0
		map_view.add_child(map_camera)
		map_camera.current = true
	party.extra_camera = map_camera if map_camera else rear_camera

## Compile this match's shaders while "Building world" is on screen. The map
## and mirror draw to their own surfaces, so they need the same warm-up.
func _warm_up(request: Scenario) -> bool:
	# WebGL compiles the shaders it needs as they appear. Rehearsing every
	# material at once can block the browser's main thread during loading.
	if OS.has_feature("web"):
		return true
	var cameras: Array[Camera3D] = [camera]
	var inset := map_view if map_view else rear_view
	if inset:
		inset.render_target_update_mode = SubViewport.UPDATE_ONCE
		cameras.append(map_camera if map_camera else rear_camera)
	if sim.halls:
		# Present the lighting step before the first expensive 3D draw.
		stage.visible = false
		ui.queue_redraw()
		await get_tree().process_frame
		if _scenario != request:
			return false
		stage.visible = true
	var trays := WarmUp.rehearse(stage, cameras, sim.halls == null)
	await get_tree().process_frame
	if _scenario != request:
		# The old stage owns the trays and inset. Never touch its replacement.
		return false
	for tray in trays:
		tray.free()
	if inset:
		# Its last picture has the specks in it. Replace it before play.
		inset.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true

func align_camera():
	yaw = 0
	view = 0
	pitch = -0.14 if (sim and sim.boss_rush) else (-0.075 if prefers_first_view() else -0.22)
	pitch_view = pitch
	boom = 6.1
	shake = 0.0
	iso_cam_pos = Vector3.ZERO
	if camera:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	_update_camera_near()
	if not sim.halls:
		arena.focus_on(sim.player.pos)
		arena.update_atmosphere(10.0, track.zone_kind(sim.player.pos.z))
	follow(0.25)
	party.update(0.2, camera, first_view())
	if bosses:
		bosses.update(0.0, sim)

func prefers_first_view() -> bool:
	return prefs.halls_first if mode == "halls" else prefs.first

## During a giant moment the camera turns to face the player, even in first person.
func first_view() -> bool:
	return prefers_first_view() and not Mode.of(mode).get("isometric", false) and not (sim and sim.giant_turn() > 0.0)

## Opens a screen the player did not ask for.
func interrupt(page: String) -> void:
	change(page)
	calm = CALM

## Heading at the top of the screen. The isometric camera looks across the road.
func screen_heading() -> float:
	return atan2(-ISO_OFFSET.x, ISO_OFFSET.z) if bool(Mode.of(mode).get("isometric", false)) else view

func toggle_view():
	if sim and Mode.of(mode).get("isometric", false):
		iso_zoom = not iso_zoom
		follow(0.25)
		party.update(0.0, camera, false)
		notify("Close view" if iso_zoom else "Wide view", 1.2)
		ui.queue_redraw()
		return
	var view_key := "halls_first" if mode == "halls" else "first"
	prefs[view_key] = not prefers_first_view()
	pitch = -0.075 if prefers_first_view() else -0.22
	pitch_view = pitch
	shake = 0.0
	if camera:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
	_update_camera_near()
	if sim:
		follow(0.25)
		party.update(0.0, camera, first_view())
		notify("First person" if prefers_first_view() else "Third person",1.3)
	journal.write()

func notify(message: String, life := 2.2):
	announcement_tip = false
	announcement = message
	announce_left = life
	headline = 1.6 if life > 2.2 else 0.0

# The simulation awards a break immediately. Keep the wall in view until
# the pick reaches it, then drop the mesh, debris and impact sound together.
func _show_breaks() -> void:
	if _mine_impact.is_empty() and sim.recent_smashes.is_empty():
		return
	var mining: bool = mode == "adventure" and sim.player.swing_kind == "pickaxe"
	var contact := ToolMotion.PICK_CONTACT if mining else ToolMotion.SWORD_DRAW + 0.14
	if (mining or not _mine_impact.is_empty()) and sim.player.dash <= 0.0 and sim.player.swing_progress() < contact:
		# Both manual and automatic breaks open the path immediately. Clear
		# the mesh early if the runner reaches it during the wind-up.
		var clearance: float = 0.65 + sim.player.velocity.length() * STEP
		# Several simulation steps can put the runner past the struck face.
		var approaching: bool = not _mine_impact.is_empty() and sim.smashed_blocks.has(_mine_impact.id) \
			and sim._inside(sim.player.pos.x, sim.player.pos.z, _mine_impact)
		for point in sim.recent_smashes:
			if sim.player.flat().distance_to(Vector2(point.x, point.z)) <= clearance:
				approaching = true
				break
		if not approaching:
			return
	if not _mine_impact.is_empty():
		arena.hit_harvest(_mine_impact)
		if not sim.smashed_blocks.has(_mine_impact.id):
			audio.fx("hit")
		elif not mining:
			audio.fx("smash")
		shake = maxf(shake, 0.12)
		_mine_impact = {}
	if sim.recent_smashes.is_empty():
		return
	arena.sync_smashed(sim.smashed_blocks)
	for point in sim.recent_smashes:
		party.burst_at(point, 26, Color("ff9e38"))
	sim.recent_smashes.clear()
	if mining:
		audio.fx("smash")
		shake = maxf(shake, 0.22)

func event(key: String, message: String, actor):
	var pickup: Array = HALL_PICKUPS.get(key, [])
	var first_pickup := false
	if not pickup.is_empty():
		first_pickup = not _hall_pickups_seen.has(key)
		_hall_pickups_seen[key] = true
		key = pickup[0]
	if key == "mine":
		_mine_impact = sim.workshop.last_hit
		return
	if key == "gather":
		var block: Dictionary = sim.workshop.last_hit
		var at: Vector3 = sim.workshop.face(block, actor.pos)
		floaters.append({"pos": at + Vector3.UP * 1.6, "text": message, "left": 0.9, "gather": true})
		return
	if key == "smash" and mode == "adventure" and actor == sim.player and not sim.recent_smashes.is_empty():
		return # _show_breaks plays the contact cue.
	var is_other: bool = actor != null and sim != null and actor != sim.player
	if key in ["star","dash","tag","jumpFX","splash","bolt","shock","cloak","slash","smash","forge","armor_block","sword_get","pickaxe_get","shield_bump"]:
		if is_other:
			audio.play_3d(key, actor.pos, 0.0 if key == "shock" else -2.5, 1.0, 46.0 if key == "shock" else 38.0, 6.5 if key == "shock" else 5.5)
		else:
			audio.fx(key)
		if key == "shield_bump" and sim and (actor == sim.player or actor.pos.distance_to(sim.player.pos) < 8.0):
			shake = maxf(shake, 0.14)
		elif key == "shock":
			shake = maxf(shake, 0.38)
		elif key == "smash":
			shake = maxf(shake, 0.22)
		elif key == "forge":
			shake = maxf(shake, 0.22)
			if state == "play" and actor == sim.player and actor.armor_tier > 0:
				audio.say(ARMOR_CLIPS[clampi(int(actor.armor_tier), 0, 4)])
		elif key == "sword_get" and actor == sim.player:
			audio.say("sword")
		elif key == "pickaxe_get" and actor == sim.player:
			audio.say("pickaxe")
		elif key == "armor_block":
			shake = maxf(shake, 0.32)
	elif key == "blast":
		if is_other:
			audio.play_3d("tag", actor.pos, -3.0, 1.0, 38.0, 5.5)
		else:
			audio.fx("tag")
	elif key == "hit_player":
		audio.fx("hit")
		danger_flash = maxf(danger_flash, 0.78)
		shake = maxf(shake, 0.42)
	elif key == "heart_lost":
		audio.fx("hit")
		danger_flash = maxf(danger_flash, 0.85)
		shake = maxf(shake, 0.45)
		if party and actor:
			party.burst(actor, 32)
	elif key == "creeper_hiss":
		if is_other:
			audio.play_3d("creeper_hiss", actor.pos, 0.5, 1.0, 46.0, 7.0)
		else:
			audio.fx("creeper_hiss")
	elif key == "creeper_boom":
		if is_other:
			audio.play_3d("creeper_boom", actor.pos, 0.5, 1.0, 46.0, 7.0)
		else:
			audio.fx("creeper_boom")
		shake = maxf(shake, 0.48)
		if party and actor:
			party.shockwave_ring(actor.pos, 8.5, Color("66ff66"))
			party.burst(actor, 36)
	elif key == "stage_shift":
		# Boss Battle starts in the last district. Keep the Warden as the first target.
		if sim and sim.boss_rush:
			return
		audio.fx("stage_shift")
		shake = maxf(shake, 0.25)
		if party and sim:
			party.burst(sim.player, 34)
	elif key == "stage_start":
		audio.fx("stage_shift")
		shake = maxf(shake, 0.20)
		if party and sim:
			party.burst(sim.player, 28)
	elif key == "bow":
		if is_other:
			audio.play_3d("bow", actor.pos, -6.0, 1.12, 34.0, 5.0)
		else:
			audio.fx("bow")
	elif key == "bow_empty":
		_rest_bow()
		audio.fx("retry", -10.0)
	elif key == "quiver":
		audio.fx("reward")
		if party:
			party.burst(actor, 22)
	elif key == "eat":
		if actor == sim.player:
			audio.fx("eat")
			if party:
				party.burst_at(_just_ahead(actor) + Vector3.UP * 1.3, 14, Color("6bff8a"))
	elif key == "guard_get":
		audio.fx("armor_block")
		if party:
			party.burst_at(_just_ahead(actor) + Vector3.UP * 1.0, 18, Kit.CYAN)
	elif key == "rod_get":
		audio.fx("reward")
		if party:
			party.burst_at(_just_ahead(actor) + Vector3.UP * 1.2, 18, Kit.GOLD)
	elif key == "fireball":
		if is_other:
			audio.play_3d("fireball", actor.pos, -1.0, 1.0, 46.0, 7.0)
		else:
			audio.fx("fireball")
	elif key == "fire_hit":
		audio.play_3d("creeper_boom", actor.pos, -9.0, 1.6, 38.0, 5.5)
		if party:
			party.burst_at(actor.pos + Vector3.UP * 1.1, 24, Color("ff8a2a"))
	elif key == "blink":
		audio.play_3d("blink", actor.pos, -4.0, 1.0, 34.0, 5.0)
		if party:
			party.burst_at(actor.pos + Vector3.UP * 1.4, 18, Color("c65cff"))
	elif key == "rival_hit":
		audio.play_3d("hit", actor.pos, -1.0, 1.15, 38.0, 5.5)
		if party:
			party.burst_at(actor.pos + Vector3.UP * 1.1, 16, Color.WHITE)
	elif key == "rival_out":
		audio.play_3d("ko", actor.pos, 0.0, 1.0, 46.0, 7.0)
		if party:
			party.burst(actor, 34)
	elif key == "giant_moment":
		audio.fx("roar", -1.0, [1.0, 1.22, 0.82][clampi(sim.giant_era(), 0, 2)])
		shake = maxf(shake, 0.5)
		# Face the finish again, so the camera swings back to an open road.
		yaw = roundf(view / TAU) * TAU
		fire = false
		jump = false
		dash = false
	elif key == "giant_lost":
		audio.fx("reward")
	elif key == "mate_back":
		if party:
			party.burst_at(actor.pos + Vector3.UP * 0.9, 24, Kit.CYAN)
	elif key == "discovery":
		audio.fx("reward")
		if party:
			party.shockwave_ring(actor.pos, 5.0, Kit.GOLD)
			party.burst_at(actor.pos + Vector3.UP, 32, Kit.GOLD)
	elif key == "chest_open":
		audio.fx("chest_open")
		if party:
			var cpos: Vector3 = actor.pos if actor else (sim.player.pos if sim else Vector3.ZERO)
			party.burst_at(cpos + Vector3.UP * 0.9, 36, Kit.GOLD)
	elif key == "anvil_buy":
		audio.fx("anvil_buy")
		shake = maxf(shake, 0.20)
		if party and actor:
			party.clad_burst(actor)
	elif key == "slow_grab":
		audio.fx("slow_grab", -11.0 if sim.halls else -4.5)
		if not sim.halls:
			danger_flash = maxf(danger_flash, 0.45)
			shake = maxf(shake, 0.25)
	elif key == "villager":
		audio.fx("villager")
	elif key == "mate_save":
		audio.fx("reward")
		if party and actor:
			party.burst_at(actor.pos + Vector3.UP * 0.9, 32, Kit.CYAN)
	elif key == "stall_open":
		audio.fx("villager")
		encounter_banner = ""
		return_page = "play"
		if message != "":
			notify(message)
		interrupt("stall")
		return
	elif key == "ko_player":
		audio.fx("ko")
		danger_flash = 0.92
		shake = 0.55
		if party and actor:
			party.burst(actor, 40)
		if prefs.turn:
			yaw = 0.0
	elif key == "hit_mob":
		if is_other:
			audio.play_3d("hit", actor.pos, -1.5, 1.18, 36.0, 5.5)
		else:
			audio.fx("hit")
		shake = maxf(shake, 0.14)
	elif key == "ko_mob":
		audio.fx("hit")
		floaters.append({"pos": actor.pos + Vector3.UP * 2.2, "text": "+3 Gold", "left": 0.9})
		if party:
			party.burst(actor, 22)
	elif key == "ko_rival":
		audio.fx("ko")
		shake = maxf(shake, 0.26)
		if party and actor:
			party.burst(actor, 44)
	elif key in ["jailed", "jailbreak", "checkpoint_rally"]:
		audio.fx("retry")
		# The red flash belongs to the player's own hearts. A caught teammate
		# gets the message and the Sky Jail panel instead.
		if key == "jailed":
			shake = maxf(shake, 0.18)
		elif key == "jailbreak":
			danger_flash = 0.95
			shake = maxf(shake, 0.55)
		elif key == "checkpoint_rally":
			danger_flash = maxf(danger_flash, 0.85)
			shake = maxf(shake, 0.45)
	elif key in ["revive", "rescue"]:
		audio.fx("reward")
	elif key in ["grab","score","checkpoint"]:
		audio.say(key)
	elif key in ["pad", "turbo", "aegis"]:
		if is_other:
			audio.play_3d("dash", actor.pos, -2.5, 1.0, 38.0, 5.5)
		else:
			audio.fx("dash")
	if key in ["tag", "hit_player", "blast"] and actor and actor.zapped > 0.0:
		audio.fx("zap")
		if party:
			party.zap_burst(actor)
	if first_pickup:
		var tip: String = pickup[1] if pickup[1] != "" else sim.halls.finds.story
		notify(tip, 3.2)
		announcement_tip = true
		audio.read(tip)
	elif message != "" and not (headline > 0.0 and key in ["pad", "turbo", "aegis", "notice", "checkpoint"]):
		notify(message, 2.5 if key == "armor_block" else 2.2)
	if actor and party:
		if key == "shock":
			party.shockwave_ring(actor.pos, 18.0, Kit.GOLD)
		elif (key == "turbo" and mode == "flag") or (key == "aegis" and mode == "run"):
			party.shockwave_ring(actor.pos, 10.0 if mode == "flag" else 20.0, Kit.CYAN)
		if key == "forge":
			party.clad_burst(actor)
		elif key == "slash":
			party.slash_arc(actor)
		elif key in ["star","tag","blast","score","grab","checkpoint","pad","turbo","aegis","splash","jailed","jailbreak","rescue","revive","shock","cloak","hit_player","armor_block","sword_get","pickaxe_get","shield_bump"]:
			party.burst(actor,9 if key == "star" else (48 if key == "shock" else 36 if key == "armor_block" else 22 if key == "shield_bump" else 28 if key in ["cloak","hit_player","sword_get","pickaxe_get"] else 36))
	if key in ENCOUNTER_KINDS:
		encounter_banner = message
		if key == "boss" and sim.boss_rush and sim.defeated_bosses.has("warden"):
			encounter_banner = "Deep Warden is beaten! Now " + message
		return_page = "play"
		if key == "boss":
			journal.reset_boss()
			audio.read(BossStrike.INTRO)
		else:
			audio.say("classroom")
		interrupt("encounter")
		return
	if actor == sim.player and prefs.turn and Mode.of(mode).has_auto_turn:
		if key == "grab":
			yaw = PI
		elif key == "score":
			yaw = 0.0

func discover():
	if sim.halls:
		return
	if marked_place >= 0:
		var pos: Vector3 = track.places[marked_place].pos
		if sim.player.flat().distance_to(Vector2(pos.x, pos.z)) <= Track.SITE_RADIUS:
			# Wait for a fresh Q press before setting off for the road again.
			keys.erase(KEY_Q)
			marked_place = -1
	var n = track.zone_index(sim.player.pos.z)
	if n == active_zone:
		return
	active_zone = n
	var place = track.zones[n].name
	if not travel_seen.has(place):
		travel_seen.append(place)
		prefs.xp += 5
		journal.write()
		if started and announce_left <= 0.0:
			notify("Discovered " + place + "    +5 Level XP", 2.5)

func finish(show_results := true) -> void:
	if frozen_round or not sim or (sim.halls and not sim.done):
		return
	frozen_round = true
	var result := _scenario.score(sim)
	if not _scenario.free_roam:
		prefs.xp += result.xp
		prefs.rounds += 1
		prefs.tokens += result.tokens
		if not result.record_key.is_empty():
			record = prefs.records.get(result.record_key, INF) > sim.elapsed
			if record:
				prefs.records[result.record_key] = sim.elapsed
		if show_results:
			audio.say("halls_exit" if sim.halls else "victory")
	prefs.coins += result.coins
	# Puzzle, boss and race prizes were banked as they were won. Show what the
	# whole round earned without adding them a second time.
	reward = prefs.coins - _starting_bank.x
	round_tokens = prefs.tokens - _starting_bank.y
	if sim.halls:
		sim.halls.exit_coins = result.coins - sim.coins
	journal.write()
	if show_results:
		change("finish")

func _use_halls(strike := false) -> void:
	var halls: Halls = sim.halls
	if halls.opening >= 0:
		return
	started = true
	var interact := halls.near_door >= 0 or halls.finds.nearby != "" or (halls.near_picture and not halls.walking)
	if strike and (halls.battle.click_to_fight() or not interact):
		halls.battle.swing(halls, sim)
	elif halls.finds.nearby != "" and halls.near_door < 0:
		Villagers.visit(self)
	elif halls.seeking():
		notify("Hold Q to reach the " + halls.finds.NAMES[halls.finds.target].to_lower(), 1.8)
	elif halls.near_picture and not halls.walking:
		halls.reveal_item()
		audio.fx("star", -11.0)
	elif halls.near_door < 0:
		halls.show_trail()
		notify("Hold Q to follow the trail", 1.8)
	elif halls.plan.finale:
		halls.enter_door(true)
	else:
		return_page = "play"
		announce_left = 0.0
		start_quiz(halls.plan.doors[halls.near_door].subject, {"kind": "door"})

func classroom() -> void:
	if sim and sim.halls:
		if state == "play":
			_use_halls()
		return
	# A paused challenge already has a puzzle goal. Keep its hit or rescue.
	if state == "pause" and sim and not sim.active_encounter.is_empty():
		back()
		return
	_reset_quiz_context()
	freed_mate_name = ""
	forged_armor_name = ""
	encounter_banner = ""
	return_page = state
	audio.say("classroom")
	change("classroom")

func back() -> void:
	match state:
		"lobby":
			request_quit()
		"trade", "riddle":
			change("play")
		"craft":
			encounter_banner = ""
			change("play" if sim.active_stall.is_empty() else "stall")
		"play":
			change("pause")
		"stall":
			if sim:
				sim.close_stall()
			encounter_banner = ""
			change("play")
		"pause":
			if sim and not sim.active_encounter.is_empty():
				change("encounter")
			elif sim and not sim.active_stall.is_empty():
				change("stall")
			else:
				change("play")
		"encounter":
			change("pause")
		"boss_strike":
			_continue_boss()
		"map":
			change(return_page)
		"classroom","question","success":
			audio.stop()
			change(_leave_quiz(return_page))
		"topics":
			audio.stop()
			change("classroom" if topics_from_classroom else "question")
		"quit":
			change("pause")
		"confirm_quit":
			change(quit_return)
		"finish":
			action("home")
		"controls","settings":
			change("pause" if sim else "lobby")
		"worlds":
			change("lobby")
		"locker":
			editing_name = false
			change("lobby")
		"store":
			change(store_return)

## Drop the puzzle's goal and name the screen to show next. An unfinished
## challenge or an open stall comes first.
func _leave_quiz(fallback: String) -> String:
	var kind: String = quiz_context.kind
	_reset_quiz_context()
	if sim and kind in ENCOUNTER_KINDS and not sim.active_encounter.is_empty():
		return "encounter"
	if sim and kind in STALL_KINDS and not sim.active_stall.is_empty():
		return "stall"
	return fallback

func start_quiz(power_kind: String, context: Dictionary = {}) -> void:
	quiz_context = {
		"kind": context.get("kind", "boost"),
		"on_correct": context.get("on_correct", Callable()),
	}
	journal.begin(power_kind, quiz_context.kind == "door", quiz_context.kind == "boss")
	open_puzzle()

func open_puzzle():
	audio.prepare_question(journal.question)
	change("question")
	audio.hear_question(journal.target_word())

func _read_choice(slot: int) -> void:
	if slot < 0 or slot >= (Villagers.OFFERS.size() if state == "trade" else 3):
		return
	_hovered_answer = slot
	_answer_hover_left = 0.0
	if state == "trade":
		audio.read(Villagers.offer_speech(slot))
		return
	if state == "riddle":
		audio.read(Villagers.LABELS[slot])
		return
	if journal.task.missed.has(slot):
		return
	if journal.is_tiles():
		audio.pronounce(journal.word_for(slot))
	elif journal.can_read_answer(slot):
		audio.read(journal.speech(journal.answer_text(slot)))

## Enter never pays for one offer while the pointer highlights another.
func _can_confirm(button: String, offer: String) -> bool:
	return ui.selected == button or (ui.selected == "" and ui.pointed in ["", button, offer])

func _pick_deal(id: String) -> void:
	if id == "forge_armor" and (exploring or mode not in ["run", "adventure"] or sim.player.armor_tier >= 4):
		return
	_hovered_offer = id
	_answer_hover_left = 0.0
	encounter_banner = ""
	if not Offers.ready(sim, id, prefs.coins):
		deal = ""
		_strike_deal(id)
		return
	deal = id
	ui.selected = "confirm_deal"
	audio.read(Offers.speech(sim, id))
	ui.queue_redraw()

## Adventure pays with Run Gold. Zombie Run pays with saved coins.
func _forge_armor() -> Dictionary:
	if mode == "adventure":
		return sim.buy_blacksmith("armor", false)
	if prefs.coins < sim.FORGE_COST:
		return {"ok": false, "msg": "Need %d more Bank coins to forge!" % (int(sim.FORGE_COST) - int(prefs.coins))}
	prefs.coins -= sim.FORGE_COST
	_starting_bank.x -= sim.FORGE_COST # Spending is not a smaller prize.
	sim.upgrade_armor()
	journal.write()
	return {"ok": true, "msg": ""}

func _strike_deal(id: String) -> void:
	var res: Dictionary
	if id == "forge_armor":
		res = _forge_armor()
		if res.ok:
			# The armor has its own recording.
			encounter_banner = res.msg
			audio.say(ARMOR_CLIPS[clampi(int(sim.player.armor_tier), 0, 4)])
			ui.queue_redraw()
			return
	elif id.begins_with("craft_"):
		res = sim.workshop.craft(sim, id.trim_prefix("craft_"))
	elif id.begins_with("buy_bs_"):
		res = sim.buy_blacksmith(id.trim_prefix("buy_bs_"), false)
	else:
		res = sim.buy_trader(id.trim_prefix("buy_tr_"), false)
		if res.ok:
			audio.fx("reward")
	if not res.ok:
		audio.fx("retry")
	encounter_banner = res.msg
	audio.read(Offers.spoken(res.msg))
	ui.queue_redraw()

func _update_offer_hover(dt: float) -> void:
	var line := Offers.speech(sim, ui.pointed)
	var target: String = ui.pointed if line != "" else ""
	if target != _hovered_offer:
		_hovered_offer = target
		_answer_hover_left = ANSWER_HOVER_DELAY
	if target == "" or _answer_hover_left <= 0.0 or audio.narration_busy():
		return
	_answer_hover_left -= dt
	if _answer_hover_left <= 0.0:
		audio.read(line)

func _update_answer_hover(dt: float) -> void:
	var target: String = ui.pointed.trim_prefix("hear_")
	var slot := int(target[-1]) if target.begins_with("answer") or (state == "trade" and target.begins_with("hall_")) else -1
	if slot != _hovered_answer:
		_hovered_answer = slot
		_answer_hover_left = ANSWER_HOVER_DELAY
	if slot < 0 or drag_slot >= 0 or _answer_hover_left <= 0.0:
		return
	if audio.narration_busy():
		return
	_answer_hover_left -= dt
	if _answer_hover_left <= 0.0:
		_read_choice(slot)

func submit(slot: int):
	if state != "question" or slot < 0 or slot >= journal.task.order.size() or journal.task.missed.has(slot):
		return
	audio.stop()
	journal.task.preview = -1
	freed_mate_name = ""
	forged_armor_name = ""
	if quiz_context.kind == "door":
		# Both answers get the same cheerful line. The pending door keeps
		# its choices and any help the player opened.
		var solved := journal.answer(slot, false, true)
		if solved and journal.task.get("door_retry", false):
			sim.halls.solved_topic = journal.question.topic
		var line_index: int = sim.halls.opened % DOOR_LINES.size()
		_reset_quiz_context()
		sim.halls.enter_door(solved)
		audio.fx("blink", -13.0, 0.76)
		change("play")
		notify(DOOR_LINES[line_index], 2.2)
		audio.read(DOOR_LINES[line_index])
		return
	if quiz_context.kind == "boss":
		_boss_answer(slot)
		return
	var word := journal.target_word()
	var award_boost: bool = quiz_context.kind == "boost"
	if journal.answer(slot, award_boost):
		practice_count += 1
		audio.fx("reward")
		var on_correct: Callable = quiz_context.on_correct
		if on_correct.is_valid():
			_reset_quiz_context()
			on_correct.call(journal.question, word)
		else:
			audio.cheer(word, journal.power)
			if award_boost and journal.power == "shield" and sim and mode == "flag" and sim.player.stun > 0.0:
				# The stun finishes normally. Don't replay the old hit over the new shield.
				announce_left = 0.0
				headline = 0.0
				danger_flash = 0.0
			if award_boost and not exploring and mode in ["run", "adventure"] and sim:
				healed = sim.player.hp < sim.player.max_hp
				sim.player.hp = mini(sim.player.max_hp, sim.player.hp + 1)
				# The screen promises to free everyone it names.
				var freed: Array[String] = sim.jailed_names()
				if not freed.is_empty():
					sim._revive_all_mates()
					freed_mate_name = ", ".join(freed)
					prefs.coins += 5
					journal.write()
					if party:
						party.burst(sim.player, 36)
				var upg: Dictionary = sim.upgrade_armor()
				if upg.upgraded:
					forged_armor_name = upg.name
					if party:
						party.burst(sim.player, 40)
			change("success")
	else:
		journal.task.preview = -1
		ui.selected = ""
		audio.fx("retry")
		audio.encourage(word, journal.task.missed.size() >= 2, journal.speech(journal.clue()))

## Screens that wait for the player have room for the reason after the reward.
func _explained(message: String, q) -> String:
	var why := str(q.get("why", "")) if q is Dictionary else ""
	return message if why.is_empty() else message + " " + why

func _on_encounter_correct(_q, word := "") -> void:
	if not sim:
		change("lobby")
		return
	var was_kind: String = sim.active_encounter.get("kind", "")
	var res: Dictionary = sim.encounter_correct()
	if res.bonus_coins > 0:
		prefs.coins += res.bonus_coins
		journal.write()
	encounter_banner = ""
	audio.cheer(word)
	match was_kind:
		"barrier":
			notify("Gate open! All your hearts are back!" if mode == "run" else "Gate unlocked! Zombies blasted away!", 2.5)
		"rescue":
			notify("Freed the whole squad! +%d coins!" % res.bonus_coins, 2.8)
		"jailbreak":
			notify("You broke free from Sky Jail! Run!", 2.8)
		"checkpoint_rally":
			notify("Rallied with all your gear! Push on!", 2.8)
	change("play")

func _boss_answer(slot: int) -> void:
	# The final hit clears active_encounter. Keep the pre-hit hearts for the shot.
	var enc: Dictionary = sim.active_encounter.duplicate()
	var hit := journal.answer(slot, false)
	journal.rotate_boss_question()
	_reset_quiz_context()
	var detail: String
	if hit:
		practice_count += 1
		var res: Dictionary = sim.encounter_correct()
		detail = journal.question.why
		encounter_banner = "One correct answer takes one heart."
		if res.revived_name != "":
			encounter_banner = "%s is free! Pick another puzzle." % res.revived_name
		if res.boss_defeated != "":
			prefs.coins += res.bonus_coins
			prefs.tokens += 2
			journal.write()
			notify("%s defeated! +%d coins, +2 tokens!" % [enc.name, res.bonus_coins], 3.0 if enc.boss == "warden" else 3.5)
			if _scenario.after_boss(sim, res.boss_defeated):
				align_camera()
			if sim.done:
				# Bank the win now, even if the player quits during the last shot.
				finish(false)
	else:
		detail = journal.clue()
		sim.encounter_wrong()
		var jailed: Array[String] = sim.jailed_names()
		encounter_banner = "One hit frees %s!" % jailed[0] if not jailed.is_empty() else "Try a new puzzle!"
	boss_strike = BossStrike.new(enc, hit, detail, prefs.calm_motion)
	boss_strike.word = journal.target_word()
	if not hit:
		boss_strike.spoken_hint = journal.speech(detail)
	add_child(boss_strike)
	change("boss_strike")
	audio.fx("bolt")

func _continue_boss() -> void:
	if state != "boss_strike" or boss_strike.elapsed < BossStrike.READY:
		return
	audio.stop()
	boss_strike.queue_free()
	boss_strike = null
	if sim.done:
		change("finish")
	else:
		change("play" if sim.active_encounter.is_empty() else "encounter")

func _on_blacksmith_quiz_correct(q, word: String, item_kind: String) -> void:
	if not sim:
		change("lobby")
		return
	var res: Dictionary = sim.buy_blacksmith(item_kind, true)
	audio.cheer(word)
	encounter_banner = _explained(str(res.get("msg", "Forged %s for free!" % item_kind.capitalize())) if bool(res.get("ok", false)) else str(res.get("msg", "Already at max tier!")), q)
	change("stall")

func _on_trader_quiz_correct(q, word := "") -> void:
	if not sim:
		change("lobby")
		return
	var res: Dictionary = sim.buy_trader("arrows", true)
	audio.cheer(word)
	encounter_banner = _explained(str(res.get("msg", "Free arrows!")) if bool(res.get("ok", false)) else str(res.get("msg", "Your quiver is already full!")), q)
	change("stall")

func _on_scout_riddle_correct(q, word: String, camp: int) -> void:
	if not sim:
		change("lobby")
		return
	var earned: int = int(sim.complete_scout_riddle(camp))
	audio.cheer(word)
	var why_txt: String = str(q.get("why", "")) if q is Dictionary else ""
	if earned > 0:
		encounter_banner = ("Scout Riddle solved! +%d Gold — %s" % [earned, why_txt]) if not why_txt.is_empty() else ("Scout Riddle solved! +%d Run Gold!" % earned)
	else:
		encounter_banner = "Riddle already solved for this camp!"
	change("stall")

func action(id: String):
	if state == "boss_strike" and id != "fullscreen":
		if id == "continue_boss":
			_continue_boss()
		return
	if state == "loading":
		return
	var ui_sound := "click"
	if id in ["close", "dismiss", "cancel_name", "close_stall", "home", "quit"]:
		ui_sound = "back"
	elif id in ["music", "voice", "muted", "easy", "turn", "quality", "calm_motion", "fullscreen", "sensitivity", "expedition", "view", "year3", "year4", "tab_sets", "tab_outfits", "tab_hats", "tab_capes", "spin_left", "spin_right", "reset_preview"] or id.begins_with("skin") or id.begins_with("scarf") or id.begins_with("preview_skin") or id.begins_with("member") or id.begins_with("pick_item"):
		ui_sound = "toggle"
	if id != "muted":
		audio.play_ui(ui_sound)
	if id.begins_with("hall_") and sim and sim.halls:
		Villagers.choose(self, id.trim_prefix("hall_").to_int())
		return
	if Offers.is_offer(id):
		if sim and state == Offers.page(id):
			_pick_deal(id)
		return
	if id.begins_with("play_"):
		launch(id.trim_prefix("play_"))
		return
	match id:
		"craft":
			if sim and sim.workshop and state in ["play", "stall"]:
				encounter_banner = ""
				change("craft")
		"confirm_deal":
			if state in ["stall", "craft", "classroom"] and deal != "":
				var chosen := deal
				# Clear the choice first, so an extra press never spends twice.
				deal = ""
				_strike_deal(chosen)
		"close_stall":
			if sim:
				sim.close_stall()
			encounter_banner = ""
			change("play")
		"quiz_bs_armor","quiz_bs_sword","quiz_bs_pickaxe":
			if sim:
				var item_kind: String = id.substr(8)
				var subj_map := {"armor": "shield", "sword": "speed", "pickaxe": "jump"}
				return_page = "stall"
				start_quiz(subj_map.get(item_kind, "shield"), {
					"kind": "blacksmith",
					"on_correct": _on_blacksmith_quiz_correct.bind(item_kind),
				})
		"quiz_tr_arrows":
			if sim:
				return_page = "stall"
				start_quiz("jump", {
					"kind": "trader",
					"on_correct": _on_trader_quiz_correct,
				})
		"quiz_scout_riddle":
			if sim:
				var camp: int = int(sim.active_stall.get("camp", maxi(0, track.camp_index(sim.player.pos.z))))
				return_page = "stall"
				start_quiz("shield", {
					"kind": "scout_riddle",
					"on_correct": _on_scout_riddle_correct.bind(camp),
				})
		"home":
			audio.stop()
			journal.write()
			_dispose()
			change("lobby")
		"close","resume","dismiss":
			back()
		"ask_quit":
			request_quit()
		"quit_app":
			audio.stop()
			journal.write()
			get_tree().quit()
		"controls","locker","pause","settings","quit":
			change(id)
		"store":
			store_return = state if state in ["lobby", "locker"] else "lobby"
			store_preview_gear = prefs.squad_gear[store_member].duplicate()
			store_preview_skin = int(prefs.skin)
			change("store")
			_sync_store_preview(true)
		"trade_token":
			if prefs.coins >= 100:
				prefs.coins -= 100
				prefs.tokens += 1
				audio.fx("reward")
				journal.write()
		"tab_sets","tab_outfits","tab_hats","tab_capes":
			store_tab = id.substr(4)
			if store_preview:
				store_preview.face_back(store_tab == "capes")
		"buy_preview":
			_buy_store_preview()
		"reset_preview":
			store_preview_gear = prefs.squad_gear[store_member].duplicate()
			store_preview_skin = int(prefs.skin)
			_sync_store_preview(false)
		"spin_left":
			if store_preview:
				store_preview.spin_by(-0.68)
		"spin_right":
			if store_preview:
				store_preview.spin_by(0.68)
		"topics":
			audio.stop()
			# From a reward the previous puzzle is complete. Back goes to the year picker.
			topics_from_classroom = state == "success"
			change(id)
		"browse_speed", "browse_shield", "browse_jump":
			# Browse before starting a puzzle. Keep pending attempts and the match return page.
			audio.stop()
			journal.browse(id.trim_prefix("browse_"))
			topics_from_classroom = true
			change("topics")
		"worlds":
			seed_input = ""
			if mode == "halls":
				preview()
			change("worlds")
		"switch_preview":
			if state == "worlds":
				seed_input = ""
				preview(_outdoor_mode if mode == "halls" else "halls")
		"map":
			if sim and sim.halls:
				if state == "play":
					started = true
					if sim.halls.plan.finale:
						sim.halls.show_trail()
					else:
						sim.halls.switch_door()
				return
			return_page = state
			change("map")
		"roll","apply":
			var number := int(seed_input)
			seed_input = ""
			if id == "apply" and number <= 0:
				return
			if mode == "halls":
				next_maze = Halls.fresh_world(next_maze) if id == "roll" else number
			else:
				prefs.route = randi_range(1000,9999) if id == "roll" else number
				journal.write()
			preview()
		"expedition":
			map_hint_zone = -1
			exploring = not exploring
		"view":
			toggle_view()
		"music","voice","muted","easy","turn","quality","calm_motion","fullscreen":
			prefs[id] = not prefs[id]
			apply_preferences()
			if id == "muted" and not prefs.muted:
				audio.play_ui("toggle")
		"sensitivity":
			var steps: Array[float] = [0.4, 0.7, 1.0, 1.3]
			var next_sens: float = steps[0]
			for s in steps:
				if s > prefs.sensitivity + 0.01:
					next_sens = s
					break
			prefs.sensitivity = next_sens
			apply_preferences()
		"play":
			launch()
		Scenario.BOSS_BATTLE:
			launch(id)
		"replay":
			if state == "finish":
				launch(_scenario.id, _scenario.free_roam)
		"edit_name":
			editing_name = true
			name_input = prefs.player_name
		"save_name":
			var cleaned: String = name_input.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
			if cleaned.length() >= 1 and cleaned.length() <= 18:
				prefs.player_name = cleaned
				if sim:
					sim.player.name = cleaned
				journal.write()
			editing_name = false
		"cancel_name":
			editing_name = false
		"enc_speed","enc_shield","enc_jump":
			if sim and not sim.active_encounter.is_empty():
				start_quiz(id.substr(4), {
					"kind": sim.active_encounter.kind,
					"on_correct": _on_encounter_correct,
				})
		"collect":
			finish()
		"classroom":
			classroom()
		"year3","year4":
			prefs.year = int(id[-1])
			journal.write()
		"speed","shield","jump","another":
			start_quiz(journal.power if id=="another" else id)
		"model":
			journal.task.step += 1
			if journal.question.subject == "Maths":
				# After Reset an example should reveal the first worked step again.
				journal.task.step %= ui.MODELS.Maths.actions_for(journal.question).size()
			if journal.task.support == "Solo":
				journal.task.support = "Model"
		"hear_question":
			audio.hear_question(journal.target_word())
		"sound_out":
			audio.sound_out()
		"hear_word":
			audio.pronounce(journal.target_word())
		"hear_preview":
			if state == "question" and journal.is_tiles() and journal.task.preview >= 0:
				audio.pronounce(journal.word_for(journal.task.preview))
		"confirm_trade":
			if state == "trade":
				Villagers.confirm_trade(self)
		"check_word":
			if state == "question":
				submit(journal.task.preview)
			elif state == "riddle" and riddle_choice >= 0:
				Villagers.check_riddle(self)
		"help":
			action(ui.next_help())
		"Hint","Example":
			journal.help(id)
			audio.stop()
			audio.read(journal.speech(journal.clue()))
		"hear_clue":
			audio.read(journal.speech(journal.clue()))
		"subjects":
			audio.stop()
			change(_leave_quiz("classroom"))
		_:
			if state == "question" and id.begins_with("hear_answer"):
				_read_choice(int(id[-1]))
			elif state in ["question", "riddle"] and id.begins_with("answer"):
				var slot := int(id[-1])
				if state == "riddle":
					riddle_choice = slot
				else:
					if journal.task.missed.has(slot):
						return
					journal.task.preview = slot
				ui.selected = "check_word"
				_read_choice(slot)
			elif id.begins_with("topic"):
				journal.choose_topic(int(id.substr(5)))
				open_puzzle()
			elif id.begins_with("scarf"):
				prefs.scarf = int(id[-1])
				journal.write()
			elif id.begins_with("skin"):
				prefs.skin = clampi(int(id.substr(4)), 0, 5)
				journal.write()
			elif id.begins_with("preview_skin"):
				store_preview_skin = clampi(int(id.substr(12)), 0, 5)
				prefs.skin = store_preview_skin
				journal.write()
				_sync_store_preview(false)
			elif id.begins_with("member"):
				store_member = clampi(int(id.substr(6)), 0, 3)
				store_preview_gear = prefs.squad_gear[store_member].duplicate()
				store_preview_skin = int(prefs.skin)
				_sync_store_preview(false)
			elif id.begins_with("pick_item"):
				_pick_store_item(int(id.substr(9)))
			elif id.begins_with("pin_") and state == "map" and mode == "adventure" and sim:
				var entry := id.substr(4)
				if entry.is_valid_int() and int(entry) >= -1 and int(entry) < track.places.size():
					marked_place = int(entry)
					back()
			elif id.begins_with("directions_") and state in ["map", "worlds"]:
				var index := id.trim_prefix("directions_")
				if index.is_valid_int() and int(index) >= 0 and int(index) < track.zones.size():
					map_hint_zone = int(index)
			elif id.begins_with("warp") and exploring and state == "map" and sim:
				var index := id.trim_prefix("warp")
				if not index.is_valid_int() or int(index) < 0 or int(index) >= track.zones.size():
					return
				var zone = track.zones[int(index)]
				if travel_seen.has(zone.name):
					var dest: Vector3 = sim.player.spawn if zone == track.zones[0] else track.safe_point(zone.z)
					marked_place = -1
					sim.teleport(dest.x,dest.z)
					align_camera()
					discover()
					change(return_page)
					notify(zone.name)
	ui.queue_redraw()

func _sync_store_preview(orient_for_tab := false) -> void:
	if store_preview == null:
		return
	store_preview.show_member(store_member, int(prefs.scarf), store_preview_skin, store_preview_gear)
	if orient_for_tab:
		store_preview.face_back(store_tab == "capes")

func store_set_cost(set_idx: int) -> Dictionary:
	var s: Dictionary = Kit.SETS[clampi(set_idx, 0, Kit.SETS.size() - 1)]
	var slots := [["outfits", Kit.OUTFITS, int(s.outfit)], ["hats", Kit.HATS, int(s.hat)], ["capes", Kit.CAPES, int(s.cape)]]
	var raw := 0
	var locked_count := 0
	for pair in slots:
		var cat: String = pair[0]
		var catalog: Array = pair[1]
		var idx: int = pair[2]
		if idx > 0 and not prefs.unlocked[cat].has(idx):
			raw += int(catalog[idx].cost)
			locked_count += 1
	var cost := raw
	if locked_count >= 2:
		cost = maxi(1, raw - int(s.discount))
	return {"cost": cost, "saved": maxi(0, raw - cost)}

func store_preview_cost() -> Dictionary:
	var slot_defs := [
		["outfits", "outfit", Kit.OUTFITS],
		["hats", "hat", Kit.HATS],
		["capes", "cape", Kit.CAPES],
	]
	var raw := 0
	var locked: Array[Dictionary] = []
	for spec in slot_defs:
		var cat: String = spec[0]
		var key: String = spec[1]
		var catalog: Array = spec[2]
		var idx := int(store_preview_gear.get(key, 0))
		if idx > 0 and not prefs.unlocked[cat].has(idx):
			raw += int(catalog[idx].cost)
			locked.append({"cat": cat, "idx": idx})
	var cost := raw
	if locked.size() >= 2:
		for s in Kit.SETS:
			if int(s.outfit) == int(store_preview_gear.outfit) and int(s.hat) == int(store_preview_gear.hat) and int(s.cape) == int(store_preview_gear.cape):
				cost = maxi(1, raw - int(s.discount))
				break
	return {"cost": cost, "saved": maxi(0, raw - cost), "locked": locked}

func _apply_owned_preview() -> void:
	prefs.squad_gear[store_member] = store_preview_gear.duplicate()
	if store_member == 0:
		prefs.skin = store_preview_skin
	journal.write()

func _pick_store_item(idx: int) -> void:
	if store_tab == "sets":
		if idx < 0 or idx >= Kit.SETS.size():
			return
		var s: Dictionary = Kit.SETS[idx]
		store_preview_gear = {"outfit": int(s.outfit), "hat": int(s.hat), "cape": int(s.cape)}
		if store_member == 0:
			store_preview_skin = int(s.skin)
		if store_preview_cost().cost == 0:
			_apply_owned_preview()
		_sync_store_preview(false)
		return
	var catalog: Array = Kit.OUTFITS if store_tab == "outfits" else (Kit.HATS if store_tab == "hats" else Kit.CAPES)
	var slot_key := "outfit" if store_tab == "outfits" else ("hat" if store_tab == "hats" else "cape")
	if idx < 0 or idx >= catalog.size():
		return
	store_preview_gear[slot_key] = idx
	if store_preview_cost().cost == 0:
		_apply_owned_preview()
	_sync_store_preview(false)

func _buy_store_preview() -> void:
	var info := store_preview_cost()
	var cost := int(info.cost)
	if cost <= 0:
		return
	if int(prefs.tokens) < cost:
		audio.fx("retry")
		return
	prefs.tokens -= cost
	for entry in info.locked:
		var cat: String = entry.cat
		var idx: int = entry.idx
		if not prefs.unlocked[cat].has(idx):
			prefs.unlocked[cat].append(idx)
	prefs.squad_gear[store_member] = store_preview_gear.duplicate()
	if store_member == 0:
		prefs.skin = store_preview_skin
	audio.fx("reward")
	journal.write()
	_sync_store_preview(false)

func _input(e):
	if state == "loading":
		return
	if e is InputEventKey:
		var key = e.physical_keycode if e.physical_keycode != KEY_NONE else e.keycode
		if not e.pressed:
			keys.erase(key)
			if key == KEY_R:
				bow_held = false
			return
		if e.echo:
			return
		if calm > 0.0 and key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_F, KEY_1, KEY_2, KEY_3]:
			calm = maxf(calm, CALM_AGAIN)
			return
		if key == KEY_F11 or (key == KEY_F and e.meta_pressed and e.ctrl_pressed):
			action("fullscreen")
		elif key == KEY_Q and (e.meta_pressed or e.ctrl_pressed):
			request_quit()
			get_viewport().set_input_as_handled()
		elif state=="locker" and editing_name:
			if key == KEY_ESCAPE:
				action("cancel_name")
			elif key == KEY_BACKSPACE:
				name_input = name_input.left(-1)
				ui.queue_redraw()
			elif key in [KEY_ENTER, KEY_KP_ENTER]:
				action("save_name")
			elif e.unicode >= 32 and name_input.length() < 18 and (ui.TITLE.has_char(e.unicode) or ThemeDB.fallback_font.has_char(e.unicode)):
				var ch := String.chr(e.unicode)
				if ch.is_valid_unicode_identifier() or ch in [" ", "-", "'"] or (e.unicode >= 48 and e.unicode <= 57):
					name_input += ch
					ui.queue_redraw()
		elif key == KEY_ESCAPE:
			audio.play_ui("back")
			back()
		elif state == "boss_strike" and key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_continue_boss()
		elif key == KEY_C and state == "craft":
			back()
		elif state=="play":
			match key:
				KEY_C:
					if mode == "adventure":
						action("craft")
					else:
						keys[key] = true
				KEY_B:
					if mode == "flag" and sim.cover.place(sim, Vector2(sin(view), -cos(view))):
						started = true
						audio.fx("smash")
				KEY_E: classroom()
				KEY_M: action("map")
				KEY_V: toggle_view()
				KEY_F3: show_fps = not show_fps
				KEY_Q:
					if sim.halls:
						# A quick tap can start and end between simulation frames.
						sim.halls.press_guide()
						keys[key] = true
					elif Mode.of(mode).get("isometric", false):
						keys[key] = true
					elif not sim.giant_moment():
						yaw += PI
				KEY_P: change("pause")
				KEY_SPACE: jump = true
				KEY_SHIFT: dash = true
				KEY_T:
					if sim.halls:
						started = true
						sim.halls.seek()
				KEY_R:
					if sim.halls:
						sim.halls.finds.drink(sim)
					else:
						_draw_bow()
				KEY_F:
					if sim.halls:
						started = true
						sim.halls.battle.swing(sim.halls, sim)
						return
					fire = true
					if mode == "adventure":
						keys[key] = true
				_: keys[key] = true
		elif state == "trade" and key >= KEY_1 and key <= KEY_5:
			ui.pointed = ""
			action("hall_" + str(key - KEY_1))
		elif state == "trade" and key in [KEY_ENTER, KEY_KP_ENTER] and _can_confirm("confirm_trade", "hall_%d" % trade_choice):
			action("confirm_trade")
		elif state in ["stall", "craft", "classroom"] and deal != "" and key in [KEY_ENTER, KEY_KP_ENTER] and _can_confirm("confirm_deal", deal):
			action("confirm_deal")
		elif state in ["question", "riddle"] and key in [KEY_1, KEY_2, KEY_3]:
			ui.pointed = ""
			action("answer"+str(key-KEY_1))
		elif state in ["question", "riddle"] and key in [KEY_ENTER, KEY_KP_ENTER] and ui.selected in ["", "check_word"]:
			action("check_word")
		elif state=="question" and key==KEY_B:
			action(ui.picture_action())
		elif state=="worlds" and ((key>=KEY_0 and key<=KEY_9) or (key>=KEY_KP_0 and key<=KEY_KP_9)):
			if seed_input.length()<6:
				var digit: int = key - KEY_0 if key <= KEY_9 else key - KEY_KP_0
				seed_input += str(digit)
				ui.queue_redraw()
		elif state=="worlds" and key==KEY_BACKSPACE:
			seed_input = seed_input.left(-1)
			ui.queue_redraw()
		elif state=="worlds" and key in [KEY_ENTER,KEY_KP_ENTER] and seed_input!="":
			action("apply")
		elif key == KEY_V and state in ["lobby","pause"]:
			toggle_view()
		elif key == KEY_E and state in ["lobby","pause"]:
			classroom()
		elif key==KEY_M and state=="pause":
			action("map")
		elif key==KEY_M and state=="map":
			back()
		else:
			ui.keyboard(key,e.shift_pressed)
	elif e is InputEventMouseMotion:
		if state=="play":
			if Mode.of(mode).get("isometric", false):
				iso_mouse_pos = e.position
			elif mouse_settle <= 0.0 and not sim.giant_moment() and not needs_mouse_capture():
				var motion: Vector2 = e.screen_relative
				var sensitivity: float = prefs.sensitivity
				if mode == "halls":
					# Godot can combine several mouse events into this delta.
					sensitivity *= HALL_TURN_MULTIPLIER
				else:
					motion = motion.clamp(Vector2(-38.0, -30.0), Vector2(38.0, 30.0))
				var first := prefers_first_view()
				yaw += motion.x * 0.00105 * sensitivity
				pitch = clampf(pitch - motion.y * 0.00095 * sensitivity, -1.0 if first else -0.75, 0.9 if first else 0.22)
		else:
			if state == "store" and store_dragging and store_preview:
				store_preview.spin_by((e.position.x - store_drag_x) * 0.012)
				store_drag_x = e.position.x
			drag_at = e.position-ui.margin
			ui.hover(e.position)
			if drag_slot >= 0:
				ui.queue_redraw()
	elif e is InputEventMouseButton and not e.pressed:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			bow_held = false
		if e.button_index == MOUSE_BUTTON_LEFT:
			store_dragging = false
			_mouse_mining = false
		if e.button_index == MOUSE_BUTTON_LEFT and drag_slot >= 0:
			var id := "answer"+str(drag_slot)
			drag_slot = -1
			ui.queue_redraw()
			var point: Vector2 = e.position-ui.margin
			if ui.drop_zone().grow(20).has_point(point) or ui.targets.get(id,Rect2()).has_point(point):
				action(id)
	elif e is InputEventMouseButton and e.pressed:
		if calm > 0.0:
			calm = maxf(calm, CALM_AGAIN)
			return
		# Allow repeat swings, but charge only once for a double-click.
		if e.double_click and (last_click_page != state or state in ["craft", "trade", "stall", "classroom", "store"]):
			return
		last_click_page = state
		if state == "play":
			# The browser requires a click inside the game to capture the mouse.
			if e.button_index == MOUSE_BUTTON_LEFT and needs_mouse_capture():
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				mouse_settle = 0.15
				return
			if e.button_index == MOUSE_BUTTON_RIGHT:
				if mode == "adventure":
					iso_mouse_pos = e.position
					_draw_bow()
				else:
					dash = true
			elif e.button_index == MOUSE_BUTTON_LEFT:
				if sim.halls:
					_use_halls(true)
					return
				if mode == "adventure":
					iso_mouse_pos = e.position
					_mouse_mining = true
				fire = true
		elif e.button_index == MOUSE_BUTTON_LEFT:
			ui.hover(e.position)
			if state=="question" and journal.is_tiles() and ui.pointed.begins_with("answer"):
				drag_slot = int(ui.pointed[-1])
				drag_from = e.position-ui.margin
				drag_at = drag_from
			elif state=="store" and STORE_PREVIEW_RECT.has_point(e.position-ui.margin) and not (ui.pointed in ["spin_left", "spin_right"]):
				store_dragging = true
				store_drag_x = e.position.x
			elif ui.pointed != "":
				action(ui.pointed)

func axis(plus,minus):
	return int(keys.has(plus))-int(keys.has(minus))

func _process(dt):
	if state == "boss_strike":
		boss_strike.step(dt, audio)
		ui.queue_redraw()
	elif state in ["question", "riddle", "trade"]:
		_update_answer_hover(dt)
	elif state in ["stall", "craft", "classroom"] and sim:
		_update_offer_hover(dt)
	timer += dt
	mouse_settle = maxf(0.0, mouse_settle - dt)
	danger_flash = maxf(0.0, danger_flash - dt * 1.4)
	shake = maxf(0.0, shake - dt * 1.8)
	if calm > 0.0:
		calm = maxf(0.0, calm - dt)
		ui.queue_redraw()
	for i in range(floaters.size() - 1, -1, -1):
		floaters[i].left -= dt
		if floaters[i].left <= 0.0:
			floaters.remove_at(i)
	if state=="play" or state=="question":
		announce_left = maxf(0,announce_left-dt)
		headline = maxf(0.0, headline - dt)
	if state=="play":
		advance(minf(dt,0.12))
	elif state=="store" and store_preview:
		store_preview.step(minf(dt, 0.05))
		ui.queue_redraw()
	# News is only drawn in play. Its timer waits behind a menu.
	if state in ["play", "lobby", "loading"] or danger_flash > 0.0 or drag_slot >= 0:
		ui.queue_redraw()

func advance(dt: float):
	var is_iso: bool = bool(Mode.of(mode).get("isometric", false))
	var p = sim.player
	var motion := Vector2.ZERO
	var aim_vec := Vector2.ZERO
	if is_iso:
		var cam_fwd := Vector2(-camera.global_basis.z.x, -camera.global_basis.z.z)
		cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() > 0.0001 else Vector2(0.0, -1.0)
		var cam_right := Vector2(camera.global_basis.x.x, camera.global_basis.x.z)
		cam_right = cam_right.normalized() if cam_right.length_squared() > 0.0001 else Vector2(1.0, 0.0)
		motion = (cam_right * float(axis(KEY_D, KEY_A) + axis(KEY_RIGHT, KEY_LEFT)) + cam_fwd * float(axis(KEY_W, KEY_S) + axis(KEY_UP, KEY_DOWN))).limit_length()
		if motion.is_zero_approx() and keys.has(KEY_Q):
			motion = _road_guide.follow_road(sim, marked_place)
		else:
			_road_guide.cancel()
		var ray_o := camera.project_ray_origin(iso_mouse_pos)
		var ray_d := camera.project_ray_normal(iso_mouse_pos)
		iso_aim_valid = absf(ray_d.y) > 0.001
		if iso_aim_valid:
			var t_hit: float = (float(p.pos.y) + 0.5 - ray_o.y) / ray_d.y
			if t_hit > 0.0 and t_hit < 200.0:
				iso_aim_world = ray_o + ray_d * t_hit
			else:
				iso_aim_valid = false
		if iso_aim_valid:
			var delta_aim := Vector2(iso_aim_world.x - p.pos.x, iso_aim_world.z - p.pos.z)
			if delta_aim.length_squared() > 0.05:
				aim_vec = delta_aim.normalized()
		if aim_vec == Vector2.ZERO and motion.length_squared() > 0.01:
			aim_vec = motion.normalized()
		iso_aim_direction = aim_vec if not aim_vec.is_zero_approx() else Vector2(sin(p.heading), -cos(p.heading))
		harvest_target = sim.workshop.target(sim, iso_aim_direction, ray_o, ray_d)
	else:
		if not sim.giant_moment():
			yaw += axis(KEY_RIGHT,KEY_LEFT)*2.05*dt
		# The maze follows the mouse closely. Guided walks keep the gentle turn.
		var direct: bool = sim.halls != null and sim.halls.opening < 0 and not sim.halls.walking
		view = lerp_angle(view,yaw,1.0-exp((-24.0 if direct else -9.5)*dt))
		pitch_view = lerpf(pitch_view,pitch,1.0-exp((-24.0 if direct else -11.0)*dt))
		motion = Vector2(axis(KEY_D,KEY_A),axis(KEY_S,KEY_W)+axis(KEY_DOWN,KEY_UP)).rotated(view)
		aim_vec = Vector2(sin(view), -cos(view))
	if sim.halls:
		sim.halls.forward = Vector3(aim_vec.x, 0, aim_vec.y)
		sim.halls.assist(keys.has(KEY_Q), not motion.is_zero_approx())
		started = started or sim.halls.guiding
	var crouch_now: bool = keys.has(KEY_C) and mode == "flag"
	started = started or motion.length_squared()>0.0 or jump or dash or fire
	accumulator += dt
	while accumulator >= STEP:
		if started and state == "play":
			# Buffer one late press with its original aim. A reset, pause or
			# stun cancels it, and release is tied to the simulation clock.
			var strike_aim := aim_vec
			var harvest_id := -1
			if is_iso:
				# A hold may start before we arrive. Only a fresh press or
				# a buffered press can hit an enemy.
				if fire or (not bow_held and (_mouse_mining or keys.has(KEY_F))):
					harvest_id = harvest_target.get("id", -1)
				if p.swing <= 0.0 or p.knocked_out or p.stun > 0.0:
					_queued_strike = Vector2.INF
				elif fire and p.swing <= STRIKE_BUFFER + STEP:
					_queued_strike = aim_vec
					_queued_harvest = harvest_id
				if _queued_strike.is_finite() and p.swing <= STEP + 0.00001:
					fire = true
					strike_aim = _queued_strike
					harvest_id = _queued_harvest
					_queued_strike = Vector2.INF
			sim.tick(STEP,motion.limit_length(),jump,dash,fire,crouch_now,strike_aim,harvest_id)
			# The tick can end the round or open a stall.
			if (bow_held or _bow_press > 0.0) and state == "play" and not sim.done:
				_bow_press = maxf(0.0, _bow_press - STEP)
				if sim.shoot(aim_vec):
					_bow_press = 0.0
			dash = false
			jump = false
			fire = false
		accumulator -= STEP
	if sim.halls:
		arena.sync(self, dt)
		follow(dt)
		party.update(dt, camera, first_view(), audio)
		if sim.done:
			finish()
		return
	arena.focus_on(p.pos)
	if cover_view:
		cover_view.sync(sim.cover.blocks)
	if is_iso:
		if not harvest_target.is_empty() and sim.smashed_blocks.has(harvest_target.id):
			harvest_target = {}
		arena.focus_harvest(harvest_target)
	arena.update_atmosphere(dt, track.zone_kind(p.pos.z))
	_show_breaks()
	follow(dt)
	party.calm = prefs.calm_motion
	party.update(dt, camera, first_view(), audio)
	if bosses:
		bosses.update(dt, sim)
	discover()
	if sim.done:
		finish()
		return
	if state != "play":
		return
	# Books only prompt. E still pauses play anywhere, including mid-dash.
	on_pad = false
	for pad in track.pads_near(p.pos.z):
		if pad.kind == "classroom" and p.pos.distance_squared_to(Vector3(pad.x, pad.y, pad.z)) <= Track.BOOK_PROMPT_RADIUS ** 2:
			on_pad = true
			break

# Refresh a small 3D view less often than the main scene. The HUD still
# updates every frame against the camera that produced the cached texture.
func _update_inset(dt: float) -> bool:
	var inset := map_view if map_view else rear_view
	if not inset or state not in ["play", "loading"]:
		return false
	var period := MAP_PERIOD if map_view else REAR_PERIOD
	if _inset_delay > 0.0:
		_inset_delay -= dt
	if _inset_delay > 0.000001:
		return false
	# Carry fractional time across frames, without catching up missed renders
	# after a teleport, hitch or opening the map.
	_inset_delay = period if dt >= period else period + _inset_delay
	inset.render_target_update_mode = SubViewport.UPDATE_ONCE
	return true

## Sparkles for something the runner picks up on the move. Starting them a
## little ahead keeps them out of the chase camera that follows.
func _just_ahead(actor) -> Vector3:
	return actor.pos + Vector3(actor.velocity.x, 0.0, actor.velocity.y) * 0.3

## Swings the chase camera round to the front, so the player sees themself
## running with the giant filling the picture behind them.
func _face_giant(turned: float, dt: float) -> void:
	var p = sim.player
	var ahead: Vector3 = camera.position - camera.global_basis.z * 8.0
	var angle := view + PI * turned
	var out := Vector3(-sin(angle), 0.0, cos(angle))
	var spot: Vector3 = p.pos + out * lerpf(0.4 if prefs.first else boom, 5.6, turned)
	var above := maxf(0.0, track.height_at(spot.x, spot.z) - p.pos.y)
	for b in track.blocks_at(spot.x, spot.z):
		if not sim.smashed_blocks.has(b.get("id", -1)) and absf(spot.x - b.x) < b.w * 0.5 + 0.5 and absf(spot.z - b.z) < b.d * 0.5 + 0.9:
			above = maxf(above, minf(b.y + b.h - p.pos.y, 3.6))
	_lookout = lerpf(_lookout, above, 1.0 - exp(-9.0 * dt))
	spot.y = p.pos.y + lerpf(camera.position.y - p.pos.y, 1.05 + _lookout, turned) + 0.9 * sin(PI * turned)
	camera.position = spot
	camera.look_at(ahead.lerp(p.pos + Vector3(0.0, 2.75, 1.5), turned))

func follow(dt: float):
	if sim.halls:
		arena.follow(self, dt)
		return
	var refresh_inset := _update_inset(dt)
	var p = sim.player
	if bool(Mode.of(mode).get("isometric", false)):
		# Ease up the screen as the boss comes into view. Keep the same
		# camera axes for steering and aiming, including at the closer zoom.
		var approach := 0.0
		if bosses:
			var finish: float = track.gate_z(track.finish_gate())
			var gate: float = track.gate_z(track.warden_gate())
			if not sim.defeated_bosses.has("warden"):
				approach = 1.0 - smoothstep(21.0, 47.0, absf(p.pos.z - gate))
			if not sim.defeated_bosses.has("dragon"):
				approach = maxf(approach, 1.0 - smoothstep(21.0, 47.0, absf(p.pos.z - finish)))
			approach *= 1.0 - smoothstep(8.0, 20.0, absf(p.pos.x))
		_boss_framing = approach if dt >= 0.2 else lerpf(_boss_framing, approach, 1.0 - exp(-6.0 * dt))
		var dist_scale := (0.72 if iso_zoom else 1.0) + _boss_framing * 0.16
		# The HUD stays in an 810-unit band when a narrower window expands
		# vertically. Leave room inside that band for both the hero and boss.
		var screen_height := camera.get_viewport().get_visible_rect().size.y
		var framing_scale := maxf(1.0, screen_height / (810.0 * 1.15))
		dist_scale *= lerpf(1.0, framing_scale, _boss_framing)
		var iso_offset := ISO_OFFSET * dist_scale
		var lead := Vector3(p.velocity.x, 0.0, p.velocity.y) * 0.14
		if lead.length() > 2.5:
			lead = lead.normalized() * 2.5
		var look_target: Vector3 = p.pos + Vector3.UP * 0.9 + lead
		var target_cam: Vector3 = look_target + iso_offset
		iso_cam_pos = target_cam if (dt >= 0.2 or iso_cam_pos == Vector3.ZERO) else iso_cam_pos.lerp(target_cam, 1.0 - exp(-8.0 * dt))
		camera.position = iso_cam_pos
		camera.near = 0.5
		camera.look_at(look_target)
		camera.position += camera.global_basis.y * _boss_framing * 7.8
		camera.fov = lerpf(camera.fov, 43.0 if iso_zoom else 41.0, 1.0 - exp(-10.0 * dt))
		if shake > 0.0 and not prefs.calm_motion:
			var s2_i: float = shake * shake
			camera.h_offset = sin(timer * 58.0) * s2_i * 0.28
			camera.v_offset = cos(timer * 49.0) * s2_i * 0.22
		else:
			camera.h_offset = 0.0
			camera.v_offset = 0.0
		if refresh_inset and map_camera:
			# Turn the overview with the main view, so up means up on both.
			var turn := -screen_heading()
			map_camera.position = p.pos + Vector3(0.0, 62.0, 20.0).rotated(Vector3.UP, turn)
			map_camera.look_at(p.pos + Vector3(0.0, 0.0, -6.0).rotated(Vector3.UP, turn))
		return
	var forward := Vector3(sin(view),0,-cos(view))
	var look := forward*cos(pitch_view)+Vector3.UP*sin(pitch_view)
	var eye: Vector3 = p.pos + Vector3.UP * (1.26 if p.crouch else 1.60)
	var fov := 74.0 if prefs.first else 63.0
	if prefs.first:
		camera.position = eye
		camera.look_at(eye+look)
	else:
		var target = eye + Vector3.UP*0.24
		var distance := 6.15 + (0.85 if p.dash > 0.0 else (0.65 if (p.rush > 0.0 and sim.boosts.speed > 0.0) else (0.45 if (p.rush > 0.0 or sim.boosts.speed > 0.0) else 0.0)))
		for i in range(1,26):
			var d = i*0.25
			var pos = target-look*d
			var blocked = pos.y < track.height_at(pos.x,pos.z)+0.4 or pos.y > arena.camera_limit(pos.x,pos.z)
			for b in sim.blocks_at(pos.x, pos.z):
				if pos.y<b.y+b.h+0.32 and absf(pos.x-b.x)<b.w/2+0.34 and absf(pos.z-b.z)<b.d/2+0.34:
					blocked=true
					break
			if blocked:
				distance = maxf(0.30,d-0.42)
				break
		boom = minf(distance,boom+dt*10.0)
		camera.position = target-look*boom
		camera.look_at(target+look*2.7+Vector3.UP*0.3)
	if p.dash > 0.0:
		fov += 12.0
	elif p.rush > 0.0 and sim.boosts.speed > 0.0:
		fov += 10.0
	elif p.rush > 0.0 or sim.boosts.speed > 0.0:
		fov += 8.0
	var turned: float = sim.giant_turn()
	if turned > 0.0:
		_face_giant(turned, dt)
		fov = lerpf(fov, 68.0, turned)
	else:
		_lookout = 0.0
	camera.fov = lerpf(camera.fov,fov,1-exp(-11*dt))
	if shake > 0.0 and not prefs.calm_motion:
		var s2: float = shake * shake
		camera.h_offset = sin(timer * 58.0) * s2 * 0.28
		camera.v_offset = cos(timer * 49.0) * s2 * 0.22
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0

	if not refresh_inset:
		return
	if rear_camera:
		var target_pos: Vector3 = p.pos + Vector3(0, 0, 14.0)
		var best_gap := INF
		var avg_x := 0.0
		var active_count := 0
		var tracked_giant := false
		for z in sim.runners:
			if not z.zombie or z.flung > 0.0:
				continue
			if z.pos.z >= p.pos.z - 2.0:
				var gap: float = z.pos.z - p.pos.z
				if gap < best_gap:
					best_gap = gap
					target_pos = z.pos
					tracked_giant = z.giant
				avg_x += z.pos.x * (2.0 if z.giant else 1.0)
				active_count += 2 if z.giant else 1
		var giant = sim.giant_zombie()
		if active_count == 0 and giant != null and giant.pos.z >= p.pos.z - 2.0:
			target_pos = giant.pos
			avg_x = giant.pos.x
			active_count = 1
			tracked_giant = true
		avg_x = (avg_x / float(active_count)) if active_count > 0 else p.pos.x
		var rear_g: float = track.height_at(avg_x, target_pos.z)
		var front_y: float = rear_g if rear_g > Track.VOID else p.pos.y
		var front_z: float = minf(target_pos.z, 6.0) if active_count == 0 else target_pos.z
		var front := Vector3(avg_x, front_y, front_z)
		var is_dragon: bool = tracked_giant and sim.giant_era() == 2
		var rear_z: float = front.z - (15.5 if is_dragon else (12.2 if tracked_giant else 7.2))
		if active_count == 0:
			rear_z = minf(front.z - 10.0, 2.0)
			front = Vector3(p.pos.x, p.pos.y, minf(p.pos.z - 6.0, -2.0))
		var rear_ground: float = track.height_at(avg_x, rear_z)
		var lift := 5.6 if is_dragon else (4.8 if tracked_giant else 3.8)
		var cam_y: float = maxf(front.y + lift, (rear_ground + 3.2) if rear_ground > Track.VOID else front.y + lift)
		rear_camera.position = Vector3(avg_x, cam_y, rear_z)
		rear_camera.look_at(front + Vector3(0, 3.5 if is_dragon else (2.75 if tracked_giant else 1.35), 0.5 if tracked_giant else 1.0))

	if map_camera:
		var is_cave: bool = track.zone_kind(p.pos.z) == "cave"
		map_camera.position = Vector3(p.pos.x * 0.40, p.pos.y + (24.0 if is_cave else 82.0), p.pos.z + (12.0 if is_cave else 36.0))
		map_camera.look_at(Vector3(p.pos.x * 0.40, p.pos.y, p.pos.z - 8.0))
