extends RefCounted

## Optional, untimed picture riddles. These never submit a door answer,
## score a curriculum attempt or give away what the last door did.
const Finds = preload("finds.gd")
const RIDDLES := [
	["I have hands but cannot clap. What am I?", "My hands tell the time."],
	["I turn in a lock but cannot walk. What am I?", "Look for a round handle and two little teeth."],
	["I have lots of teeth. I tidy hair. What am I?", "Look for a row of teeth all the same length."],
]
const LABELS := ["Clock", "Key", "Comb"]
const OFFERS := ["Sell 1 gem", "Stronger sword", "Armour • 2 hits", "Speed potion", "Mystery charm"]
## Drawn over their heads as the player comes near.
const GREETINGS := {"trader": "Psst! Want to trade?", "sage": "I know a riddle!"}
const TINT := Color("ffcd64")

static func visit(game) -> void:
	var halls = game.sim.halls
	var finds = halls.finds
	match finds.nearby:
		"chest":
			halls.stop_seeking()
			finds.open(game.sim)
		"echo":
			halls.take_echo()
			game.audio.fx("blink")
			game.notify("A different hall! Your doors still count.", 3.2)
		"trader", "sage":
			halls.stop_seeking()
			finds.message = ""
			game.audio.fx("villager")
			game.change("trade" if finds.nearby == "trader" else "riddle")

static func choose(game, index: int) -> void:
	if game.state != "trade" or index < 0 or index >= OFFERS.size():
		return
	game.trade_choice = index
	game.sim.halls.finds.message = ""
	game.ui.selected = "confirm_trade"
	game._read_choice(index)
	game.ui.queue_redraw()

## Clear the choice after each try, so an extra press never spends twice.
static func confirm_trade(game) -> void:
	if game.trade_choice < 0:
		return
	var finds = game.sim.halls.finds
	if finds.trade(game.sim, game.trade_choice):
		game.audio.fx("anvil_buy")
	game.trade_choice = -1
	game.audio.read(finds.message)
	game.ui.queue_redraw()

static func price(index: int) -> String:
	if index == 0:
		return "+5 coins"
	return "2 gems" if index == 4 else "%d coins" % Finds.PRICES[index]

static func confirm_label(index: int) -> String:
	var item: String = OFFERS[index].get_slice(" •", 0)
	return item if index == 0 else "Buy " + item

static func offer_speech(index: int) -> String:
	return OFFERS[index].replace(" •", ",") + (", for " + price(index).trim_prefix("+")) + "."

static func check_riddle(game) -> void:
	var halls = game.sim.halls
	if game.riddle_choice == halls.finds.riddle:
		game.change("play")
		halls.solve_riddle(game.sim)
	else:
		halls.finds.hint = true
		game.riddle_choice = -1
		game.audio.stop()
	game.ui.queue_redraw()

static func trade(u) -> void:
	var m = u.g.sim
	var finds = m.halls.finds
	u.panel("The wandering trader", 808, 730)
	u.sprite(3, 425, 138, 50)
	u.txt("%d maze coin%s" % [m.coins, "" if m.coins == 1 else "s"], 477, 138, 210, 50, 26, TINT, u.TITLE, 0)
	u._draw_token_gem(836, 162, 18)
	u.txt("%d gem%s" % [finds.gems, "" if finds.gems == 1 else "s"], 868, 138, 160, 50, 26, u.CYAN, u.TITLE, 0)
	for i in OFFERS.size():
		var y := 202 + 77 * i
		var chosen: bool = i == u.g.trade_choice
		var ready: bool = finds.offer(i, m.coins) == ""
		var kind := "teal" if i == 0 else ("purple" if i == 4 else "blue")
		u.btn("hall_%d" % i, "", 390, y, 660, 65, "gold" if chosen else kind if ready else "dark")
		u.keycap(str(i + 1), 410, y + 15, 44)
		u.txt(OFFERS[i], 475, y, 350, 60, 25, u.NAVY if chosen else u.WHITE if ready else u.PALE, u.TITLE, 0, not chosen)
		u.txt(price(i), 821, y, 196, 60, 25, u.NAVY if chosen else TINT if ready else u.PALE, u.TITLE, 2, not chosen)
	var message: String = finds.message if finds.message != "" else "1 gem = 5 coins here, 1 coin at the exit."
	u.txt(message, 350, 591, 740, 56, 25, TINT)
	u.btn("close", "Back", 385, 666, 290, 64, "dark")
	var picked: bool = u.g.trade_choice >= 0
	u.btn("confirm_trade", confirm_label(u.g.trade_choice) + "    Enter" if picked else "Choose an offer", 695, 666, 360, 64, "gold" if picked else "dark")

static func riddle(u) -> void:
	var finds = u.g.sim.halls.finds
	var clue: Array = RIDDLES[finds.riddle]
	u.panel("The passage keeper", 958, 618)
	u.txt(clue[0], 264, 208, 912, 62, 31)
	for i in LABELS.size():
		var x := 304 + i * 283
		var chosen: bool = i == u.g.riddle_choice
		u.btn("answer%d" % i, "", x, 303, 264, 195, "gold" if chosen else "teal")
		var at := Vector2(x + 132, 380)
		match i:
			0: _clock(u, at)
			1: _key(u, at)
			2: _comb(u, at)
		u.txt("%d    %s" % [i + 1, LABELS[i]], x, 437, 264, 52, 27, u.NAVY if chosen else u.WHITE, u.TITLE, 1, not chosen)
	u.txt(clue[1] if finds.hint else "Solve it to open a secret passage.", 263, 514, 914, 66, 25, TINT)
	u.btn("close", "Back", 385, 605, 290, 64, "dark")
	var ready: bool = u.g.riddle_choice >= 0
	u.btn("check_word", "Check answer" if ready else "Choose an answer", 695, 605, 360, 64, "gold" if ready else "dark")

static func _clock(u, at: Vector2) -> void:
	u.draw_circle(at, 52, TINT, true, -1, true)
	u.draw_circle(at, 45, u.WHITE, true, -1, true)
	for i in 12:
		var dir := Vector2.UP.rotated(i * TAU / 12)
		u.draw_line(at + dir * 36, at + dir * 42, u.NAVY, 3.0, true)
	u.draw_line(at, at + Vector2.UP * 33, u.NAVY, 5.0, true)
	u.draw_line(at, at + Vector2(22, 12), u.NAVY, 7.0, true)
	u.draw_circle(at, 6, u.RED, true, -1, true)

static func _key(u, at: Vector2) -> void:
	var dir := Vector2.RIGHT.rotated(-0.49)
	u.draw_circle(at - dir * 40, 23, TINT, false, 12, true)
	u.draw_line(at - dir * 20, at + dir * 66, TINT, 15, true)
	for d in [36, 57]:
		var start: Vector2 = at + dir * d
		u.draw_line(start, start + dir.orthogonal() * 27, TINT, 11, true)

static func _comb(u, at: Vector2) -> void:
	u.slab(Rect2(at - Vector2(71, 35), Vector2(142, 25)), TINT, 9)
	for i in 12:
		u.slab(Rect2(at + Vector2(-70 + i * 12, -22), Vector2(8, 58)), TINT, 4)
