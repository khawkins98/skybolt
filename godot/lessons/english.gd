extends RefCounted

## Language models for Skybolt's Year 3/4 reading and spelling bank.
## All positions are in the 620 × 350 board. Each support step is reversible.
const LESSON_ART = preload("res://assets/lesson-icons.webp")
const TILES_ART = preload("res://assets/tiles.webp")
const ICON_CELL := {
	"shield": Vector2i(0, 3), "bag": Vector2i(1, 3),
	"boot": Vector2i(2, 3), "keys": Vector2i(3, 3),
	"map": Vector2i(4, 3), "tent": Vector2i(5, 3),
	"cap": Vector2i(6, 3), "badge": Vector2i(7, 3),
	"bell": Vector2i(7, 2), "owl": Vector2i(7, 0),
	"bird": Vector2i(5, 1), "battery": Vector2i(2, 0),
	"flat": Vector2i(3, 0),
}
const INK := Color("0b2450")
const BLUE := Color("2368db")
const TEAL := Color("07877b")
const SUN := Color("ffce31")
const ORANGE := Color("f77840")
const PINK := Color("b64274")
const SKY := Color("dceeff")
const MINT := Color("d1f4e8")
const LEMON := Color("fff0b7")
const PAPER := Color.WHITE
const AQUA := Color("44baf0")
const GREEN := Color("68c789")
const BROWN := Color("924b2b")

# Each illustrated strip is arranged as picture, reading cue. The final row
# changes the relationship under investigation on the second view.
const STRIPS := {
	"e3-find-2":["A handover at dawn", "flagboy","shield","robot", "Blaze","Shield","Nova", "Who ends up with the shield?", "Read from the giver to the receiver."],
	"e3-find-3":["When do the gates open?", "redgate","clock","gate", "Red gate","Time","Blue gate", "Find the sentence about each gate.", "Red opens at noon. Find the other time."],
	"e3-order-1":["Our island journey", "bag","boat","island", "First","Then","Finally", "Which picture belongs in the middle?", "Follow the journey from packing to landing."],
	"e3-order-2":["Before the jump", "robot","boot","jump", "Pip","First","Then jumps", "Read the part after the comma.", "Before means earlier. Go back one step."],
	"e3-order-3":["On your marks", "gate","happy","run", "?","We cheer","We run", "What needed to happen before the cheer?", "Trace back from the cheering to the gate."],
	"e3-links-1":["Join the clues", "boot","gap","mud", "I wore boots","?","Muddy ground", "How do these parts fit together?", "The ground gives a reason for wearing boots."],
	"e3-links-2":["Waiting for the signal", "robot","gap","bell", "Stay here","?","Bell rings", "When can the team move?", "The bell marks the end of the wait."],
	"e3-links-3":["What must happen?", "gate","gap","button", "Gate opens","?","Press button", "Does one action depend on another?", "The button controls whether the gate opens."],
	"e3-feel-1":["Read Rex’s face", "flag","robot","happy", "Flag goes up","Rex","Fist in the air", "Look at Rex’s eyes and mouth.", "Think of a time you grinned like that."],
	"e3-feel-2":["A first jump", "worry","gap","island", "Nova","The jump","Landing spot", "Imagine standing at the edge.", "“What if I miss?” Listen to her worry."],
	"e3-feel-3":["Jet’s missing map", "worry","map","relief", "Searching","Map found","Jet sighs", "What changed between the two faces?", "The search is over. Jet says “Phew!”"],
	"e4-refer-1":["Which noun matches “it”?", "flagboy","badge","gap", "Ruby","A badge","it", "What could Ruby polish?", "“She” points to a person. “It” points to a thing."],
	"e4-refer-2":["Who does “they” point to?", "group","glider","gap", "The scouts","A glider","they", "Which picture could cheer?", "“They” refers back to a group here."],
	"e4-refer-3":["What does “them” replace?", "keys","bag","gap", "Keys","A bag","them", "Which picture shows several things?", "“Them” points back to a plural noun here."],
	"e4-possess-1":["Who owns the cap?", "robot","gap","cap", "One runner","?","Cap", "Start with the owner.", "One runner owns it. Attach the ending to runner."],
	"e4-possess-2":["Who owns the boots?", "group","gap","boot", "Three runners","?","Boots", "Count the owners.", "Write runners first. It already ends in s."],
	"e4-possess-3":["Sharing a tent", "group","gap","tent", "Children","?","Tent", "What do we call the group?", "Children is plural, but its last letter is n."],
	"e4-head-1":["One heading for all three", "battery","bag","button", "Charge","Check straps","Test switch", "Which title covers all three pictures?", "All the checks happen before the trip."],
	"e4-head-2":["Two clues from the fort", "owl","tower","bird", "Owl","Fort","Swift", "What do the clues have in common?", "Include both creatures and where they live."],
	"e4-head-3":["What connects these clues?", "rain","sign","tunnel", "Flooded path","Broken sign","New route", "Find a link between the problems and the choice.", "Why did the team choose the tunnel?"],
	"e4-context-1":["Which meaning of “flat”?", "flat","robot","stopped", "Battery","Robot","Cannot move", "Look for a cause and an effect.", "What does this robot need from its battery?"],
	"e4-context-2":["Which meaning of “port”?", "boat","rope","pier", "Ship","Rope","Arrival", "Which objects belong in the same scene?", "Picture sailors tying a ship to a post."],
	"e4-context-3":["Which meaning of “sharp”?", "run","bend","robot", "Running","Bend","Slow down", "Trace the track with a finger.", "What about the track makes running harder?"],
	"e4-infer-1":["Find the hidden cause", "pennant","gap","cap", "Flags stretch","?","Hold hat down", "What could affect both the flags and the hat?", "Imagine something pushing the cloth sideways."],
	"e4-infer-2":["Can Rex find the way?", "robot","fork","fork", "Rex","First turn","Next turn", "“I know this route.” Which action suggests doubt?", "What would someone do if they got lost?"],
	"e4-infer-3":["A loose plank", "plank","flagboy","bridge", "First bridge","Ruby","Other bridge", "Why would Ruby want her friends to stop?", "Think about the risk on the first bridge."]
}

# Word parts stay in their ordinary order. An example in the second view
# shows the same operation on a different word.
const PARTS := {
	"e3-prefix-1":["re","play","re","do","What does re add to the word play?","What happens when you redo a task?"],
	"e3-prefix-2":["un","lock","un","tie","Look at the part added to lock.","Think of a knot. What does untie do?"],
	"e3-prefix-3":["mis","read","mis","spell","Look at the part before read.","What happens if you misspell a word?"],
	"e4-suffix-1":["help","ful","hope","ful","Look at the ending added to help.","Someone hopeful is full of hope."],
	"e4-suffix-2":["end","less","wing","less","Look at the ending added to end.","What would a wingless bird be missing?"],
	"e4-suffix-3":["careful","ly","slow","ly","Look at the ending of carefully.","“Walk slowly.” What does slowly tell you?"]
}

const TALK := {
	"e3-voice-1":["Pip","Wait for me!","Pip calls","Find the words inside the bubble."],
	"e3-voice-2":["Ace","I am ready.","Ace says","Which words belong outside speech marks?"],
	"e3-voice-3":["Pip","Is the path clear?","asks Pip","Who tells you that Pip is asking?"],
	"e4-speech-1":["Pip","Ready?","asked Pip","Which mark goes with the question?"],
	"e4-speech-2":["Pip","We made it!","Pip said","What separates the introduction from the speech?"],
	"e4-speech-3":["Jet","I can help","said Jet","Where does Jet stop speaking?"]
}

static func action_label(q: Dictionary, step: int) -> String:
	if step%2: return "Reset the picture"
	var id: String = q.id
	if id in PARTS: return "Try another word"
	if id in TALK: return "Trace the speech"
	if "-spell-" in id: return "Build a similar word"
	if "-comma-" in id: return "Group the words"
	if "-tense-" in id: return "Mark the time"
	if "-order-" in id: return "Trace the order"
	if "-where-" in id: return "Trace the position"
	if "-meaning-" in id: return "Compare pictures"
	if "-article-" in id: return "Spot the first sound"
	if "-sounds-" in id: return "Sort the meanings"
	return "Spot a clue"

static func _text(u, value: String, x: float,y: float,w: float,h: float, size := 27, color := INK, display := false) -> void:
	u.txt(value,x,y,w,h,size,color,u.TITLE if display else u.BODY,1,false)

static func _pill(u,x:float,y:float,w:float,h:float,col:Color,r:=15) -> void:
	u.slab(Rect2(x,y,w,h),col,r)

static func _dot(u,x:float,y:float,r:float,col:Color) -> void:
	u.draw_circle(Vector2(x,y),r,col,true,-1,true)

static func _line(u,x:float,y:float,x2:float,y2:float,col:Color,w:=5.0) -> void:
	u.draw_line(Vector2(x,y),Vector2(x2,y2),col,w,true)

static func _triangle(u,x:float,y:float,x2:float,y2:float,x3:float,y3:float,col:Color) -> void:
	u.draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x2,y2),Vector2(x3,y3)]),col)

static func _frame(u,heading:String,cue:String,guide:bool) -> void:
	_text(u,heading,18,8,584,57,34,INK,true)
	_pill(u,16,277,588,58,MINT if guide else SKY)
	_text(u,cue,32,280,556,51,23)

static func _arrow(u,x:float,y:float,dir:=1) -> void:
	_line(u,x-14*dir,y,x+7*dir,y,TEAL,7)
	_triangle(u,x+15*dir,y,x+1*dir,y-12,x+1*dir,y+12,TEAL)

static func _robot(u,x:float,y:float,expression:String,paint:=BLUE) -> void:
	_pill(u,x-23,y+18,46,26,paint,9)
	_pill(u,x-23,y+22,46,10,SUN,4)
	_line(u,x,y-46,x,y-28,INK,5)
	_dot(u,x,y-46,7,ORANGE)
	_pill(u,x-47,y-16,94,29,INK,10)
	_pill(u,x-40,y-35,80,62,paint,17)
	_pill(u,x-33,y-25,66,46,INK,14)
	for f in [-1,1]:
		var a:float=x+f*16
		if expression=="stopped":
			_line(u,a-7,y-7,a+7,y-7,AQUA,4)
		elif expression in ["happy","relief"]:
			u.draw_arc(Vector2(a,y-5),6,PI,TAU,12,AQUA,4,true)
		else:
			_pill(u,a-4,y-15,8,15,AQUA,4)
			if expression=="worry": _line(u,a-7*f,y-23,a+6*f,y-18,SKY,3)
	if expression=="worry":
		u.draw_arc(Vector2(x,y+14),8,PI,TAU,12,PAPER,3,true)
	elif expression=="stopped":
		_line(u,x-8,y+7,x+8,y+7,PAPER,4)
	elif expression=="relief":
		_dot(u,x,y+9,5,AQUA)
		for dy in [-4,5]: _line(u,x+42,y+dy,x+57,y+dy+4,TEAL,3)
	else:
		u.draw_arc(Vector2(x,y+3),10,0.2,PI-.2,12,PAPER,3,true)
	if expression=="happy":
		_line(u,x+26,y+32,x+58,y-12,paint,12)
		_pill(u,x+47,y-27,22,25,INK,7)

static func _flag(u,x:float,y:float,col:Color) -> void:
	_line(u,x-32,y-43,x-32,y+45,INK,7)
	_dot(u,x-32,y-45,6,SUN)
	_triangle(u,x-29,y-41,x+51,y-16,x-29,y+11,col)
	_triangle(u,x-16,y-28,x+5,y-17,x-16,y-7,SUN)

static func _icon(u,kind:String,x:float,y:float) -> void:
	if ICON_CELL.has(kind):
		var cell: Vector2i = ICON_CELL[kind]
		var src := Rect2(float(cell.x) * 256.0, float(cell.y) * 256.0, 256.0, 256.0)
		u.draw_texture_rect_region(LESSON_ART, Rect2(x - 48.0, y - 48.0, 96.0, 96.0), src)
		return
	if kind == "boat":
		u.slab(Rect2(x - 64.0, y - 37.0, 128.0, 74.0), INK, 12)
		u.draw_texture_rect_region(TILES_ART, Rect2(x - 62.0, y - 35.0, 124.0, 70.0), Rect2(512.0, 288.0, 512.0, 288.0))
		return
	match kind:
		"gust":
			for i in 3:
				var center:=Vector2(x+21-(i%2)*18,y-37+i*28)
				var start:=center+Vector2(0,10)
				_line(u,x-50+10*i,start.y,start.x,start.y,TEAL,6)
				u.draw_arc(center,10,-PI,PI/2,24,TEAL,6,true)
		"stopped","flagboy","robot","happy","worry","relief":
			_robot(u,x,y,kind,PINK if kind=="flagboy" else BLUE)
		"group":
			for i in [-1,1,0]:
				var yy:float = y-12 if i else y+13
				var xx:float=x+i*39
				_pill(u,xx-22,yy-19,44,40,[BLUE,TEAL,PINK][i+1],10)
				_pill(u,xx-16,yy-12,32,24,INK,8)
				for s in [-1,1]: _dot(u,xx+7*s,yy,3,AQUA)
		"shield":
			for layer in [0,1]:
				var d:int = layer*8
				var col:Color=[INK,BLUE][layer]
				_pill(u,x-41+d,y-42+d,82-2*d,60-2*d,col,10)
				_triangle(u,x-41+d,y+10-d,x+41-d,y+10-d,x,y+50-d,col)
			_triangle(u,x-16,y+5,x+6,y-23,x+4,y+5,SUN)
			_triangle(u,x-3,y-3,x+16,y-3,x-8,y+24,SUN)
		"bag":
			u.slab(Rect2(x-18,y-49,36,22),SKY,8,INK,6)
			_pill(u,x-38,y-37,76,82,BLUE,18)
			_pill(u,x-38,y-33,76,40,TEAL,12)
			for f in [-1,1]: _pill(u,x+f*20-5,y-35,10,53,SUN,4)
			_pill(u,x-24,y+22,48,13,SKY,5)
		"boat":
			_line(u,x,y-49,x,y+19,INK,5)
			_triangle(u,x-5,y-45,x-5,y+7,x-46,y+7,PINK)
			_triangle(u,x+6,y-34,x+6,y+7,x+44,y+7,SUN)
			_pill(u,x-54,y+15,108,27,BLUE,12)
			for i in [-2,-1,0,1,2]: _dot(u,x+19*i,y+42,11,AQUA)
		"island","tent":
			_pill(u,x-61,y+23,122,22,TEAL,11)
			if kind=="tent":
				_triangle(u,x,y-42,x+53,y+24,x-53,y+24,ORANGE)
				_triangle(u,x,y-21,x+21,y+24,x-21,y+24,INK)
			else:
				_line(u,x-6,y+26,x-17,y-29,BROWN,10)
				for i in [-1,0,1]: _dot(u,x-17+i*21,y-20-12*(1-abs(i)),20,GREEN)
				_dot(u,x+39,y-32,14,SUN)
		"boot","run","jump":
			var offset := 17 if kind=="jump" else 0
			for i in [-1,1]:
				var xx:float=x+i*21
				var yy:float=y+8*i-offset
				_pill(u,xx-20,yy-32,29,69,TEAL if i<0 else BLUE,8)
				_pill(u,xx-20,yy+11,54,30,INK,8)
				_pill(u,xx-20,yy+10,54,22,TEAL if i<0 else BLUE,8)
				_pill(u,xx-24,yy-34,37,12,SUN,5)
			if kind=="run":
				for h in [-20,-5]: _line(u,x-64,y+h,x-49,y+h,BLUE,5)
			if kind=="jump": _line(u,x-51,y+49,x+51,y+49,TEAL,6)
		"flag","pennant": _flag(u,x,y,ORANGE if kind=="flag" else PINK)
		"clock":
			_dot(u,x,y,46,BLUE)
			_dot(u,x,y,39,PAPER)
			for i in 12:
				var p := Vector2.from_angle(i*PI/6)*32
				_dot(u,x+p.x,y+p.y,2,INK)
			_text(u,"?",x-24,y-31,48,60,44,PINK,true)
		"redgate","gate","tower","tunnel":
			var col:Color=PINK if kind=="redgate" else BLUE
			_pill(u,x-49,y-29,98,75,col,10)
			if kind!="tunnel":
				for i in range(-2,3): _pill(u,x-9+i*20,y-43,16,21,col,2)
			_pill(u,x-23,y-13,46,58,INK,22)
			_pill(u,x-23,y+12,46,34,INK,1)
			if kind!="tunnel": _pill(u,x-15,y,30,46,ORANGE,10)
		"gap":
			_dot(u,x,y,38,INK)
			_text(u,"?",x-40,y-39,80,77,50,SUN,true)
		"keys":
			for i in [-1,1]:
				var xx:float=x+26*i
				_dot(u,xx,y-22,21,ORANGE)
				_dot(u,xx,y-22,10,LEMON)
				_pill(u,xx-6,y-9,12,56,ORANGE,3)
				_pill(u,xx,y+27,21,11,ORANGE,3)
		"mud","rain":
			_pill(u,x-55,y+17,110,24,BROWN if kind=="mud" else BLUE,12)
			_pill(u,x-30,y+32,77,17,BROWN if kind=="mud" else BLUE,7)
			for i in [-1,0,1]:
				_dot(u,x+i*23,y-26,17,AQUA)
				_line(u,x+i*23,y-2,x+i*23-4,y+9,BLUE,5)
		"bell":
			_dot(u,x,y-35,11,ORANGE)
			_dot(u,x,y+34,13,ORANGE)
			_pill(u,x-33,y-35,66,68,SUN,31)
			_pill(u,x-45,y+20,90,16,ORANGE,8)
			for i in [-1,1]: _line(u,x+i*45,y-12,x+i*56,y-21,INK,4)
		"button":
			_pill(u,x-53,y+4,106,38,INK,11)
			_pill(u,x-40,y-18,80,35,PINK,12)
			_pill(u,x-24,y-13,48,6,PAPER,3)
		"badge":
			for i in [-1,1]: _line(u,x,y+3,x+i*21,y+45,PINK,21)
			_dot(u,x,y-9,37,ORANGE)
			_dot(u,x,y-9,31,SUN)
			_text(u,"1",x-20,y-37,40,55,41,INK,true)
		"map":
			_pill(u,x-50,y-38,100,76,INK,9)
			_pill(u,x-45,y-33,90,66,LEMON,6)
			for i in 7: _dot(u,x-36+i*9,y+20-i*5+sin(i)*5,3,TEAL)
			for i in [-1,1]: _line(u,x+19,y-22-i*10,x+37,y-22+i*10,PINK,5)
		"glider","bird":
			var col:Color=INK if kind=="bird" else BLUE
			_triangle(u,x-62,y-22,x+62,y-22,x,y+26,col)
			_triangle(u,x-39,y-22,x+39,y-22,x,y-6,SKY)
			_line(u,x,y-19,x,y+27,TEAL,9)
			if kind=="bird": _triangle(u,x-6,y+26,x+6,y+26,x,y+39,ORANGE)
		"owl":
			_pill(u,x-37,y-37,74,86,BROWN,35)
			for i in [-1,1]:
				_dot(u,x+16*i,y-10,17,LEMON)
				_dot(u,x+16*i,y-10,9,INK)
			_triangle(u,x-9,y+8,x+9,y+8,x,y+20,ORANGE)
		"flat","battery":
			_pill(u,x+40,y-13,18,26,INK,4)
			_pill(u,x-56,y-29,106,58,INK,10)
			_pill(u,x-49,y-22,92,44,PAPER,6)
			_pill(u,x-44,y-17,8 if kind=="flat" else 67,34,PINK if kind=="flat" else TEAL,3)
		"rope","pier","bridge","plank":
			_pill(u,x-61,y+25,122,17,AQUA,7)
			for i in [-1,1]: _pill(u,x+44*i-6,y-28,12,68,BROWN,4)
			if kind=="rope":
				u.draw_arc(Vector2(x,y-48),52,.56,PI-.56,28,ORANGE,7,true)
			else:
				for i in range(-3,4):
					var dy := -14 if kind=="plank" and i==1 else 0
					_pill(u,x+15*i-7,y+dy,14,18,ORANGE,3)
		"cap":
			_pill(u,x-39,y-30,78,56,BLUE,28)
			_pill(u,x-42,y+10,99,16,INK,8)
			_dot(u,x+14,y-6,9,SUN)
		"sign","fork","bend":
			if kind=="sign":
				_line(u,x-12,y+49,x-5,y+11,BROWN,11)
				_line(u,x+6,y-1,x+27,y-38,BROWN,10)
				_line(u,x-20,y-41,x+54,y-13,ORANGE,21)
			else:
				_line(u,x-18,y+47,x-18,y-6,INK,23)
				_line(u,x-25,y-1,x+46,y-35,INK,23)
				if kind=="fork": _line(u,x-19,y-3,x-49,y-35,INK,23)
				_line(u,x-18,y+46,x-18,y-7,SUN,4)
				_line(u,x-18,y-7,x+44,y-35,SUN,4)

static func render(u,q:Dictionary,step:int) -> void:
	var id:String=q.id
	var k:=int(id[-1])-1
	var guide:=step%2==1
	if id in STRIPS:
		_strip(u,id,STRIPS[id],guide)
	elif id in PARTS:
		_parts(u,PARTS[id],"-prefix-" in id,guide)
	elif id in TALK:
		_talk(u,TALK[id],id,guide)
	else:
		match id.get_slice("-",1):
			"find": _fountain(u,guide)
			"where": _position(u,k,guide)
			"article": _article(u,k,guide)
			"sounds":
				var clues:=["Over here or over where?","Who owns the bags?","Try two words in the gap."]
				_strip(u,id,["Same sound, different jobs","island","bag","group","A place","Belongs to","They are","What does the sentence need?",clues[k]],guide)
			"meaning": _meaning(u,k,guide)
			"spell": _double(u,k,guide)
			"comma": _opening(u,k,guide)
			"tense": _time(u,k,guide)

static func _strip(u,id:String,data:Array,guide:bool) -> void:
	_frame(u,data[0],data[8 if guide else 7],guide)
	var k:=int(id[-1])-1
	var topic:=id.get_slice("-",1)
	var focus:int={"find":[0,2,2],"order":[1,1,0],"feel":[2,0,2],"refer":[1,0,0],"context":[0,2,1],"infer":[1,1,0],"sounds":[0,1,2],"links":[2,2,2]}.get(topic,[0,0,0])[k]
	for i in 3:
		var x:=106+i*204
		var hidden:=topic=="order" and i==focus and not guide
		var highlight:=guide and (focus==i or topic=="head")
		u.slab(Rect2(x-81,72,162,183),LEMON if highlight else [SKY,MINT,SKY][i],21,TEAL if highlight else PAPER,4 if highlight else 0)
		var picture:String="gap" if hidden else data[i+1]
		if guide and id=="e4-infer-2" and i>0: picture="map"
		if guide and id=="e4-infer-1" and i==1: picture="gust"
		_icon(u,picture,x,144)
		var caption:String=data[i+4]
		if guide and topic=="order" and i==focus: caption=["Then","Checks boots","Gate opens"][k]
		if guide and topic=="refer" and i==2:
			var target:=106+focus*204
			_line(u,target,265,x,265,TEAL,4)
			_line(u,x,265,x,252,TEAL,4)
			_triangle(u,target,249,target-10,265,target+10,265,TEAL)
		_text(u,caption,x-74,200,148,47,24)
		if i<2:
			if (topic=="order" and (k!=1 or i==1)) or (guide and topic in ["find","possess","feel","context","links"]):
				_arrow(u,x+102,155,-1 if topic=="links" and k!=1 else 1)
			else:
				for n in [-1,0,1]: _dot(u,x+102+n*9,155,3,TEAL)

static func _parts(u,data:Array,prefix:bool,guide:bool) -> void:
	_frame(u,"Build a word",data[5 if guide else 4],guide)
	var start:=2 if guide else 0
	var left:String=data[start]
	var right:String=data[start+1]
	var a:=PINK if prefix else BLUE
	var b:=BLUE if prefix else PINK
	for i in 2:
		var x:=100+i*235
		_text(u,("Prefix" if prefix else "Suffix") if (i==0)==prefix else "Base word",x,57,185,39,23)
		_pill(u,x,98,185,65,[a,b][i],15)
		_text(u,[left,right][i],x+6,98,173,65,41,PAPER)
	_text(u,"+",287,98,46,65,42)
	var width:float=u.BODY.get_string_size(left,0,-1,48).x
	var end:float=u.BODY.get_string_size(right,0,-1,48).x
	_pill(u,90,183,440,79,SKY)
	_text(u,left,308-(width+end)/2,184,width+4,76,48,a)
	_text(u,right,308+(width-end)/2,184,end+4,76,48,b)

static func _talk(u,data:Array,id:String,guide:bool) -> void:
	var cue:String={
		"e3-voice-1":"Which words can the other runners hear?",
		"e3-voice-2":"Only the words Ace says need speech marks.",
		"e3-voice-3":"Look for the words that name the speaker.",
		"e4-speech-1":"Which words form the question?",
		"e4-speech-2":"Find the words that introduce the speech.",
		"e4-speech-3":"Where does the speech change to narration?"
	}[id]
	_frame(u,"Speech and story",data[3] if guide else cue,guide)
	_robot(u,107,148,"happy" if "!" in data[1] else "robot")
	_text(u,data[0],32,207,150,49,32,INK,true)
	_triangle(u,156,162,226,118,233,152,LEMON if guide else SKY)
	_pill(u,200,73,380,102,LEMON if guide else SKY,36)
	var line:String=data[1]
	if guide:
		line="“"+line+("," if id=="e4-speech-3" else "")+"”"
	_text(u,line,210,74,360,100,36)
	_pill(u,200,192,380,65,MINT)
	_text(u,"Narrator",209,197,122,55,23,TEAL)
	_text(u,data[2]+("," if guide and id in ["e3-voice-1","e3-voice-2","e4-speech-2"] else ""),334,197,237,55,31)

static func _article(u,k:int,guide:bool) -> void:
	var clue:=["Orange starts with a vowel sound.","Blue starts with the sound of b.","Hour sounds like our. The h is silent."]
	_frame(u,"Listen to the start",clue[k] if guide else "Which word comes just after the gap?",guide)
	_pill(u,28,78,160,169,SKY,25)
	if k==1:
		u.draw_arc(Vector2(96,195),12,0,PI,15,INK,5,true)
		_line(u,108,98,108,123,INK,5)
		var canopy:=PackedVector2Array()
		for i in 33:
			canopy.append(Vector2(108,158)+Vector2.from_angle(PI+PI*i/32)*54)
		u.draw_colored_polygon(canopy,BLUE)
		for i in [-1,0,1]: _dot(u,108+i*36,158,18,SKY)
		_line(u,108,141,108,195,INK)
		for i in [-1,1]:
			_line(u,108,106,108+i*17,141,AQUA,3)
	else: _icon(u,"flag" if k==0 else "clock",108,164)
	_pill(u,210,120,88,84,LEMON)
	_text(u,"?",210,120,88,84,45,INK,true)
	var phrase:String=["orange flag","blue umbrella","hour"][k]
	_text(u,phrase,312,115,280,94,39)
	if guide:
		var length:float=u.BODY.get_string_size(phrase,0,-1,39).x
		var x:=452-minf(length,280)*.5
		_line(u,x,193,x+[25,22,75][k],193,PINK)

static func _double(u,k:int,guide:bool) -> void:
	var root:String=[["run","stop","admit"],["jog","clap","regret"]][1 if guide else 0][k]
	var suffix:String=["ing","ed","ed"][k]
	var first:=["Find the last consonant after a short vowel.","Look at the vowel and the last consonant.","Say ad-MIT. The last beat is stronger."]
	_frame(u,"Try the same pattern" if guide else "Adding an ending",("Say re-GRET. Double the final t." if k==2 else "Double the final letter. It still makes one sound.") if guide else first[k],guide)
	for i in 2:
		var x:=102+i*235
		_pill(u,x,76,181,70,BLUE if i==0 else TEAL)
		_text(u,root if i==0 else suffix,x,76,181,70,42,PAPER)
	_text(u,"+",278,75,64,70,44)
	var full:=root+(root[-1] if guide else "?")+suffix
	var start:=310-(full.length()*54-5)/2
	for i in full.length():
		var x:=start+i*54
		var emphasis:=i==root.length()-1 or i==root.length()
		_pill(u,x,179,49,69,LEMON if emphasis else (SKY if i<root.length() else MINT),10)
		_text(u,full[i],x,179,49,69,40,PINK if emphasis else INK)
	var joint:=start+(root.length()-1)*54
	_line(u,joint,256,joint+103,256,PINK)

static func _opening(u,k:int,guide:bool) -> void:
	var clues:=["After what?","Beyond what?","With what?"]
	_frame(u,["When?","Where?","How?"][k],clues[k] if guide else "Where does the opening phrase end?",guide)
	_icon(u,["clock","gate","happy"][k],310,122)
	var words:PackedStringArray=["After lunch we race.","Beyond the gate we rested.","With a grin Pip ran."][k].split(" ")
	var font_size:=32
	var lengths:Array[float]=[]
	var total:=0.0
	for word in words:
		var width:float=u.BODY.get_string_size(word,0,-1,font_size).x+24
		lengths.append(width)
		total+=width
	var x:=310-total/2
	for i in words.size():
		var lead:bool=i<[2,3,3][k]
		_pill(u,x+2,188,lengths[i]-4,67,LEMON if guide and lead else SKY,10)
		_text(u,words[i],x,188,lengths[i],67,font_size)
		x+=lengths[i]
		if guide and i==[1,2,2][k]:
			_line(u,x,180,x,263,PINK,4)

static func _time(u,k:int,guide:bool) -> void:
	var clues:=["The flag is with the team now.","Yesterday is over.","They arrived at dawn and are still here."]
	_frame(u,"Follow the timeline",clues[k] if guide else "Does the action connect to now?",guide)
	_icon(u,["flag","map","group"][k],150,125)
	if k==2: _icon(u,"group",488,125)
	else: _robot(u,488,125,"robot",TEAL)
	_line(u,71,193,545,193,INK,6)
	_triangle(u,559,193,535,179,535,207,INK)
	if guide:
		if k!=1:
			_line(u,150,193,483,193,TEAL,12)
			_arrow(u,318,133)
		else: u.draw_arc(Vector2(150,193),24,0,TAU,40,PINK,6,true)
	for i in 2:
		var x:=150+338*i
		_dot(u,x,193,13,BLUE if i==0 else TEAL)
		_text(u,["Earlier","Yesterday","Dawn"][k] if i==0 else "Now",x-93,216,186,49,28)

static func _fountain(u,guide:bool) -> void:
	_frame(u,"The fountain garden","Beside means next to something." if guide else "Where would you plant Ruby’s flag?",guide)
	_pill(u,25,72,570,184,SKY,20)
	_pill(u,25,212,570,44,GREEN,20)
	_line(u,474,217,474,141,BROWN,23)
	for i in [-1,1,0]: _dot(u,474+i*36,119+30*abs(i),42,TEAL if i else GREEN)
	for i in [-1,1]:
		u.draw_arc(Vector2(185+i*37,153),37,PI,TAU,32,AQUA,8,true)
		_line(u,185+i*74,153,185+i*74,190,AQUA,8)
	_line(u,185,196,185,143,BLUE,27)
	_pill(u,90,183,190,49,BLUE,22)
	_pill(u,85,179,200,19,AQUA,9)
	if guide: _flag(u,342,184,PINK)
	else:
		for x in [185,340,522]:
			_dot(u,x,178,21,LEMON)
			_text(u,"?",x-21,156,42,44,31,INK,true)

static func _position(u,k:int,guide:bool) -> void:
	var clues:=["Look below the seat.","Trace the path from bank to bank.","What is on each side of the note?"]
	_frame(u,["Find the shield","The river bridge","Hide the note"][k],clues[k] if guide else "Which word describes this position?",guide)
	_pill(u,30,72,560,186,MINT,20)
	match k:
		0:
			for x in [160,460]: _line(u,x,104,x,237,BROWN,22)
			_pill(u,114,90,392,35,ORANGE)
			_icon(u,"shield",310,189)
			if guide:
				_line(u,237,131,237,184,TEAL,8)
				_triangle(u,237,198,224,177,250,177,TEAL)
		1:
			_pill(u,200,72,220,186,AQUA,0)
			for x in [230,296,373]:
				_line(u,x,94,x,120,SKY,8)
				_line(u,x+13,211,x+13,241,SKY,8)
			_pill(u,129,130,362,72,BROWN)
			for i in 12: _pill(u,134+i*29,136,25,60,ORANGE,4)
			if guide:
				_line(u,100,166,520,166,INK,7)
				_triangle(u,530,166,505,152,505,180,INK)
		2:
			for x in [158,462]: _icon(u,"shield",x,165)
			_pill(u,276,127,68,76,LEMON,8)
			for j in 3: _line(u,287,145+j*17,329-j*3,145+j*17,BROWN,4)
			if guide:
				_arrow(u,239,164)
				_arrow(u,381,164,-1)

static func _meaning(u,k:int,guide:bool) -> void:
	_frame(u,["A tiny flag","A taut rope","A faint shape"][k],"How does the first picture differ from the second?" if guide else ["Could it fit inside a pocket?","Trace the rope between the posts.","Can you make out the fort in the mist?"][k],guide)
	for i in (2 if guide else 1):
		var x:=165+290*i if guide else 310
		var compare:=i==1
		_pill(u,x-134,74,268,185,SKY,24)
		match k:
			0:
				if compare: _flag(u,x,139,PINK)
				else:
					_line(u,x-9,155,x-9,122,INK,4)
					_triangle(u,x-7,122,x+20,132,x-7,143,PINK)
				_pill(u,x-55,154,110,66,BLUE,12)
				_triangle(u,x-55,210,x+55,210,x,238,BLUE)
				for j in 7: _line(u,x-48+j*14,166,x-39+j*14,166,SUN,4)
			1:
				for side in [-1,1]:
					_pill(u,x+side*94-10,109,20,118,BROWN,8)
					_dot(u,x+side*94,128,12,SUN)
				if compare:
					u.draw_arc(Vector2(x,128),94,0,PI,48,INK,8,true)
				else: _line(u,x-94,128,x+94,128,INK,8)
			2:
				_icon(u,"tower",x,164)
				if not compare:
					_pill(u,x-100,90,200,150,Color(SKY,.78),24)
					for j in 3: _pill(u,x-113+29*(j%2),135+j*36,191,17,Color(PAPER,.6),8)
