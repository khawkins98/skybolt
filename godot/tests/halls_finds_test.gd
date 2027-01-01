extends SceneTree

const Match = preload("../match.gd")
const Track = preload("../track.gd")
const Journal = preload("../journal.gd")
const HallHUD = preload("../halls/hud.gd")

var checks := 0
var errors := 0
var app

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(label)

func _initialize() -> void:
	Journal.save_path = "user://finds_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	call_deferred("_exercise")

func _exercise() -> void:
	_resume_walk()
	for seed_value in range(31000, 31032):
		_explore(Match.new(Track.new("halls", seed_value)))
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.set_process_input(false)
	app.prefs.muted = true
	app.next_maze = 92101
	await app.launch("halls")
	var m: Match = app.sim
	var h := m.halls
	var bag := h.finds
	var bank: int = app.prefs.coins
	_key(KEY_T)
	_check(bag.target == "chest", "T selects the chest")
	var door := h.plan.doors[0]
	m.player.reset_to(door.pos + door.normal * 2.0)
	app._process(0.1)
	_key(KEY_E)
	_check(h.near_door == 0 and h.seeking() and app.state == "play", "Early E skips passing doors on a chest trail")
	_check(not _prompts().has("E"), "No E prompt for a door on a chest trail")
	m.player.reset_to(h.plan.spawn)
	_walk("chest")
	_key(KEY_E)
	for i in 5:
		app._process(0.1)
	_check(bag.lid == 1.0 and m.coins == 5 and bag.gems == 1 and bag.blade == 2, "Open the chest and equip its sword")
	_check(m.player.sword_tier == 2 and bag.target == "", "Equip and resume door trail")
	_check(app.announcement_tip and app.announcement == "You got a gold sword, a gem and 5 coins!", "The first chest names its prize in a bubble")
	bag.open(m)
	_check(m.coins == 5 and bag.gems == 1, "Single chest payout")
	app.event("hall_chest_sword", "Gold sword", m.player)
	_check(not app.announcement_tip and app.announcement == "Gold sword", "The same prize later keeps the short notice")
	h.route.answer(true)
	h._enter("speed")
	app._process(0.1)
	_key(KEY_T)
	_walk("echo")
	_key(KEY_F)
	_check(not bag.used_echo and app.state == "play", "A sword swing at the back door cannot change rooms")
	var remaining := h.route.remaining()
	var seed_value := h.plan.seed_value
	_key(KEY_E)
	app._process(0.1)
	_check(bag.in_echo and not bag.echo and h.plan.seed_value != seed_value, "Back leads to a different hall once")
	_check(h.route.remaining() == remaining and bag.blade == 2 and h.battle.kind == "", "Progress and equipment survive going back")
	_key(KEY_T)
	_key(KEY_T)
	_walk("sage")
	_key(KEY_E)
	_check(app.state == "riddle", "Meet the passage keeper")
	var before := m.elapsed
	_key(KEY_1 + (bag.riddle + 1) % 3)
	_check(app.state == "riddle" and not bag.hint, "Selecting a riddle choice waits for Check")
	_key(KEY_ENTER)
	app._process(0.1)
	_check(app.state == "riddle" and bag.hint and m.elapsed == before, "A hint leaves the riddle paused")
	_key(KEY_ESCAPE)
	_check(app.state == "play" and h.route.remaining() == remaining, "Back out freely")
	_key(KEY_E)
	var walls := h.plan.walls.size()
	_key(KEY_1 + bag.riddle)
	_check(not bag.solved and h.plan.walls.size() == walls, "Selecting the correct picture does not open the passage")
	_key(KEY_ENTER)
	app._process(0.1)
	_check(h.plan.walls.size() < walls and h.guiding and h.destination == h.shifts.shortcut_door, "Solved riddle opens and marks a new path")
	_check(h.route.remaining() == remaining and bag.solved and bag.charms.size() == 1, "Optional riddle leaves the lesson unchanged")
	h.solve_riddle(m)
	_check(bag.charms.size() == 1 and m.coins == 10, "No repeat riddle reward")
	h.route.answer(true)
	h._enter("shield")
	app._process(0.1)
	_key(KEY_T)
	_walk("chest")
	_key(KEY_T)
	_check(bag.target == "trader" and bag.nearby == "chest" and h.seeking(), "Pass the chest on the way to the trader")
	_check(_prompts().has("Open chest"), "The prompt offers the chest beside you")
	_key(KEY_E)
	_check(bag.armour == 2 and bag.potions == 1 and bag.gems == 2, "Second chest gives armour and a potion")
	_key(KEY_R)
	_check(bag.potions == 0 and h.haste > 0.0, "R uses one speed potion")
	var rush: float = h.haste
	bag.potions = 1
	_key(KEY_R)
	_check(bag.potions == 0 and h.haste >= rush + 11.9, "A second potion adds its full time")
	_key(KEY_T)
	var called := false
	_key(KEY_Q)
	for i in 380:
		app._process(0.1)
		called = called or _screen().has("Psst! Want to trade?")
		if bag.nearby == "trader":
			break
	_key(KEY_Q, false)
	_check(bag.nearby == "trader", "Walk to trader")
	_check(called and not _screen().has("Psst! Want to trade?"), "The trader calls out, then makes room for the E prompt")
	_key(KEY_E)
	_check(app.state == "trade", "Open the trader")
	before = m.elapsed
	app._process(0.1)
	app.prefs.muted = false
	app.ui.pointed = "hall_4"
	app._process(0.05)
	app._process(0.4)
	_check(app.audio.reading == "Mystery charm, for 2 gems." and app.trade_choice == -1, "Hover reads an offer without selecting it")
	_check(app.audio.speaker.playing and app.audio.speaker.stream.resource_path == app.audio._narration_path(app.audio.reading), "The matching recording plays without system speech")
	_key(KEY_1)
	app.ui.selected = ""
	app.ui.pointed = "hall_4"
	_key(KEY_ENTER)
	_check(bag.gems == 2 and app.trade_choice == 0, "Enter never sells a gem while a charm is highlighted")
	app.audio.stop()
	app.prefs.muted = true
	_key(KEY_ESCAPE)
	_key(KEY_E)
	app.ui.pointed = ""
	_key(KEY_ENTER)
	_check(bag.gems == 2 and app.state == "trade", "Enter without a choice spends nothing")
	_key(KEY_5)
	_check(bag.gems == 2 and app.trade_choice == 4, "Selecting an offer waits for Trade")
	_key(KEY_ENTER)
	_check(m.elapsed == before and bag.gems == 0 and bag.charms.size() == 2 and m.coins == 15, "Trade two gems for another distinct charm")
	_buy(KEY_1)
	_check(m.coins == 15 and bag.gems == 0, "Cannot sell a missing gem")
	_buy(KEY_2)
	_key(KEY_ENTER)
	_check(m.coins == 10, "A second Enter never buys twice")
	_buy(KEY_2)
	_check(m.coins == 10 and bag.blade == 3, "Buy the last sword tier only once")
	_buy(KEY_3)
	_key(KEY_4)
	await process_frame
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = app.ui.targets["confirm_trade"].get_center() + app.ui.margin
	for second in [false, true]:
		click.pressed = true
		click.double_click = second
		app._input(click)
		click.pressed = false
		app._input(click)
	_check(m.coins == 3 and bag.potions == 1, "Double click buys a single potion")
	_buy(KEY_3)
	_check(m.coins == 3 and bag.armour == 4 and bag.potions == 1, "Cannot overspend on equipment")
	_key(KEY_ESCAPE)
	_check(app.state == "play" and app.prefs.coins == bank, "Saved coins remain untouched")
	app.action("home")
	# Let the audio mixer release the last voice before quitting.
	for sound in app.audio.mixer:
		sound.stop()
	await create_timer(0.2).timeout
	_charm_story()
	print("Skybolt hallway discoveries: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

## Collects the words the prompt would draw.
class Page:
	const BODY = null
	const TITLE = preload("res://assets/lilita-one.ttf")
	const CYAN := Color.CYAN
	const OCEAN := Color.BLUE
	var margin := Vector2.ZERO
	var size := Vector2(1440, 810)
	const POWER_COLORS := {"speed": Color.WHITE, "shield": Color.WHITE, "jump": Color.WHITE}
	var g
	var journal
	var words: Array[String] = []

	func slab(_rect, _color, _radius = 0, _edge = null, _width = 0) -> void:
		pass

	func keycap(label, _x, _y, _w) -> void:
		words.append(label)

	func txt(text, _x, _y, _w, _h, _size, _color, _font = null, _align = 1, _shadow = true) -> void:
		words.append(str(text))

	func sprite(_num, _x, _y, _d) -> void:
		pass

	func draw_circle(_at, _r, _c, _filled = true, _w = -1.0, _aa = false) -> void:
		pass

	func draw_line(_a, _b, _c, _w = -1.0, _aa = false) -> void:
		pass

	func draw_rect(_rect, _c) -> void:
		pass

	func draw_colored_polygon(_points, _c) -> void:
		pass

func _screen() -> Array[String]:
	var page := Page.new()
	page.g = app
	page.journal = app.journal
	HallHUD.render(page)
	return page.words

## A first charm is named. A full set never promises another one.
func _charm_story() -> void:
	var m := Match.new(Track.new("halls", 1248))
	var bag := m.halls.finds
	for full in [false, true]:
		if full:
			bag.charms.assign(bag.CHARMS)
		bag.chest = true
		bag.lid = 0.0
		bag.nearby = "chest"
		bag._loot = 2
		bag.open(m)
		if full:
			_check(bag.story == "You got a gem and 5 coins!", "A full set adds no charm")
		else:
			_check(bag.story == "You got the %s charm, a gem and 5 coins!" % bag.charms[0], "The first charm is named")

func _prompts() -> Array[String]:
	var page := Page.new()
	page.g = app
	page.journal = app.journal
	HallHUD._prompt(page, app.sim.halls, false)
	return page.words

func _key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	app._input(event)

func _buy(code: Key) -> void:
	_key(code)
	_key(KEY_ENTER)

func _walk(target: String) -> void:
	_key(KEY_Q)
	for i in 380:
		app._process(0.1)
		if app.sim.halls.finds.nearby == target:
			break
	_key(KEY_Q, false)
	_check(app.sim.halls.finds.nearby == target, "Walk to %s" % target)

func _resume_walk() -> void:
	var m := Match.new(Track.new("halls", 1248))
	var h := m.halls
	h.destination = 0
	m.player.pos = h.plan.spawn + Vector3.FORWARD * 1.7
	var from := m.player.pos
	h.press_guide()
	h.assist(true, false)
	m.tick(0.2, Vector2.ZERO, false, false)
	h.assist(true, false)
	m.tick(0.1, Vector2.ZERO, false, false)
	_check(m.player.pos.z < from.z, "Resuming Q in a lane never doubles back to a tile centre")
	h.assist(false, false)
	m.tick(0.1, Vector2.ZERO, false, false)
	m.player.pos = h.plan.spawn
	h.destination = 0
	h.assist(true, false)
	m.tick(1.3, Vector2.ZERO, false, false)
	_check(m.player.velocity.length() > m.spec.player_pace, "A long guided walk builds to a jog")
	var jog := m.player.velocity.length()
	h.finds.potions = 1
	h.finds.drink(m)
	h.visitor = "moth"
	h.visitor_pos = m.player.pos
	h.plan.treasures[1] = m.player.pos
	m.tick(0.04, Vector2.ZERO, false, false)
	_check(m.player.velocity.length() >= jog and h.haste > 11.0, "A potion speeds up a jog and a moth never shortens it")

func _explore(m: Match) -> void:
	var h := m.halls
	var bag := h.finds
	for room in 5:
		if room:
			h.route.answer(true)
			h._enter("speed")
		for target in bag.targets():
			h.seek()
			_check(bag.target == target, "Cycle to " + target)
			for i in 380:
				h.assist(true, false)
				m.tick(0.1, Vector2.ZERO, false, false)
				if bag.nearby == target:
					break
			_check(bag.nearby == target and h.near_door < 0, "Reach %s in %d at %s, nearby %s, goal %s, door %d" % [target, h.plan.seed_value, m.player.pos, bag.nearby, bag.point(h.plan, target), h.near_door])
			if target == "trader":
				bag.gems = 1
				var coins := m.coins
				_check(bag.trade(m, 0) and m.coins == coins + 5 and bag.gems == 0, "Trading adds only the sale price")
		h.switch_door()
		_check(bag.target == "", "M restores door")
	h.route.answer(true)
	h._enter("jump")
	_check(h.plan.finale and bag.targets().is_empty(), "Keep the sunny exit clear")
	bag.gems = 2
	var kept := m.coins
	m.tick(8.0, Vector2.UP, false, false)
	m.tick(1.0, Vector2.UP, false, false)
	_check(m.done and m.coins == kept + 2, "Unspent gems convert once at the exit")
