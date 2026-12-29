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
		"finish": results()
		"classroom": classroom()
		"question": quiz()
		"read": read_together()
		"topics": topic_list()
		"success": earned()
		"settings": options()
		"controls": guide()
		"locker": locker()
		"worlds","map": region_map()
		"loading":
			draw_rect(Rect2(-margin,size),Color("0a204ca8"))
			slab(Rect2(410,341,620,128),NAVY,28)
			txt("Building world "+str(data.route)+"...",410,352,620,54,38,GOLD)
			txt(g.track.zones[0].name,420,411,600,39,26,WHITE,BODY)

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
	paragraph("Rookie mode adds safe edges, kinder tags and a protected first flag delivery.",405,688,630,58,21,PALE)

func guide():
	panel("Controls",940,680)
	var pairs = [["W A S D","Run"],["Mouse","Look around"],["Space","Jump"],["Shift / click","Dash"],["V","Change view"],["Q","Turn around"],["E","Classroom"],["M","World map"],["1  2  3","Choose answer"],["Esc","Pause or close"]]
	for i in pairs.size():
		var pair = pairs[i]
		var x = 299+i%2*431
		var y = 190+floori(i/2.0)*66
		slab(Rect2(x,y,408,53),NAVY,12)
		keycap(pair[0],x+13,y+11,131)
		txt(pair[1],x+161,y,223,53,24,WHITE,TITLE,0)
	var goal: String = Mode.of(g.mode).controls_goal
	if g.exploring:
		goal = "Explore the islands alone. Find star coins and visit every district. Return to any discovered place on the map."
	paragraph(goal,314,525,812,92,24)
	txt("Gold strips boost speed. Green pads launch you. A book opens the classroom.",294,623,852,35,20,PALE,BODY)
	btn("close","Got it",588,674,264,50,"gold",25)

func classroom():
	panel("Classroom",950,640)
	txt(("Game paused. " if g.sim else "")+"Solve a puzzle to power up Blue Team!",288,193,864,48,28,WHITE,BODY)
	for year in [3,4]:
		btn("year"+str(year),"Year "+str(year),517+(year-3)*210,263,193,54,"gold" if data.year==year else "dark")
	var i = 0
	for key in journal.POWERS:
		var x = 288+i*291
		var color = POWER_COLORS[key]
		var r = Rect2(x,359,280,230)
		var is_hot = interact(key,r)
		slab(r,BLUE if is_hot else Color("153f86"),25,WHITE if is_hot else color,4)
		txt(journal.SUBJECTS[key],x,385,280,46,37)
		txt(journal.POWERS[key],x,437,280,34,28,color)
		txt(["Run faster together","Block tags and bumps","Leap over rivals"][i],x+7,474,266,37,21,WHITE,BODY)
		slab(Rect2(x+52,523,176,42),NAVY,20)
		var rest = ceili(data.boosts[key])
		txt(("%ds   " % rest if rest>0 else "")+"+%ds" % journal.SECONDS[key],x+52,523,176,42,23,color)
		i+=1
	btn("close",g.return_label(),546,628,348,58,"dark")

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
	var label = "Auto    •    " if j.focus.get(j.topic_key(),"")=="" else "Topic    •    "
	btn("topics",label+q.topic+"    >",94,134,454,51,"dark",24)
	if not data.muted and data.voice:
		if g.audio.prompt_clip:
			btn("hear_question","Hear question",566,134,251,51,"blue",24)
		if g.audio.blend_clip:
			btn("sound_out","Sound it out",835,134,227,51,"teal",24)
		elif not tiles and not j.target_word().is_empty():
			btn("hear_word","Hear the word",835,134,227,51,"teal",24)
	txt("Team "+j.POWERS[j.power]+"    +%ds" % j.SECONDS[j.power],1080,134,265,51,28,POWER_COLORS[j.power],TITLE,2)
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
	btn("subjects","Subjects",94,704,277,53,"dark",24)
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
	panel("Team boost ready!",828,570)
	txt(j.POWERS[j.power]+"    +"+str(j.SECONDS[j.power])+"s",352,245,736,52,43,POWER_COLORS[j.power])
	slab(Rect2(357,321,726,161),NAVY,22)
	txt(q.get("target",q.choices[int(q.correct)]),388,328,665,53,29,GOLD)
	paragraph(q.why,382,389,676,81,25)
	sprite(3,438,499,52)
	txt("+5 coins in your bank    •    +20 XP",499,501,505,50,28,GOLD)
	btn("another","One more",380,584,295,60)
	btn("close",g.return_label(),697,584,365,60,"gold")

func counted(amount: int, noun: String) -> String:
	return "%d %s%s" % [amount,noun,"" if amount==1 else "s"]

func locker():
	panel(data.player_name+"'s locker",926,708)
	txt("Level %d    •    %d XP    •    %s    •    %s    •    %s" % [1+int(data.xp/100),data.xp,counted(data.coins,"coin"),counted(data.solved,"puzzle"),counted(data.rounds,"round")],312,164,816,51,27,GOLD)
	var thresholds = [0,80,240,480]
	for i in 4:
		var x = 327+200*i
		var r = Rect2(x,235,185,90)
		var can = data.coins >= thresholds[i]
		var hot = can and interact("scarf"+str(i),r)
		slab(r,BLUE if hot else NAVY,18,GOLD if i==data.scarf else NAVY,3)
		slab(Rect2(x+19,250,147,21),[GOLD,GREEN,Color("ff50ad"),Color("aa62ff")][i],8)
		txt(["Sun","Lime","Berry","Grape"][i] if can else str(thresholds[i])+" coins",x,275,185,38,22)
	txt("Scarf colours unlock as you collect coins.",299,333,842,37,21,PALE,BODY)
	txt("Recently solved",293,395,854,43,32)
	if data.history.is_empty():
		txt("Visit the classroom to start your practice log.",291,478,858,53,23,PALE,BODY)
	for i in mini(5,data.history.size()):
		var h = data.history[-1-i]
		var y = 457+i*42
		slab(Rect2(311,y,818,36),NAVY,11)
		txt("Y%d  %s"%[h.year,h.subject],330,y,210,36,21,PALE,BODY,0)
		txt(h.topic,549,y,358,36,21,WHITE,BODY,0)
		var method: String = {"Solo":"First try","Model":"With picture","Example":"With example","Hint":"With hint","Retry":"After a retry"}.get(h.support,h.support)
		txt(method,906,y,194,36,21,GOLD,BODY,2)
	txt("Which clue helped you work it out?",294,682,852,42,22,PALE,BODY)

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
	var rows = ceili(n/3.0) if n>8 else 4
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
			line = "Pip high-fives you at the line. All 18 districts cleared!"
			stats = "%d:%02d     •     %s" % [int(m.elapsed/60),int(m.elapsed)%60,"Personal best!" if g.record else "3,600 metres"]
	txt(stats,349,240,742,60,37,GOLD)
	paragraph(line,373,306,694,83,27)
	txt("+%s     •     %s" % [counted(g.reward,"coin"),counted(g.practice_count,"puzzle")],362,410,716,55,31,GREEN)
	txt("Which shortcut or clue helped most?",360,482,720,52,22,PALE,BODY)
	btn("home","Lobby",384,570,283,66)
	btn("play","Play again",689,570,369,66,"gold")
