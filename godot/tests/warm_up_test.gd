extends SceneTree

## Every look that can appear during play must be drawn behind the loading
## screen, or the graphics driver pauses to compile its shader mid-game.
const Journal = preload("res://journal.gd")
const Mode = preload("res://mode.gd")
const WarmUp = preload("res://warm_up.gd")

var app
var checks := 0
var errors := 0

func _initialize() -> void:
	Journal.save_path = "user://warm_up_test_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	process_frame.connect(_watch_insets)
	call_deferred("_exercise")

# Model the automatic reset after a single render without needing a GPU. This
# runs before launch() resumes, so a view still set to update asked again.
func _watch_insets() -> void:
	for view in [app.map_view, app.rear_view] if app else []:
		if view and view.render_target_update_mode == SubViewport.UPDATE_ONCE:
			view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _exercise() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.action("muted")
	app.prefs.route = 1248
	for mode in Mode.SPECS:
		app.mode = mode
		app.preview()
		await app.launch()
		_check(app.state == "play", mode + " starts after its warm-up")
		_check(app.camera.get_child_count() == 0, mode + " clears the specks before play")
		var inset: SubViewport = app.map_view if app.map_view else app.rear_view
		if inset:
			_check(inset.render_target_update_mode == SubViewport.UPDATE_ONCE, mode + " redraws the map or mirror without specks")
		var ready := WarmUp.looks(app.stage)
		_check(ready.size() > 8, mode + " finds the looks to rehearse")
		var late: Dictionary[String, String] = {}
		if app.sim.halls:
			# The final garden and both visitors need warmed materials too.
			var halls = app.sim.halls
			_check(app.stage.visible, "Maze becomes visible after the lighting step")
			_check(app.stage.find_children("*", "OmniLight3D", true, false).is_empty(),
					"Maze needs no local lamp shaders")
			for i in 5:
				app.sim.player.pos = halls.plan.doors[0].pos + halls.plan.doors[0].normal
				app.sim.tick(0.02, Vector2.ZERO, false, false)
				halls.enter_door(true)
				app.sim.tick(1.3, Vector2.ZERO, false, false)
				app.arena.sync(app, 0.02)
				_collect(ready, late, "hall %d" % i)
			_check(halls.plan.finale, "Maze reaches the garden arch")
		else:
			# Visit each district, then set off every effect built on demand.
			for zone in app.track.zones:
				app.arena.focus_on(Vector3(0.0, 0.0, float(zone.z)))
				_collect(ready, late, "district " + str(zone.kind))
			_set_off_effects()
		_collect(ready, late, "effects")
		for look in late:
			_check(false, "%s first draws %s during play (%s)" % [mode, look.left(90), late[look]])
		_check(late.is_empty(), mode + " rehearses every look before play")
	await _check_quit_while_loading()
	await _check_restart("play_halls", 2)
	await _check_restart("boss_battle", 1)
	await _check_restart("boss_battle", 2)
	await _check_restart("play_flag", 0)
	app._dispose()
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(Journal.save_path)
	print("Skybolt warm-up: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func _collect(ready: Dictionary[String, GeometryInstance3D], late: Dictionary[String, String], when: String) -> void:
	var now := WarmUp.looks(app.stage)
	for look in now:
		if not ready.has(look) and not late.has(look):
			late[look] = when

func _set_off_effects() -> void:
	var player = app.sim.player
	app.party.shockwave_ring(player.pos, 8.0, Color.WHITE)
	app.party.burst_at(player.pos, 12, Color.WHITE)
	if app.mode == "adventure":
		app.sim.loose(player, Vector2.UP)
	player.sword_tier = 1
	player.pickaxe_tier = 1
	player.pos.y = app.sim.track.height_at(player.pos.x, player.pos.z)
	for kind in ["sword", "pickaxe"]:
		var trail := false
		player.begin_swing(kind, 1.0)
		for left in [0.9, 0.65, 0.5, 0.35]:
			player.swing = left
			app.party.update(0.01, app.camera, false)
			trail = trail or app.party._rigs[0]._tool_trail.visible
		_check(trail, app.mode + " shows a %s trail" % kind)

## Closing the window while a world is built must still ask before leaving.
func _check_quit_while_loading() -> void:
	app.launch()
	await process_frame
	await process_frame
	_check(app.state == "loading" and app.stage != null, "The warm-up runs behind the loading screen")
	app.request_quit()
	await process_frame
	await process_frame
	_check(app.state == "confirm_quit", "Closing the window during a warm-up keeps the question open")
	app.action("close")
	_check(app.state == "lobby" and app.stage == null and app.sim == null, "Stay returns to a clean lobby")

## Both launches use the same loading screen. An old continuation must not
## start a boss fight in the arena or tear down its replacement.
func _check_restart(first_action: String, frames: int) -> void:
	var timing := "%s after %d frames" % [first_action, frames]
	app.action(first_action)
	for frame in frames:
		await process_frame
	_check(app.state == "loading" and (app.stage != null) == (frames == 2), "Interrupt " + timing)
	app.request_quit()
	_check(app.state == "confirm_quit" and app.stage == null and app.sim == null, "Cancel the old launch " + timing)
	app.action("close")
	_check(app.state == "lobby", "Stay returns to the lobby " + timing)
	app.action("play_flag")
	await process_frame
	_check(app.state == "loading" and app.sim == null, "Old launch cannot build during the new loading screen " + timing)
	# Wait past both warm-ups so a stale callback cannot hide behind an early success.
	for frame in 4:
		await process_frame
	_check(app.state == "play" and app.sim != null and app.sim.mode == "flag" and not app.sim.boss_rush,
		"Capture the Flag starts without boss rules after cancelling " + timing)
	var stages := 0
	for child in app.get_children():
		if child is Node3D:
			stages += 1
	_check(stages == 1 and app.stage != null, "Only the new stage remains after cancelling " + timing)
	app.action("home")
