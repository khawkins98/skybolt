extends RefCounted
## Interactive models in the quiz's 620 × 350 drawing space.
## Positions, group boundaries and scales come from the same values as the working.

const INK := Color("0b2450")
const BLUE := Color("2368db")
const NAVY := Color("184ba6")
const TEAL := Color("07877b")
const DARK_TEAL := Color("00645e")
const GOLD := Color("ffce31")
const ORANGE := Color("f77840")
const BERRY := Color("b64274")
const PALE := Color("dfedff")
const LIGHT := Color("eff5ff")
const GREEN := Color("d2f3e7")
const EDGE := Color("97b7e5")
const WHITE := Color.WHITE
const CELLS := {
	"m3-groups":[[2,3],[3,3],[4,3]],
	"m3-array":[[5,4],[4,5],[5,6]],
	"m3-tables":[[5,4],[5,8],[6,8]],
	"m4-tables":[[6,7],[9,7],[12,8]]
}

static func _text(u, value: Variant, x: float, y: float, w: float, h: float, size := 26, colour := INK) -> void:
	u.txt(value,x,y,w,h,size,colour,u.TITLE,1,false)

static func _title(u, value: String) -> void:
	_text(u,value,24,12,572,43,32)

static func _note(u, value: String) -> void:
	u.slab(Rect2(36,285,548,50),LIGHT,16)
	_text(u,value,45,285,530,48,25,NAVY)

static func _line(u, a: Vector2, b: Vector2, colour := INK, width := 4.0) -> void:
	u.draw_line(a,b,colour,width,true)

static func _dot(u, at: Vector2, r: float, col: Color) -> void:
	u.draw_circle(at,r,col,true,-1,true)

static func _arrow(u, a: Vector2, b: Vector2, col := INK, width := 5.0) -> void:
	var direction := (b-a).normalized()
	var tip := b-direction*minf(16,a.distance_to(b)*0.45)
	var wing := direction.orthogonal()*(width+3)
	_line(u,a,tip,col,width)
	u.draw_colored_polygon(PackedVector2Array([b,tip+wing,tip-wing]),col)

static func _token(u, at: Vector2, radius: float, col: Color) -> void:
	_dot(u,at+Vector2(0,2),radius,col.darkened(.27))
	_dot(u,at,radius,col)
	_dot(u,at-Vector2(radius*.27,radius*.32),radius*.25,col.lightened(.55))

static func _fraction(u, x: float, y: float, top: Variant, bottom: int, col := INK) -> void:
	_text(u,top,x-37,y-47,74,43,36,col)
	_line(u,Vector2(x-30,y),Vector2(x+30,y),col,4)
	_text(u,bottom,x-37,y+1,74,43,36,col)

static func _bar(u, x: float, y: float, w: float, h: float, parts: int, filled: int, col := BLUE) -> void:
	# Dividers sit on exact fractions of the same whole, regardless of part count.
	u.draw_rect(Rect2(x,y,w,h),PALE)
	if filled > 0:
		u.draw_rect(Rect2(x,y,w*filled/parts,h),col)
	for k in range(1,parts):
		var dx := x+w*k/parts
		_line(u,Vector2(dx,y),Vector2(dx,y+h),INK,3)
	u.draw_rect(Rect2(x,y,w,h),INK,false,4,true)

static func actions_for(q: Dictionary) -> Array:
	var key: String = q.id.left(-2)
	var n := int(q.id[-1])-1
	var actions: Array = []
	if CELLS.has(key):
		actions = ["Count by rows","Group by columns"]
		if n==2 and key!="m3-array":
			actions = ["Group the counters","Compare the groups"]
	match key:
		"m3-shares","m3-half": actions = ["Share equally","Pick the groups"]
		"m4-fractions": actions = ["Mark the eighths","Group equal parts"] if n!=2 else ["Add three tenths","Make two equal parts"]
		"m4-link": actions = ["Group the parts","Join the pieces"]
		"m4-percent": actions = ["Show groups of 25","Compare hundredths"]
		"m4-decimals": actions = [["Split into hundredths"],["Compare hundredths"],["Split each pound","Collect a share"]][n]
		"m3-place","m4-place":
			actions = ["Show the values"]
			if key=="m4-place" and n==2: actions = ["Check hundreds","Check tens"]
		"m3-steps": actions = ["Show the jumps"]
		"m4-round": actions = ["Mark halfway","Compare the gaps"]
		"m3-change","m4-calcs": actions = ["Split the change","Follow the jumps"]
		"m3-coins": actions = ["Find the gap","Count up to the total"]
		"m3-clock","m4-time": actions = ["Trace the minutes"] if key=="m3-clock" or n==2 else ["Match the hours"]
		"m3-turns": actions = ["Trace the turn","Mark right angles"]
		"m3-scale": actions = ["Use the key"]
		"m4-grid": actions = ["Move across","Check the height"]
		"m4-measure": actions = ["Match the units"]
		"m4-shape": actions = ["Count the rows"] if n==0 else ["Trace the edge","Group equal sides"]
	actions.append("Reset")
	return actions

static func action_label(q: Dictionary, step: int) -> String:
	var actions := actions_for(q)
	return actions[step%actions.size()]

static func render(u, q: Dictionary, step: int) -> void:
	var key: String = q.id.left(-2)
	var n := int(q.id[-1])-1
	if CELLS.has(key):
		_array(u,key,n,step%3)
		return
	match key:
		"m3-shares","m3-half": _share(u,key,n,step%3)
		"m4-link","m4-fractions": _bars(u,key,n,step%3)
		"m4-percent": _percent(u,n,step%3)
		"m4-decimals": _decimals(u,n,step%(3 if n==2 else 2))
		"m3-place","m4-place": _place(u,key,n,step)
		"m3-steps": _steps(u,n,step%2)
		"m4-round": _rounding(u,n,step%3)
		"m3-change","m4-calcs": _calculation(u,key,n,step%3)
		"m3-coins": _money(u,n,step%3)
		"m3-clock","m4-time": _time(u,key,n,step%2)
		"m3-turns": _turn(u,n,step%3)
		"m3-scale": _scale(u,n,step%2)
		"m4-grid": _grid(u,n,step%3)
		"m4-measure": _measure(u,n,step%2)
		"m4-shape": _shape(u,n,step%(2 if n==0 else 3))
		_: push_error("Missing visual maths model for "+q.id)

static func _array(u, key: String, n: int, stage: int) -> void:
	var rows: int = CELLS[key][n][0]
	var cols: int = CELLS[key][n][1]
	var missing := n==2 and key!="m3-array"
	var unknown_size := missing and key=="m4-tables"
	var rotating := stage==2 and not missing
	var grouped := (not missing or stage>0) and not rotating
	var title := "%d groups of %d" % ([cols,rows] if rotating else [rows,cols])
	if missing:
		title = "%d groups make %d" % [rows,rows*cols] if unknown_size else "%d in packs of %d" % [rows*cols,cols]
	_title(u,title)
	var pitch_y := minf(75,210.0/rows)
	var pitch_x := minf(92,405.0/cols)
	var radius := minf(24,pitch_y*.345)
	var x0 := 310.0-cols*pitch_x*.5
	var y0 := 167.0-rows*pitch_y*.5
	if rotating:
		for c in cols:
			u.slab(Rect2(x0+c*pitch_x+3,y0,pitch_x-6,pitch_y*rows),GREEN,12)
	for row in rows:
		var y := y0+(row+.5)*pitch_y
		if grouped:
			u.slab(Rect2(x0,y-pitch_y*.5+1,cols*pitch_x,pitch_y-2),GREEN if stage==2 else PALE,mini(16,int(pitch_y*.4)))
		if stage==1 and not missing:
			_text(u,(row+1)*cols,x0+pitch_x*cols+6,y-16,70,32,mini(25,int(pitch_y)),NAVY)
		for col in cols:
			var x := x0+(col+.5)*pitch_x
			var colour := BLUE if stage<2 else TEAL
			if stage==1 and row%2: colour = NAVY
			if stage==2 and (col if rotating else row)%2: colour = DARK_TEAL
			if key=="m3-groups":
				var w := radius*1.35
				u.slab(Rect2(x-w/2,y-radius,w,2*radius),colour,6,INK,2)
				u.slab(Rect2(x-w*.25,y-radius-4,w*.5,5),INK,2)
				for k in 3:
					u.slab(Rect2(x-w*.32,y+radius*(k*.5-.65),w*.64,radius*.32),GOLD,2)
			elif key=="m3-tables" and n==0:
				_dot(u,Vector2(x,y),radius,INK)
				_dot(u,Vector2(x,y),radius*.64,colour)
				_dot(u,Vector2(x,y),radius*.28,GOLD)
			else:
				_token(u,Vector2(x,y),radius,colour)
	var note := "%d × %d = ?" % [rows,cols]
	if missing:
		note = "%d × ? = %d" % [rows,rows*cols] if unknown_size else "%d ÷ %d = ?" % [rows*cols,cols]
	if stage==1 and not missing:
		note = "Each new row adds %d more." % cols
	if rotating:
		note = "%d columns × %d in each" % [cols,rows]
	elif stage==2:
		note = "%d equal rows of %d" % [rows,cols]
	_note(u,note)

static func _share(u, key: String, n: int, stage: int) -> void:
	var total: int = [12,18,20][n] if key=="m3-half" else [14,16,16][n]
	var parts := 2 if key=="m3-half" or n==0 else 4
	var take := 3 if key=="m3-shares" and n==2 else 1
	var per := total/parts
	_title(u,"%d to share equally" % total)
	var cols := total/2 if stage==0 else 5 if per==10 else 3 if per in [6,9] else 2 if per==4 else 4
	var groups := 1 if stage==0 else parts
	var dx := 564.0/groups
	var spacing := minf(57,(dx-22)/cols)
	var rows := ceili(float(total/groups)/cols)
	for group in groups:
		var cx := 28.0+dx*(group+.5)
		var picked := stage==2 and group<take
		u.slab(Rect2(cx-dx*.5+4,73,dx-8,192),PALE if picked else LIGHT,15,BLUE if picked else EDGE,4 if picked else 2)
		for k in total/groups:
			var x := cx+(k%cols-(cols-1)*.5)*spacing
			var y := 167+(k/cols-(rows-1)*.5)*56.0
			_token(u,Vector2(x,y),minf(20,spacing*.36),BLUE if picked else TEAL if stage<2 else EDGE)
	_note(u,["Make %d equal groups."%parts,"Compare each group's size.","Count the blue counters in the selected boxes."][stage])

static func _bars(u, key: String, n: int, stage: int) -> void:
	var link := key=="m4-link"
	var adding := not link and n==2
	var parts: int = [4,6,8][n] if link else [2,4,10][n]
	var fill: int = [2,2,6][n] if link else (2 if stage==0 else 5) if adding else (1 if n==0 else 3)
	var target := parts/2 if link else 2 if adding else 8
	var filled := target*fill/parts
	_title(u,"Keep the whole the same size" if not adding else "Fill the tank in tenths")
	_bar(u,45,82,430,63,parts,fill)
	_fraction(u,538,114,fill,parts)
	if adding and stage>0:
		u.draw_rect(Rect2(45+2*43,82,3*43,63),TEAL)
		for i in range(2,6):
			_line(u,Vector2(45+43*i,82),Vector2(45+43*i,145),INK,3)
	_line(u,Vector2(45,161),Vector2(45,186),EDGE,3)
	_line(u,Vector2(475,161),Vector2(475,186),EDGE,3)
	if not adding or stage==2:
		_bar(u,45,202,430,63,target,filled if stage==2 else 0,TEAL)
		_fraction(u,538,234,filled if stage==2 else "?",target)
	else:
		_bar(u,45,202,430,63,10,3,TEAL)
		_text(u,"Added 3/10" if stage else "+ 3/10",486,198,122,71,29,TEAL)
	if stage>0 and not adding:
		var cut := 45+430.0*fill/parts
		_line(u,Vector2(cut,76),Vector2(cut,270),ORANGE,5)
		if link:
			var width := 430.0/target
			for i in target:
				u.draw_rect(Rect2(45+i*width,82,width,63),ORANGE,false,4,true)
	var note := "Can you line up the filled parts?"
	if adding:
		note = ["Add three more equal parts.","The 3 green tenths are now in the top bar.","The five filled parts make one of two halves."][stage]
	elif stage==1:
		note = "Each %s holds 2 pieces." % ["half","third","quarter"][n] if link else "How many eighths reach the line?"
	elif stage==2:
		note = "Same amount. Different size pieces."
	_note(u,note)

static func _percent(u, n: int, stage: int) -> void:
	var amount: int = [50,25,75][n]
	_title(u,"A whole made of 100 squares")
	for row in 10:
		for col in 10:
			var part := row/5*2+col/5
			var colour := BLUE if part<amount/25 else PALE
			if part<amount/25 and stage>0 and part%2: colour = TEAL
			u.draw_rect(Rect2(66+col*22,59+row*22,21,21),colour)
	if stage>0:
		for i in 4:
			var x := 66+(i%2)*110
			var y := 59+(i/2)*110
			u.draw_rect(Rect2(x,y,220/2,220/2),INK,false,3,true)
			if i<amount/25:
				_text(u,"25",x+19,y+27,72,56,35,WHITE)
	var top := ["50 out of 100","25 out of 100","3 of 4 equal parts"][n] as String
	_text(u,top,308,77,280,46,29)
	_arrow(u,Vector2(449,128),Vector2(449,169),ORANGE)
	if n==1:
		_fraction(u,449,225,1 if stage==2 else "?",4)
	else:
		_text(u,"%d%%"%amount if stage==2 else "? %",320,176,258,84,53,TEAL)
	_note(u,["Percent means out of 100.","Each big square has 5 rows of 5.","%d of 100 = %d quarters"%[amount,amount/25] if amount>25 else "25 of 100 = one quarter"][stage])

static func _decimals(u, n: int, stage: int) -> void:
	if n==0:
		_title(u,"Six tenths of a whole")
		for row in 10:
			u.draw_rect(Rect2(67,58+row*22,220,21),BLUE if row<6 else PALE)
			if stage:
				for col in range(1,10):
					_line(u,Vector2(67+22*col,58+row*22),Vector2(67+22*col,79+row*22),WHITE,1)
		_text(u,"0.6",339,78,212,66,57)
		_fraction(u,445,201,60 if stage else 6,100 if stage else 10,TEAL)
		_note(u,"Each tenth holds ten hundredths." if stage else "One strip is one tenth.")
	elif n==1:
		_title(u,"Compare the same metre")
		for i in 3:
			var y := 80+66*i
			var value: int = [75,8,80][i]
			var label: String = ["0.75 m","0.08 m","0.8 m"][i]
			_text(u,"%d cm"%value if stage else label,20,y,110,42)
			var col: Color = [BLUE,BERRY,TEAL][i]
			u.draw_rect(Rect2(141,y,435,42),PALE)
			u.draw_rect(Rect2(141,y,435*value*.01,42),col)
			for k in range(1,10):
				_line(u,Vector2(141+43.5*k,y),Vector2(141+43.5*k,y+42),WHITE,2)
		_note(u,"1 metre = 100 centimetres" if stage else "All three rulers start in the same place.")
	else:
		_title(u,"Share £3 between four teams")
		for i in 3:
			var x := 131+i*179
			if stage==0:
				_dot(u,Vector2(x,163),72,ORANGE)
				_dot(u,Vector2(x,160),70,GOLD)
				_text(u,"£1",x-55,107,110,107,48)
			else:
				for j in 4:
					var active := j==0 and stage==2
					var rect := Rect2(x-75,62+j*53,150,46)
					u.slab(rect,TEAL if active else PALE,10)
					_text(u,"25p",rect.position.x,rect.position.y,150,46,26,WHITE if active else INK)
		_note(u,["Each team gets part of every pound.","£1 = 100p. Four shares of 25p make £1.","One team gets 25p from each pound."][stage])

static func _place(u, key: String, n: int, step: int) -> void:
	var compare := key=="m4-place" and n==2
	var stage := step%(3 if compare else 2)
	var count := 3 if key=="m3-place" else 4
	var index := n if count==3 else n+3
	var width := 574.0/count
	var highlighted: int = [1,0,1,0,0,stage][index]
	var value: String = ["347","582","609","4218","3057",""][index]
	var values := ["6085","6508","6580"] if compare else [value]
	_title(u,"Compare from the left" if compare else "Place value")
	for i in count:
		var x := 23+i*width
		var active := i==highlighted
		u.slab(Rect2(x+4,62,width-8,207),GREEN if active else LIGHT,15,TEAL if active else EDGE,3 if active else 1)
		_text(u,["Thousands","Hundreds","Tens","Ones"][4-count+i],x+5,66,width-10,40,24,DARK_TEAL if active else NAVY)
		for j in values.size():
			var digit := int(values[j][i])
			var label := str(digit)
			if index==2 and active and stage==0: label = "?"
			if index==4 and active and stage==1:
				label = "3 + 1"
				digit += 1
			var y := 106+j*51
			if compare:
				u.slab(Rect2(x+12,y,width-24,46),TEAL if active else WHITE,8)
			_text(u,label,x+9,y,width-18,46 if compare else 58,37 if compare else 48,WHITE if compare and active else INK)
			if not compare:
				for k in digit:
					var px := x+width/2+(k%5-2)*22
					_token(u,Vector2(px,181+(k/5)*24),9,TEAL if active else BLUE)
				if stage:
					_text(u,digit*int(pow(10,count-i-1)),x+12,220,width-24,40,29,DARK_TEAL if active else NAVY)
	var note: String = ["Each counter in the marked column is worth 10.","Each counter in the marked column is worth 100.","What digit keeps an empty place?","A thousand is ten hundreds.","Add one counter in the thousands place.",["All three have six thousands.","Which scores also have five hundreds?","Now compare their tens."][stage]][index]
	_note(u,note)

static func _steps(u, n: int, stage: int) -> void:
	var start: int = [20,16,400][n]
	var jump: int = [4,8,-50][n]
	var unknown := 2 if n==1 else 3
	_title(u,"Equal jumps")
	for i in 4:
		var x := 85+150*i
		var missing := i==unknown
		if i<3:
			_arrow(u,Vector2(x+12,145),Vector2(x+138,145),TEAL)
			if stage:
				_text(u,"%+d"%jump,x+20,91,110,46,29,TEAL)
		_dot(u,Vector2(x,145),11,INK)
		u.slab(Rect2(x-51,173,102,76),GOLD if missing else PALE,16)
		_text(u,"?" if missing else str(start+i*jump),x-51,173,102,76,34)
	_note(u,"Count back in fifties." if n==2 else "Try counting on in %ds."%jump)

static func _rounding(u, n: int, stage: int) -> void:
	var left: int = [40,300,2000][n]
	var right: int = [50,400,3000][n]
	var value: int = [48,350,2436][n]
	var x := 69.0+482.0*(value-left)/(right-left)
	_title(u,"Which end is nearer?")
	_line(u,Vector2(69,176),Vector2(551,176),NAVY,6)
	for i in 11:
		var px := 69.0+48.2*i
		var dy := 20 if i%5==0 else 10
		_line(u,Vector2(px,176-dy),Vector2(px,176+dy),NAVY,4)
	for i in 3:
		if i==1 and not stage: continue
		_text(u,left+(right-left)*i/2,11+241*i,204,116,48,30,TEAL if i==1 else INK)
	_dot(u,Vector2(x,176),12,ORANGE)
	_line(u,Vector2(x,137),Vector2(x,168),ORANGE,4)
	u.slab(Rect2(x-60,76,120,59),GOLD,12)
	_text(u,value,x-60,76,120,59,31)
	if stage==2:
		_line(u,Vector2(69,176),Vector2(x-11,176),TEAL,8)
		_line(u,Vector2(x+11,176),Vector2(551,176),ORANGE,8)
	_note(u,"Find the halfway point." if stage==0 else "Exactly halfway? Round up to the higher end." if n==1 else "On which side of halfway is the marker?")

static func _calculation(u, key: String, n: int, stage: int) -> void:
	var index := n if key=="m3-change" else n+3
	var start: int = [124,185,168,1250,2000,1375][index]
	var changes: Array = [[10,10,10],[-10,-10,-10,-10],[2,30],[300,20],[-600,-50],[400,60,5]][index]
	var total := 0
	for v in changes: total += int(v)
	var subtract := total<0
	var missing := index==2
	_title(u,"%d + ? = 200"%start if missing else "%d %s %d = ?"%[start,"−" if subtract else "+",absi(total)])
	var count := changes.size() if stage else 1
	var sign_x := -1 if subtract else 1
	var stride := sign_x*468.0/count
	var base := 544 if subtract else 76
	var amount := start
	for j in range(count+1):
		var x := base+j*stride
		if j<count:
			var v := int(changes[j]) if stage else total
			_arrow(u,Vector2(x+sign_x*17,166),Vector2(x+stride-sign_x*17,166),BERRY if subtract else TEAL,6)
			_text(u,"+ ?" if missing and not stage else "%+d"%v,x+stride/2-55,91,110,55,31,BERRY if subtract else DARK_TEAL)
		_dot(u,Vector2(x,166),12,INK)
		var known := j==0 or (stage==2 and j<count) or (missing and j==count)
		u.slab(Rect2(x-52,188,104,64),PALE if known else GOLD,13)
		_text(u,str(amount) if known else "?",x-52,188,104,64,30)
		if j<count: amount += int(changes[j]) if stage else total
	_note(u,["Count on in tens.","Go back in tens.","Go to the next ten first.","Add the hundreds before the tens.","Subtract the hundreds before the tens.","Add hundreds, tens, then ones."][index])

static func _money(u, n: int, stage: int) -> void:
	var price: int = [30,72,65][n]
	var paid := 50 if n==0 else 100
	var split: int = [40,80,70][n]
	var x := 49.0+522.0*price/paid
	var gap := 49.0+522.0*split/paid
	_title(u,"How much comes back?")
	_text(u,"Paid 50p" if n==0 else "Paid £1  =  100p",145,64,330,49,32)
	_line(u,Vector2(49,120),Vector2(571,120),INK,4)
	u.draw_rect(Rect2(49,139,x-49,70),BLUE)
	u.draw_rect(Rect2(x,139,571-x,70),GOLD)
	if n==2:
		_line(u,Vector2(49+522*.45,139),Vector2(49+522*.45,209),WHITE)
		_text(u,"45p",49,139,235,70,30,WHITE)
		_text(u,"20p",284,139,104,70,30,WHITE)
	else:
		_text(u,"%dp"%price,49,139,x-49,70,30,WHITE)
	if stage:
		_line(u,Vector2(gap,139),Vector2(gap,209))
		_line(u,Vector2(gap,209),Vector2(gap,225),INK,3)
		_text(u,"%dp"%split,gap-44,225,88,44,26)
		if gap-x<47 and stage==2:
			_line(u,Vector2(x-31,241),Vector2((x+gap)*.5,191),INK,3)
			_text(u,"%dp"%(split-price),x-77,225,44,44,26)
		else:
			_text(u,"%dp"%(split-price) if stage==2 else "?",x,139,gap-x,70,26)
		_text(u,"%dp"%(paid-split) if stage==2 else "?",gap,139,571-gap,70,26)
	else:
		_text(u,"?",x,139,571-x,70,35)
		_text(u,"Change",x,216,571-x,47,25)
	_text(u,"Cost",49,216,x-49,47,25,NAVY)
	_note(u,["All the money is in one bar.","Count on from %dp to %dp."%[price,paid],"Join the two yellow amounts."][stage])

static func _clock(u, centre: Vector2, mins: int, elapsed: int) -> void:
	_dot(u,centre,103,INK)
	_dot(u,centre,97,WHITE)
	if elapsed>0:
		var start := -PI/2+TAU*(mins%60)/60.0
		u.draw_arc(centre,93,start,start+TAU*elapsed/60.0,66,ORANGE,9,true)
	for i in 12:
		var point := centre+Vector2.UP.rotated(i*TAU/12)*74
		_text(u,12 if i==0 else i,point.x-16,point.y-15,32,30,20)
	_line(u,centre,centre+Vector2.UP.rotated(mins*TAU/720)*41,INK,9)
	_line(u,centre,centre+Vector2.UP.rotated(mins*TAU/60)*63,BLUE,6)
	_dot(u,centre,7,TEAL)

static func _time(u, key: String, n: int, stage: int) -> void:
	if key=="m3-clock":
		var mins: int = [600,260,590][n]
		var elapsed := 15 if n==0 else 25
		_title(u,"Start and finish")
		_clock(u,Vector2(161,167),mins,elapsed if stage else 0)
		_arrow(u,Vector2(281,166),Vector2(339,166),TEAL)
		if n==0 and not stage:
			_dot(u,Vector2(459,167),101,PALE)
			_text(u,"?",375,88,168,158,73,NAVY)
		else:
			_clock(u,Vector2(459,167),mins+elapsed,0)
		_note(u,"Each jump between numbers is five minutes." if stage else "Watch the long blue hand.")
	elif n!=2:
		_title(u,"Afternoon hours")
		if n==0 and not stage:
			_dot(u,Vector2(162,167),101,PALE)
			_text(u,"?",78,88,168,158,73,NAVY)
		else:
			_clock(u,Vector2(162,167),990 if n==0 else 1065,0)
		_text(u,"24-hour time",311,56,255,36,23,NAVY)
		u.slab(Rect2(311,95,255,64),NAVY,12)
		_text(u,"16:30" if n==0 else "17:45" if stage else "?:45",311,95,255,64,39,WHITE)
		_text(u,"12-hour time",311,172,255,36,23,DARK_TEAL)
		u.slab(Rect2(311,210,255,61),TEAL,12)
		_text(u,"5:45 pm" if n==1 else "4:30 pm" if stage else "?:30 pm",311,210,255,61,37,WHITE)
		_note(u,"The minutes stay the same. Change the hour by 12.")
	else:
		_title(u,"Airship journey")
		for i in 4:
			var x := 76+156*i
			if i<3:
				_arrow(u,Vector2(x+16,164),Vector2(x+140,164),TEAL)
				_text(u,["15 min","60 min","10 min"][i] if stage else "?",x+18,95,120,54,27,DARK_TEAL)
			_dot(u,Vector2(x,164),12,INK)
			_text(u,["13:45","14:00","15:00","15:10"][i],x-62,181,124,62,31)
		_note(u,"Add the three lengths of time." if stage else "Count on to the next whole hour.")

static func _turn(u, n: int, stage: int) -> void:
	var centre := Vector2(310,169)
	_title(u,["A quarter turn","A half turn","Three right angles"][n])
	_dot(u,centre,100,PALE)
	for i in 4:
		var angle := i*PI/2.0
		var point := centre+Vector2.UP.rotated(angle)*93
		_line(u,centre,point,INK,3)
		u.draw_arc(centre,99,angle-PI/2,angle,33,BLUE if i<=n else EDGE,9,true)
		if i<=n and stage==2:
			var a := centre+Vector2.UP.rotated(angle)*28
			var b := centre+Vector2.RIGHT.rotated(angle)*28
			_line(u,a,a+b-centre,TEAL,4)
			_line(u,a+b-centre,b,TEAL,4)
		if i<=n and stage>0:
			var label := centre+Vector2.UP.rotated(angle+PI/4)*63
			_text(u,i+1,label.x-20,label.y-21,40,42,29,TEAL)
	var end_angle := (n+1)*PI/2
	_arrow(u,centre,centre+Vector2.UP*96,BLUE)
	_arrow(u,centre,centre+Vector2.UP.rotated(end_angle)*96,ORANGE)
	_dot(u,centre,9,INK)
	_text(u,"Start",130,63,142,46,26,NAVY)
	_text(u,"Finish",423 if n==0 else 375 if n==1 else 58,224 if n==1 else 144,140,46,26,BERRY)
	_note(u,"Four right angles make one full turn.")

static func _scale(u, n: int, stage: int) -> void:
	var value := 2 if n==0 else 5
	var unit: String = ["runners","flags","laps"][n]
	u.slab(Rect2(111,19,398,58),PALE,17)
	if n==1:
		u.slab(Rect2(146,32,32,32),BLUE,4)
	else:
		_token(u,Vector2(162,47),17,BLUE)
	_text(u,"=   %d %s"%[value,unit],186,20,283,54,30)
	if n==1:
		for i in 15:
			var x := 48+(i%5)*30+(i/5)*184
			var y := 158
			if stage and i%5==0:
				u.slab(Rect2(x-12,96,164,159),GREEN,12,TEAL,3)
				_text(u,"5 flags",x-5,196,151,45,24,DARK_TEAL)
			_line(u,Vector2(x,y-33),Vector2(x,y+30))
			u.draw_colored_polygon(PackedVector2Array([Vector2(x,y-32),Vector2(x+25,y-18),Vector2(x,y-4)]),BLUE)
		_note(u,"Each group needs one square." if stage else "Can you find groups of five?")
		return
	for row in (2 if n==2 else 1):
		var length := 6 if n==2 and row==0 else 4
		var y := 129+89*row if n==2 else 170
		var colour := BLUE if row==0 else BERRY
		_text(u,"Blue" if row==0 else "Red",22,y-25,98,50,27,colour)
		for j in length:
			var x := 161+j*75
			_token(u,Vector2(x,y),27,colour if not stage or n==0 or j>=4 else EDGE)
			if stage:
				_text(u,value,x-21,y-20,42,40,26,WHITE if n==0 or j>=4 else INK)
	_note(u,"Count only the unmatched dots." if n==2 else "Each dot stands for two runners.")

static func _measure(u, n: int, stage: int) -> void:
	var whole: int = [230,3000,1650][n]
	var unit := 100 if n==0 else 1000
	_title(u,["Flag rope","Trail length","Course distance"][n])
	var scale := 528.0/whole
	for i in ceili(whole/float(unit)):
		var value := mini(unit,whole-i*unit)
		var x := 46+scale*i*unit
		var width := scale*value
		var colour := TEAL if i%2 else BLUE
		if n==2 and i==1: colour = INK
		u.draw_rect(Rect2(x,129,width,81),colour)
		var caption := "1 m" if n==0 else "1 km"
		if stage or value!=unit: caption = str(value)+(" cm" if n==0 else " m")
		if n==2 and i==1: caption = "?"
		_text(u,caption,x+3,129,width-6,81,28,WHITE)
		for k in ceili(10.0*value/unit):
			var tick := x+scale*k*unit*.1
			_line(u,Vector2(tick,190),Vector2(tick,210),WHITE,2)
	_line(u,Vector2(46,114),Vector2(574,114),INK,3)
	_text(u,["2 m and 30 cm","3 km","1,650 m"][n],80,58,460,55,33)
	_note(u,"1 metre = 100 centimetres" if n==0 else "1 kilometre = 1,000 metres")

static func _shape(u, n: int, stage: int) -> void:
	_title(u,"Count the tiles inside" if n==0 else "Trace the outside edge")
	var w := 150 if n==0 else 208 if n==1 else 156
	var h := 200 if n==0 else 156
	var x := 310-w/2
	var y := 170-h/2
	u.draw_rect(Rect2(x,y,w,h),PALE)
	if n==0:
		for row in 4:
			for col in 3:
				var pos := Rect2(x+50*col,y+50*row,50,50)
				u.draw_rect(pos,TEAL if stage and row%2 else BLUE)
				u.draw_rect(pos,WHITE,false,3,true)
			if stage: _text(u,3*(row+1),x+w+18,y+row*50,70,50,28,TEAL)
		_note(u,"Each row has three tiles.")
		return
	var corners := [Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i+1)%4]
		var colour := TEAL if n==2 or i%2 else BLUE
		if stage:
			_arrow(u,a,b,colour,7)
		else:
			_line(u,a,b,colour,5)
		var centre := (a+b)*.5+(b-a).orthogonal().normalized()*(53 if i%2 else 20)
		if n==2 or i<2 or stage==2:
			_text(u,"?" if n==2 else "3 m" if i%2 else "4 m",centre.x-44,centre.y-20,88,40,26,colour)
	_text(u,"28 m around" if n==2 else "Perimeter",x+8,y+30,w-16,h-60,26)
	_note(u,"Share 28 m among four equal sides." if n==2 else "Opposite sides have the same length.")
	if stage==2 and n==2:
		_text(u,"28 ÷ 4",x+10,y+95,w-20,50,31,DARK_TEAL)

static func _grid(u, n: int, stage: int) -> void:
	var start: Vector2 = [Vector2(0,0),Vector2(2,3),Vector2(5,6)][n]
	var end: Vector2 = [Vector2(3,4),Vector2(6,3),Vector2(3,7)][n]
	var corner := Vector2(end.x,start.y)
	var origin := Vector2(185,268)
	var unit := Vector2(30,-30)
	for k in range(9):
		var x := origin.x+unit.x*k
		var y := origin.y+unit.y*k
		_line(u,Vector2(x,28),Vector2(x,268),EDGE if k else INK,2 if k else 4)
		_line(u,Vector2(185,y),Vector2(425,y),EDGE if k else INK,2 if k else 4)
		_text(u,k,x-14,270,28,26,20)
		if k: _text(u,k,145,y-14,30,28,20)
	var at := origin+unit*start
	var middle := origin+unit*corner
	var dest := origin+unit*end
	if stage>0: _arrow(u,at,middle,TEAL)
	if stage>1 and middle!=dest: _arrow(u,middle,dest,BERRY)
	_dot(u,at,9,BLUE)
	if n==2 or stage==2:
		_dot(u,dest,9,INK)
		_line(u,dest,dest+Vector2(0,-29),INK,3)
		u.draw_colored_polygon(PackedVector2Array([dest+Vector2(0,-29),dest+Vector2(26,-20),dest+Vector2(0,-11)]),ORANGE)
	_note_grid(u,69,"Start",BLUE,start)
	if n==2: _note_grid(u,539,"Finish",BERRY,end)
	else: _text(u,"?",482,121,96,88,57,TEAL)
	_text(u,"Move right. Stay at the same height." if n==1 else "Move across first, then up.",43,296,534,42,24,NAVY)

static func _note_grid(u, x: int, label: String, colour: Color, point: Vector2) -> void:
	_text(u,label,x-51,112,102,38,25,colour)
	_text(u,"(%d, %d)"%[point.x,point.y],x-53,153,106,46,30)
