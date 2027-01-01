extends "res://interface.gd"
const Villagers = preload("halls/villagers.gd")
const HUD = preload("hud.gd")
const Offers = preload("offers.gd")
const HudLayers = preload("hud_layers.gd")
const Workbench = preload("workbench.gd")
const AdventureMap = preload("adventure_map.gd")
const LEAVE_HALLS := "Puzzle rewards stay. Leaving resets the maze and its coins."
const LEAVE_ADVENTURE := "Puzzle rewards and discoveries stay. Gear, blocks, Craft XP and unbanked coins reset."

const BOARD := Rect2(94,150,620,350)
const Tiles = preload("lessons/tiles.gd")
const MODELS = {
	"Maths":preload("lessons/maths.gd"),
	"Science":preload("lessons/science.gd"),
	"English":preload("lessons/english.gd")
}

var hud := HudLayers.new()

func _init() -> void:
	add_child(hud)

func _draw():
	if not g:
		return
	targets.clear()
	margin = (size-Vector2(1440,810))*0.5
	hud.visible = g.state == "play"
	draw_set_transform(margin)
	if g.state=="lobby":
		lobby()
		return
	if not g.sim or (g.state == "loading" and g.mode == "halls"):
		art()
	match g.state:
		"play":
			HUD.render(self)
			if g.needs_mouse_capture():
				slab(Rect2(535, 728, 370, 52), NAVY, 18)
				txt("Click the game to look around", 535, 728, 370, 52, 23)
		"trade": Villagers.trade(self)
		"riddle": Villagers.riddle(self)
		"pause": pause_panel()
		"quit":
			panel("Leave the maze?" if g.mode == "halls" else "Leave the match?",660,355)
			var message := "Keep puzzle rewards and discoveries. Lose this round’s coins."
			if g.mode == "adventure":
				message = LEAVE_ADVENTURE
			elif g.mode == "halls":
				message = LEAVE_HALLS
			if not journal.profile.saved:
				message = "Progress isn't saving. Keep playing or return to the menu."
			paragraph(message,435,350,570,98)
			btn("home","Leave",475,485,214,58,"dark")
			btn("close","Stay",710,485,260,58,"gold")
		"confirm_quit":
			panel("Quit Skybolt?",660,355)
			var qmsg := "Progress saved."
			if not journal.profile.saved:
				qmsg = "Progress isn't saving. Closing the game will lose your new progress."
			elif g.sim and g.mode == "adventure" and not g.frozen_round:
				qmsg = LEAVE_ADVENTURE
			elif g.sim and g.mode == "halls" and not g.frozen_round:
				qmsg = LEAVE_HALLS
			elif g.sim and not g.frozen_round:
				qmsg = "Unbanked coins will be lost. Puzzle rewards and discoveries stay."
			paragraph(qmsg,435,344,570,108)
			btn("quit_app","Quit",475,485,214,58,"dark")
			btn("close","Stay",710,485,260,58,"gold")
		"finish": results()
		"classroom": classroom()
		"stall": stall_panel()
		"craft": Workbench.render(self)
		"encounter": encounter_panel()
		"boss_strike": _boss_strike()
		"question": quiz()
		"topics": topic_list()
		"success": earned()
		"settings": options()
		"controls": guide()
		"locker": locker()
		"store": outfit_store()
		"worlds","map": region_map()
		"loading":
			draw_rect(Rect2(-margin,size),Color("0a204ca8"))
			if g.mode == "halls":
				HallHUD.loading(self)
			else:
				slab(Rect2(410,341,620,128),NAVY,28)
				txt("Building world "+str(data.route)+"...",410,352,620,54,38,GOLD)
				txt(g.track.zones[0].name,420,411,600,39,26,WHITE,BODY)
	if g.calm > 0.0 and g.state in ["encounter", "stall", "classroom"]:
		# The screen brightens once it is ready for a click.
		draw_rect(Rect2(-margin, size), Color(0.02, 0.08, 0.22, 0.62 * minf(1.0, g.calm / 0.35)))
	if g.danger_flash > 0.0 and g.state != "question" and data.calm_motion:
		# A steady frame still says "ouch" without a flash.
		var edge := Color(1.0, 0.36, 0.42, 0.7)
		for r: Rect2 in [Rect2(0, 0, size.x, 10), Rect2(0, size.y - 10, size.x, 10), Rect2(0, 10, 10, size.y - 20), Rect2(size.x - 10, 10, 10, size.y - 20)]:
			draw_rect(Rect2(r.position - margin, r.size), edge)
	elif g.danger_flash > 0.0 and g.state != "question":
		var a: float = clampf(g.danger_flash, 0.0, 1.0)
		draw_rect(Rect2(-margin, size), Color(0.92, 0.06, 0.14, a * 0.24))
		var edge := Color(1.0, 0.10, 0.18, a * 0.56)
		var inner := Color(1.0, 0.10, 0.18, a * 0.26)
		var left := -margin.x
		var top := -margin.y
		var w := size.x
		var h := size.y
		draw_rect(Rect2(left, top, w, 34.0), edge)
		draw_rect(Rect2(left, top + h - 34.0, w, 34.0), edge)
		draw_rect(Rect2(left, top, 34.0, h), edge)
		draw_rect(Rect2(left + w - 34.0, top, 34.0, h), edge)
		draw_rect(Rect2(left + 34.0, top + 34.0, w - 68.0, 24.0), inner)
		draw_rect(Rect2(left + 34.0, top + h - 58.0, w - 68.0, 24.0), inner)
		draw_rect(Rect2(left + 34.0, top + 58.0, 24.0, h - 116.0), inner)
		draw_rect(Rect2(left + w - 58.0, top + 58.0, 24.0, h - 116.0), inner)

func pause_panel():
	var halls: bool = g.mode == "halls"
	panel("Maze %d paused" % g.track.variant if halls else "Game paused",600,670)
	var encounter: bool = not g.sim.active_encounter.is_empty()
	btn("resume","Resume    E" if encounter else "Resume",482,190,476,70,"gold",32)
	if halls or encounter:
		_year_buttons(286)
	else:
		btn("classroom","Classroom    E",482,282,476,64,"purple")
	if halls:
		txt("Hold Q to walk. M doors. T secrets.",472,363,496,59,23,PALE,BODY)
	else:
		btn("map","World map    M",482,363,476,59)
	var view_label := "Third person" if g.prefers_first_view() else "First person"
	if g.mode == "adventure":
		view_label = "Zoom out" if g.iso_zoom else "Zoom in"
	btn("view","V     " + view_label,482,440,476,59)
	btn("controls","Controls",482,518,229,59)
	btn("settings","Settings",729,518,229,59)
	if g.exploring:
		btn("collect","Bank coins & finish",482,602,476,65,"teal")
		if g.mode == "adventure":
			txt("Finishing clears your gear, blocks and Craft XP.", 458, 676, 524, 40, 21, PALE, BODY)
	else:
		btn("quit","Leave maze" if halls else "Leave match",482,602,476,65,"dark")

func options():
	panel("Settings",735,722)
	var names = {"easy":"Rookie mode","turn":"Auto-turn on capture","view":"Camera","sensitivity":"Mouse sensitivity","quality":"Graphics","calm_motion":"Calm motion","music":"Music","voice":"Voice","muted":"Mute all","fullscreen":"Full screen"}
	var i := 0
	for k in names:
		var y = 157+i*52
		var text: String
		if k=="view":
			text = "First person" if g.prefers_first_view() else "Third person"
			if g.sim and g.mode == "adventure":
				text = "Close" if g.iso_zoom else "Wide"
		elif k=="quality":
			text = "High detail" if data.quality else "Performance"
		elif k=="sensitivity":
			text = "%.1fx" % data.sensitivity
		else:
			text = "On" if data[k] else "Off"
		txt(names[k],413,y,365,45,24,WHITE,BODY,0)
		btn(k,text,811,y,218,42,"teal" if text=="On" else "dark" if text=="Off" else "blue",21)
		i+=1
	paragraph("Rookie mode adds safe edges, slower rivals and kinder tags.",405,688,630,58,21,PALE)

func guide():
	panel("Controls",940,680)
	var spec: Dictionary = Mode.of(g.mode)
	var pairs: Array = spec.controls_pairs
	for i in pairs.size():
		var pair = pairs[i]
		var x = 299+i%2*431
		var y = 190+floori(i/2.0)*66
		slab(Rect2(x,y,408,53),NAVY,12)
		keycap(pair[0],x+13,y+11,131)
		var following: bool = g.mode == "adventure" and g.marked_place >= 0 and pair[0] == "Hold Q"
		txt("Follow pin" if following else pair[1],x+161,y,223,53,24,WHITE,TITLE,0)
	var goal: String = spec.controls_goal
	if g.sim and g.sim.boss_rush:
		goal = "Run to the Deep Warden, then the Ender Dragon. Solve puzzles to hit the boss and free your friends."
	elif g.mode == "adventure" and g.exploring:
		goal = "Pick a star on the map. Hold Q to follow it or return to the road. Visit a district to unlock fast travel."
	elif g.exploring and g.mode != "halls":
		goal = "Collect stars and explore. Use the map to revisit districts."
	paragraph(goal,314,525,812,92,24)
	var hint := "Gold speeds you up. Green launches you. Press E for puzzles anywhere."
	if g.sim and g.sim.boss_rush:
		hint = "Take your time. You can pick the same subject again."
	elif g.mode == "adventure":
		hint = "Hold left-click or F near trees, rocks or houses to mine. Press C to craft."
	elif g.mode == "halls":
		hint = "Swing with F or click. You can also run past. R drinks a speed potion."
	elif g.mode == "flag":
		hint = "Press B to place cover. Gold strips boost speed and green pads launch you."
	txt(hint,294,623,852,35,20,PALE,BODY)
	btn("close","OK",588,674,264,50,"gold",25)

func _year_buttons(y: int) -> void:
	for year in [3,4]:
		btn("year"+str(year),"Year "+str(year),517+(year-3)*210,y,193,54,"gold" if data.year==year else "dark")

func classroom():
	panel("Classroom",950,640)
	var jailed_ids: Array[int] = []
	var jailed: Array[String] = []
	if g.sim and not g.exploring and g.mode in ["run", "adventure"]:
		jailed = g.sim.jailed_names()
		for i in range(1, mini(g.sim.squad, g.sim.runners.size())):
			if g.sim.runners[i].name in jailed:
				jailed_ids.append(i)
	var subtitle := "Pick a puzzle. Take your time."
	if g.sim:
		subtitle = "Game paused. Take your time."
		if not g.exploring and g.mode in ["run", "adventure"] and g.sim.player.hp < g.sim.player.max_hp:
			subtitle = "Game paused. Solve one to heal a heart."
	if not jailed.is_empty():
		subtitle = "Solve one to free %s!" % ", ".join(jailed)
		txt(subtitle,288,180,864,30,23,GOLD,BODY)
		var start_x: float = 720.0 - float(jailed_ids.size() - 1) * 26.0
		for idx in jailed_ids.size():
			runner_avatar(start_x + idx * 52.0, 236.0, 44.0, jailed_ids[idx], true)
	else:
		txt(subtitle,288,193,864,48,28,WHITE,BODY)
	_year_buttons(263)
	var i = 0
	for key in journal.POWERS:
		var x = 288+i*291
		var color = POWER_COLORS[key]
		var r = Rect2(x,338,280,183)
		var is_hot = interact(key,r)
		slab(r,BLUE if is_hot else Color("153f86"),25,WHITE if is_hot else color,4)
		draw_texture_rect_region(SUBJECT_ART,Rect2(x+107,348,66,66),Rect2(float(i)*256.0,0.0,256.0,256.0))
		txt(journal.SUBJECTS[key],x,414,280,38,32)
		txt("Earn %ds of %s" % [journal.SECONDS[key], journal.POWERS[key]],x+7,451,266,32,22,color)
		var left := ceili(data.boosts[key])
		var detail: String = ["Run faster","Block hits","Jump higher"][i]
		txt(("%ds left" % left) if left > 0 else detail,x+7,484,266,27,19,WHITE,BODY)
		i+=1
	# Keep the three quick starts adjacent in keyboard order.
	var browse := ["Maths topics", "Reading & spelling", "Science topics"]
	for n in browse.size():
		btn("browse_" + journal.POWERS.keys()[n], browse[n], 288+n*291, 535, 280, 50, "dark", 22)
	if g.sim and not g.exploring and g.mode in ["run", "adventure"]:
		var a_tier: int = clampi(int(g.sim.player.armor_tier), 0, Kit.ARMOR_TIERS.size() - 1)
		var t_spec: Dictionary = Kit.ARMOR_TIERS[a_tier]
		var max_p: int = int(t_spec.plates)
		var rim_col: Color = Color("ff6b2b") if a_tier == 4 else (t_spec.trim if a_tier > 0 else CYAN)
		if g.deal == "forge_armor":
			# Takes over the armor label until the player buys or leaves.
			confirm_deal(Rect2(288, 628, 296, 58), "Buy", "")
		else:
			slab(Rect2(288, 628, 296, 58), Color("2b1b3d") if a_tier == 4 else NAVY, 16, rim_col, 2)
			var status_txt: String = "Armor: %s %d/%d" % [t_spec.short, int(g.sim.player.armor_plates), max_p] if a_tier > 0 else "Armor: Recruit"
			txt(status_txt, 298, 628, 276, 58, 20, Color("ff9f66") if a_tier == 4 else (t_spec.trim if a_tier > 0 else PALE))
		if a_tier < 4:
			var adv_forge: bool = g.mode == "adventure"
			var forge_price: int = int(g.sim.camp.blacksmith_price("armor")) if adv_forge else int(g.sim.FORGE_COST)
			var forge_funds: int = int(g.sim.run_gold) if adv_forge else int(data.coins)
			var next_short: String = Kit.ARMOR_TIERS[a_tier + 1].short
			var forge_label := ("Forge %s · %d Gold" if adv_forge else "Forge %s · %dc") % [next_short, forge_price]
			btn("forge_armor", forge_label, 594, 628, 246, 58, "gold" if forge_funds >= forge_price else "dark", 20)
		else:
			slab(Rect2(594, 628, 246, 58), Color("3c1d59"), 16, Color("ff6b2b"), 3)
			txt("MAX TIER", 594, 628, 246, 58, 21, GOLD)
		if g.encounter_banner != "":
			slab(Rect2(288, 594, 864, 30), Color("4a2e00eb"), 10, GOLD, 2)
			txt(g.encounter_banner, 300, 594, 840, 30, 17, GOLD, BODY)
		btn("close", "Back", 852, 628, 300, 58, "dark")
	else:
		btn("close","Back",546,628,348,58,"dark")

## An explanation can need a second line between the cards and the buttons.
func _stall_banner() -> void:
	if g.encounter_banner == "":
		return
	var wraps: bool = BODY.get_string_size(g.encounter_banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x > 900.0
	var r := Rect2(256, 591, 928, 52) if wraps else Rect2(256, 598, 928, 38)
	slab(r, Color("0a3f4a"), 12, CYAN, 2)
	paragraph(g.encounter_banner, 270, r.position.y, 900, r.size.y, 19, GOLD)

## The chosen card gets a bold white edge to match the confirm button.
func _offer_card(id: String, r: Rect2, accent: Color) -> void:
	var chosen: bool = g.deal == id
	slab(r, Color("15346e"), 22, WHITE if chosen else accent, 7 if chosen else 3)

func confirm_deal(r: Rect2, verb: String, prompt: String) -> void:
	var chosen: bool = g.deal != ""
	btn("confirm_deal", "%s %s    Enter" % [verb, Offers.name(g.sim, g.deal)] if chosen else prompt,
		r.position.x, r.position.y, r.size.x, r.size.y, "gold" if chosen else "dark", 23)

func stall_panel() -> void:
	if not g.sim or g.sim.active_stall.is_empty():
		return
	var stall: Dictionary = g.sim.active_stall
	var kind: String = str(stall.get("kind", stall.get("type", "blacksmith")))
	var p = g.sim.player
	var gold: int = int(g.sim.run_gold)
	var armor_names: Array[String] = ["Recruit", "Iron", "Gold", "Diamond", "Netherite"]
	var tool_names: Array[String] = ["Wooden", "Iron", "Gold", "Diamond", "Netherite"]
	if kind == "blacksmith":
		panel(str(stall.get("name", "Village Blacksmith")), 1020, 650, "close_stall")
		slab(Rect2(256, 186, 224, 44), NAVY, 16, GOLD, 2)
		sprite(3, 258, 186, 42)
		txt("Run Gold: %d" % gold, 300, 186, 170, 44, 21, GOLD, TITLE, 0)
		txt("Pay with Gold or solve a puzzle.", 496, 186, 688, 44, 20, PALE, BODY, 0)
		var bs_defs: Array[Dictionary] = [
			{"id": "armor", "title": "Armor", "tier": clampi(int(p.armor_tier), 0, 4), "names": armor_names, "color": Color("ff9f43"), "desc": "Blocks zombie hits & grabs"},
			{"id": "sword", "title": "Sword", "tier": clampi(int(p.sword_tier), 0, 4), "names": tool_names, "color": CYAN, "desc": "Hits harder and reaches further"},
			{"id": "pickaxe", "title": "Pickaxe", "tier": clampi(int(p.pickaxe_tier), 0, 4), "names": tool_names, "color": GOLD, "desc": "Faster cracked wall breaks"},
		]
		for i in bs_defs.size():
			var item: Dictionary = bs_defs[i]
			var cx := 256.0 + float(i) * 316.0
			var cy := 244.0
			var tier: int = int(item.tier)
			var accent: Color = Color("ff6b2b") if tier == 4 else item.color
			_offer_card("buy_bs_" + str(item.id), Rect2(cx, cy, 296, 342), accent)
			txt(str(item.title), cx + 14, cy + 16, 268, 38, 30, WHITE)
			var t_names: Array = item.names
			txt("Tier %d / 4  •  %s" % [tier, str(t_names[tier])], cx + 14, cy + 56, 268, 30, 20, accent, BODY)
			for pip in 4:
				var px := cx + 82.0 + float(pip) * 44.0
				var lit: bool = pip < tier
				slab(Rect2(px, cy + 96, 34, 14), accent if lit else Color("ffffff24"), 7, WHITE if lit else Color("ffffff40"), 1)
			paragraph(str(item.desc), cx + 18, cy + 122, 260, 56, 19, PALE)
			if tier < 4:
				var price: int = int(g.sim.camp.blacksmith_price(str(item.id)))
				btn("buy_bs_" + str(item.id), "Forge • %d Gold" % price, cx + 18, cy + 196, 260, 54, "gold" if gold >= price else "dark", 20)
				btn("quiz_bs_" + str(item.id), "Solve to forge", cx + 18, cy + 264, 260, 54, "purple", 19)
			else:
				slab(Rect2(cx + 28, cy + 224, 240, 62), Color("3c1d59"), 16, Color("ff6b2b"), 3)
				txt("MAX TIER", cx + 28, cy + 224, 240, 62, 26, GOLD)
		_stall_banner()
		btn("craft", "Craft", 256, 648, 220, 56, "teal", 24)
		btn("close_stall", "Back", 492, 648, 220, 56, "dark", 24)
		confirm_deal(Rect2(728, 648, 456, 56), "Buy", "Choose an upgrade")
	elif kind == "trader":
		panel(str(stall.get("name", "Arrow Trader")), 1020, 650, "close_stall")
		var arrows: int = p.arrows
		var quiver: int = g.sim.QUIVER
		var max_hp := maxi(1, int(p.max_hp))
		var cur_hp := clampi(int(p.hp), 0, max_hp)
		slab(Rect2(256, 186, 244, 44), NAVY, 16, GOLD, 2)
		sprite(3, 258, 186, 42)
		txt("Run Gold: %d" % gold, 300, 186, 190, 44, 20, GOLD, TITLE, 0)
		slab(Rect2(520, 186, 312, 44), NAVY, 16, CYAN, 2)
		txt("Arrows: %d / %d" % [arrows, quiver], 532, 186, 288, 44, 20, CYAN)
		slab(Rect2(852, 186, 332, 44), NAVY, 16, RED if cur_hp == 1 else GREEN, 2)
		txt("Hearts: %d / %d" % [cur_hp, max_hp], 868, 186, 160, 44, 20, WHITE, TITLE, 0)
		for hi in max_hp:
			HUD._draw_heart(self, 1082.0 + float(hi) * 32.0, 208.0, 10.5, hi < cur_hp, 1.0)
		# Card 1: Arrows
		var cx0 := 256.0
		var cy := 244.0
		_offer_card("buy_tr_arrows", Rect2(cx0, cy, 296, 342), GOLD)
		var bundle := counted(g.sim.camp.arrow_refill(), "Arrow") if arrows < quiver else "Arrows"
		txt(bundle, cx0 + 14, cy + 16, 268, 38, 28, WHITE)
		txt("%d / %d carried" % [arrows, quiver], cx0 + 14, cy + 56, 268, 30, 20, GOLD, BODY)
		paragraph("Hit monsters from far away. Hold R or right-click to keep shooting.", cx0 + 18, cy + 102, 260, 78, 19, PALE)
		if arrows < quiver:
			var price: int = int(g.sim.camp.trader_price("arrows"))
			btn("buy_tr_arrows", "%s • %d Gold" % [bundle, price], cx0 + 18, cy + 196, 260, 54, "gold" if gold >= price else "dark", 20)
			btn("quiz_tr_arrows", "Solve for arrows", cx0 + 18, cy + 264, 260, 54, "teal", 20)
		else:
			slab(Rect2(cx0 + 28, cy + 224, 240, 62), Color("124c38"), 16, GREEN, 3)
			txt("QUIVER FULL", cx0 + 28, cy + 224, 240, 62, 22, GREEN)
		# Card 2: Mend armor
		var cx1 := 572.0
		var plates: int = p.armor_plates
		var armor: int = p.armor_tier
		var amber := Color("ff9f43")
		_offer_card("buy_tr_heart", Rect2(cx1, cy, 296, 342), amber)
		txt("Mend armor", cx1 + 14, cy + 16, 268, 38, 28, WHITE)
		txt("%d / %d plates" % [plates, armor] if armor > 0 else "No armor yet", cx1 + 14, cy + 56, 268, 30, 20, amber, BODY)
		for pip in armor:
			slab(Rect2(cx1 + 153.0 - armor * 22.0 + pip * 44.0, cy + 96, 34, 14), amber if pip < plates else Color("ffffff24"), 7)
		paragraph("Each plate blocks one hit.", cx1 + 18, cy + 138, 260, 52, 18, PALE)
		if plates < armor:
			var p_mend: int = int(g.sim.camp.trader_price("heart"))
			btn("buy_tr_heart", "Mend armor • %d Gold" % p_mend, cx1 + 18, cy + 216, 260, 62, "gold" if gold >= p_mend else "dark", 20)
		else:
			slab(Rect2(cx1 + 28, cy + 224, 240, 62), Color("124c38"), 16, GREEN, 3)
			txt("ARMOR FULL" if armor > 0 else "Forge armor first", cx1 + 28, cy + 224, 240, 62, 22, GREEN)
		# Card 3: Shield 35s
		var cx2 := 888.0
		var sh_s := ceili(float(g.sim.boosts.get("shield", 0.0)))
		_offer_card("buy_tr_shield", Rect2(cx2, cy, 296, 342), CYAN)
		txt("Shield 35s", cx2 + 14, cy + 16, 268, 38, 28, WHITE)
		txt(("Active: %ds left" % sh_s) if sh_s > 0 else "Ready to equip", cx2 + 14, cy + 56, 268, 30, 20, CYAN, BODY)
		paragraph("Blocks zombie tags & grabs for 35 seconds.", cx2 + 18, cy + 108, 260, 68, 19, PALE)
		if g.sim.camp.shield_full(g.sim):
			slab(Rect2(cx2 + 28, cy + 224, 240, 62), Color("124c38"), 16, GREEN, 3)
			txt("SHIELD FULL", cx2 + 28, cy + 224, 240, 62, 22, GREEN)
		else:
			var p_shield: int = int(g.sim.camp.trader_price("shield"))
			btn("buy_tr_shield", "Shield 35s • %d Gold" % p_shield, cx2 + 18, cy + 216, 260, 62, "gold" if gold >= p_shield else "dark", 20)
		_stall_banner()
		btn("close_stall", "Back", 256, 648, 296, 56, "dark", 24)
		confirm_deal(Rect2(572, 648, 612, 56), "Buy", "Choose an offer")
	else:
		var camp: int = int(stall.get("camp", maxi(0, g.track.camp_index(p.pos.z))))
		var tips: Array[String] = [
			"Safe Road stays wide and steady while the Treasure Trail hides extra chests and cracked walls. Bring a Pickaxe, and shoot far-off monsters with your bow (R)!",
			"The Nether grows hotter with faster Piglin pursuers and traps! Upgrade your Sword and Armor at the Blacksmith before stepping through the Stage Gate.",
			"The End holds the final bosses! Fill your quiver, top up your hearts and shield, and use Hints or Examples anytime during boss puzzles.",
		]
		var fallback_tip: String = tips[clampi(camp, 0, tips.size() - 1)]
		var tip_text: String = str(stall.get("tip", fallback_tip))
		var riddle_done: bool = bool(g.sim.camp.scout_riddles_done.get(camp, false))
		panel(str(stall.get("name", "Village Scout")), 920, 560, "close_stall")
		slab(Rect2(304, 240, 832, 210), NAVY, 22, GREEN, 3)
		txt("Camp %d Trail Tip" % (maxi(0, camp) + 1), 334, 256, 772, 34, 24, GREEN, TITLE, 0)
		paragraph(tip_text, 334, 300, 772, 132, 24, WHITE)
		if g.encounter_banner != "":
			slab(Rect2(304, 464, 832, 44), Color("0a3f4a"), 14, CYAN, 2)
			txt(g.encounter_banner, 318, 464, 804, 44, 20, GOLD, BODY)
		if not riddle_done:
			btn("quiz_scout_riddle", "Riddle • +25 Gold", 330, 528, 370, 58, "gold", 23)
			btn("close_stall", "Back", 720, 528, 360, 58, "dark", 23)
		else:
			if g.encounter_banner == "":
				slab(Rect2(330, 598, 780, 38), Color("124c38"), 12, GREEN, 2)
				txt("Riddle solved! +25 Gold", 344, 598, 752, 38, 19, GREEN, BODY)
			btn("close_stall", "Back", 546, 528, 348, 58, "gold", 23)

func _squad_strip(x: float, y: float, w: float, h: float) -> void:
	if not g.sim:
		return
	var count := mini(g.sim.squad, g.sim.runners.size())
	var cell := (w - 10.0 * (count - 1)) / float(maxi(count, 1))
	# Friends help in a boss battle. On the road they are racing you.
	var racing: bool = g.mode == "run" and g.sim.active_encounter.get("kind", "") != "boss"
	var order: Array = g.sim.race.standings(g.sim) if racing else g.sim.runners.slice(0, count)
	for i in count:
		var actor = order[i]
		var down: bool = actor.knocked_out
		var rx := x + i * (cell + 10.0)
		slab(Rect2(rx, y, cell, h), Color("5b3700") if down else Color("0d426c"), 14, GOLD if down else CYAN, 2)
		runner_avatar(rx + 33.0, y + h * 0.5, 52.0, actor.id, down)
		txt(actor.name, rx + 64.0, y + 7.0, cell - 72.0, 28.0, 21, WHITE, TITLE, 0)
		txt("JAILED" if down else (HUD.PLACES[i] if racing else "OK"), rx + 64.0, y + 33.0, cell - 72.0, 24.0, 17, GOLD if down else GREEN, BODY, 0)

func _boss_hearts(hp: int, maximum: int, x: float, y: float, radius: float, lost := -1.0) -> void:
	for i in maximum:
		var cx := x + (i - (maximum - 1) * 0.5) * radius * 2.65
		HUD._draw_heart(self, cx, y, radius, i < hp, 1.0)
		if i == hp and lost >= 0.0 and lost < 0.46:
			var t := lost / 0.46
			HUD._draw_heart(self, cx, y - 52 * t, radius * (1.0 - t * 0.85), true, 1.0 - t)

func _boss_strike() -> void:
	var shot = g.boss_strike
	var t: float = shot.elapsed - shot.IMPACT
	var hp: int = shot.hearts()
	var color: Color = POWER_COLORS[journal.power]
	panel(shot.title, 1040, 758, "")
	slab(Rect2(232, 130, 976, 408), NAVY, 24)
	draw_circle(Vector2(720, 344), 180, Color("102b61"))
	draw_arc(Vector2(720, 344), 180, 0, TAU, 96, Color("245796"), 3, true)
	draw_texture_rect(shot.get_texture(), Rect2(400, 163, 640, 380), false)
	_boss_hearts(hp, shot.maximum, 720, 171, 27, t if shot.hit and not shot.calm else -1.0)
	var source := Vector2(307, 453)
	var target := Vector2(720, 350) if shot.hit else Vector2(477, 152)
	var subject: int = journal.POWERS.keys().find(journal.power)
	draw_texture_rect_region(SUBJECT_ART, Rect2(source - Vector2(44,44), Vector2(88,88)), Rect2(subject*256,0,256,256))
	txt(journal.SUBJECTS[journal.power], 237, 495, 140, 32, 23, color)
	if not shot.calm:
		if t < 0.0:
			var pos := source.lerp(target, shot.elapsed / shot.IMPACT)
			draw_line(source.lerp(pos, 0.58), pos, color, 9, true)
			draw_circle(pos, 25, Color(color, 0.35))
			draw_circle(pos, 15, color)
			draw_circle(pos, 9, WHITE)
		elif shot.hit and t < 0.48:
			var f := t / 0.48
			for i in 12:
				var ray := Vector2.RIGHT.rotated(TAU * i / 12)
				draw_line(target + ray * (25 + f * 132), target + ray * (73 + f * 95), Color(color, 1.0 - f), 8, true)
	var result := "Your answer fires a shot!"
	if t >= 0.0:
		if shot.defeated():
			result = "Last heart gone! %s defeated!" % shot.title
		elif shot.hit:
			result = "Direct hit! One heart down!"
		else:
			result = "Miss! No hearts lost."
		txt("%d / %d" % [hp, shot.maximum], 1000, 281, 175, 76, 52, WHITE)
		txt("hearts left", 1000, 351, 175, 44, 26, PALE, BODY)
	txt(result, 245, 544, 950, 58, 42, GOLD if shot.hit else CYAN)
	paragraph(shot.detail, 250, 604, 940, 74, 24, WHITE)
	if shot.elapsed >= shot.READY:
		var label := "See results" if g.sim.done else ("Continue" if shot.defeated() else "Next puzzle")
		btn("continue_boss", label, 525, 697, 390, 62, "gold", 30)

func encounter_panel() -> void:
	var enc: Dictionary = g.sim.active_encounter if g.sim else {}
	if enc.is_empty():
		return
	var title: String = enc.get("name", "Challenge")
	var kind: String = enc.get("kind", "barrier")
	if kind == "checkpoint_rally":
		title = "Regroup"
	panel(title, 960, 704, "")
	if kind == "boss":
		var hp: int = enc.hp
		var max_hp: int = maxi(1, int(enc.max_hp))
		_boss_hearts(hp, max_hp, 395, 172, 18)
		txt("Each correct answer takes one heart.", 530, 148, 622, 49, 29, WHITE)
	else:
		var goal: String = {
			"barrier": "Solve one to open the gate.",
			"checkpoint_rally": "Return to the checkpoint with your gear.",
			"rescue": "Solve one to free your team.",
			"jailbreak": "Solve one to escape Sky Jail.",
		}.get(kind, "Pick a puzzle.")
		txt(goal, 288, 158, 864, 36, 25, CYAN, BODY)
	_squad_strip(288, 198, 864, 64)
	if g.encounter_banner != "":
		paragraph(g.encounter_banner, 288, 268, 864, 52, 23, GOLD)
	var i := 0
	for key in journal.POWERS:
		var x := 288 + i * 291
		var color: Color = POWER_COLORS[key]
		var r := Rect2(x, 330, 280, 236)
		var is_hot: bool = interact("enc_" + key, r)
		slab(r, BLUE if is_hot else Color("153f86"), 25, WHITE if is_hot else color, 4)
		draw_texture_rect_region(SUBJECT_ART, Rect2(x + 102, 344, 76, 76), Rect2(float(i) * 256.0, 0.0, 256.0, 256.0))
		txt(journal.SUBJECTS[key], x, 424, 280, 38, 32)
		txt("Hit the boss" if kind == "boss" else "Solve one", x, 480, 280, 36, 24, color)
		i += 1
	var hint := "No timer. Hints are free."
	if kind == "boss":
		hint = "Miss a shot? Try a new puzzle. Hints are free."
	txt(hint, 270, 576, 900, 36, 22, PALE, BODY)
	btn("pause", "Pause", 546, 626, 348, 56, "dark")

func drop_zone() -> Rect2:
	var box := Tiles.box(journal.question.tiles.find("_"))
	box.position += BOARD.position
	return box

## What solving this puzzle does, in a few words.
func quiz_prize() -> String:
	match g.quiz_context.kind:
		"door": return "Open the door"
		"boss":
			var jailed: Array[String] = g.sim.jailed_names()
			if jailed.is_empty():
				return "Hit the boss"
			if jailed.size()>1 and g.sim.active_encounter.hp==1:
				return "Hit to free everyone"
			return "Hit to free %s" % jailed[0]
		"barrier": return "Unlock Gate"
		"rescue": return "Free Squad!"
		"jailbreak": return "Break Free!"
		"checkpoint_rally": return "Rally!"
		"blacksmith": return "Free Forge!"
		"trader": return "Free Arrows!"
		"scout_riddle": return "+25 Gold!"
	return "Earn %ds of %s" % [journal.SECONDS[journal.power], journal.POWERS[journal.power]]

## One button offers the hint first and then the worked example.
func next_help() -> String:
	return "Example" if journal.task.show == "Hint" else "Hint"

## Clicking the picture sounds out a tile word or moves a model on a step.
func picture_action() -> String:
	if journal.is_tiles():
		return "sound_out" if g.audio.blend_clip else "hear_word"
	return "model"

func quiz():
	var j = journal
	var q = j.question
	var task = j.task
	var tiles: bool = j.is_tiles()
	var audible: bool = not data.muted and data.voice
	var enc: Dictionary = {}
	if g.quiz_context.kind in g.ENCOUNTER_KINDS and g.sim:
		enc = g.sim.active_encounter
	panel("Year %d %s" % [q.year,q.subject] if enc.is_empty() else quiz_prize(),1340,762)
	if enc.is_empty():
		txt(quiz_prize(),1000,40,296,56,28,POWER_COLORS[j.power],TITLE,2)
	else:
		slab(Rect2(86, 40, 268, 56), NAVY, 16, Color("ff3af2") if enc.kind == "boss" else CYAN, 2)
		if enc.kind == "boss":
			txt("%s   %d/%d" % [enc.name, int(enc.hp), int(enc.max_hp)], 96, 40, 248, 30, 18, Color("ff9df8"), TITLE)
			_boss_hearts(enc.hp, enc.max_hp, 220, 80, 10)
		else:
			txt(enc.name, 96, 40, 248, 56, 21, CYAN, TITLE)
		var together: bool = g.mode != "run" or enc.kind == "boss"
		if together:
			slab(Rect2(1034, 38, 266, 58), NAVY, 16, CYAN, 2)
		for m_i in (mini(g.sim.squad, g.sim.runners.size()) if together else 0):
			var mate = g.sim.runners[m_i]
			runner_avatar(1069.0 + m_i * 65.0, 67.0, 46.0, m_i, mate.knocked_out)
	_question(audible)
	if tiles:
		_tile_answers()
	else:
		_answers(audible)
	_confirm_answer(500 if tiles else 566)
	_picture(audible)
	_help(audible)
	if g.quiz_context.kind == "boost":
		btn("topics","Topics",86,42,132,48,"dark",22)
	if g.drag_slot>=0 and g.drag_at.distance_to(g.drag_from)>8:
		var r = Rect2(g.drag_at-Vector2(62,45),Vector2(124,80))
		slab(r,GOLD,14,NAVY,4)
		txt(q.choices[task.order[g.drag_slot]],r.position.x,r.position.y,124,80,40,NAVY,BODY,1,false)

## Text beside a speaker that reads itself aloud when clicked.
func _spoken(id: String, text: String, r: Rect2, fs: int, c: Color, fill := Color.TRANSPARENT) -> void:
	var hot: bool = interact(id,r)
	if hot or fill.a > 0.0:
		slab(r,OCEAN if hot else fill,18)
	speaker(r.position.x+38,r.get_center().y,WHITE if hot else CYAN)
	paragraph(text,r.position.x+72,r.position.y+5,r.size.x-90,r.size.y-10,fs,c)

func speaker(x: float, y: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x-13,y-5),Vector2(x-7,y-5),Vector2(x+1,y-12),
			Vector2(x+1,y+12),Vector2(x-7,y+5),Vector2(x-13,y+5)]),c)
	for radius in [7.0,13.0]:
		draw_arc(Vector2(x+2,y),radius,-0.85,0.85,12,c,3.0,true)

func _question(audible: bool) -> void:
	var r := Rect2(752,150,594,150)
	if audible and g.audio.prompt_clip:
		_spoken("hear_question",journal.question.prompt,r,32,WHITE)
	else:
		paragraph(journal.question.prompt,r.position.x,r.position.y,r.size.x,r.size.y,32)

func _answers(audible: bool) -> void:
	for i in 3:
		var id := "answer"+str(i)
		var r := Rect2(752,322+i*82,594,70)
		var missed: bool = i in journal.task.missed
		var can_hear: bool = audible and journal.can_read_answer(i) and (
			g.audio.can_read(journal.speech(journal.answer_text(i))))
		var ear := Rect2(r.end.x-66,r.position.y+6,58,56)
		# Listed first, so a click on the speaker reads instead of answering.
		var listening: bool = can_hear and interact("hear_"+id,ear)
		var hot: bool = not missed and interact(id,r) and not listening
		if hot:
			slab(r.grow(4),WHITE,20)
		var fill := Color("708cb2") if missed else Color("b0f4e3") if i == journal.task.preview else Color("fff094") if hot else Color("edf7ff")
		slab(r,fill,16,NAVY,3)
		slab(Rect2(768,r.position.y+12,47,45),OCEAN if missed else BLUE,10)
		txt(i+1,768,r.position.y+11,47,45,24)
		txt(journal.answer_text(i),833,r.position.y,440 if can_hear else 494,70,28,NAVY,BODY,0,false)
		if can_hear:
			if listening:
				slab(ear,BLUE,14)
			speaker(ear.get_center().x-1,ear.get_center().y,WHITE if listening else Color("6d8fc4"))

func _tile_answers() -> void:
	var task = journal.task
	for i in 3:
		var r := Rect2(757+i*200,330,180,126)
		var missed: bool = i in task.missed
		var hot: bool = not missed and interact("answer"+str(i),r)
		var fill := Color("708cb2") if missed else Color("b0f4e3") if i == task.preview else GOLD if hot else Color("edf7ff")
		slab(Rect2(r.position+Vector2(0,7),r.size),NAVY,22)
		slab(r,fill,22,WHITE if hot else NAVY,4)
		slab(Rect2(r.position+Vector2(11,10),Vector2(30,28)),OCEAN if missed else BLUE,9)
		txt(i+1,r.position.x+11,r.position.y+9,30,28,19)
		txt(journal.answer_text(i),r.position.x+15,r.position.y+6,150,115,55,NAVY,BODY,1,false)

func _confirm_answer(y: float) -> void:
	if journal.task.preview >= 0:
		btn("check_word", "Check answer    Enter", 813, y, 466, 48, "gold", 24)
	else:
		txt("Choose an answer, then Check", 752, y, 594, 48, 23, PALE, BODY)

## The photo plays the target. The lower row plays the learner's own word.
func _tile_listen(id: String, label: String, row: Rect2, button: Rect2) -> void:
	var hot: bool = interact(id,row)
	slab(button,CYAN if hot else Color("077875"),20,NAVY,3)
	var ink := NAVY if hot else WHITE
	speaker(button.position.x+29,button.get_center().y,ink)
	txt(label,button.position.x+50,button.position.y,button.size.x-65,button.size.y,22,ink,TITLE,1,not hot)

func _picture(audible: bool) -> void:
	var q = journal.question
	slab(BOARD,Color("fffefa"),22)
	draw_set_transform(margin+BOARD.position)
	if journal.is_tiles():
		Tiles.render(self,journal,audible)
		draw_set_transform(margin)
		if audible:
			var id := picture_action()
			_tile_listen(id,"Sound out picture" if id=="sound_out" else "Hear picture",
				Rect2(113,162,582,178),Rect2(436,219,245,62))
			if journal.task.preview>=0:
				_tile_listen("hear_preview","Hear my word",Rect2(113,352,582,146),Rect2(436,443,245,49))
		return
	var model = MODELS[q.subject]
	var cards: bool = MODELS.Science.has_animal_choices(q)
	if cards:
		model.render(self,q,journal.task.step,journal.task.order)
	else:
		model.render(self,q,journal.task.step)
	draw_set_transform(margin)
	var label: String = model.action_label(q,journal.task.step)
	var w := TITLE.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+76.0
	var tab := Rect2(BOARD.get_center().x-w*0.5,BOARD.end.y-13,w,43)
	# Sorting cards select an answer. Keep the experiment on its own tab.
	var hot: bool = interact("model",tab if cards else BOARD.grow_side(SIDE_BOTTOM,30))
	if cards:
		_animal_choices()
	elif hot:
		slab(BOARD.grow(3),Color.TRANSPARENT,25,CYAN,5)
	slab(tab,CYAN if hot else Color("077875"),21,NAVY,3)
	var ink := NAVY if hot else WHITE
	draw_colored_polygon(PackedVector2Array([tab.position+Vector2(22,12),tab.position+Vector2(22,31),tab.position+Vector2(38,21.5)]),ink)
	txt(label,tab.position.x+48,tab.position.y,w-62,41,22,ink,TITLE,1,not hot)

func _animal_choices() -> void:
	for i in 3:
		var r: Rect2 = MODELS.Science.animal_card(i,3)
		r.position += BOARD.position
		var missed: bool = i in journal.task.missed
		if missed:
			slab(r,Color("61779966"),19)
		else:
			var hot: bool = interact("answer_picture"+str(i),r)
			if hot or i == journal.task.preview:
				slab(r,Color.TRANSPARENT,19,Color("077875") if i == journal.task.preview else BLUE,4)
		var badge := Rect2(r.position+Vector2(6,5),Vector2(32,32))
		slab(badge,OCEAN if missed else BLUE,9)
		txt(i+1,badge.position.x,badge.position.y,32,32,21)

func _help(audible: bool) -> void:
	var clue: String = journal.clue()
	btn("help",next_help(),94,640,226,76,"gold",32)
	if clue == "":
		return
	# Keep printed and spoken help tied to the same step.
	var can_hear: bool = audible and g.audio.can_read(journal.speech(clue))
	clue = journal.task.show + ": " + clue
	var r := Rect2(346,622,1000,112)
	if can_hear:
		_spoken("hear_clue",clue,r,28,Color("fff3a7"),NAVY)
	else:
		slab(r,NAVY,18)
		paragraph(clue,r.position.x+18,r.position.y+5,r.size.x-36,r.size.y-10,28,Color("fff3a7"))

# Keep the bank and saved history stable while using shorter classroom labels.
const TOPIC_LABELS := {
	"Finding clues": "Reading • Find clues",
	"Following evidence": "Reading • Find clues",
	"Sound tiles": "Spelling • Sounds",
	"Reading feelings": "Reading • Feelings",
	"Event order": "Story order",
	"Words in context": "Word meanings",
	"Meanings in context": "Word meanings",
	"Build arrays": "Rows and columns",
	"Same amount": "Fractions • Same amount",
	"Adding and taking away": "Add and subtract",
}

func topic_list():
	panel("Year %d %s" % [data.year, journal.SUBJECTS[journal.power]],856,705)
	btn("topic-1","Mixed practice",369,173,702,56,"gold")
	var count: int = journal.topics.size()
	var cols := 3 if count > 12 else 2
	var rows := ceili(float(count) / cols)
	var gap := 15 if cols == 3 else 21
	var width := int((768 - gap * (cols - 1)) / float(cols)) if cols == 3 else 357
	var pitch := mini(66, int(400.0 / maxi(rows, 1)))
	var origin := 336 if cols == 3 else 351
	for i in count:
		var topic: String = journal.topics[i]
		var label: String = TOPIC_LABELS.get(topic, topic)
		var x := origin + (width + gap) * (i % cols)
		var y := 250 + pitch * floori(i / float(cols))
		btn("topic"+str(i),label,x,y,width,mini(54,pitch-10),"blue",22 if cols == 3 else 25)
	var note := "Mixed practice brings back tricky questions."
	if data.year==4 and journal.power=="speed":
		note = "Mixed practice skips bonus percentages."
	txt(note,336,654,768,36,22,PALE,BODY)
	if g.topics_from_classroom:
		btn("close","Back",585,697,270,46,"dark",22)
	else:
		btn("subjects","Subjects",585,697,270,46,"dark",22)

func earned():
	var j = journal
	var q = j.question
	var rescued: String = g.freed_mate_name
	var forged: String = g.forged_armor_name
	var healed: bool = g.sim != null and not g.exploring and g.mode in ["run", "adventure"] and g.healed
	var extras := int(rescued != "") + int(forged != "")
	var panel_h := 570 + extras * 46
	panel("Team boost ready!" if g.sim and not g.exploring and g.mode != "run" else "Boost ready!",828,panel_h)
	txt(j.POWERS[j.power]+"    +"+str(j.SECONDS[j.power])+"s",352,245,736,52,43,POWER_COLORS[j.power])
	slab(Rect2(357,321,726,161),NAVY,22)
	txt(q.get("target",q.choices[int(q.correct)]),388,328,665,53,29,GOLD)
	paragraph(q.why,382,389,676,81,25)
	sprite(3,384,499,48)
	txt("+5 coins  •  +20 XP  •  +1 token" + ("  •  +1 heart" if healed else ""),438,501,616,50,26,GOLD)
	var strip_y := 551
	var btn_y := 584
	if rescued != "":
		slab(Rect2(357,strip_y,726,40),Color("15494a"),14,CYAN,2)
		txt("%s freed! +5 coins" % rescued,369,strip_y,702,40,22,CYAN)
		strip_y += 46
		btn_y += 46
	if forged != "":
		var is_neth := forged == "Netherite Armor"
		slab(Rect2(357,strip_y,726,40),Color("351d4a") if is_neth else Color("173a6e"),14,Color("ff6b2b") if is_neth else GOLD,2)
		txt("%s ready!" % forged,369,strip_y,702,40,22,Color("ff9f66") if is_neth else GOLD)
		strip_y += 46
		btn_y += 46
	btn("another","One more",357,btn_y,230,60)
	btn("topics","Topics",605,btn_y,230,60)
	var destination: String = {"play":"Resume", "pause":"Pause", "lobby":"Lobby"}.get(g.return_page, "Back")
	btn("close",destination,853,btn_y,230,60,"gold")

func counted(amount: int, noun: String) -> String:
	return "%d %s%s" % [amount,noun,"" if amount==1 else "s"]

func locker():
	panel(data.player_name+"'s locker",926,748)
	txt("Level %d  •  %d XP  •  %s  •  %s  •  %s  •  %s" % [1+int(data.xp/100),data.xp,counted(data.coins,"coin"),counted(data.tokens,"token"),counted(data.solved,"puzzle"),counted(data.rounds,"round")],304,130,832,42,23,GOLD)
	txt("Name",318,180,96,46,24,PALE,BODY,0)
	slab(Rect2(416,180,350,46),NAVY,12,GOLD if g.editing_name else CYAN,3 if g.editing_name else 2)
	var shown_name: String = (g.name_input + "|") if g.editing_name else data.player_name
	txt(shown_name,432,180,318,46,24,WHITE,BODY,0)
	if g.editing_name:
		btn("save_name","Save",782,180,156,46,"gold",22)
		btn("cancel_name","Cancel",950,180,170,46,"dark",22)
	else:
		btn("edit_name","Edit name",782,180,338,46,"blue",22)
	for i in Kit.SKINS.size():
		var skin: Dictionary = Kit.SKINS[i]
		var x := 318 + i * 136
		var r := Rect2(x, 236, 124, 92)
		var hot: bool = interact("skin"+str(i), r)
		slab(r, BLUE if hot else NAVY, 14, GOLD if i == data.skin else NAVY, 3)
		draw_texture_rect_region(AVATARS, Rect2(x + 35, 242, 54, 54), Rect2(float(i) * 256.0, 0.0, 256.0, 256.0))
		txt(skin.name, x, 296, 124, 28, 18)
	var thresholds = [0,80,240,480]
	for i in 4:
		var x = 327+200*i
		var r = Rect2(x,338,185,68)
		var can = data.coins >= thresholds[i]
		var hot = can and interact("scarf"+str(i),r)
		slab(r,BLUE if hot else NAVY,16,GOLD if i==data.scarf else NAVY,3)
		slab(Rect2(x+19,348,147,18),[GOLD,GREEN,Color("ff50ad"),Color("aa62ff")][i],7)
		txt(["Sun","Lime","Berry","Grape"][i] if can else str(thresholds[i])+" coins",x,370,185,30,21)
	txt("Collect coins to unlock scarves.",299,414,842,30,19,PALE,BODY)
	txt("Recently solved",293,450,854,36,29)
	if data.history.is_empty():
		txt("Solve a puzzle to see it here.",291,522,858,50,23,PALE,BODY)
	for i in mini(4,data.history.size()):
		var h = data.history[-1-i]
		var y = 494+i*42
		slab(Rect2(311,y,818,36),NAVY,11)
		txt("Y%d  %s"%[h.year,h.subject],330,y,210,36,21,PALE,BODY,0)
		txt(TOPIC_LABELS.get(h.topic,h.topic),549,y,358,36,21,WHITE,BODY,0)
		var method: String = {"Solo":"First try","Model":"With picture","Example":"With example","Hint":"With hint","Retry":"After a retry"}.get(h.support,h.support)
		txt(method,906,y,194,36,21,GOLD,BODY,2)
	txt("Which clue helped you work it out?",299,688,495,46,21,PALE,BODY,0)
	btn("store","Outfit Store  •  %s" % counted(data.tokens,"token"),812,686,318,46,"teal",22)

func _draw_token_gem(cx: float, cy: float, r: float) -> void:
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 8:
		var a := float(i) * TAU / 8.0 - PI * 0.5
		outer.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
		inner.append(Vector2(cx + cos(a + 0.2) * r * 0.55, cy + sin(a + 0.2) * r * 0.55))
	draw_colored_polygon(outer, Color("ffbf16"))
	draw_polyline(outer + PackedVector2Array([outer[0]]), Color("fff39c"), 2.0, true)
	draw_colored_polygon(inner, Color("57faff"))

func outfit_store() -> void:
	panel("Outfit Store", 1320, 750)
	var preview_info: Dictionary = g.store_preview_cost()
	var preview_cost := int(preview_info.cost)
	var pgear: Dictionary = g.store_preview_gear
	var names: Array[String] = [data.player_name, "Pip", "Nova", "Jet"]
	# Top utility strip: 4 compact member pills, tokens, coins, trade, Done.
	for i in 4:
		var mx := 88.0 + float(i) * 148.0
		var mr := Rect2(mx, 136.0, 138.0, 50.0)
		var is_sel: bool = g.store_member == i
		var mhot: bool = interact("member" + str(i), mr)
		slab(mr, Color("174999") if is_sel else (BLUE if mhot else NAVY), 16, GOLD if is_sel else (WHITE if mhot else Color("2a569c")), 3 if is_sel else 2)
		runner_avatar(mx + 26.0, 161.0, 38.0, i, false)
		txt(names[i], mx + 50.0, 136.0, 82.0, 50.0, 19, GOLD if is_sel else WHITE, TITLE, 0)
	slab(Rect2(690, 136, 148, 50), NAVY, 16, GOLD, 2)
	_draw_token_gem(714.0, 161.0, 11.0)
	txt(counted(data.tokens, "token"), 728, 136, 102, 50, 19, GOLD)
	slab(Rect2(848, 136, 142, 50), NAVY, 16, CYAN, 2)
	sprite(3, 851, 139, 42)
	txt("%d coins" % int(data.coins), 893, 136, 90, 50, 19, CYAN)
	btn("trade_token", "100c → +1 Token", 1002, 136, 232, 50, "gold" if data.coins >= 100 else "dark", 19)
	btn("close", "Done", 1246, 136, 106, 50, "blue", 20)
	# Left column: Live 3D Character Dressing Room preview.
	var frame_rim: Color = GOLD if preview_cost > 0 else CYAN
	slab(Rect2(88, 200, 436, 392), NAVY, 20, frame_rim, 3)
	if g.store_preview:
		draw_texture_rect(g.store_preview.get_texture(), Rect2(91, 203, 430, 386), false)
	var badge_bg: Color = Color("5a2ab8") if preview_cost > 0 else Color("077875")
	slab(Rect2(100, 212, 122, 30), badge_bg, 10, GOLD if preview_cost > 0 else CYAN, 2)
	txt("PREVIEW" if preview_cost > 0 else "EQUIPPED", 100, 212, 122, 30, 16, GOLD if preview_cost > 0 else WHITE)
	if preview_cost > 0 and int(preview_info.saved) > 0:
		slab(Rect2(394, 212, 118, 30), Color("155e43"), 10, GREEN, 2)
		txt("Save %d!" % int(preview_info.saved), 394, 212, 118, 30, 16, GREEN)
	btn("spin_left", "<", 100, 542, 44, 40, "dark", 22)
	slab(Rect2(168, 546, 276, 32), Color("061944d8"), 12, Color("2a569c"), 1)
	txt("Drag or click to spin", 174, 546, 264, 32, 16, PALE, BODY)
	btn("spin_right", ">", 468, 542, 44, 40, "dark", 22)
	# Skin swatches for Spark (member 0) or teammate summary bar.
	var o_short: String = Kit.OUTFITS[clampi(int(pgear.outfit), 0, Kit.OUTFITS.size() - 1)].short
	var h_short: String = Kit.HATS[clampi(int(pgear.hat), 0, Kit.HATS.size() - 1)].short
	var c_short: String = Kit.CAPES[clampi(int(pgear.cape), 0, Kit.CAPES.size() - 1)].short
	if g.store_member == 0:
		for s_i in Kit.SKINS.size():
			var sk: Dictionary = Kit.SKINS[s_i]
			var sx := 88.0 + float(s_i) * 74.0
			var sr := Rect2(sx, 602.0, 66.0, 50.0)
			var s_sel: bool = g.store_preview_skin == s_i
			var shot: bool = interact("preview_skin" + str(s_i), sr)
			slab(sr, BLUE if shot else NAVY, 12, GOLD if s_sel else (WHITE if shot else Color("2a569c")), 3 if s_sel else 1)
			slab(Rect2(sx + 8.0, 609.0, 50.0, 16.0), sk.paint, 6, NAVY, 1)
			txt(sk.name, sx + 2.0, 626.0, 62.0, 22.0, 13, GOLD if s_sel else WHITE, BODY)
	else:
		slab(Rect2(88, 602, 436, 50), Color("0a2352"), 14, Color("2a569c"), 2)
		txt("%s  •  Suit: %s  ·  Hat: %s  ·  Back: %s" % [names[g.store_member], o_short, h_short, c_short], 96, 602, 420, 50, 17, CYAN, BODY)
	# Buy & Equip / Reset primary action bar.
	if preview_cost > 0:
		var can_afford: bool = int(data.tokens) >= preview_cost
		var tok_word := "token" if preview_cost == 1 else "tokens"
		var buy_label := ("Buy & Equip · %d %s" % [preview_cost, tok_word]) if can_afford else ("Need %d %s" % [preview_cost, tok_word])
		btn("buy_preview", buy_label, 88, 664, 310, 58, "gold" if can_afford else "dark", 20)
		btn("reset_preview", "Reset", 408, 664, 116, 58, "dark", 20)
	else:
		slab(Rect2(88, 664, 436, 58), Color("0e4b4d"), 16, CYAN, 2)
		txt("Pick an item to try it on.", 98, 664, 416, 58, 18, WHITE, BODY)
	if g.store_member == 0:
		txt("Suit: %s  ·  Hat: %s  ·  Back: %s" % [o_short, h_short, c_short], 88, 730, 436, 26, 16, PALE, BODY)
	# Right column: 4 category tabs.
	var tab_defs := [["sets", "Full Sets"], ["outfits", "Outfits"], ["hats", "Hats"], ["capes", "Capes & Wings"]]
	for t_i in 4:
		var tx := 550.0 + float(t_i) * 204.0
		var tid: String = tab_defs[t_i][0]
		var tlabel: String = tab_defs[t_i][1]
		btn("tab_" + tid, tlabel, tx, 200, 190, 48, "gold" if g.store_tab == tid else "dark", 20)
	# 2x3 item or Full Set grid.
	var tab: String = g.store_tab
	if tab == "sets":
		for i in Kit.SETS.size():
			var s: Dictionary = Kit.SETS[i]
			var cx := 550.0 + float(i % 3) * 272.0
			var cy := 264.0 + float(floori(float(i) / 3.0)) * 238.0
			var card := Rect2(cx, cy, 258.0, 220.0)
			var is_previewed: bool = int(pgear.outfit) == int(s.outfit) and int(pgear.hat) == int(s.hat) and int(pgear.cape) == int(s.cape)
			var eq_gear: Dictionary = data.squad_gear[g.store_member]
			var is_eq: bool = int(eq_gear.outfit) == int(s.outfit) and int(eq_gear.hat) == int(s.hat) and int(eq_gear.cape) == int(s.cape)
			var set_info: Dictionary = g.store_set_cost(i)
			var scost := int(set_info.cost)
			var can_buy: bool = int(data.tokens) >= scost
			var hot: bool = interact("pick_item" + str(i), card)
			var rim: Color = GOLD if (is_eq or is_previewed) else (WHITE if hot else (CYAN if scost == 0 else Color("2a569c")))
			slab(card, Color("153f86") if is_previewed else (BLUE if hot else NAVY), 20, rim, 4 if (is_eq or is_previewed) else 2)
			# Triptych collage of Outfit + Hat + Cape/Wings from STORE_ART.
			slab(Rect2(cx + 14.0, cy + 12.0, 230.0, 120.0), Color("0a2352"), 14, Color("204788"), 1)
			draw_texture_rect_region(STORE_ART, Rect2(cx + 18.0, cy + 18.0, 128.0, 108.0), Rect2(float(int(s.outfit)) * 320.0, 0.0, 320.0, 180.0))
			if int(s.hat) > 0:
				draw_texture_rect_region(STORE_ART, Rect2(cx + 150.0, cy + 18.0, 90.0, 51.0), Rect2(float(int(s.hat)) * 320.0, 180.0, 320.0, 180.0))
				draw_texture_rect_region(STORE_ART, Rect2(cx + 150.0, cy + 75.0, 90.0, 51.0), Rect2(float(int(s.cape)) * 320.0, 360.0, 320.0, 180.0))
			else:
				draw_texture_rect_region(STORE_ART, Rect2(cx + 150.0, cy + 44.0, 90.0, 56.0), Rect2(float(int(s.cape)) * 320.0, 360.0, 320.0, 180.0))
			if int(set_info.saved) > 0 and scost > 0:
				txt(s.name, cx + 16.0, cy + 136.0, 152.0, 30.0, 19, GOLD if (is_eq or is_previewed) else WHITE, TITLE, 0)
				slab(Rect2(cx + 174.0, cy + 139.0, 68.0, 24.0), Color("155e43"), 8, GREEN, 1)
				txt("Save %d" % int(set_info.saved), cx + 174.0, cy + 139.0, 68.0, 24.0, 14, GREEN)
			else:
				txt(s.name, cx + 10.0, cy + 136.0, 238.0, 30.0, 21, GOLD if (is_eq or is_previewed) else WHITE)
			var pill := Rect2(cx + 18.0, cy + 170.0, 222.0, 36.0)
			if is_eq and scost == 0:
				slab(pill, GOLD, 12)
				txt("EQUIPPED", pill.position.x, pill.position.y, pill.size.x, pill.size.y, 17, Color("452306"), TITLE, 1, false)
			elif is_previewed and scost > 0:
				slab(pill, Color("5a2ab8"), 12, GOLD, 2)
				txt("PREVIEW · %d %s" % [scost, "tok" if scost == 1 else "toks"], pill.position.x, pill.position.y, pill.size.x, pill.size.y, 17, GOLD)
			elif scost == 0:
				slab(pill, Color("077875"), 12)
				txt("Equip Set", pill.position.x, pill.position.y, pill.size.x, pill.size.y, 17, WHITE)
			else:
				slab(pill, Color("1663dd") if can_buy else Color("0d1f42"), 12, GOLD if can_buy else Color("334c75"), 2 if can_buy else 1)
				_draw_token_gem(pill.position.x + 26.0, pill.position.y + 18.0, 9.0)
				txt("%d %s" % [scost, "token" if scost == 1 else "tokens"], pill.position.x + 38.0, pill.position.y, pill.size.x - 44.0, pill.size.y, 17, GOLD if can_buy else Color("7e97bd"))
	else:
		var catalog: Array = Kit.OUTFITS if tab == "outfits" else (Kit.HATS if tab == "hats" else Kit.CAPES)
		var slot_key := "outfit" if tab == "outfits" else ("hat" if tab == "hats" else "cape")
		var unlocked_list: Array = data.unlocked[tab]
		var cur_equipped: int = int(data.squad_gear[g.store_member][slot_key])
		var cur_preview: int = int(pgear[slot_key])
		for i in catalog.size():
			var item: Dictionary = catalog[i]
			var cx := 550.0 + float(i % 3) * 272.0
			var cy := 264.0 + float(floori(float(i) / 3.0)) * 238.0
			var card := Rect2(cx, cy, 258.0, 220.0)
			var is_owned := unlocked_list.has(i)
			var is_eq := cur_equipped == i and is_owned
			var is_prev := cur_preview == i and not is_owned
			var cost := int(item.cost)
			var can_buy: bool = int(data.tokens) >= cost
			var hot: bool = interact("pick_item" + str(i), card)
			var rim: Color = GOLD if (is_eq or is_prev) else (WHITE if hot else (CYAN if is_owned else Color("2a569c")))
			slab(card, Color("153f86") if (is_eq or is_prev) else (BLUE if hot else NAVY), 20, rim, 4 if (is_eq or is_prev) else 2)
			slab(Rect2(cx + 19.0, cy + 12.0, 220.0, 122.0), Color("0a2352"), 14, Color("204788"), 1)
			if tab == "outfits" or i > 0:
				var art_row := 0 if tab == "outfits" else (1 if tab == "hats" else 2)
				draw_texture_rect_region(STORE_ART, Rect2(cx + 21.0, cy + 14.0, 216.0, 118.0), Rect2(float(i) * 320.0, float(art_row) * 180.0, 320.0, 180.0))
			else:
				var ic := Vector2(cx + 129.0, cy + 73.0)
				draw_arc(ic, 28.0, 0.0, TAU, 28, Color("7f9ec4"), 5.0, true)
				draw_line(ic + Vector2(-19.0, 19.0), ic + Vector2(19.0, -19.0), Color("7f9ec4"), 5.0, true)
			txt(item.name, cx + 10.0, cy + 136.0, 238.0, 30.0, 21, GOLD if (is_eq or is_prev) else WHITE)
			var pill := Rect2(cx + 18.0, cy + 170.0, 222.0, 36.0)
			if is_prev:
				slab(pill, Color("5a2ab8"), 12, GOLD, 2)
				txt("PREVIEW · %d %s" % [cost, "tok" if cost == 1 else "toks"], pill.position.x, pill.position.y, pill.size.x, pill.size.y, 17, GOLD)
			elif is_eq:
				slab(pill, GOLD, 12)
				txt("EQUIPPED", pill.position.x, pill.position.y, pill.size.x, pill.size.y, 17, Color("452306"), TITLE, 1, false)
			elif is_owned:
				slab(pill, Color("077875"), 12)
				txt("Equip", pill.position.x, pill.position.y, pill.size.x, pill.size.y, 17, WHITE)
			else:
				slab(pill, Color("1663dd") if can_buy else Color("0d1f42"), 12, GOLD if can_buy else Color("334c75"), 2 if can_buy else 1)
				_draw_token_gem(pill.position.x + 26.0, pill.position.y + 18.0, 9.0)
				txt("%d %s" % [cost, "token" if cost == 1 else "tokens"], pill.position.x + 38.0, pill.position.y, pill.size.x - 44.0, pill.size.y, 17, GOLD if can_buy else Color("7e97bd"))
	txt("Earn tokens from puzzles, rounds and bosses.", 550, 730, 802, 26, 17, PALE, BODY)

func region_map():
	var live = g.sim != null
	if live and g.mode == "adventure":
		AdventureMap.render(self)
		return
	var halls: bool = g.mode == "halls"
	panel("%s %d    •    %s" % ["Maze" if halls else "World", g.track.variant, "Map" if live else "Preview"],1090,744)
	var n = g.track.zones.size()
	var spec := Mode.of(g.mode)
	var caption := "%s    •    %s" % [spec.title, spec.map_caption]
	if live and g.sim.boss_rush:
		caption = "Boss Battle    •    " + ("Ender Dragon" if g.sim.defeated_bosses.has("warden") else "Deep Warden")
	txt(caption if halls else "%s    •    %d/%d visited" % [caption, g.travel_seen.size(), n],220,143,1000,45,27,PALE)
	var hint_color := GREEN if g.map_hint_zone >= 0 else WHITE
	# Keep Back and Play before the district list in keyboard focus order.
	if live:
		txt(AdventureMap.directions(g),210,198,1020,40,23,hint_color,BODY)
		btn("resume","Back",539,662,362,65,"gold",28)
	else:
		btn("switch_preview", "Worlds" if halls else "Mazes", 204,54,170,48,"dark",23)
		btn("roll","New maze" if halls else "New world",230,204,211,54)
		if halls:
			txt("or enter a number",457,204,253,54,23,PALE,BODY)
		else:
			btn("expedition",("Free roam    ON" if g.exploring else "Free roam    OFF"),457,204,253,54,"teal" if g.exploring else "dark")
		slab(Rect2(732,205,329,56),NAVY,15)
		var prompt := "Maze number" if halls else "World number"
		txt(prompt if g.seed_input=="" else g.seed_input,744,204,305,56,22,PALE,BODY)
		btn("apply","Load",1078,204,132,54,"blue",24)
		if halls:
			HallHUD.preview(self)
			btn("play","Play",818,660,384,63,"gold",28)
			return
		txt(AdventureMap.directions(g),229,665,570,59,24,hint_color,BODY,0)
		btn("play","Explore" if g.exploring else "Play",818,660,384,63,"gold",28)
	var show_ctf_map: bool = live and g.mode == "flag" and g.map_view != null
	if show_ctf_map:
		slab(Rect2(227, 272, 360, 360), NAVY, 18, CYAN, 3)
		draw_texture_rect(g.map_view.get_texture(), Rect2(233, 278, 348, 348), false)
		txt("Arena", 227, 636, 360, 26, 18, PALE, BODY)
	var cols := 3 if n > 8 else 2
	var cw := int(994 / cols)
	var ch := int(354 / ceili(float(n) / cols))
	for i in n:
		var zone = g.track.zones[i]
		var rect := Rect2(227 + i % cols * cw, 283 + floori(float(i) / cols) * ch, cw - 10, ch - 10)
		if show_ctf_map:
			rect = Rect2(612, 284 + i * 116, 598, 100)
		var active: bool = live and i == g.active_zone
		var visited: bool = g.travel_seen.has(zone.name)
		var picked: bool = i == g.map_hint_zone
		var hot: bool = interact(AdventureMap.district_action(g, i), rect)
		var border := GREEN if picked else GOLD if active else CYAN
		slab(rect, BLUE if hot else OCEAN if visited else NAVY, 13, border, 3 if active or visited or picked or hot else 0)
		var dot_col: Color = REGION_COLORS.get(zone.kind, CYAN)
		if g.mode == "flag" and (i == 0 or i == n - 1):
			dot_col = BLUE if i == 0 else RED
		draw_circle(Vector2(rect.position.x + 28, rect.get_center().y), 12, dot_col)
		var label := "%02d   %s" % [i + 1, zone.name]
		if show_ctf_map:
			label += ["  •  Blue Base", "  •  Midfield", "  •  Red Base"][i]
		var width := rect.size.x - 68
		if live and g.exploring:
			width -= 70
			AdventureMap.travel_badge(self, Vector2(rect.end.x - 44, rect.get_center().y), visited)
		txt(label, rect.position.x + 50, rect.position.y, width, rect.size.y, 23 if n > 8 else 26, WHITE, TITLE, 0)

func results():
	var m = g.sim
	var win = m.blue==2
	var title := "Adventure complete" if g.exploring else ("Adventure complete!" if g.mode=="adventure" else ("Finish line!" if g.mode=="run" else ("Blue Team wins!" if win else "Good game, Blue!")))
	var race_place := 0
	if g.mode == "run" and not g.exploring and not m.boss_rush:
		race_place = m.race.finish_place
	if g.mode == "halls":
		title = "You found daylight!"
	elif race_place > 0:
		title = "You won the race!" if race_place == 1 else "You came %s!" % HUD.PLACES[race_place - 1]
	panel(title,840,580)
	var line = "Your discoveries stay on the map."
	var stats = "%s discovered   •   %s" % [counted(g.travel_seen.size(),"district"),counted(m.bonus,"bonus star")]
	if not g.exploring:
		if g.mode == "halls":
			line = "The moths fly out with you into the sunshine!"
			if not m.halls.solved_topic.is_empty():
				line = "The moths are free! You solved the “%s” puzzle." % m.halls.solved_topic
			stats = "%s opened" % counted(m.halls.opened, "door")
			if not m.halls.finds.charms.is_empty():
				stats += "    •    Charms   " + ", ".join(m.halls.finds.charms)
		elif g.mode=="flag":
			line = "Pip waves from the castle. “We did it!”" if win else "Red got there first. Pip saves you a spot for the rematch."
			stats = "Blue %d   –   %d Red      •      %s" % [m.blue,m.red,counted(m.tags,"tag")]
		elif g.mode=="adventure":
			var opened_chests := 0
			for ch in m.chests:
				if ch.get("opened", ch.get("taken", false)):
					opened_chests += 1
			var stages_cleared := 3 if (m.done or m.defeated_bosses.has("dragon")) else maxi(1, clampi(int(m.active_stage), 1, 3))
			if m.defeated_bosses.has("dragon"):
				line = "You cleared all 3 stages and defeated the End bosses! Every village cheers!"
			else:
				line = "You conquered the Adventure trail and brought your loot home!"
			stats = "%d Run Gold   •   %s   •   %d / 3 stages" % [int(m.run_gold), counted(opened_chests, "chest"), stages_cleared]
		else:
			if m.defeated_bosses.has("dragon"):
				line = "You beat the Deep Warden and Ender Dragon! All sky islands are safe!"
			else:
				line = "Pip high-fives you at the line. All 18 districts cleared!"
			if race_place > 0:
				line = ("Faster than Pip, Nova and Jet! " if race_place == 1 else "What a race! ") + "Prize: %d coins." % m.race.PRIZES[race_place - 1]
			stats = "Both bosses beaten!" if m.boss_rush else "%d:%02d     •     %s" % [int(m.elapsed/60),int(m.elapsed)%60,"Personal best!" if g.record else "3,600 metres"]
	if g.mode == "halls":
		txt(stats,349,217,742,52,35,GOLD)
		HallHUD.subjects(self, m.halls.visits_by_subject)
		paragraph(line,373,323,694,78,26)
	else:
		txt(stats,349,240,742,60,37,GOLD)
		paragraph(line,373,306,694,83,27)
	var gain_line := "+%s" % counted(g.reward,"coin")
	if g.practice_count > 0:
		gain_line += "     •     %s this round" % counted(g.practice_count,"puzzle")
	if g.round_tokens > 0:
		gain_line += "     •     +%s" % counted(g.round_tokens,"token")
	if g.mode == "halls":
		var puzzles: int = g.reward - m.coins - m.halls.exit_coins
		var gems: int = m.halls.finds.gems
		var kept := "Unspent %d" % (m.coins - gems)
		if gems > 0:
			kept += "    +    Gems %d" % gems
		txt("%s    +    Puzzles %d    +    Exit %d" % [kept, puzzles, m.halls.exit_coins], 334, 396, 772, 34, 22, PALE, BODY)
		txt(gain_line,330,433,780,48,30,GREEN)
	else:
		txt(gain_line,330,410,780,55,30,GREEN)
	var balance := "Bank   %s   •   %s" % [counted(data.coins, "coin"), counted(data.tokens, "token")]
	txt(balance if journal.profile.saved else "Progress isn’t saving",360,482,720,52,24,PALE,BODY)
	btn("home","Lobby",384,570,283,66)
	btn("replay","Play again",689,570,369,66,"gold")
