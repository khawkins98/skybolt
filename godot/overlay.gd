extends "res://interface.gd"
const HUD = preload("hud.gd")

const BOARD := Rect2(94,202,620,350)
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
			if not journal.profile.saved:
				message = "Progress isn't saving. Keep playing or return to the menu."
			paragraph(message,435,350,570,98)
			btn("home","Leave",475,485,214,58,"dark")
			btn("close","Keep playing",710,485,260,58,"gold")
		"confirm_quit":
			panel("Quit Skybolt?",660,355)
			var qmsg := "Your progress is saved. Are you sure you want to close the game?"
			if g.sim and not g.exploring:
				qmsg = "Your classroom rewards and discoveries are safe, but this round will end. Are you sure you want to quit?"
			paragraph(qmsg,435,344,570,108)
			btn("quit_app","Quit game",475,485,214,58,"dark")
			btn("close","Keep playing",710,485,260,58,"gold")
		"finish": results()
		"classroom": classroom()
		"encounter": encounter_panel()
		"question": quiz()
		"read": read_together()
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
	btn("view","V     Switch to "+("third" if data.first else "first")+" person",482,440,476,59)
	btn("controls","Controls",482,518,229,59)
	btn("settings","Settings",729,518,229,59)
	if g.exploring:
		btn("collect","Bank coins & finish",482,602,476,65,"teal")
	else:
		btn("quit","Leave match",482,602,476,65,"dark")

func options():
	panel("Settings",735,722)
	var names = {"easy":"Rookie mode","turn":"Auto-turn on capture","view":"Camera","sensitivity":"Mouse sensitivity","quality":"High detail","music":"Music","voice":"Announcer & reading","muted":"Mute all sound","fullscreen":"Full screen"}
	var i := 0
	for k in names:
		var y = 159+i*58
		var text: String
		if k=="view":
			text = "First person" if data.first else "Third person"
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
		txt(pair[1],x+161,y,223,53,24,WHITE,TITLE,0)
	var goal: String = spec.controls_goal
	if g.exploring:
		goal = "Explore the islands alone. Find star coins and visit every district. Return to any discovered place on the map."
	paragraph(goal,314,525,812,92,24)
	txt("Gold strips boost speed. Green pads launch you. A book opens the classroom.",294,623,852,35,20,PALE,BODY)
	btn("close","Got it",588,674,264,50,"gold",25)

func classroom():
	panel("Classroom",950,640)
	var jailed_ids: Array[int] = []
	var jailed: Array[String] = []
	if g.sim and not g.exploring and g.mode == "run":
		for i in range(1, mini(4, g.sim.runners.size())):
			if g.sim.runners[i].knocked_out:
				jailed_ids.append(i)
				jailed.append(g.sim.runners[i].name)
	var subtitle: String = ("Game paused. " if g.sim else "") + "Solve a puzzle to power up Blue Team!"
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
		txt(["Run faster together","Block tags and bumps","Leap over rivals"][i],x+7,514,266,26,18,WHITE,BODY)
		slab(Rect2(x+52,544,176,36),NAVY,18)
		var rest = ceili(data.boosts[key])
		txt(("%ds   " % rest if rest>0 else "")+"+%ds" % journal.SECONDS[key],x+52,544,176,36,21,color)
		i+=1
	if g.sim and not g.exploring and g.mode == "run":
		var a_tier: int = clampi(int(g.sim.player.armor_tier), 0, Kit.ARMOR_TIERS.size() - 1)
		var t_spec: Dictionary = Kit.ARMOR_TIERS[a_tier]
		var max_p: int = int(t_spec.plates)
		var rim_col: Color = Color("ff6b2b") if a_tier == 4 else (t_spec.trim if a_tier > 0 else CYAN)
		slab(Rect2(288, 628, 296, 58), Color("2b1b3d") if a_tier == 4 else NAVY, 16, rim_col, 2)
		var status_txt: String = "Netherite Armor MAX!" if a_tier == 4 else ("Armor: %s %d/%d" % [t_spec.short, int(g.sim.player.armor_plates), max_p] if a_tier > 0 else "Armor: Recruit")
		txt(status_txt, 298, 628, 276, 58, 20, Color("ff9f66") if a_tier == 4 else (t_spec.trim if a_tier > 0 else PALE))
		if a_tier < 4:
			var next_short: String = Kit.ARMOR_TIERS[a_tier + 1].short
			btn("forge_armor", "Forge %s · %dc" % [next_short, g.sim.FORGE_COST], 594, 628, 246, 58, "gold" if data.coins >= g.sim.FORGE_COST else "dark", 20)
		else:
			slab(Rect2(594, 628, 246, 58), Color("3c1d59"), 16, Color("ff6b2b"), 3)
			txt("MAX TIER", 594, 628, 246, 58, 21, GOLD)
		btn("close", g.return_label(), 852, 628, 300, 58, "dark")
	else:
		btn("close",g.return_label(),546,628,348,58,"dark")

func _squad_strip(x: float, y: float, w: float, h: float) -> void:
	if not g.sim:
		return
	var count := mini(4, g.sim.runners.size())
	var cell := (w - 10.0 * (count - 1)) / float(maxi(count, 1))
	for i in count:
		var actor = g.sim.runners[i]
		var down: bool = actor.knocked_out
		var rx := x + i * (cell + 10.0)
		slab(Rect2(rx, y, cell, h), Color("5b3700") if down else Color("0d426c"), 14, GOLD if down else CYAN, 2)
		runner_avatar(rx + 33.0, y + h * 0.5, 52.0, i, down)
		txt(actor.name, rx + 64.0, y + 7.0, cell - 72.0, 28.0, 21, WHITE, TITLE, 0)
		txt("JAILED" if down else "OK", rx + 64.0, y + 33.0, cell - 72.0, 24.0, 17, GOLD if down else GREEN, BODY, 0)

func encounter_panel() -> void:
	var enc: Dictionary = g.sim.active_encounter if g.sim else {}
	if enc.is_empty():
		return
	var title: String = enc.get("name", "Challenge")
	var kind: String = enc.get("kind", "barrier")
	panel(title, 960, 704, "")
	if kind == "boss":
		var hp: int = enc.hp
		var max_hp: int = maxi(1, int(enc.max_hp))
		txt("Boss HP   %d / %d" % [hp, max_hp], 288, 158, 290, 36, 25, Color("ff7ef8"), TITLE, 0)
		progress(float(hp) / float(max_hp), 580, 162, 568, 28, Color("ff3af2"))
	else:
		var sub := "Break the barrier with one puzzle!" if kind == "barrier" else "Free the whole squad with one puzzle!" if kind == "rescue" else "Break out of Sky Jail and blast zombies away!"
		txt(sub, 288, 158, 864, 36, 25, CYAN, BODY)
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
		var note: String = "Strike boss + free mate" if kind == "boss" else "Unlock gate + free team" if kind == "barrier" else "Free squad + blast"
		txt(note, x + 10, 490, 260, 28, 19, WHITE, BODY)
		slab(Rect2(x + 48, 522, 184, 34), NAVY, 17)
		txt("Untimed puzzle", x + 48, 522, 184, 34, 18, PALE, BODY)
		i += 1
	var hint_text := "Wrong choices send a standing teammate to Sky Jail — use Hint & Example to free them!" if kind == "boss" else "Take your time. Hints, examples and Read together are ready."
	txt(hint_text, 270, 576, 900, 36, 20, PALE, BODY)
	btn("pause", "Pause", 546, 626, 348, 56, "dark")

func drop_zone() -> Rect2:
	var box := Tiles.box(journal.question.tiles.find("_"))
	box.position += BOARD.position
	return box

func quiz():
	var j = journal
	var q = j.question
	var task = j.task
	var tiles: bool = j.is_tiles()
	panel(q.subject+"   /   Year "+str(data.year),1340,762)
	if g.quiz_context.kind in ["barrier", "boss", "jailbreak", "rescue", "revive"] and g.sim and not g.sim.active_encounter.is_empty():
		var enc: Dictionary = g.sim.active_encounter
		slab(Rect2(86, 40, 268, 56), NAVY, 16, Color("ff3af2") if enc.kind == "boss" else CYAN, 2)
		if enc.kind == "boss":
			txt("%s   %d/%d" % [enc.name, int(enc.hp), int(enc.max_hp)], 96, 40, 248, 30, 18, Color("ff9df8"), TITLE)
			progress(float(enc.hp) / float(maxi(1, int(enc.max_hp))), 100, 72, 240, 14, Color("ff3af2"))
		else:
			txt(enc.name, 96, 40, 248, 56, 21, CYAN, TITLE)
		slab(Rect2(1034, 38, 266, 58), NAVY, 16, CYAN, 2)
		for m_i in mini(4, g.sim.runners.size()):
			var mate = g.sim.runners[m_i]
			runner_avatar(1069.0 + m_i * 65.0, 67.0, 46.0, m_i, mate.knocked_out)
	var label = "Auto    •    " if j.focus.get(j.topic_key(),"")=="" else "Topic    •    "
	btn("topics",label+q.topic+"    >",94,134,454,51,"dark",24)
	if not data.muted and data.voice:
		if g.audio.prompt_clip:
			btn("hear_question","Hear question",566,134,251,51,"blue",24)
		if g.audio.blend_clip:
			btn("sound_out","Sound it out",835,134,227,51,"teal",24)
		elif not tiles and not j.target_word().is_empty():
			btn("hear_word","Hear the word",835,134,227,51,"teal",24)
	var prize_label: String = "Team "+j.POWERS[j.power]+"    +%ds" % j.SECONDS[j.power]
	if g.quiz_context.kind == "boss":
		prize_label = "Strike Boss"
	elif g.quiz_context.kind == "barrier":
		prize_label = "Unlock Gate"
	elif g.quiz_context.kind == "rescue":
		prize_label = "Free Squad!"
	elif g.quiz_context.kind in ["jailbreak", "revive"]:
		prize_label = "Break Free!"
	txt(prize_label,1080,134,265,51,28,POWER_COLORS[j.power],TITLE,2)
	var model = MODELS[q.subject]
	slab(BOARD,Color("fffefa"),22)
	draw_set_transform(margin+BOARD.position)
	if tiles:
		Tiles.render(self,j)
	else:
		model.render(self,q,task.step)
	draw_set_transform(margin)
	if tiles:
		word_controls()
	else:
		btn("model",model.action_label(q,task.step),94,565,620,53,"teal",25)
		paragraph(q.prompt,751,191,592,149,30)
		for i in 3:
			var id = "answer"+str(i)
			var y = 349+i*89
			var r = Rect2(752,y,594,76)
			var missed = i in task.missed
			var c = Color("708cb2") if missed else Color("fff094") if interact(id,r) else Color("edf7ff")
			slab(r,c,16,NAVY,3)
			slab(Rect2(768,y+15,47,45),OCEAN if missed else BLUE,10)
			txt(i+1,768,y+14,47,45,24)
			txt(q.choices[task.order[i]],833,y,494,76,28,NAVY,BODY,0,false)
	if task.show!="":
		var lead = "Try this example. " if task.show=="Example" else "Hint. "
		slab(Rect2(94,628,1252,65),NAVY,14)
		paragraph(lead+q[task.show.to_lower()],109,629,1222,63,23,Color("fff3a7"))
	elif tiles:
		var tip = "Click or drag a tile to the yellow box. You can try all three."
		if task.preview>=0:
			tip = "Try another tile or press Enter to check your word."
		txt(tip,94,629,1252,62,24,PALE,BODY)
	else:
		txt("Explore the picture or choose an answer. Take your time.",94,629,1252,62,23,PALE,BODY)
	btn("subjects","Back to fight" if g.quiz_context.kind == "boss" else "Subjects",94,704,277,53,"dark",24)
	btn("Listen","Read together",389,704,325,53,"dark",24)
	btn("Example","Example",752,704,284,53,"blue",24)
	btn("Hint","Hint",1053,704,293,53,"gold",24)
	if g.drag_slot>=0 and g.drag_at.distance_to(g.drag_from)>8:
		var r = Rect2(g.drag_at-Vector2(62,45),Vector2(124,80))
		slab(r,GOLD,14,NAVY,4)
		txt(q.choices[task.order[g.drag_slot]],r.position.x,r.position.y,124,80,40,NAVY,BODY,1,false)

func word_controls():
	var q = journal.question
	var task = journal.task
	var audible: bool = not data.muted and data.voice
	if audible:
		btn("hear_word","Hear the target",94,565,302,53,"teal",24)
		if task.preview>=0:
			btn("hear_mine","Hear my word",412,565,302,53,"teal",24)
		else:
			txt("Pick a tile to hear it",412,565,302,53,22,PALE,BODY)
	else:
		txt("Sound off    •    Use the picture clue",94,565,620,53,23,PALE,BODY)
	paragraph(q.prompt,754,197,588,117,32)
	for i in 3:
		var r := Rect2(757+i*200,340,180,126)
		var missed = i in task.missed
		var hot = not missed and interact("answer"+str(i),r)
		var fill := Color("708cb2") if missed else GOLD if hot else Color("b0f4e3") if i==task.preview else Color("edf7ff")
		slab(Rect2(r.position+Vector2(0,7),r.size),NAVY,22)
		slab(r,fill,22,WHITE if hot else NAVY,4)
		slab(Rect2(r.position+Vector2(11,10),Vector2(30,28)),OCEAN if missed else BLUE,9)
		txt(i+1,r.position.x+11,r.position.y+9,30,28,19)
		txt(q.choices[task.order[i]],r.position.x+15,r.position.y+6,150,115,55,NAVY,BODY,1,false)
	if task.preview>=0:
		btn("check_word","Check word",813,522,466,76,"gold",31)
	else:
		txt("Try a tile    •    1, 2 or 3",755,515,584,80,29,CYAN)

func read_together() -> void:
	panel("Read together",990,630)
	if data.muted or not data.voice:
		var reason := "Sound is muted in Settings." if data.muted else "Reading aloud is off in Settings."
		txt(reason,278,194,884,52,24,PALE,BODY)
	elif g.reading_index == 0 and g.audio.prompt_clip:
		btn("hear_question","Hear question",565,193,310,51,"blue",24)
	elif g.missing_reader:
		txt("No English reading voice on this device.",278,194,884,52,24,PALE,BODY)
	else:
		btn("read_part","Read with device voice",548,193,344,51,"dark",24)
	var part: Dictionary = g.reading_parts[g.reading_index]
	var total: int = g.reading_parts.size()
	slab(Rect2(282,259,876,272),NAVY,22)
	txt("%s     •     %d of %d" % [part.label,g.reading_index+1,total],310,275,820,48,30,GOLD)
	paragraph(part.text,311,331,818,174,38)
	txt("Use the arrow keys to read one part at a time.",270,545,900,40,22,PALE,BODY)
	btn("close","Back to puzzle",294,605,259,63,"dark")
	if g.reading_index > 0:
		btn("prev_part","Previous",574,605,216,63)
	btn("next_part","Next part" if g.reading_index+1<total else "Try the puzzle",811,605,335,63,"gold")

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
	txt(note,336,658,768,50,22,PALE,BODY)

func earned():
	var j = journal
	var q = j.question
	var rescued: String = g.freed_mate_name
	var forged: String = g.forged_armor_name
	var extras := int(rescued != "") + int(forged != "")
	var panel_h := 570 + extras * 46
	panel("Team boost ready!",828,panel_h)
	txt(j.POWERS[j.power]+"    +"+str(j.SECONDS[j.power])+"s",352,245,736,52,43,POWER_COLORS[j.power])
	slab(Rect2(357,321,726,161),NAVY,22)
	txt(q.get("target",q.choices[int(q.correct)]),388,328,665,53,29,GOLD)
	paragraph(q.why,382,389,676,81,25)
	sprite(3,384,499,48)
	txt("+5 coins  •  +20 XP  •  +1 token",438,501,616,50,26,GOLD)
	var btn_y := 584
	if rescued != "":
		slab(Rect2(357,551,726,40),Color("15494a"),14,CYAN,2)
		txt("Freed %s from Sky Jail! (+5 bonus coins)" % rescued,369,551,702,40,22,CYAN)
		btn_y += 46
	if forged != "":
		var fy := 551 + (46 if rescued != "" else 0)
		var is_neth := forged == "Netherite Armor"
		slab(Rect2(357,fy,726,40),Color("351d4a") if is_neth else Color("173a6e"),14,Color("ff6b2b") if is_neth else GOLD,2)
		txt("Upgraded to %s!" % forged,369,fy,702,40,22,Color("ff9f66") if is_neth else GOLD)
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
		draw_circle(Vector2(x+28,y+(ch-10)*0.5),12,REGION_COLORS[zone.kind])
		txt(("%02d    "%(i+1))+zone.name,x+54,y,cw-77,ch-10,23 if n>8 else 26,WHITE,TITLE,0)
	if live:
		btn("resume",g.return_label(),539,662,362,65,"gold",28)
	else:
		txt("No rivals, zombies or timer." if g.exploring else "Play with your team.",229,665,540,59,24,WHITE,BODY,0)
		btn("play","Explore" if g.exploring else "Play this world",818,660,384,63,"gold",28)

func results():
	var m = g.sim
	var win = m.blue==2
	panel("Adventure complete" if g.exploring else "Finish line!" if g.mode=="run" else "Blue Team wins!" if win else "Good game, Blue!",840,580)
	var line = "Your discoveries stay on the map."
	var stats = "%s discovered   •   %s" % [counted(g.travel_seen.size(),"district"),counted(m.bonus,"bonus star")]
	if not g.exploring:
		if g.mode=="flag":
			line = "Pip waves from the castle. “We did it!”" if win else "Red got there first. Pip saves you a spot for the rematch."
			stats = "Blue %d   –   %d Red      •      %s" % [m.blue,m.red,counted(m.tags,"tag")]
		else:
			if m.defeated_bosses.has("dragon"):
				line = "You beat the Deep Warden and Ender Dragon! All sky islands are safe!"
			else:
				line = "Pip high-fives you at the line. All 18 districts cleared!"
			stats = "%d:%02d     •     %s" % [int(m.elapsed/60),int(m.elapsed)%60,"Personal best!" if g.record else "3,600 metres"]
	txt(stats,349,240,742,60,37,GOLD)
	paragraph(line,373,306,694,83,27)
	var gain_line := "+%s     •     %s" % [counted(g.reward,"coin"),counted(g.practice_count,"puzzle")]
	if g.round_tokens > 0:
		gain_line += "     •     +%s" % counted(g.round_tokens,"token")
	txt(gain_line,330,410,780,55,30,GREEN)
	txt("Which shortcut or clue helped most?",360,482,720,52,22,PALE,BODY)
	btn("home","Lobby",384,570,283,66)
	btn("play","Play again",689,570,369,66,"gold")
