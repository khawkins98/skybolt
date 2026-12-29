extends RefCounted

## Each experiment opens on the evidence from the question. One action changes
## a variable or takes a closer look. Repeating it restores the initial setup.
const INK := Color("0b2450")
const BLUE := Color("2368db")
const SEA := Color("07877b")
const SUN := Color("ffce31")
const ORANGE := Color("f77840")
const PINK := Color("b64274")
const LEAF := Color("7ecb53")
const WATER := Color("57c8f1")
const SKY := Color("e4f4ff")
const SAND := Color("ffedc5")
const WOOD := Color("a96840")
const GREY := Color("92acca")
const WHITE := Color.WHITE
const ACTIONS := {
	"plants":["Follow the water","Wait a while","Follow the sunlight"],
	"flowers":["Move the bee","Cut the apple","Try a breeze"],
	"bones":["See inside the head","Look under the ribs","Bend the knee"],
	"food":["Sort the food","Sort the food","Sort the food"],
	"rocks":["Group by appearance","Try the scratch test","Compare amounts"],
	"past":["Inspect the rock","Watch time pass","Look below ground"],
	"light":["Switch off the torch","Trace the light","Turn off the light"],
	"shade":["Try thick card","Trace the rays","Move closer to lamp"],
	"magnets":["Lift the magnet","Let the bars move","Let the bars move"],
	"fair":["Give equal pushes","Measure the roll","Line up the distances"],
	"sort":["Count the legs","Inspect the wings","Check the body covering"],
	"homes":["Dry out the pond","Remove the flowers","Lift the log"],
	"teeth":["Find the front teeth","Find the broad teeth","Follow the food"],
	"chain":["Follow the energy","Follow the energy","Follow the energy"],
	"states":["Change the cup","Let some air out","Warm the ice"],
	"water":["Wait in the breeze","Cool the water vapour","Wait the same time"],
	"sound":["Strike the drum","Ring the bell","Remove the air"],
	"pitch":["Hit it harder","Vibrate faster","Walk further away"],
	"circuits":["Lift the lever","Open the switch","Remove a lamp"],
	"conduct":["Look inside the wire","Look across the wire","Test all three"],
}

var u
var item: int
var changed: bool

static func action_label(q: Dictionary, step: int) -> String:
	var keys: PackedStringArray = q.id.split("-")
	return ACTIONS[keys[1]][int(keys[2])-1] if step%2==0 else "Show the start"

static func render(canvas, q: Dictionary, step: int) -> void:
	var model := new()
	model.u = canvas
	var keys: PackedStringArray = q.id.split("-")
	model.item = int(keys[2])
	model.changed = step%2==1
	match keys[1]:
		"plants": model.plants()
		"flowers": model.flowers()
		"bones": model.bones()
		"food","chain": model.food(keys[1]=="chain")
		"rocks","past": model.earth(keys[1]=="past")
		"light": model.light()
		"shade": model.shadow()
		"magnets": model.magnets()
		"fair": model.rolling()
		"sort": model.classify()
		"homes": model.homes()
		"teeth": model.teeth()
		"states": model.states()
		"water": model.water()
		"sound": model.sound()
		"pitch": model.pitch()
		"circuits": model.circuits()
		"conduct": model.wires()

func box(x:float,y:float,w:float,h:float,c:Color,r:=14,outline:=0) -> void:
	u.slab(Rect2(x,y,w,h),c,r,INK,outline)

func oval(x:float,y:float,a:float,b:float,c:Color) -> void:
	u.draw_ellipse(Vector2(x,y),a,b,c,true,-1,true)

func dot(x:float,y:float,r:float,c:Color) -> void:
	u.draw_circle(Vector2(x,y),r,c,true,-1,true)

func line(x:float,y:float,xx:float,yy:float,c:=INK,w:=4.0) -> void:
	u.draw_line(Vector2(x,y),Vector2(xx,yy),c,w,true)
	dot(x,y,w/2,c)
	dot(xx,yy,w/2,c)

func tri(x:float,y:float,x2:float,y2:float,x3:float,y3:float,c:Color) -> void:
	u.draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x2,y2),Vector2(x3,y3)]),c)

func arrow(x:float,y:float,xx:float,yy:float,c:=BLUE) -> void:
	var tip := Vector2(xx,yy)
	var dir := (tip-Vector2(x,y)).normalized()
	var back := tip-dir*15
	var side := dir.orthogonal()*10
	line(x,y,back.x,back.y,c,6)
	u.draw_colored_polygon(PackedVector2Array([tip,back+side,back-side]),c)

func label(text:String,x:float,y:float,w:=140.0,size:=24,c:=INK) -> void:
	u.txt(text,x-w/2,y-19,w,38,size,c,u.TITLE,1,false)

func tip(text:String) -> void:
	box(24,286,572,48,SKY,16)
	u.txt(text,36,286,548,48,23,INK,u.BODY,1,false)

func sun(x:float,y:float) -> void:
	for i in 10:
		var v := Vector2.from_angle(i*PI/5)
		line(x+v.x*32,y+v.y*32,x+v.x*42,y+v.y*42,ORANGE,5)
	dot(x,y,24,SUN)

func drop(x:float,y:float) -> void:
	tri(x,y-15,x-8,y+1,x+8,y+1,BLUE)
	dot(x,y+3,8.5,BLUE)
	dot(x-3,y+1,2.4,WHITE)

func bloom(x:float,y:float,r:float,c:Color) -> void:
	for i in 10:
		var v := Vector2.from_angle(i*PI/5)*r*0.68
		dot(x+v.x,y+v.y,r*0.34,c)
	dot(x,y,r*0.49,WOOD)
	for i in 8:
		var v := Vector2.from_angle(i*PI/4)*r*0.29
		dot(x+v.x,y+v.y,r*0.063,SUN)

func bee(x:float,y:float) -> void:
	oval(x-12,y-19,13,16,WATER)
	oval(x+6,y-19,13,16,WATER)
	oval(x,y,34,22,INK)
	oval(x,y,31,19,SUN)
	for offset in [-17,-3]:
		line(x+offset,y-14,x+offset,y+14,INK,7)
	dot(x+18,y-5,4,INK)

func apple(x:float,y:float,cut:bool) -> void:
	line(x,y-34,x+8,y-69,WOOD,8)
	oval(x+25,y-61,20,10,SEA)
	for d in [-1,1]:
		oval(x+d*21,y,42,49,PINK)
	if cut:
		for d in [-1,1]:
			oval(x+d*21,y,37,44,SAND)
		for d in [-1,1]:
			oval(x+d*10,y,6,12,WOOD)

func plants() -> void:
	box(24,18,572,253,SKY,21)
	var cut := item==2
	if cut:
		box(226,176,168,87,WHITE,17,3)
		box(231,195,158,63,WATER,12)
		label("Blue water",128,220)
		line(200,220,239,220)
	else:
		box(24,197,572,74,Color("dca56b"),19)
		line(42,199,576,199,LEAF,13)
		for d in [-1,1]:
			for i in 3:
				line(310,200,310+d*(34+i*27),252-i*15,WHITE,6)
				line(310+d*(34+i*27),252-i*15,310+d*(48+i*27),258-i*15,WHITE,4)
		for dx in [-152,-116,116,152]:
			drop(310+dx,231)
		sun(104,82)
	line(310,90,310,222 if cut else 198,WOOD if item==3 else SEA,20 if item==3 else 13)
	if item==3:
		for i in 5:
			dot(208+i*51,108-32*sin(i*PI/4),45,SEA)
			dot(208+i*51,96-32*sin(i*PI/4),40,LEAF)
		if changed:
			for i in 3:
				arrow(135+i*10,66+i*21,193+i*12,74+i*24,ORANGE)
	else:
		for d in [-1,1]:
			var h: int = 138+d*14
			oval(310+d*35,h,38,16,LEAF)
			line(310,h,310+d*60,h,SEA,3)
		bloom(310,73,45,SUN if not cut else (WATER if changed else WHITE))
		if changed:
			if cut:
				arrow(310,221,310,99,BLUE)
			else:
				for d in [-1,1]:
					arrow(310+d*99,248,310+d*35,219,BLUE)
		label("Petals",472,68)
		line(365,73,415,73)
	if item==1 or changed:
		label("Leaves" if item==3 else "Stem",475,165)
		line(414 if item==3 else 324,132 if item==3 else 174,427,165)
	tip(["Look above and below the soil.","What links the water to the petals?","Where does most light land?"][item-1])

func flowers() -> void:
	if item==1:
		for x in [133,487]:
			line(x,164,x,257,SEA,10)
			bloom(x,148,63,Color("ffb7ce"))
		bee(451 if changed else 183,83)
		arrow(239,82,378,82)
		for i in 6:
			dot((426 if changed else 160)+8*i,108+5*(i%2),5,ORANGE)
		tip("What sticks to the bee on its trip?")
	elif item==2:
		bloom(113,153,53,Color("ffb7ce"))
		arrow(194,152,299,152)
		apple(427,158,changed)
		label("Blossom",113,243)
		label("Apple",427,243)
		tip("Look for a new plant inside the fruit.")
	else:
		box(24,23,572,243,SKY)
		for dx in [0,57,114]:
			var x: int = 170+dx+(dx+80 if changed else 0)
			var y := 130+43*sin(dx*0.06)
			for i in 9:
				line(x,y,x+28*cos(i*PI/8),y-12-30*sin(i*PI/8),INK,2)
			line(x,y,x,y+46,WOOD,3)
			oval(x,y+45,7,14,WOOD)
		if changed:
			for i in 3:
				arrow(53,76+66*i,157+i*20,76+66*i,BLUE)
		tip("How could the tuft help the seed travel?")

func bones() -> void:
	if item==3:
		var knee_x := 347 if changed else 315
		var knee_y := 152 if changed else 144
		var hip := 215 if changed else 295
		line(hip,49,knee_x,knee_y,GREY,24)
		line(knee_x,knee_y,286,245,GREY,23)
		line(286,245,368,245,INK,19)
		for s in [-1,1]:
			line(hip+27*s,55,knee_x+24*s,knee_y,PINK,16 if not changed else (26 if s==-1 else 12))
			line(knee_x+24*s,knee_y,309,207,PINK,6)
		dot(knee_x,knee_y,17,INK)
		dot(knee_x,knee_y,11,WHITE)
		line(knee_x+24,knee_y,444,knee_y)
		label("Knee",499,knee_y)
		label("Muscle" if changed else "?",113,97)
		line(164,96,hip-23,77)
		tip("Look for the bands attached to the bones.")
		return
	box(288,94,44,169,GREY,15)
	dot(310,74,58,INK)
	dot(310,74,53,SAND)
	for d in [-1,1]:
		dot(310+22*d,85,11,INK)
		line(310,144,310+88*d,162,GREY,16)
		line(310+88*d,162,310+114*d,255,GREY,16)
		oval(310+31*d,200,34,44,Color("ffacaa"))
	if item==1:
		if changed:
			for i in 5:
				dot(278+16*i,52-8*sin(i*PI/4),15,PINK)
		arrow(133,76,241,76)
		label("Head",98,76,71)
	else:
		dot(299,192,15,PINK)
		dot(318,192,15,PINK)
		tri(284,197,333,197,310,225,PINK)
		arrow(127,194,225,194)
		label("Chest",85,194,85)
	for i in 5:
		var rib := 68-i*3
		u.draw_arc(Vector2(310,213+i*13),rib,PI*1.12,PI*1.88,28,Color("d28221") if not changed or item==1 else Color("d2822122"),8,true)
	tip("Which hard part acts like a helmet?" if item==1 else "What makes a cage around these organs?")

## Compact field-guide portraits, all centred on a common anchor.
func portrait(kind:String,x:float,y:float) -> void:
	match kind:
		"Leaves":
			line(x,y+35,x,y-33,SEA,5)
			for i in 4:
				var d := -1 if i%2 else 1
				var h := y-30+i*16
				oval(x+d*19,h,21,13,LEAF)
				line(x,h+6,x+d*30,h-2,SEA,3)
		"Grass":
			for i in 7:
				var p := x-41+i*13
				tri(p,y+27,p+15,y+27,p+14*sin(i*1.6),y-23-(i%3)*12,LEAF if i%2 else SEA)
		"Seeds","Berries":
			for i in 5:
				oval(x-24+(i%3)*24+11*floori(i/3.0),y-12+29*floori(i/3.0),11 if kind=="Seeds" else 14,15,WOOD if kind=="Seeds" else PINK)
		"Snail":
			box(x-44,y+15,87,19,LEAF,9)
			line(x+30,y+22,x+42,y-10,SEA,10)
			dot(x+42,y-13,6,INK)
			dot(x-8,y-4,31,ORANGE)
			u.draw_arc(Vector2(x-8,y-4),20,0,5.1,26,WOOD,5,true)
			dot(x-8,y-4,8,WOOD)
		"Beetle","Spider":
			var count := 3 if kind=="Beetle" else 4
			for i in count:
				for d in [-1,1]:
					line(x+16*d,y+i*13-17,x+41*d,y+i*22-(count-1)*11,INK,5)
					if changed: dot(x+41*d,y+i*22-(count-1)*11,6,ORANGE)
			dot(x,y-25,17,INK)
			oval(x,y+5,28,33,SEA if count==3 else PINK)
			if count==3:
				line(x,y-22,x,y+34,INK)
				for d in [-1,1]:
					dot(x+d*13,y,6,SUN)
		"Grasshopper":
			line(x-31,y+27,x-11,y-22,INK,6)
			line(x-11,y-22,x+9,y+19,INK,6)
			line(x+10,y+5,x+23,y+29,SEA,6)
			oval(x,y,39,14,SEA)
			dot(x+27,y-10,15,LEAF)
			line(x+28,y-20,x+38,y-37,INK,3)
			dot(x+32,y-15,4,INK)
		"Snake":
			u.draw_arc(Vector2(x-12,y+7),26,0,PI*1.45,26,SEA,15,true)
			line(x+14,y+7,x+14,y-11,SEA,15)
			oval(x+20,y-12,20,16,SEA)
			dot(x+24,y-18,5,WHITE)
			dot(x+25,y-18,3,INK)
			line(x+35,y-10,x+50,y-10,PINK,3)
		"Tadpole":
			tri(x-40,y-20,x-34,y+19,x+4,y,BLUE)
			oval(x+14,y,29,21,SEA)
			dot(x+29,y-6,5,WHITE)
			dot(x+29,y-6,3,INK)
		"Bat":
			for d in [-1,1]:
				tri(x+d*12,y-8,x+d*65,y-36,x+d*35,y+19,INK)
				tri(x+d*12,y-8,x+d*35,y+19,x+d*5,y+9,INK)
				tri(x+d*8,y,x+d*9,y-38,x+d*25,y-7,INK)
			dot(x,y,23,INK)
			for d in [-1,1]: dot(x+d*9,y,4,WHITE)
		"Hawk","Eagle","Robin","Bird":
			var bird := kind in ["Robin","Bird"]
			oval(x,y+5,35,32,ORANGE if bird else WOOD)
			if kind=="Eagle":
				for d in [-1,1]:
					for i in 4:
						line(x+d*18,y,x+d*(70-i*8),y-36+i*16,WOOD,11)
			else:
				oval(x-21,y+7,23,14,WOOD if bird else INK)
			dot(x+18,y-18,23,WOOD if bird else WHITE)
			tri(x+34,y-23,x+54,y-13,x+34,y-10,SUN)
			dot(x+24,y-24,4,INK)
		_:
			var face: Color = {"Fox":ORANGE,"Mouse":GREY,"Frog":LEAF,"Owl":WOOD}.get(kind,Color("eed4ad"))
			for d in [-1,1]:
				if kind=="Rabbit":
					oval(x+18*d,y-37,12,30,face)
					oval(x+18*d,y-38,5,19,PINK)
				elif kind in ["Fox","Owl"]:
					tri(x+d*9,y-18,x+d*38,y-46,x+d*38,y,face)
				else:
					dot(x+d*24,y-19,19,face)
					if kind=="Mouse": dot(x+d*24,y-19,11,PINK)
			oval(x,y+4,39,33,face)
			for d in [-1,1]:
				if kind in ["Frog","Owl"]: dot(x+d*18,y-(22 if kind=="Frog" else 6),13,WHITE)
				dot(x+d*18,y-(22 if kind=="Frog" else 6),5,INK)
			if kind=="Frog":
				line(x-14,y+7,x+14,y+7,INK,3)
			elif kind=="Owl":
				tri(x-7,y+6,x+7,y+6,x,y+19,SUN)
			else:
				oval(x,y+14,21,14,WHITE)
				oval(x,y+9,8,5,INK)

func food(chain:bool) -> void:
	var all_chains := [["Grass","Rabbit","Fox"],["Seeds","Mouse","Owl"],["Grass","Grasshopper","Frog","Snake"]]
	var diets := [["Grass","Leaves","Rabbit"],["Mouse","Bird","Hawk"],["Berries","Mouse","Fox"]]
	var names: Array = (all_chains if chain else diets)[item-1]
	if chain:
		var spacing := 560.0/names.size()
		for i in names.size():
			var x := 30+(i+0.5)*spacing
			dot(x,146,53,SKY)
			portrait(names[i],x,146)
			label(names[i],x,232,133,22)
			if i>0:
				arrow(x-spacing+54,145,x-54,145,ORANGE if changed else BLUE)
		if changed:
			if item==1:
				sun(64,58)
				arrow(106,63,118,92,ORANGE)
			label("Energy moves from food to eater",332,48,405)
		tip("Read the arrows from left to right.")
	else:
		for i in 2:
			var y := 83+126*i
			box(40,y-53,230,106,SKY)
			portrait(names[i],104,y)
			label(names[i],207,y-9,115)
			if changed:
				label("Plant" if item==1 or (i==0 and item==3) else "Animal",207,y+23,101,21,SEA)
			arrow(295,y,374,143+14*i)
		dot(472,150,78,SAND)
		portrait(names[2],472,152)
		label(names[2],472,253)
		tip("What kinds of food are on the menu?")

func rock(x:float,y:float,c:Color) -> void:
	box(x-71,y-25,142,68,c,28)
	oval(x-8,y-17,52,40,c)
	line(x-35,y-24,x-12,y-37,WHITE,6)
	for i in 4:
		dot(x-32+i*21,y+15+sin(i*2)*8,5,c.darkened(0.25))

func earth(past:bool) -> void:
	if past:
		box(65,110,490,154,WOOD,20)
		for i in 3:
			box(65,134+44*i,490,14,Color("d99a61"),6)
		if item==1:
			tri(115,183,159,130,194,228,WATER)
			tri(115,183,135,222,194,228,BLUE)
			tri(159,130,205,172,194,228,SKY)
			line(136,169,149,154,WHITE,6)
			oval(449,105,66,21,Color("744329"))
			for i in 5:
				dot(389+i*25,58+14*cos(i*2),6+i,Color("744329"))
			oval(310,185,69,60,SAND)
			for i in 7:
				var a := PI+i*PI/6
				line(310,228,310+63*cos(a),199+60*sin(a),PINK if changed else WOOD,6)
			if changed: u.draw_arc(Vector2(310,185),79,0,TAU,50,PINK,5,true)
		if item==2:
			oval(310,114,49,21,INK)
			for i in 4: dot(266+i*28,89,11,INK)
			if changed:
				box(65,38,490,69,Color("e4b571"),14)
				box(65,99,490,22,Color("ffd694"),8)
		if item==3:
			for i in 6:
				var x := 131+i*72
				var y := 110+sin(i)*10
				oval(x,y,20,13,LEAF)
				line(x-27,y,x+12,y,SEA,3)
				if changed:
					var depth := 200+sin(i)*29
					tri(x-14,depth+11,x+18,depth+9,x-7,depth-12,GREY)
					var h := 179+cos(i)*27
					oval(x-24,h,17,8,Color("daca66"))
					line(x-45,h,x-13,h,WOOD,3)
		tip(["Look for a shape left by a living thing.","How could this print stay safe?","What lies under fallen leaves?"][item-1])
	elif item==1:
		for i in 3:
			var x := 138+i*171
			if changed: box(x-76,22,152,247,SKY)
			rock(x,94,[PINK,GREY,ORANGE][i])
			rock(x,214,[PINK,GREY,ORANGE][i if changed else (i+1)%3])
		tip("Which features can your eyes compare?")
	else:
		for i in 2:
			var x := 167+286*i
			box(x-127,27,254,241,SKY)
			label("Rock A" if i==0 else "Rock B",x,55)
			if item==2:
				rock(x,198,GREY)
				line(x+6,137,x+53,97,WOOD,18)
				tri(x-12,113,x+28,145,x-29,175,INK)
				if changed and i==0: line(x-27,174,x+33,219,INK,6)
			else:
				if not changed: rock(x,192,GREY)
				for k in (2+4*i):
					if changed:
						box(x-47,232-23*k,94,19,BLUE,5)
					else:
						drop(x-35+(k%3)*34,107+31*floori(k/3.0))
				label("%d ml" % (2+i*4),x+94,173,63,22)
		tip("Same tool. Same push." if item==2 else "Each blue mark stands for 1 ml of water.")

func classify() -> void:
	var kinds: Array = [["Spider","Beetle","Snail"],["Eagle","Bat"],["Robin","Frog","Rabbit"]][item-1]
	var clues: Array = [["8 legs","6 legs","No legs"],["Feathers","Skin between fingers"],["Feathers","Smooth skin","Fur"]][item-1]
	var pitch_x := 568.0/kinds.size()
	for i in kinds.size():
		var x := 26+pitch_x*(i+0.5)
		box(x-pitch_x*0.46,43,pitch_x*0.92,211,SKY,19)
		portrait(kinds[i],x,133)
		label(kinds[i],x,202)
		if changed: label(clues[i],x,232,pitch_x*0.8,21,SEA)
	tip(["Count both sides of each body.","Both can fly. How do their wings differ?","Look at what covers each animal."][item-1])

func homes() -> void:
	box(24,22,572,246,SKY)
	box(24,144,572,124,LEAF)
	if item==1:
		oval(311,197,173,59,WOOD if changed else WATER)
		if not changed: portrait("Tadpole",307,198)
		else: label("?",310,192,50,53,WHITE)
		portrait("Fox",106,125)
		portrait("Robin",506,116)
	elif item==2:
		if not changed:
			for x in [133,240,359,486]:
				line(x,162,x,235,SEA,7)
				bloom(x,148,34,PINK)
		bee(305,78)
	else:
		var y := 42 if changed else 126
		box(149,y,321,85,WOOD,23)
		for i in 3: line(192,y+21+i*20,381,y+21+i*20,Color("d69c5c"),6)
		oval(459,y+42,30,43,SAND)
		oval(459,y+42,15,28,WOOD)
		if changed:
			for i in 3:
				oval(214+i*78,196,26,19,INK)
				for j in 4: line(200+i*78+j*9,183,200+i*78+j*9,208,GREY,4)
			drop(149,194)
			drop(462,194)
	tip(["Which animal depends on the pond?","What did the bee get from the flowers?","Which spot stays cool and damp?"][item-1])

func torch(x:float,y:float,on:bool) -> void:
	box(x-80,y-16,70,32,INK,9)
	box(x-58,y-17,19,10,ORANGE,4)
	box(x-27,y-29,29,58,GREY,7,3)
	oval(x,y,7,25,SUN if on else INK)

func light() -> void:
	box(24,22,572,246,Color("193762"),20)
	if item==1:
		if not changed: tri(187,151,499,47,499,198,Color("ffe798"))
		torch(185,151,not changed)
		box(463,63,59,135,GREY,10)
		box(472,72,41,117,SKY,9)
		line(480,128,504,87,WHITE,6)
		dot(323,172,27,GREY)
		dot(323,172,17,WHITE)
		label("Badge",323,228,125,23,WHITE)
		label("Torch",139,228,124,23,WHITE)
		label("Mirror",491,228,134,23,WHITE)
	else:
		var lit := item!=3 or not changed
		if lit:
			line(329,68,329,218,WHITE,7)
			tri(329,71,218,109,329,141,PINK)
			oval(496,191,41,26,WHITE)
			dot(483,191,20,WATER)
			dot(483,191,10,INK)
			dot(478,185,4,WHITE)
			torch(144,108,true)
			if changed:
				arrow(156,109,250,109,SUN)
				arrow(276,115,447,182,SUN)
			else:
				tri(145,108,268,69,268,147,Color("ffe798"))
		else:
			box(24,22,572,246,Color("071124"),20)
	tip(["Which object can shine by itself?","How does light get from the torch to an eye?","Compare the tunnel with and without light."][item-1])

func shadow() -> void:
	var x := 254 if item==3 and changed else 365
	var solid := item!=1 or changed
	var half := 32.0 if item==3 else 51.0
	var spread := half*(542-117)/(x-117)
	box(27,24,566,245,Color("193762"))
	var predicting := item==2 and not changed
	if predicting:
		tri(117,146,277,106,277,186,SAND)
		label("?",472,146,50,43,WHITE)
	else:
		tri(117,146,542,36,542,256,SAND)
	torch(116,146,true)
	box(536,35,17,222,WHITE,7)
	if solid and not predicting:
		tri(x,146-half,x,146+half,542,146+spread,Color("304d73"))
		tri(x,146-half,542,146-spread,542,146+spread,Color("304d73"))
		line(542,146-spread,542,146+spread,INK,12)
	if item==2:
		box(x-45,95,88,102,ORANGE,7)
		box(x-45,95,88,28,SUN,7)
	else:
		box(x-8,146-half,16,2*half,ORANGE if solid else WATER,4)
	if changed:
		for d in [-1,1]:
			line(117,146,542,146+d*spread,SUN,3)
	label(("Thick card" if changed else "Clear glass") if item==1 else ("Box" if item==2 else "Toy"),x,235,152,22,WHITE)
	tip("Where is light blocked?" if item!=3 else "Compare the dark patch on the wall.")

func magnet(x:float,y:float,north_first:bool) -> void:
	for i in 2:
		var north := (i==0)==north_first
		var left := x-87+87*i
		box(left,y-32,87,64,PINK if north else BLUE,8)
		label("N" if north else "S",left+43,y,74,34,WHITE)

func magnets() -> void:
	if item==1:
		magnet(310,62 if changed else 87,true)
		box(83,165,52,53,WOOD,8)
		line(109,166,109,198,SAND)
		dot(485,192,27,ORANGE)
		for d in [-1,1]: dot(485+d*8,192,5,WHITE)
		var y := 100 if changed else 173
		line(310,y,310,y+49,GREY,9)
		line(292,y,328,y,INK,9)
		label("Wooden peg",110,249,165)
		label("Iron nail",310,249,163)
		label("Plastic button",485,249,178)
		tip("Compare all three materials.")
	else:
		var apart := 121 if not changed else (177 if item==2 else 87)
		magnet(310-apart,153,false)
		magnet(310+apart,153,item==2)
		if changed:
			for d in [-1,1]:
				arrow(310+d*(78 if item==2 else 177),72,310+d*(177 if item==2 else 78),72)
		else:
			label("?",310,151,45,38)
		tip("Check the two ends facing each other.")

func car(x:float,y:float) -> void:
	box(x-28,y-27,50,21,BLUE,7)
	box(x-34,y-17,69,22,BLUE,9)
	box(x-18,y-23,29,10,WATER,3)
	for d in [-1,1]:
		dot(x+d*20,y+4,10,INK)
		dot(x+d*20,y+4,4,GREY)

func rolling() -> void:
	var runs := 3 if item==3 else 2
	for i in runs:
		var y := 73+i*(75 if runs==3 else 115)
		var x: int = 155+([360,220,120][i] if changed or runs==3 else 0)
		label(["Wood","Felt","Grass"][i],83,y,93)
		box(146,y+14,406,14,[WOOD,PINK,SEA][i],6)
		line(155,y-33,155,y+28,INK,3)
		if changed:
			box(155,y-13,x-155,18,[WOOD,PINK,SEA][i],6)
			if runs==3:
				line(x,y-20,x,y+10,INK,3)
		if not changed or runs==2: car(x,y)
		if item==3:
			label(["90 cm","55 cm","30 cm"][i],x+(42 if changed else -74),y-9,79,20)
	label("Start",155,25,100,20)
	tip(["What should stay the same on both tracks?","Measure from the same start line.","Each track uses the same scale."][item-1])

func teeth() -> void:
	if item==3:
		box(192,35,127,99,Color("ffd4af"),38)
		box(266,93,62,107,Color("ffd4af"),25)
		line(194,92,254,92,PINK,15)
		line(254,92,291,127,PINK,15)
		line(291,127,291,214,PINK,15)
		line(260,138,260,197,BLUE,12)
		oval(334,225,53,34,PINK)
		label("Mouth",103,93)
		line(152,93,186,93)
		label("Stomach",485,229)
		line(387,225,423,225)
		if changed:
			for i in 4: dot(291,133+26*i,5,SUN)
			arrow(337,125,337,185)
		else: dot(213,91,9,SUN)
		tip("Trace the path a mouthful takes.")
	else:
		oval(253,143,156,121,Color("f49fa4"))
		oval(253,150,108,83,PINK)
		for d in [-1,1]:
			for i in 4:
				box(232+d*(126-i*7),33+42*i,42,38,SUN if changed and item==2 and i<3 else WHITE,12,2)
			for i in 2:
				box(235+d*(20+i*41),201-16*i,36,47,SUN if changed and item==1 else WHITE,9,2)
		label("Back",486,65,112)
		label("Front",486,234,112)
		arrow(449,73,407,73)
		arrow(448,235,354,235)
		tip("Compare the narrow edges and the broad tops.")

func states() -> void:
	if item==1:
		for i in 2:
			var x := 162+i*291
			var w := 152+62*i
			box(x-w*0.5,102,w,150,SKY,18,4)
			if int(changed)==i:
				box(x-52,139,104,104,WATER,13,4)
				line(x-32,170,x+1,158,WHITE,7)
		arrow(260,145,324,145)
		tip("Does the ice spread out in a wider cup?")
	elif item==2:
		var r := 69 if changed else 103
		oval(306,138,r,r*1.1,Color("fde6eb"))
		u.draw_arc(Vector2(306,138),r,0,TAU,55,PINK,5,true)
		tri(306,138+r,290,153+r,322,153+r,PINK)
		var count := 5 if changed else 9
		for i in count:
			var v := Vector2.from_angle(2.4*i)*(r*0.73*sqrt(float(i)/count))
			dot(306+v.x,138+v.y,6,BLUE)
		if changed:
			for i in 4: dot(303+18*i,228+11*(i%3),6,BLUE)
			arrow(391,233,461,233)
		tip("The dots stand for tiny particles of air.")
	else:
		sun(125,77)
		box(90,227,449,25,GREY,9)
		if changed:
			oval(308,207,129,20,WATER)
		else:
			box(241,89,138,138,WATER,16,4)
			line(266,130,320,111,WHITE,8)
		tip("Same water. What happened to its shape?")

func water() -> void:
	if item==2:
		box(35,25,550,238,SKY)
		if changed:
			for i in 5:
				dot(188+i*60,154-31*sin(i*PI/4),68,WHITE)
		for i in 19:
			var v := Vector2(sin(i*2.7),cos(i*4.8))
			dot(310+v.x*(137 if changed else 220),139+v.y*(37 if changed else 96),6 if changed else 4,BLUE)
		tip("Dots show droplets in a cloud." if changed else "Dots stand for invisible water vapour.")
		return
	var count := 2 if item==3 else 1
	for i in count:
		var x := 211 if count==1 else 77+285*i
		line(x,62,x,248,INK,8)
		tri(x+4,67,x+164,119,x+4,170,PINK)
		if count==2: label("Cooler" if i==0 else "Warmer",x+63,32)
		for j in (4 if not changed else (2 if count==2 and i==0 else 0)):
			drop(x+27+33*j,119)
		if changed and count==1:
			for j in 3: arrow(x+43+45*j,83,x+91+45*j,39)
		if count==2:
			label("Wet" if not changed else ("Damp" if i==0 else "Dry"),x+90,216)
	tip("Both flags start equally wet." if count==2 else "Follow the water on the flag.")

func drum(x:float,y:float) -> void:
	box(x-60,y,120,77,ORANGE,9,3)
	for i in 4:
		line(x-55+28*i,y+9,x-39+28*i,y+66,SAND,5)
	oval(x,y,61,17,INK)
	oval(x,y,55,13,SAND)
	line(x-55,y-68,x,y-(8 if changed else 43),WOOD,9)
	dot(x,y-(8 if changed else 43),13,INK)

func wave(x:int,y:int,w:int,height:int,cycles:int) -> void:
	line(x,y,x+w,y,GREY,2)
	var pts := PackedVector2Array()
	for i in 161:
		pts.append(Vector2(x+w*i/160.0,y+height*sin(TAU*cycles*i/160)))
	u.draw_polyline(pts,BLUE,5,true)

func sound() -> void:
	if item==1:
		drum(135,147)
		arrow(214,149,264,149)
		label("Skin over time",416,51,290)
		wave(281,137,264,49 if changed else 0,4)
		tip("Watch the stretched surface after a hit.")
		return
	box(24,21,572,248,SKY)
	dot(101,176,15,ORANGE)
	oval(101,144,37,44,SUN)
	box(51,164,101,15,ORANGE,6)
	label("Bell",101,222)
	oval(528,141,34,53,Color("ffb484"))
	u.draw_arc(Vector2(525,131),21,-1.7,1.5,20,WOOD,6,true)
	label("Ear",528,222)
	var empty := item==3 and changed
	if not empty:
		for i in 11:
			for j in 4:
				var dx := 7*sin(i*1.45) if changed else 0.0
				dot(190+i*26+dx,106+j*25,6,BLUE)
	label("Vacuum" if empty else "Air",319,62,200)
	if changed and not empty: arrow(201,211,444,211)
	tip("Which particles can pass a vibration along?")

func pitch() -> void:
	var captions := ["Hit","String","Buzzer"]
	label(captions[item-1],106,48)
	label("Same length of time",385,48,372)
	for i in 2:
		var y := 112+i*107
		if i==1 and not changed:
			label("?",380,y,167,47,BLUE)
			continue
		var height: int = [[15,40],[29,29],[39,13]][item-1][i]
		label([["Gentle","Harder"],["Slower","Faster"],["Near","Further"]][item-1][i],106,y,125)
		wave(194,y,376,height,7 if item==2 and i==1 else 3)
	tip("Count the wiggles in each row." if item==2 else "Compare how tall the wiggles are.")

func bulb(x:float,y:float,lit:bool) -> void:
	if lit:
		dot(x,y,54,SAND)
		for i in 8:
			var v := Vector2.from_angle(i*PI/4)
			line(x+v.x*40,y+v.y*40,x+v.x*48,y+v.y*48,ORANGE,4)
	dot(x,y,34,INK)
	dot(x,y,30,SUN if lit else SKY)
	line(x-16,y-16,x+16,y+16)
	line(x+16,y-16,x-16,y+16)

func circuits() -> void:
	var y := 91
	line(116,y,116,227)
	line(513,y,513,227)
	line(116,227,297,227)
	line(321,227,513,227)
	line(297,201,297,253,INK,6)
	line(321,214,321,240,INK,8)
	label("Cell",389,240,94)
	line(116,y,218,y)
	line(301,y,373,y)
	line(452,y,513,y)
	var open := changed and item!=3
	line(218,y,296,44 if open else y,SEA,9)
	for x in [218,301]: dot(x,y,9,INK)
	label("Switch" if item==2 or changed else "Lever",255,146)
	line(373,y,381,y)
	line(445,y,452,y)
	if item!=3 or not changed:
		bulb(413,y,not changed)
		label("Lamp",414,157)
	else:
		for x in [381,445]: dot(x,y,6,INK)
		label("Gap",414,y,52,20)
	if item==3:
		bulb(116,165,not changed)
	tip("Follow the wire all the way round the loop.")

func wires() -> void:
	if item==3:
		for i in 3:
			var x := 126+184*i
			box(x-79,29,158,228,SKY)
			if changed:
				bulb(x,94,i!=1)
			else:
				label("?",x,94,67,44,BLUE)
			if i==0:
				oval(x-24,172,19,12,GREY)
				line(x-11,172,x+38,172,GREY,9)
			elif i==1:
				u.draw_arc(Vector2(x,171),22,0,TAU,36,PINK,7,true)
			else:
				dot(x,172,22,ORANGE)
				dot(x,172,17,SUN)
			label(["Spoon","Rubber band","Coin"][i],x,226,137)
		tip("Use the same lamp and cell each time.")
	elif changed:
		dot(310,142,119,BLUE)
		dot(310,142,78,WOOD)
		for i in 7:
			var v := Vector2.ZERO if i==6 else Vector2.from_angle(i*PI/3)*49
			dot(310+v.x,142+v.y,22,ORANGE)
			dot(303+v.x,136+v.y,7,SAND)
		label("Plastic",100,92,149)
		arrow(154,92,223,92,SEA)
		label("Copper",521,152,152)
		arrow(463,152,373,152,SEA)
		tip("Electricity travels through the metal inside.")
	else:
		var end := 423
		line(78,154,550,154,WOOD,36)
		for i in 3: line(113,143+i*11,548,143+i*11,ORANGE,7)
		box(53,106,end-53,96,BLUE,18)
		line(79,125,end-25,125,WATER,9)
		label("Outer cover",175,52,191)
		arrow(176,74,176,110,SEA)
		label("Inner strands",475,239,195)
		arrow(475,218,475,176,SEA)
		tip("Which part carries electricity? Which protects us?")
