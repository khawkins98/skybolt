extends Control
## Canvas UI in 1440 × 810 design coordinates. Layout, keyboard focus and
## pointer hits all use the same rectangles, including in ultrawide windows.
const TITLE = preload("res://assets/lilita-one.ttf")
const BODY = preload("res://assets/nunito.ttf")
const HERO = preload("res://assets/hero.webp")
const LOGO = preload("res://assets/logo.webp")
const ICONS = preload("res://assets/icons.webp")
const AVATARS = preload("res://assets/avatars.webp")
const STORE_ART = preload("res://assets/store-items.webp")
const SUBJECT_ART = preload("res://assets/subjects.webp")
const HallHUD = preload("halls/hud.gd")
const HALL_ICON := 4
const Mode = preload("mode.gd")
const Kit = preload("actors/kit.gd")
const NAVY = Color("061944")
const OCEAN = Color("113676")
const BLUE = Color("1663dd")
const PALE = Color("bce8ff")
const CYAN = Color("57eeff")
const GOLD = Color("ffdb27")
const GREEN = Color("79ff9e")
const RED = Color("dd234b")
const WHITE = Color.WHITE
const POWER_COLORS = {"speed":GOLD,"shield":CYAN,"jump":GREEN}
const REGION_COLORS = {"castle":Color("599fff"),"canyon":Color("ff9556"),"maze":Color("85ed4c"),"village":Color("ffce59"),"cave":Color("b296ff"),"crystal":Color("55e4ff"),"snow":Color("d9faff"),"forest":Color("38edac"),"nether":Color("ff5c2b"),"end":Color("d84cff")}
var g
var data
var journal
var targets := {}
var pointed := ""
var selected := ""
var margin := Vector2.ZERO
var paints := {}

# Godot’s bundled fallback covers name characters missing from both UI fonts.
static func _static_init() -> void:
	TITLE.set_fallbacks([ThemeDB.fallback_font])
	BODY.set_fallbacks([ThemeDB.fallback_font])

func setup(root):
	g = root
	data = g.prefs
	journal = g.journal
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func reset():
	targets.clear()
	selected = {"classroom":"speed","encounter":"enc_speed","pause":"resume","confirm_quit":"close","quit":"close"}.get(g.state,"")
	pointed = ""
	queue_redraw()

func hover(pos):
	var prev_pointed := pointed
	var prev_selected := selected
	pointed = ""
	for id in targets:
		if targets[id].has_point(pos-margin):
			pointed = id
			# A nudge over empty space keeps the keyboard's place.
			selected = ""
			break
	if pointed != prev_pointed or selected != prev_selected:
		if pointed != prev_pointed and pointed != "" and g and g.audio:
			g.audio.play_ui("hover")
		queue_redraw()

func click(pos):
	hover(pos)
	if pointed != "":
		g.action(pointed)

func _lobby_neighbor(code: Key) -> String:
	var current := selected if selected in targets else pointed
	if current not in targets:
		current = "play_" + g.mode
	if current not in targets:
		return "play_flag"
	var origin: Rect2 = targets[current]
	var horizontal := code in [KEY_LEFT, KEY_RIGHT]
	var direction := -1.0 if code in [KEY_LEFT, KEY_UP] else 1.0
	var best := current
	var nearest := INF
	var alignment := INF
	# Follow the drawn rows. Left/right stay on one row, and up/down
	# select the best aligned button in the adjacent row.
	for id in targets:
		var rect: Rect2 = targets[id]
		var offset := rect.get_center() - origin.get_center()
		var same_row := absf(offset.y) < minf(origin.size.y, rect.size.y) * 0.5
		if horizontal != same_row:
			continue
		var distance := direction * (offset.x if horizontal else offset.y)
		if distance <= 0.0:
			continue
		if distance < nearest or (distance == nearest and absf(offset.x) < alignment):
			nearest = distance
			alignment = absf(offset.x)
			best = id
	return best

func keyboard(code,shift):
	var ids = targets.keys()
	if ids.is_empty():
		return
	var prev_selected := selected
	if code in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_TAB]:
		var move := -1 if code in [KEY_UP,KEY_LEFT] or shift else 1
		# The X and bottom button both need independent mouse targets. Tab
		# reaches the X last, after useful actions on the current panel.
		if ids.has("dismiss"):
			ids.erase("dismiss")
			ids.append("dismiss")
		var idx = ids.find(selected)
		if g.state == "lobby" and code != KEY_TAB:
			selected = _lobby_neighbor(code)
		else:
			selected = ids[posmod(idx+move,ids.size()) if idx>=0 else (0 if move>0 else -1)]
		pointed = ""
		if selected != prev_selected:
			if selected != "" and g and g.audio:
				g.audio.play_ui("hover")
			queue_redraw()
	if code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		if selected in ids:
			g.action(selected)
		elif g.state=="lobby":
			g.action("play")
		elif g.state=="pause":
			g.action("resume")
		elif g.state=="success":
			g.action("close")

func interact(id:String,r:Rect2):
	targets[id] = r
	return pointed==id or selected==id

func slab(r:Rect2,c:Color,radius:int=18,border:Color=NAVY,width:int=0):
	var key := Vector4i(c.to_rgba32(), radius, border.to_rgba32(), width)
	if not paints.has(key):
		if paints.size() > 128:
			paints.clear()
		var style := StyleBoxFlat.new()
		style.bg_color = c
		style.set_corner_radius_all(radius)
		style.corner_detail = 8
		style.border_color = border
		style.set_border_width_all(width)
		paints[key] = style
	draw_style_box(paints[key],r)

func txt(s, x:float, y:float, w:float, h:float, px:int=27, c:Color=WHITE, font:Font=TITLE, align:int=1, shadow:=true):
	var text := str(s)
	var fs := px
	while fs>13 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>w:
		fs-=1
	var baseline := Vector2(roundf(x),roundf(y+h*0.5+(font.get_ascent(fs)-font.get_descent(fs))*0.5))
	if shadow:
		draw_string(font,baseline+Vector2(0,2),text,align,w,fs,Color("001039bb"))
	draw_string(font,baseline,text,align,w,fs,c)

func paragraph(text:String,x,y,w,h,fs=27,c=WHITE):
	var lines := []
	var line := ""
	for word in text.split(" "):
		var next = word if line.is_empty() else line+" "+word
		if BODY.get_string_size(next,0,-1,fs).x>w:
			lines.append(line)
			line = word
		else:
			line = next
	lines.append(line)
	var step = mini(fs+9,int(h/lines.size()))
	for i in lines.size():
		txt(lines[i],x,y+(h-step*lines.size())/2+i*step,w,step,mini(fs,step-3),c,BODY)

func sprite(num:int,x,y,d):
	var source := Rect2((num%2)*627+14, floori(num/2.0)*627+14,599,599)
	draw_texture_rect_region(ICONS,Rect2(x,y,d,d),source)

func keycap(text,x,y,w):
	slab(Rect2(x,y,w,30),Color("cbe4ff"),7)
	txt(text,x,y,w,30,18,NAVY,TITLE,1,false)

func runner_avatar(cx: float, cy: float, sz: float, actor_id: int, jailed: bool) -> void:
	var r := sz * 0.5
	var col: int = posmod(int(data.skin), Kit.SKINS.size()) if actor_id == 0 else (5 + clampi(actor_id, 1, 3))
	var row := 1 if jailed else 0
	var rim: Color = GOLD if jailed else CYAN
	if actor_id == 0 and not jailed and int(data.skin) > 0:
		var skin: Dictionary = Kit.SKINS[posmod(int(data.skin), Kit.SKINS.size())]
		rim = skin.paint
	slab(Rect2(cx - r, cy - r, sz, sz), Color("4c2900") if jailed else NAVY, maxi(5, int(sz * 0.20)), rim, 2)
	var src := Rect2(float(col) * 256.0, float(row) * 256.0, 256.0, 256.0)
	var inset := 2.0
	draw_texture_rect_region(AVATARS, Rect2(cx - r + inset, cy - r + inset, sz - inset * 2.0, sz - inset * 2.0), src)

func btn(id:String,title:String,x,y,w,h=58,kind="blue",fs=26):
	var r = Rect2(x,y,w,h)
	var active = interact(id,r)
	var c:Color = {"blue":BLUE,"dark":OCEAN,"gold":GOLD,"purple":Color("6445d9"),"teal":Color("077875"),"red":RED}.get(kind,BLUE)
	if active:
		r.position.y-=3
		c = c.lightened(0.13)
		slab(r.grow(4),WHITE,20)
	slab(Rect2(r.position+Vector2(0,5),r.size),NAVY,17)
	slab(r,c.darkened(0.26),17,NAVY,3)
	r = r.grow(-3)
	r.size.y -= 5
	slab(r,c,14)
	draw_line(r.position+Vector2(13,2),r.position+Vector2(r.size.x-13,2),Color(1,1,1,0.38),3,true)
	txt(title,r.position.x+7,r.position.y,r.size.x-14,r.size.y,fs,Color("452306") if kind=="gold" else WHITE,TITLE,1,kind!="gold")

func panel(title:String,w:int,h:int,close_id:="dismiss"):
	draw_rect(Rect2(-margin,size),Color("041438af"))
	var r := Rect2(720-w/2,405-h/2,w,h)
	slab(Rect2(r.position+Vector2(0,9),r.size),NAVY,32)
	slab(r.grow(3),Color("54b8ff"),35)
	slab(r,Color("0c285f"),32,NAVY,4)
	slab(Rect2(r.position+Vector2(4,4),Vector2(w-8,90)),Color("124693"),27)
	txt(title,r.position.x+80,r.position.y+2,w-160,90,44)
	if close_id!="":
		btn(close_id,"X",r.end.x-73,r.position.y+20,50,48,"dark",24)
	return r.position

func progress(amount,x,y,w,h,c=CYAN):
	slab(Rect2(x,y,w,h),Color("051536"),h/2)
	var pixels = clampf(amount,0,1)*(w-6)
	if pixels>1:
		slab(Rect2(x+3,y+3,pixels,h-6),c,(h-6)/2)

func art():
	var scale_factor = maxf(size.x/HERO.get_width(),size.y/HERO.get_height())
	var extent = HERO.get_size()*scale_factor
	draw_texture_rect(HERO,Rect2((size-extent)/2-margin,extent),false)

func lobby_card(id: String, title: String, sub: String, rect: Rect2, fill: Color, rim_col: Color, icon_kind: int) -> void:
	var r := rect
	var hot: bool = interact(id, r)
	if hot:
		r.position.y -= 3.0
		slab(r.grow(4.0), WHITE, 24)
	var rim: Color = WHITE if hot else rim_col
	var body_col: Color = fill.lightened(0.08) if hot else fill
	slab(Rect2(r.position + Vector2(0.0, 6.0), r.size), NAVY, 24)
	slab(r.grow(2.0), NAVY, 24)
	slab(r, body_col, 22, rim, 4)
	draw_line(r.position + Vector2(20.0, 7.0), r.position + Vector2(r.size.x - 20.0, 7.0), Color("ffffff55"), 3.0)
	var med := Rect2(r.position.x + 12.0, r.get_center().y - 39.0, 78.0, 78.0)
	if icon_kind == 2:
		slab(med, NAVY, 16, GOLD, 2)
		draw_texture_rect_region(STORE_ART, Rect2(med.position.x + 4.0, med.position.y + 19.0, 70.0, 40.0), Rect2(320.0, 180.0, 320.0, 180.0))
	elif icon_kind == 3:
		slab(med, Color("062a2a"), 16, Color("ffae2b"), 2)
		var mc := med.get_center()
		draw_circle(mc, 29.0, Color("0b3d3a"), true, -1, true)
		draw_arc(mc, 29.0, 0.0, TAU, 28, Color("ffae2b"), 2.5, true)
		draw_line(mc + Vector2(0.0, -29.0), mc + Vector2(0.0, -21.0), Color("ff6b4a"), 3.0, true)
		draw_line(mc + Vector2(0.0, 21.0), mc + Vector2(0.0, 29.0), PALE, 2.2, true)
		draw_line(mc + Vector2(-29.0, 0.0), mc + Vector2(-21.0, 0.0), PALE, 2.2, true)
		draw_line(mc + Vector2(21.0, 0.0), mc + Vector2(29.0, 0.0), PALE, 2.2, true)
		# Crisp diagonal cyan/white sword emblem with gold guard and pommel.
		var blade := PackedVector2Array([
			mc + Vector2(21.0, -21.0),
			mc + Vector2(18.0, -10.0),
			mc + Vector2(-5.0, 11.0),
			mc + Vector2(-11.0, 5.0),
			mc + Vector2(10.0, -18.0),
		])
		draw_colored_polygon(blade, CYAN)
		draw_line(mc + Vector2(-6.0, 6.0), mc + Vector2(17.0, -17.0), WHITE, 2.6, true)
		draw_line(mc + Vector2(-15.0, -2.0), mc + Vector2(2.0, 15.0), GOLD, 5.5, true)
		draw_line(mc + Vector2(-9.0, 9.0), mc + Vector2(-19.0, 19.0), Color("7d4f24"), 5.5, true)
		draw_circle(mc + Vector2(-20.0, 20.0), 4.5, GOLD, true, -1, true)
	elif icon_kind == HALL_ICON:
		HallHUD.door_icon(self, med.get_center())
		txt(title, r.position.x + 110, r.position.y + 14, 380, 40, 35, WHITE, TITLE, 0)
		txt(sub, r.position.x + 110, r.position.y + 56, 380, 30, 21, HallHUD.CREAM, BODY, 0)
	else:
		sprite(icon_kind, r.position.x + 10.0, r.get_center().y - 41.0, 82.0)
	if icon_kind != HALL_ICON:
		txt(title, r.position.x + 98.0, r.position.y + 8.0, 220.0, 31.0, 27, WHITE, TITLE, 0)
		txt(sub, r.position.x + 98.0, r.position.y + 39.0, 220.0, 23.0, 16, Color("e6fff9") if icon_kind >= 2 else Color("e0f7ff"), BODY, 0)
	if icon_kind == 2:
		var pill := Rect2(r.position.x + 98.0, r.position.y + 65.0, 114.0, 30.0)
		slab(pill, NAVY, 12, GOLD, 2)
		var gx := pill.position.x + 18.0
		var gy := pill.position.y + 15.0
		var hex := PackedVector2Array()
		for k in 6:
			var ang := float(k) * TAU / 6.0 - PI * 0.5
			hex.append(Vector2(gx + cos(ang) * 9.0, gy + sin(ang) * 9.0))
		draw_colored_polygon(hex, GOLD)
		var inner_hex := PackedVector2Array()
		for k in 6:
			var ang := float(k) * TAU / 6.0 - PI * 0.5
			inner_hex.append(Vector2(gx + cos(ang) * 5.5, gy + sin(ang) * 5.5))
		draw_colored_polygon(inner_hex, CYAN)
		txt(str(int(data.tokens)) + " tok", pill.position.x + 32.0, pill.position.y, 74.0, 30.0, 18, GOLD, TITLE, 1, false)
	else:
		var pp := Rect2(r.position.x + 98.0, r.position.y + 65.0, 102.0, 30.0)
		if icon_kind == HALL_ICON:
			pp = Rect2(r.end.x - 166, r.get_center().y - 24, 138, 48)
		slab(pp, GOLD, 13, NAVY, 2)
		var pc := Vector2(pp.position.x + 22.0, pp.get_center().y)
		draw_colored_polygon(PackedVector2Array([pc + Vector2(-5.0, -7.0), pc + Vector2(8.0, 0.0), pc + Vector2(-5.0, 7.0)]), Color("432705"))
		txt("PLAY", pp.position.x + 34.0, pp.position.y, pp.size.x - 44, pp.size.y, 25 if icon_kind == HALL_ICON else 18, Color("432705"), TITLE, 1, false)

func _game_card(id: String, x: float, y: float, fill: Color, rim: Color, icon: int) -> void:
	var spec := Mode.of(id)
	var sub: String = spec.get("explore_subtitle", spec.subtitle) if g.exploring else spec.subtitle
	lobby_card("play_" + id, spec.title, sub, Rect2(x, y, 682 if icon == HALL_ICON else 332, 104), fill, rim, icon)

func lobby():
	art()
	var avatar = Rect2(30,26,226,64)
	slab(avatar,Color("103266"),17,WHITE if interact("locker",avatar) else NAVY,3)
	runner_avatar(62.0, 58.0, 54.0, 0, false)
	txt(data.player_name,107,30,87,32,25)
	txt("LV. "+str(1+int(data.xp/100)),195,33,49,26,18,GOLD)
	progress((int(data.xp)%100)*0.01,110,66,128,12)
	if not journal.profile.saved:
		slab(Rect2(282,27,678,59),NAVY,17,GOLD,2)
		var reason := "Please tell a grown-up."
		if journal.profile.conflict:
			reason = "Restart to open the newer save."
		elif not journal.profile.writable:
			reason = "Your old file is unchanged."
		txt("You can play, but progress isn't saving.  "+reason,296,27,650,59,23,GOLD,BODY)
	slab(Rect2(986,29,106,56),OCEAN,26,NAVY,3)
	sprite(3,986,30,54)
	txt(data.coins,1039,26,45,60,24)
	btn("muted","Unmute" if data.muted else "Mute",1104,29,102,53,"dark",21)
	btn("settings","Settings",1217,29,114,53,"dark",21)
	btn("ask_quit","Quit",1342,29,70,53,"dark",21)
	draw_set_transform(margin+Vector2(387.0,195.0+sin(g.timer*1.8)*3.0),-0.052)
	draw_texture_rect(LOGO,Rect2(-270.0,-102.0,540.0,204.0),false)
	draw_set_transform(margin)
	# Keep the original four cards in keyboard order, then visit the wide card.
	_game_card("flag", 46, 464, Color("136de4"), CYAN, 0)
	_game_card("run", 396, 464, Color("104e9e"), GREEN, 1)
	lobby_card("store", "Outfit Store", "Outfits, hats & wings", Rect2(396.0, 586.0, 332.0, 104.0), Color("0a7a78"), GOLD, 2)
	_game_card("adventure", 46, 586, Color("0d7a52"), Color("ffae2b"), 3)
	_game_card("halls", 46, 342, Color("5440a7"), HallHUD.BRASS, HALL_ICON)
	btn("controls","Controls",30,728,175,56,"dark",23)
	var world := "World "+str(data.route)+("   /   Free roam on" if g.exploring else "   /   Free roam off")
	btn("worlds", "Next maze  %d" % g.next_maze if g.mode == "halls" else world, 223,728,345,56,"dark",23)
	btn("view","V    "+("First person" if g.prefers_first_view() else "Third person"),586,728,235,56,"dark",22)
	btn("boss_battle","Boss Battle",839,728,270,56,"red",26)
	btn("classroom","Classroom"+("   +" if data.boosts.values().max()>0 else ""),1127,728,283,56,"purple",26)
