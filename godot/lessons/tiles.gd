extends RefCounted

## Each grapheme gets one box, including sh, oa and igh. The drawing is
## always the target. The text below changes as the player tests a sound.
const INK := Color("102b58")
const SKY := Color("d3f0ff")
const BLUE := Color("2066d9")
const TEAL := Color("087f82")
const SUN := Color("ffcd31")
const RED := Color("fa5645")
const MILK := Color("fffdf1")
const GREEN := Color("2fbd9a")

static func box(index: int) -> Rect2:
	return Rect2(95+147*index,202,136,85)

static func _dot(u, x, y, radius, colour):
	u.draw_circle(Vector2(x,y),radius,colour,true,-1,true)

static func _line(u, x, y, a, b, colour, weight):
	u.draw_line(Vector2(x,y),Vector2(a,b),colour,weight,true)

static func _water(u, ship: bool):
	_dot(u,125,67,30,SUN)
	for x in [206,464]:
		u.slab(Rect2(x,61,72,17),Color.WHITE,9)
		_dot(u,x+28,59,18,Color.WHITE)
	u.slab(Rect2(41,144,538,34),Color("64d3fa"),17)
	if ship:
		for x in [254,308]:
			u.slab(Rect2(x,44,38,53),RED,6,INK,4)
			u.slab(Rect2(x,39,38,15),INK,4)
		u.slab(Rect2(218,74,183,63),MILK,9,INK,5)
		for x in range(238,396,28):
			u.slab(Rect2(x,86,17,14),BLUE,4)
	else:
		_line(u,308,27,308,133,INK,7)
		u.draw_colored_polygon([Vector2(319,35),Vector2(395,107),Vector2(319,107)],RED)
		u.draw_colored_polygon([Vector2(297,45),Vector2(297,107),Vector2(235,107)],Color.WHITE)
	var d := 140 if ship else 104
	u.draw_colored_polygon([Vector2(310-d,115),Vector2(310+d,115),Vector2(276+d,159),Vector2(344-d,159)],INK)
	_line(u,315-d,117,305+d,117,SUN,7)
	for i in range(-2,3):
		_dot(u,310+i*32,136,6,Color.WHITE)
	for x in [160,284,390]:
		u.slab(Rect2(x,155,64,7),Color.WHITE,4)

static func _bug(u):
	u.slab(Rect2(91,118,438,53),Color("a6e8aa"),26)
	for d in [-1,1]:
		for i in 3:
			var x = 310+d*47
			var y = 93+i*28
			_line(u,x,y,x+d*27,y-5,INK,6)
			_line(u,x+d*27,y-5,x+d*38,y+5,INK,6)
		_line(u,310+d*14,53,310+d*38,26,INK,5)
		_dot(u,310+d*38,26,7,INK)
	_dot(u,310,69,39,INK)
	_dot(u,310,118,60,INK)
	_dot(u,310,118,55,RED)
	_line(u,310,74,310,174,INK,6)
	for d in [-1,1]:
		_dot(u,310+d*15,54,10,Color.WHITE)
		_dot(u,310+d*14,54,5,INK)
		_dot(u,310+d*26,103,10,INK)
		_dot(u,310+d*20,144,12,INK)
		_dot(u,310+d*43,124,6,INK)

static func _hat(u):
	u.slab(Rect2(226,80,168,95),TEAL,30,INK,6)
	u.slab(Rect2(244,101,132,57),INK,19)
	for x in [281,339]:
		u.slab(Rect2(x,118,11,26),u.CYAN,5)
	_dot(u,309,41,20,SUN)
	u.slab(Rect2(218,42,183,71),RED,28,INK,6)
	u.slab(Rect2(190,83,239,30),SUN,13,INK,5)
	for x in range(218,415,22):
		_line(u,x,90,x-5,105,Color("ed852e"),5)

static func _light(u):
	for i in 12:
		var ray := Vector2.from_angle(PI*i/6.0)
		if ray.y < 0.8:
			u.draw_line(Vector2(310,86)+ray*63,Vector2(310,86)+ray*78,SUN,7,true)
	_dot(u,310,86,55,INK)
	_dot(u,310,86,50,SUN)
	u.slab(Rect2(282,110,56,55),INK,10)
	for x in [291,329]:
		_line(u,x,83,310,133,MILK,6)
	_dot(u,291,65,11,MILK)
	for y in [136,150]:
		u.slab(Rect2(290,y,40,7),SKY,3)
	u.slab(Rect2(299,164,22,9),INK,4)

static func _shop(u):
	u.slab(Rect2(194,50,232,125),MILK,8,INK,5)
	u.slab(Rect2(214,87,68,88),BLUE,8,INK,4)
	_dot(u,267,130,6,SUN)
	u.slab(Rect2(298,88,111,63),SKY,5,INK,5)
	for x in range(320,400,32):
		u.slab(Rect2(x-3,105,10,16),GREEN,4)
		_dot(u,x,129,13,RED)
	for i in 9:
		u.slab(Rect2(179+i*29,32,30,47),RED if i%2==0 else Color.WHITE,9)
	u.slab(Rect2(179,26,262,13),INK,6)
	u.slab(Rect2(168,167,284,10),INK,5)

static func render(u, j):
	var q = j.question
	var slot: int = j.task.preview
	u.slab(Rect2(19,12,582,175),Color("194682") if q.target=="light" else SKY,16)
	match q.target:
		"boat","ship": _water(u,q.target=="ship")
		"bug": _bug(u)
		"hat": _hat(u)
		"shop": _shop(u)
		"light": _light(u)
	for i in q.tiles.size():
		var r := box(i)
		var gap: bool = q.tiles[i]=="_"
		var letters: String = q.tiles[i]
		var fill := Color("edf4ff")
		if gap:
			letters = "?" if slot<0 else q.choices[j.task.order[slot]]
			fill = Color("fff1a7") if slot<0 else Color("b0f4e3")
			if u.g.drag_slot>=0 and u.drop_zone().grow(20).has_point(u.g.drag_at):
				fill = u.CYAN
		u.slab(r,fill,17,TEAL if gap else Color("a6c5e9"),5 if gap else 3)
		u.txt(letters,r.position.x+5,r.position.y-2,r.size.x-10,r.size.y,56,INK,u.BODY,1,false)
	if slot<0:
		u.txt("One sound in each box",24,293,572,48,25,INK,u.TITLE,1,false)
	else:
		u.txt(j.word_for(slot),24,289,572,55,37,TEAL,u.BODY,1,false)
