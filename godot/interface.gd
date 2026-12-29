extends Control
## Canvas UI in 1440 × 810 design coordinates. Layout, keyboard focus and
## pointer hits all use the same rectangles, including in ultrawide windows.
const TITLE = preload("res://assets/lilita-one.ttf")
const BODY = preload("res://assets/nunito.ttf")
const HERO = preload("res://assets/hero.webp")
const LOGO = preload("res://assets/logo.webp")
const ICONS = preload("res://assets/icons.webp")
const AVATARS = preload("res://assets/avatars.webp")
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
const REGION_COLORS = {"castle":Color("599fff"),"canyon":Color("ff9556"),"maze":Color("85ed4c"),"village":Color("ffce59"),"cave":Color("b296ff"),"crystal":Color("55e4ff"),"snow":Color("d9faff"),"forest":Color("38edac")}
var g
var data
var journal
var targets := {}
var pointed := ""
var selected := ""
var margin := Vector2.ZERO
var paints := {}

func setup(root):
	g = root
	data = g.prefs
	journal = g.journal
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func reset():
	targets.clear()
	selected = {"classroom":"speed","encounter":"enc_speed","pause":"resume","read":"next_part"}.get(g.state,"")
	pointed = ""
	queue_redraw()

func hover(pos):
	var prev_pointed := pointed
	var prev_selected := selected
	pointed = ""
	selected = ""
	for id in targets:
		if targets[id].has_point(pos-margin):
			pointed = id
			break
	if pointed != prev_pointed or selected != prev_selected:
		queue_redraw()

func click(pos):
	hover(pos)
	if pointed != "":
		g.action(pointed)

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
		if idx < 0 and g.state == "lobby" and code in [KEY_DOWN,KEY_UP]:
			idx = ids.find(g.mode)
		selected = ids[posmod(idx+move,ids.size()) if idx>=0 else (0 if move>0 else -1)]
		pointed = ""
		if selected != prev_selected:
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
	var key := "%s-%d-%s-%d" % [c.to_html(),radius,border.to_html(),width]
	if not paints.has(key):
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

func mode_card(key, title, sub, y, image):
	var r = Rect2(110,y,465,92)
	var hot = interact(key,r)
	var chosen = g.mode==key
	var rim = WHITE if hot else GOLD if chosen else NAVY
	slab(Rect2(r.position+Vector2(0,6),r.size),NAVY,24)
	slab(r.grow(2),NAVY,24)
	slab(r,Color("136de4") if chosen else Color("12356b"),22,rim,4)
	draw_line(r.position+Vector2(24,7),r.position+Vector2(441,7),Color("ffffff50"),3)
	sprite(image,116,y-4,98)
	txt(title,220,y+10,310,40,34,WHITE,TITLE,0)
	txt(sub,220,y+50,312,30,19,Color("e0f7ff"),BODY,0)
	draw_circle(Vector2(536,y+46),15,rim,true,-1,true)
	if chosen:
		draw_polyline(PackedVector2Array([Vector2(528,y+46),Vector2(534,y+52),Vector2(544,y+40)]),NAVY,4,true)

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
		var reason := "Your old file is unchanged." if not journal.profile.writable else "Please tell a grown-up."
		txt("You can play, but progress isn't saving.  "+reason,296,27,650,59,23,GOLD,BODY)
	slab(Rect2(986,29,106,56),OCEAN,26,NAVY,3)
	sprite(3,986,30,54)
	txt(data.coins,1039,26,45,60,24)
	btn("muted","Unmute" if data.muted else "Sound on",1106,29,137,53,"dark",23)
	btn("settings","Settings",1257,29,155,53,"dark",24)
	draw_set_transform(margin+Vector2(341,232+sin(g.timer*1.8)*3),-0.058)
	draw_texture_rect(LOGO,Rect2(-289,-109,578,218),false)
	draw_set_transform(margin)
	var flag_spec: Dictionary = Mode.of("flag")
	var run_spec: Dictionary = Mode.of("run")
	mode_card("flag",flag_spec.title,flag_spec.subtitle,363,0)
	mode_card("run",run_spec.title,run_spec.subtitle,476,1)
	btn("play","EXPLORE" if g.exploring else "PLAY",110,597,465,89,"gold",51)
	var tri = Vector2(220 if g.exploring else 249,639)
	draw_colored_polygon(PackedVector2Array([tri+Vector2(-12,-19),tri+Vector2(15,0),tri+Vector2(-12,19)]),Color("432705"))
	btn("controls","Controls",30,731,155,53,"dark",23)
	btn("worlds","World "+str(data.route)+("   /   Free roam on" if g.exploring else "   /   Free roam off"),202,731,315,53,"dark",23)
	btn("view","V    "+("First person" if data.first else "Third person"),534,731,206,53,"dark",22)
	btn("boss_battle","Boss Battle",964,727,220,57,"red",25)
	btn("classroom","Classroom"+("   +" if data.boosts.values().max()>0 else ""),1200,727,209,57,"purple",26)
