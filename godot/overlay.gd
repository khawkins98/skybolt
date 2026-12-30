extends "res://interface.gd"
const HUD = preload("hud.gd")
const Workbench = preload("workbench.gd")
const AdventureMap = preload("adventure_map.gd")
const LEAVE_ADVENTURE := "Puzzle rewards and discoveries stay. Gear, blocks, Craft XP and unbanked coins reset."

const BOARD := Rect2(94,150,620,350)
const Tiles = preload("lessons/tiles.gd")
const MODELS = {
	"Maths":preload("lessons/maths.gd"),
	"Science":preload("lessons/science.gd"),
	"English":preload("lessons/english.gd")
}

func _draw():
	if not g:
		return
	targets.clear()
	margin = (size-Vector2(1440,810))*0.5
	draw_set_transform(margin)
	if g.state=="lobby":
		lobby()
		return
	if not g.sim:
		art()
	match g.state:
		"play": HUD.render(self)
		"pause": pause_panel()
		"quit":
			panel("Leave the match?",660,355)
			var message := "Your classroom rewards and discoveries are safe. Finish a round to collect its coins."
			if g.mode == "adventure":
				message = LEAVE_ADVENTURE
			if not journal.profile.saved:
				message = "Progress isn't saving. Keep playing or return to the menu."
			paragraph(message,435,350,570,98)
			btn("home","Leave",475,485,214,58,"dark")
			btn("close","Keep playing",710,485,260,58,"gold")
		"confirm_quit":
			panel("Quit Skybolt?",660,355)
			var qmsg := "Your progress is saved. Are you sure you want to close the game?"
			if not journal.profile.saved:
				qmsg = "Progress isn't saving. Closing the game will lose your new progress."
			elif g.sim and g.mode == "adventure" and not g.frozen_round:
				qmsg = LEAVE_ADVENTURE
			elif g.sim and not g.exploring:
				qmsg = "Your classroom rewards and discoveries are safe, but this round will end. Are you sure you want to quit?"
			paragraph(qmsg,435,344,570,108)
			btn("quit_app","Quit game",475,485,214,58,"dark")
			btn("close","Keep playing",710,485,260,58,"gold")
		"finish": results()
		"classroom": classroom()
		"stall": stall_panel()
		"craft": Workbench.render(self)
		"encounter": encounter_panel()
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
			slab(Rect2(410,341,620,128),NAVY,28)
			txt("Building world "+str(data.route)+"...",410,352,620,54,38,GOLD)
			txt(g.track.zones[0].name,420,411,600,39,26,WHITE,BODY)
	if g.calm > 0.0 and g.state in ["encounter", "stall", "classroom"]:
		# The screen brightens once it is ready for a click.
		draw_rect(Rect2(-margin, size), Color(0.02, 0.08, 0.22, 0.62 * minf(1.0, g.calm / 0.35)))
	if g.danger_flash > 0.0:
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
	panel("Game paused",600,670)
	btn("resume","Resume",482,190,476,70,"gold",32)
	btn("classroom","Classroom    E",482,282,476,64,"purple")
	btn("map","World map    M",482,363,476,59)
	var view_label := "Switch to " + ("third" if data.first else "first") + " person"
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
		btn("quit","Leave match",482,602,476,65,"dark")

func options():
	panel("Settings",735,722)
	var names = {"easy":"Rookie mode","turn":"Auto-turn on capture","view":"Camera","sensitivity":"Mouse sensitivity","quality":"Graphics","music":"Music","voice":"Announcer & reading","muted":"Mute all sound","fullscreen":"Full screen"}
	var i := 0
	for k in names:
		var y = 159+i*58
		var text: String
		if k=="view":
			text = "First person" if data.first else "Third person"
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
	if g.mode == "adventure" and g.exploring:
		goal = "Walk anywhere with WASD. Press M and pick a star, then hold Q to follow your pin. Without a pin, Q takes you back to the main road. Pick a blue district to travel there."
	elif g.exploring:
		goal = "Explore the islands alone. Find star coins and visit every district. Return to any discovered place on the map."
	paragraph(goal,314,525,812,92,24)
	var hint := "Gold strips boost speed. Green pads launch you. A book opens the classroom."
	if g.mode == "adventure":
		hint = "Hold left-click or F near trees, rocks or houses to mine. Press C to craft."
	elif g.mode == "flag":
		hint = "Press B to place cover. Gold strips boost speed and green pads launch you."
	txt(hint,294,623,852,35,20,PALE,BODY)
	btn("close","Got it",588,674,264,50,"gold",25)

func classroom():
	panel("Classroom",950,640)
	var jailed_ids: Array[int] = []
	var jailed: Array[String] = []
	if g.sim and not g.exploring and g.mode in ["run", "adventure"]:
		jailed = g.sim.jailed_names()
		for i in range(1, mini(g.sim.squad, g.sim.runners.size())):
			if g.sim.runners[i].name in jailed:
				jailed_ids.append(i)
	var subtitle: String = ("Game paused. " if g.sim else "") + ("Solve a puzzle to power up & restore +1 heart!" if (g.sim and not g.exploring and g.mode in ["run", "adventure"]) else "Solve a puzzle to power up Blue Team!")
	if not jailed.is_empty():
		subtitle = "Game paused. Solve a puzzle to free %s from Sky Jail!" % ", ".join(jailed)
		txt(subtitle,288,180,864,30,23,GOLD,BODY)
		var start_x: float = 720.0 - float(jailed_ids.size() - 1) * 26.0
		for idx in jailed_ids.size():
			runner_avatar(start_x + idx * 52.0, 236.0, 44.0, jailed_ids[idx], true)
	else:
		txt(subtitle,288,193,864,48,28,WHITE,BODY)
	for year in [3,4]:
		btn("year"+str(year),"Year "+str(year),517+(year-3)*210,263,193,54,"gold" if data.year==year else "dark")
	var i = 0
	for key in journal.POWERS:
		var x = 288+i*291
		var color = POWER_COLORS[key]
		var r = Rect2(x,359,280,230)
		var is_hot = interact(key,r)
		slab(r,BLUE if is_hot else Color("153f86"),25,WHITE if is_hot else color,4)
		draw_texture_rect_region(SUBJECT_ART,Rect2(x+102,372,76,76),Rect2(float(i)*256.0,0.0,256.0,256.0))
		txt(journal.SUBJECTS[key],x,450,280,38,32)
		txt(journal.POWERS[key],x,486,280,28,23,color)
		txt(["Move faster in dungeons","Block mob hits & grabs","Higher vault & dodge"][i] if g.mode == "adventure" else ["Run faster","Block every hit","Leap over rivals"][i] if g.mode == "run" else ["Run faster together","Block tags and bumps","Leap over rivals"][i],x+7,514,266,26,18,WHITE,BODY)
		slab(Rect2(x+52,544,176,36),NAVY,18)
		var rest = ceili(data.boosts[key])
		txt(("%ds   " % rest if rest>0 else "")+"+%ds" % journal.SECONDS[key],x+52,544,176,36,21,color)
		i+=1
	if g.sim and not g.exploring and g.mode in ["run", "adventure"]:
		var a_tier: int = clampi(int(g.sim.player.armor_tier), 0, Kit.ARMOR_TIERS.size() - 1)
		var t_spec: Dictionary = Kit.ARMOR_TIERS[a_tier]
		var max_p: int = int(t_spec.plates)
		var rim_col: Color = Color("ff6b2b") if a_tier == 4 else (t_spec.trim if a_tier > 0 else CYAN)
		slab(Rect2(288, 628, 296, 58), Color("2b1b3d") if a_tier == 4 else NAVY, 16, rim_col, 2)
		var status_txt: String = "Armor: %s %d/%d" % [t_spec.short, int(g.sim.player.armor_plates), max_p] if a_tier > 0 else "Armor: Recruit"
		txt(status_txt, 298, 628, 276, 58, 20, Color("ff9f66") if a_tier == 4 else (t_spec.trim if a_tier > 0 else PALE))
		if a_tier < 4:
			var adv_forge: bool = g.mode == "adventure"
			var forge_price: int = int(g.sim.blacksmith_price("armor")) if adv_forge else int(g.sim.FORGE_COST)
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
		btn("close", g.return_label(), 852, 628, 300, 58, "dark")
	else:
		btn("close",g.return_label(),546,628,348,58,"dark")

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
		txt("Upgrade gear with Gold or solve 1 puzzle for a Free Forge!", 496, 186, 688, 44, 20, PALE, BODY, 0)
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
			slab(Rect2(cx, cy, 296, 342), Color("15346e"), 22, accent, 3)
			txt(str(item.title), cx + 14, cy + 16, 268, 38, 30, WHITE)
			var t_names: Array = item.names
			txt("Tier %d / 4  •  %s" % [tier, str(t_names[tier])], cx + 14, cy + 56, 268, 30, 20, accent, BODY)
			for pip in 4:
				var px := cx + 82.0 + float(pip) * 44.0
				var lit: bool = pip < tier
				slab(Rect2(px, cy + 96, 34, 14), accent if lit else Color("ffffff24"), 7, WHITE if lit else Color("ffffff40"), 1)
			paragraph(str(item.desc), cx + 18, cy + 122, 260, 56, 19, PALE)
			if tier < 4:
				var price: int = int(g.sim.blacksmith_price(str(item.id)))
				btn("buy_bs_" + str(item.id), "Forge • %d Gold" % price, cx + 18, cy + 196, 260, 54, "gold" if gold >= price else "dark", 20)
				btn("quiz_bs_" + str(item.id), "Free Forge (1 Puzzle)", cx + 18, cy + 264, 260, 54, "purple", 19)
			else:
				slab(Rect2(cx + 28, cy + 224, 240, 62), Color("3c1d59"), 16, Color("ff6b2b"), 3)
				txt("MAX TIER", cx + 28, cy + 224, 240, 62, 26, GOLD)
		if g.encounter_banner != "":
			slab(Rect2(256, 598, 928, 38), Color("0a3f4a"), 12, CYAN, 2)
			txt(g.encounter_banner, 270, 598, 900, 38, 19, GOLD, BODY)
		btn("craft", "Craft with blocks", 389, 648, 320, 56, "teal", 24)
		btn("close_stall", "Back to village", 731, 648, 320, 56, "dark", 24)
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
		slab(Rect2(cx0, cy, 296, 342), Color("15346e"), 22, GOLD, 3)
		txt("10 Arrows", cx0 + 14, cy + 16, 268, 38, 28, WHITE)
		txt("%d / %d carried" % [arrows, quiver], cx0 + 14, cy + 56, 268, 30, 20, GOLD, BODY)
		paragraph("Hit monsters from far away. Hold R or right-click to keep shooting.", cx0 + 18, cy + 102, 260, 78, 19, PALE)
		if arrows < quiver:
			var price: int = int(g.sim.trader_price("arrows"))
			btn("buy_tr_arrows", "10 Arrows • %d Gold" % price, cx0 + 18, cy + 196, 260, 54, "gold" if gold >= price else "dark", 20)
			btn("quiz_tr_arrows", "Free Arrows (1 Puzzle)", cx0 + 18, cy + 264, 260, 54, "teal", 20)
		else:
			slab(Rect2(cx0 + 28, cy + 224, 240, 62), Color("124c38"), 16, GREEN, 3)
			txt("QUIVER FULL", cx0 + 28, cy + 224, 240, 62, 22, GREEN)
		# Card 2: Full Hearts
		var cx1 := 572.0
		slab(Rect2(cx1, cy, 296, 342), Color("15346e"), 22, Color("ff6b81"), 3)
		txt("Full Hearts", cx1 + 14, cy + 16, 268, 38, 28, WHITE)
		txt("%d / %d hearts" % [cur_hp, max_hp], cx1 + 14, cy + 56, 268, 30, 20, Color("ff9eb0"), BODY)
		for hi in max_hp:
			HUD._draw_heart(self, cx1 + 114.0 + float(hi) * 34.0, cy + 116.0, 12.0, hi < cur_hp, 1.0)
		paragraph("Refill every heart before the next stage.", cx1 + 18, cy + 138, 260, 52, 18, PALE)
		if cur_hp < max_hp:
			var p_heart: int = int(g.sim.trader_price("heart"))
			btn("buy_tr_heart", "Full Hearts • %d Gold" % p_heart, cx1 + 18, cy + 216, 260, 62, "gold" if gold >= p_heart else "dark", 20)
		else:
			slab(Rect2(cx1 + 28, cy + 224, 240, 62), Color("124c38"), 16, GREEN, 3)
			txt("HEARTS FULL", cx1 + 28, cy + 224, 240, 62, 22, GREEN)
		# Card 3: Shield 35s
		var cx2 := 888.0
		var sh_s := ceili(float(g.sim.boosts.get("shield", 0.0)))
		slab(Rect2(cx2, cy, 296, 342), Color("15346e"), 22, CYAN, 3)
		txt("Shield 35s", cx2 + 14, cy + 16, 268, 38, 28, WHITE)
		txt(("Active: %ds left" % sh_s) if sh_s > 0 else "Ready to equip", cx2 + 14, cy + 56, 268, 30, 20, CYAN, BODY)
		paragraph("Blocks zombie tags & grabs for 35 seconds.", cx2 + 18, cy + 108, 260, 68, 19, PALE)
		var p_shield: int = int(g.sim.trader_price("shield"))
		btn("buy_tr_shield", "Shield 35s • %d Gold" % p_shield, cx2 + 18, cy + 216, 260, 62, "gold" if gold >= p_shield else "dark", 20)
		if g.encounter_banner != "":
			slab(Rect2(256, 598, 928, 38), Color("0a3f4a"), 12, CYAN, 2)
			txt(g.encounter_banner, 270, 598, 900, 38, 19, GOLD, BODY)
		btn("close_stall", "Back to village", 546, 648, 348, 56, "dark", 24)
	else:
		var camp: int = int(stall.get("camp", maxi(0, g.track.camp_index(p.pos.z))))
		var tips: Array[String] = [
			"Safe Road stays wide and steady while the Treasure Trail hides extra chests and cracked walls. Bring a Pickaxe, and shoot far-off monsters with your bow (R)!",
			"The Nether grows hotter with faster Piglin pursuers and traps! Upgrade your Sword and Armor at the Blacksmith before stepping through the Stage Gate.",
			"The End holds the final bosses! Fill your quiver, top up your hearts and shield, and use Hints or Examples anytime during boss puzzles.",
		]
		var fallback_tip: String = tips[clampi(camp, 0, tips.size() - 1)]
		var tip_text: String = str(stall.get("tip", fallback_tip))
		var riddle_done: bool = bool(g.sim.scout_riddles_done.get(camp, false))
		panel(str(stall.get("name", "Village Scout")), 920, 560, "close_stall")
		slab(Rect2(304, 240, 832, 210), NAVY, 22, GREEN, 3)
		txt("Camp %d Trail Tip" % (maxi(0, camp) + 1), 334, 256, 772, 34, 24, GREEN, TITLE, 0)
		paragraph(tip_text, 334, 300, 772, 132, 24, WHITE)
		if g.encounter_banner != "":
			slab(Rect2(304, 464, 832, 44), Color("0a3f4a"), 14, CYAN, 2)
			txt(g.encounter_banner, 318, 464, 804, 44, 20, GOLD, BODY)
		if not riddle_done:
			btn("quiz_scout_riddle", "Scout Riddle (+25 Gold)", 330, 528, 370, 58, "gold", 23)
			btn("close_stall", "Back to village", 720, 528, 360, 58, "dark", 23)
		else:
			if g.encounter_banner == "":
				slab(Rect2(330, 598, 780, 38), Color("124c38"), 12, GREEN, 2)
				txt("Scout Riddle complete! (+25 Gold earned)", 344, 598, 752, 38, 19, GREEN, BODY)
			btn("close_stall", "Back to village", 546, 528, 348, 58, "gold", 23)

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

func encounter_panel() -> void:
	var enc: Dictionary = g.sim.active_encounter if g.sim else {}
	if enc.is_empty():
		return
	var title: String = enc.get("name", "Challenge")
	var kind: String = enc.get("kind", "barrier")
	if kind == "checkpoint_rally":
		title = "Regroup & Push On!"
	panel(title, 960, 704, "")
	if kind == "boss":
		var hp: int = enc.hp
		var max_hp: int = maxi(1, int(enc.max_hp))
		txt("Boss HP   %d / %d" % [hp, max_hp], 288, 158, 290, 36, 25, Color("ff7ef8"), TITLE, 0)
		progress(float(hp) / float(max_hp), 580, 162, 568, 28, Color("ff3af2"))
	else:
		var sub := "Break the barrier with one puzzle!" if kind == "barrier" else ("Solve 1 puzzle to rally ~100 m back with all your gear!" if kind == "checkpoint_rally" else ("Free the whole squad with one puzzle!" if kind == "rescue" else "Break out of Sky Jail and blast zombies away!"))
		txt(sub, 288, 158, 864, 36, 24 if kind == "checkpoint_rally" else 25, CYAN, BODY)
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
		txt(journal.POWERS[key], x, 460, 280, 28, 23, color)
		var note: String = "Strike boss + free mate" if kind == "boss" else ("Rally ~100 m back + full hearts" if kind == "checkpoint_rally" else ("Open gate + full hearts" if kind == "barrier" else "Break free + blast"))
		txt(note, x + 10, 490, 260, 28, 18 if kind == "checkpoint_rally" else 19, WHITE, BODY)
		slab(Rect2(x + 48, 522, 184, 34), NAVY, 17)
		txt("Untimed puzzle", x + 48, 522, 184, 34, 18, PALE, BODY)
		i += 1
	var hint_text := "Wrong choices send a standing teammate to Sky Jail — use Hint & Example to free them!" if kind == "boss" else ("Keep all your gold and gear! Use Hint and Example anytime." if kind == "checkpoint_rally" else "Take your time. Hints, examples and Read together are ready.")
	txt(hint_text, 270, 576, 900, 36, 20, PALE, BODY)
	btn("pause", "Pause", 546, 626, 348, 56, "dark")

func drop_zone() -> Rect2:
	var box := Tiles.box(journal.question.tiles.find("_"))
	box.position += BOARD.position
	return box

## What solving this puzzle does, in a few words.
func quiz_prize() -> String:
	match g.quiz_context.kind:
		"boss":
			var jailed: Array[String] = g.sim.jailed_names()
			if jailed.is_empty():
				return "Strike Boss"
			return "Strike + free %s" % (jailed[0] if jailed.size() < 3 else "all")
		"barrier": return "Unlock Gate"
		"rescue": return "Free Squad!"
		"jailbreak": return "Break Free!"
		"checkpoint_rally": return "Rally!"
		"blacksmith": return "Free Forge!"
		"trader": return "Free Arrows!"
		"scout_riddle": return "+25 Gold!"
	return "%s  +%ds" % [journal.POWERS[journal.power], journal.SECONDS[journal.power]]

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
	if g.quiz_context.kind in ["barrier", "boss", "jailbreak", "rescue", "checkpoint_rally"] and g.sim:
		enc = g.sim.active_encounter
	panel(q.subject if enc.is_empty() else quiz_prize(),1340,762)
	if enc.is_empty():
		txt(quiz_prize(),1000,40,296,56,28,POWER_COLORS[j.power],TITLE,2)
	else:
		slab(Rect2(86, 40, 268, 56), NAVY, 16, Color("ff3af2") if enc.kind == "boss" else CYAN, 2)
		if enc.kind == "boss":
			txt("%s   %d/%d" % [enc.name, int(enc.hp), int(enc.max_hp)], 96, 40, 248, 30, 18, Color("ff9df8"), TITLE)
			progress(float(enc.hp) / float(maxi(1, int(enc.max_hp))), 100, 72, 240, 14, Color("ff3af2"))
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
		var r := Rect2(752,322+i*92,594,78)
		var missed: bool = i in journal.task.missed
		var can_hear: bool = audible and journal.can_read_answer(i)
		var ear := Rect2(r.end.x-66,r.position.y+8,58,62)
		# Listed first, so a click on the speaker reads instead of answering.
		var listening: bool = can_hear and interact("hear_"+id,ear)
		var hot: bool = not missed and interact(id,r) and not listening
		slab(r,Color("708cb2") if missed else Color("fff094") if hot else Color("edf7ff"),16,NAVY,3)
		slab(Rect2(768,r.position.y+16,47,45),OCEAN if missed else BLUE,10)
		txt(i+1,768,r.position.y+15,47,45,24)
		txt(journal.answer_text(i),833,r.position.y,440 if can_hear else 494,78,28,NAVY,BODY,0,false)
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
		var fill := Color("708cb2") if missed else GOLD if hot else Color("b0f4e3") if i==task.preview else Color("edf7ff")
		slab(Rect2(r.position+Vector2(0,7),r.size),NAVY,22)
		slab(r,fill,22,WHITE if hot else NAVY,4)
		slab(Rect2(r.position+Vector2(11,10),Vector2(30,28)),OCEAN if missed else BLUE,9)
		txt(i+1,r.position.x+11,r.position.y+9,30,28,19)
		txt(journal.answer_text(i),r.position.x+15,r.position.y+6,150,115,55,NAVY,BODY,1,false)
	if task.preview>=0:
		btn("check_word","Check word",813,500,466,76,"gold",31)
	else:
		txt("Try a tile in the yellow box",755,500,584,76,28,PALE,BODY)

func _picture(audible: bool) -> void:
	var q = journal.question
	var tiles: bool = journal.is_tiles()
	var id := picture_action()
	var works: bool = audible or not tiles
	var hot: bool = works and interact(id,BOARD.grow_side(SIDE_BOTTOM,30))
	if hot:
		slab(BOARD.grow(5),CYAN,27)
	slab(BOARD,Color("fffefa"),22)
	draw_set_transform(margin+BOARD.position)
	if tiles:
		Tiles.render(self,journal)
	else:
		MODELS[q.subject].render(self,q,journal.task.step)
	draw_set_transform(margin)
	if not works:
		return
	# A tab on the picture's edge names what clicking it does.
	var label: String = {"sound_out":"Sound it out","hear_word":"Hear the word"}.get(id,"")
	if label == "":
		label = MODELS[q.subject].action_label(q,journal.task.step)
	var w := TITLE.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+76.0
	var tab := Rect2(BOARD.get_center().x-w*0.5,BOARD.end.y-13,w,43)
	slab(tab,CYAN if hot else Color("077875"),21,NAVY,3)
	var ink := NAVY if hot else WHITE
	if tiles:
		speaker(tab.position.x+30,tab.get_center().y,ink)
	else:
		draw_colored_polygon(PackedVector2Array([tab.position+Vector2(22,12),tab.position+Vector2(22,31),tab.position+Vector2(38,21.5)]),ink)
	txt(label,tab.position.x+48,tab.position.y,w-62,41,22,ink,TITLE,1,not hot)

func _help(audible: bool) -> void:
	var clue: String = journal.clue()
	btn("help",next_help(),94,640,226,76,"gold",32)
	if clue == "":
		return
	# An example uses other words or numbers, so say which one this is.
	clue = journal.task.show + ": " + clue
	var r := Rect2(346,622,1000,112)
	if audible:
		_spoken("hear_clue",clue,r,28,Color("fff3a7"),NAVY)
	else:
		slab(r,NAVY,18)
		paragraph(clue,r.position.x+18,r.position.y+5,r.size.x-36,r.size.y-10,28,Color("fff3a7"))

func topic_list():
	panel("Choose a topic",856,705)
	btn("topic-1","Auto   /   Mix practice and review",369,173,702,56,"gold")
	var count: int = journal.topics.size()
	if count > 12:
		var cols := 3
		var rows := ceili(float(count) / cols)
		var gap_x := 15
		var btn_w := int((768 - gap_x * (cols - 1)) / float(cols))
		var row_pitch := mini(66, int(400.0 / maxi(rows, 1)))
		var btn_h := mini(54, row_pitch - 10)
		for i in count:
			btn("topic"+str(i),journal.topics[i],336+(btn_w+gap_x)*(i%cols),250+row_pitch*floori(i/float(cols)),btn_w,btn_h,"blue",22)
	else:
		for i in count:
			btn("topic"+str(i),journal.topics[i],351+378*(i%2),250+66*floori(i/2.0),357,54,"blue",25)
	var note := "Auto revisits questions that needed help."
	if data.year==4 and journal.power=="speed":
		note = "Percentages are a bonus. Auto skips them."
	txt(note,336,654,768,36,22,PALE,BODY)
	btn("subjects","Change subject",585,697,270,46,"dark",22)

func earned():
	var j = journal
	var q = j.question
	var rescued: String = g.freed_mate_name
	var forged: String = g.forged_armor_name
	var healed_racer: bool = g.sim != null and not g.exploring and g.mode == "run" and g.healed
	var show_adv_tip: bool = g.sim != null and not g.exploring and g.mode == "adventure"
	var extras := int(rescued != "") + int(forged != "") + int(show_adv_tip)
	var panel_h := 570 + extras * 46
	panel("Boost ready!" if g.sim and g.mode == "run" else "Team boost ready!",828,panel_h)
	txt(j.POWERS[j.power]+"    +"+str(j.SECONDS[j.power])+"s",352,245,736,52,43,POWER_COLORS[j.power])
	slab(Rect2(357,321,726,161),NAVY,22)
	txt(q.get("target",q.choices[int(q.correct)]),388,328,665,53,29,GOLD)
	paragraph(q.why,382,389,676,81,25)
	sprite(3,384,499,48)
	txt("+5 coins  •  +20 XP  •  +1 token" + ("  •  +1 heart" if healed_racer else ""),438,501,616,50,26,GOLD)
	var strip_y := 551
	var btn_y := 584
	if rescued != "":
		slab(Rect2(357,strip_y,726,40),Color("15494a"),14,CYAN,2)
		txt("Freed %s from Sky Jail! (+5 bonus coins)" % rescued,369,strip_y,702,40,22,CYAN)
		strip_y += 46
		btn_y += 46
	if forged != "":
		var is_neth := forged == "Netherite Armor"
		slab(Rect2(357,strip_y,726,40),Color("351d4a") if is_neth else Color("173a6e"),14,Color("ff6b2b") if is_neth else GOLD,2)
		txt("Upgraded to %s!" % forged,369,strip_y,702,40,22,Color("ff9f66") if is_neth else GOLD)
		strip_y += 46
		btn_y += 46
	if show_adv_tip:
		var tips: Array[String] = [
			"Tip: Press R to shoot monsters from far away.",
			"Tip: Visit stalls in every safe village camp.",
			"Tip: Treasure Trails hide extra chests & Run Gold.",
		]
		slab(Rect2(357,strip_y,726,40),Color("0f4438"),14,GREEN,2)
		txt(("+1 Heart restored! " if g.healed else "") + tips[int(data.solved) % tips.size()],369,strip_y,702,40,19,GREEN,BODY)
		btn_y += 46
	btn("another","One more",380,btn_y,295,60)
	btn("close",g.return_label(),697,btn_y,365,60,"gold")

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
	txt("Pick a robot skin and unlock scarf colours with coins.",299,414,842,30,19,PALE,BODY)
	txt("Recently solved",293,450,854,36,29)
	if data.history.is_empty():
		txt("Visit the classroom to start your practice log.",291,522,858,50,23,PALE,BODY)
	for i in mini(4,data.history.size()):
		var h = data.history[-1-i]
		var y = 494+i*42
		slab(Rect2(311,y,818,36),NAVY,11)
		txt("Y%d  %s"%[h.year,h.subject],330,y,210,36,21,PALE,BODY,0)
		txt(h.topic,549,y,358,36,21,WHITE,BODY,0)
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
	# Skin swatches for Lucian (member 0) or teammate summary bar.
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
		txt("Wearing this look! Click any item to try it on.", 98, 664, 416, 58, 18, WHITE, BODY)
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
	txt("Click any item or Full Set to try it on live  •  +1 token/puzzle  •  +2/round or boss", 550, 730, 802, 26, 17, PALE, BODY)

func region_map():
	var live = g.sim != null
	if live and g.mode == "adventure":
		AdventureMap.render(self)
		return
	panel("World "+str(data.route)+("    /    Map" if live else "    /    Choose your route"),1090,744)
	var n = g.track.zones.size()
	var caption: String = Mode.of(g.mode).map_caption
	txt(caption+"      •      %d districts      •      %d discovered" % [n,g.travel_seen.size()],220,143,1000,45,27,PALE)
	if live and g.exploring:
		txt("Choose a blue district to travel. 01 takes you to the start.",210,198,1020,40,23,WHITE,BODY)
	elif live:
		txt("The round is paused. Free roam lets you travel between discoveries.",210,198,1020,40,22,WHITE,BODY)
	else:
		btn("roll","New world",230,204,211,54)
		btn("expedition",("Free roam    ON" if g.exploring else "Free roam    OFF"),457,204,253,54,"teal" if g.exploring else "dark")
		slab(Rect2(732,205,329,56),NAVY,15)
		txt("Type a world number" if g.seed_input=="" else g.seed_input,744,204,305,56,22,PALE,BODY)
		btn("apply","Load",1078,204,132,54,"blue",24)
	var show_ctf_map: bool = live and g.mode == "flag" and g.map_view != null
	if show_ctf_map:
		slab(Rect2(227, 272, 360, 360), NAVY, 18, CYAN, 3)
		draw_texture_rect(g.map_view.get_texture(), Rect2(233, 278, 348, 348), false)
		txt("Live Arena Overview", 227, 636, 360, 26, 18, PALE, BODY)
		for i: int in n:
			var zone = g.track.zones[i]
			var rx: int = 612
			var ry: int = 284 + i * 116
			var rw := 598
			var rh := 100
			var active = live and i == g.active_zone
			var visited = g.travel_seen.has(zone.name)
			var rect = Rect2(rx, ry, rw, rh)
			var hot = live and g.exploring and visited and interact("warp" + str(i), rect)
			slab(rect, BLUE if hot else OCEAN if visited else NAVY, 15, GOLD if active else CYAN, 3 if active or visited else 0)
			var dot_col: Color = BLUE if i == 0 else (RED if i == n - 1 else REGION_COLORS.get(zone.kind, CYAN))
			draw_circle(Vector2(rx + 36, ry + rh * 0.5), 14, dot_col)
			var side_tag := "  •  Blue Base" if i == 0 else ("  •  Red Base" if i == n - 1 else "  •  Mid-field")
			txt(("%02d    " % (i + 1)) + zone.name + side_tag, rx + 66, ry, rw - 82, rh, 26, WHITE, TITLE, 0)
	else:
		var rows = ceili(n/3.0) if n>8 else ceili(n/2.0)
		var cols = 3 if n>8 else 2
		var cw = int(994/cols)
		var ch = int(354/rows)
		for i in n:
			var zone = g.track.zones[i]
			var x = 227+i%cols*cw
			var y = 283+floori(float(i)/cols)*ch
			var active = live and i==g.active_zone
			var visited = g.travel_seen.has(zone.name)
			var rect = Rect2(x,y,cw-10,ch-10)
			var hot = live and g.exploring and visited and interact("warp"+str(i),rect)
			slab(rect,BLUE if hot else OCEAN if visited else NAVY,13,GOLD if active else CYAN,3 if active or visited else 0)
			var dot_col: Color = (BLUE if i == 0 else (RED if i == n - 1 else REGION_COLORS.get(zone.kind, CYAN))) if g.mode == "flag" else REGION_COLORS.get(zone.kind, CYAN)
			draw_circle(Vector2(x+28,y+(ch-10)*0.5),12,dot_col)
			txt(("%02d    "%(i+1))+zone.name,x+54,y,cw-77,ch-10,23 if n>8 else 26,WHITE,TITLE,0)
	if live:
		btn("resume",g.return_label(),539,662,362,65,"gold",28)
	else:
		txt("No rivals, zombies or timer." if g.exploring else "Play with your team.",229,665,540,59,24,WHITE,BODY,0)
		btn("play","Explore" if g.exploring else "Play this world",818,660,384,63,"gold",28)

func results():
	var m = g.sim
	var win = m.blue==2
	var title := "Adventure complete" if g.exploring else ("Adventure complete!" if g.mode=="adventure" else ("Finish line!" if g.mode=="run" else ("Blue Team wins!" if win else "Good game, Blue!")))
	var race_place := 0
	if g.mode == "run" and not g.exploring and not m.boss_rush:
		race_place = m.race.finish_place
	if race_place > 0:
		title = "You won the race!" if race_place == 1 else "You came %s!" % HUD.PLACES[race_place - 1]
	panel(title,840,580)
	var line = "Your discoveries stay on the map."
	var stats = "%s discovered   •   %s" % [counted(g.travel_seen.size(),"district"),counted(m.bonus,"bonus star")]
	if not g.exploring:
		if g.mode=="flag":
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
	txt(stats,349,240,742,60,37,GOLD)
	paragraph(line,373,306,694,83,27)
	var gain_line := "+%s     •     %s" % [counted(g.reward,"coin"),counted(g.practice_count,"puzzle")]
	if g.round_tokens > 0:
		gain_line += "     •     +%s" % counted(g.round_tokens,"token")
	txt(gain_line,330,410,780,55,30,GREEN)
	txt("Which shortcut or clue helped most?",360,482,720,52,22,PALE,BODY)
	btn("home","Lobby",384,570,283,66)
	btn("play","Play again",689,570,369,66,"gold")
