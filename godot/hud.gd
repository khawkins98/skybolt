extends RefCounted

const Mode = preload("mode.gd")
const INK := Color("061944ed")
const HUD_BLUE := Color("1464d9")
const AHEAD := Color("ffdd3d")

static func render(u):
	var game = u.g
	var spec: Dictionary = Mode.of(game.mode)
	var m = game.sim
	var p = m.player
	var position: Vector3 = p.pos
	var track = game.track
	var area = track.zone_at(position.z)
	var carrier = m.carrier(1)
	var opponent = m.carrier(-1)
	var target = Vector3(0,0,-track.base_z)
	var goal = "Take the red flag"
	if game.exploring:
		var next = mini(game.active_zone+1,track.zones.size()-1)
		target = track.ground(0,track.zones[next].z)
		goal = "Explore • "+str(game.travel_seen.size())+" of "+str(track.zones.size())+" discovered"
		if game.travel_seen.size() == track.zones.size():
			goal = "All districts found!   Esc to finish"
		u.slab(Rect2(551,24,338,59),INK,19)
		u.txt("Free roam",555,24,330,55,32,u.GOLD)
	else:
		match game.mode:
			"flag":
				if p.carry:
					goal = "Return to blue base!"
					target.z = track.base_z
				elif carrier:
					goal = ("Meet "+carrier.name+" for a hand-off") if carrier.pos.z < -track.base_z * 0.35 else ("Guard "+carrier.name+"!")
					target = carrier.pos
				elif opponent and p.pos.distance_to(opponent.pos)<110:
					goal = "Tag "+opponent.name+" to save our flag!"
					target = opponent.pos
				u.slab(Rect2(541,24,358,64),INK,20)
				u.slab(Rect2(545,27,146,56),HUD_BLUE,16)
				u.slab(Rect2(749,27,146,56),u.RED,16)
				u.txt("Blue    "+str(m.blue),551,29,133,50,31)
				u.txt("VS",694,25,52,61,24,u.GOLD)
				u.txt(str(m.red)+"    Red",749,28,144,52,31)
			"run":
				target.z = -minf(track.race_length,(m.checkpoint+1)*track.checkpoint_spacing)
				goal = "Next checkpoint" if m.checkpoint<17 else "Finish line!"
				u.slab(Rect2(513,22,414,62),INK,20)
				u.sprite(1,519,26,54)
				u.progress(-position.z/track.race_length,585,43,222,21,u.GREEN)
				u.txt("%d / 18"%[m.checkpoint+1],819,27,94,49,22)
				var gap := INF
				var closest_giant := false
				for behind_only in [true, false]:
					for a in m.runners:
						if a.zombie and a.flung <= 0.0 and (not behind_only or a.pos.z >= position.z - 2.0):
							var d := position.distance_to(a.pos)
							if d < gap:
								gap = d
								closest_giant = a.giant
					if gap < INF:
						break
				if game.rear_view:
					u.slab(Rect2(1164,20,251,144),INK,8)
					u.draw_texture_rect(game.rear_view.get_texture(),Rect2(1168,24,243,136),false)
				u.slab(Rect2(1184,141,212,43),INK,22)
				var z_label := "Zombies   Blasted!" if gap == INF else ("%s   %d m" % ["Big Zombie" if closest_giant else "Zombies", roundi(gap)])
				var z_col: Color = u.RED if (closest_giant and gap <= 15.0) else (u.GREEN if (gap == INF or gap > 10.0) else u.GOLD)
				u.txt(z_label,1192,141,196,43,19,z_col)
				var tier: int = m.zone_tier(position.z)
				u.slab(Rect2(1176,189,228,34),INK,15)
				u.txt("Tier %d • %s" % [tier + 1, m.TIER_NAMES[tier]],1184,189,212,34,17,u.PALE if tier < 2 else u.GOLD)
			_:
				push_error("Unknown Skybolt mode: " + game.mode)
	var delta = target-position
	var heading = atan2(delta.x,-delta.z)-game.view
	var dist = roundi(Vector2(delta.x,delta.z).length())
	var title = goal if game.exploring else goal+"    •    "+str(dist)+" m"
	u.slab(Rect2(514,97,412,46),INK,22)
	u.txt(title,526,98,388,43,23)
	if not game.exploring:
		var dot = Vector2(720,165)
		u.draw_circle(dot,17,INK)
		var points = PackedVector2Array()
		for v in [Vector2(0,-12),Vector2(10,9),Vector2(0,5),Vector2(-10,9)]:
			points.append(dot+v.rotated(heading))
		u.draw_colored_polygon(points,AHEAD)
	u.slab(Rect2(25,23,292,64),INK,18)
	u.txt(area,38,27,267,36,26)
	var amount := 0.0
	match game.mode:
		"flag":
			amount = (track.base_z-position.z)/(2*track.base_z)
		"run":
			amount = -position.z/track.race_length
		_:
			push_error("Unknown Skybolt mode: " + game.mode)
	u.progress(amount,47,63,248,13,u.REGION_COLORS[track.zone_kind(position.z)])
	u.slab(Rect2(26,99,292,47),INK,21)
	u.sprite(3,27,98,48)
	u.txt("Bank %d    •    Run +%d" % [game.prefs.coins,m.coins],79,99,226,46,21)
	if not game.exploring and game.mode == "run":
		var a_tier: int = clampi(int(p.armor_tier), 0, u.Kit.ARMOR_TIERS.size() - 1)
		var t_spec: Dictionary = u.Kit.ARMOR_TIERS[a_tier]
		var max_plates: int = int(t_spec.plates)
		var border_col: Color = Color("ff6b2b") if a_tier == 4 else (t_spec.trim if a_tier > 0 else INK)
		var bg_col: Color = Color("2b1b3deb") if a_tier == 4 else INK
		u.slab(Rect2(26,154,292,48),bg_col,16,border_col,2)
		var label_col: Color = Color("ff9f66") if a_tier == 4 else (t_spec.trim if a_tier > 0 else u.PALE)
		var label_txt: String = t_spec.name if a_tier > 0 else "Armor: Recruit"
		u.txt(label_txt,38,154,180,48,18,label_col,u.TITLE,0)
		for pip in 4:
			var px := 228.0 + float(pip) * 20.0
			var active_pip := pip < int(p.armor_plates)
			var valid_pip := pip < max_plates
			var pip_col: Color = (Color("ff6b2b") if a_tier == 4 else t_spec.trim) if active_pip else (Color("ffffff35") if valid_pip else Color("ffffff12"))
			u.draw_circle(Vector2(px, 178.0), 6.5 if active_pip else 5.5, pip_col)
			if valid_pip:
				u.draw_arc(Vector2(px, 178.0), 6.5, 0, TAU, 12, border_col if active_pip else Color("ffffff45"), 1.5)
	if not game.exploring and game.mode == "flag":
		var on_blue: bool = position.z >= 0.0
		u.slab(Rect2(26,154,292,38),INK if on_blue else Color("561224eb"),16,u.CYAN if on_blue else u.RED,2)
		u.txt("Blue Turf  •  Safe" if on_blue else "Red Turf  •  Danger!",36,154,272,38,19,u.CYAN if on_blue else Color("ff8096"))
		if p.cloak > 0.0:
			u.slab(Rect2(26,200,292,42),Color("35176eeb"),16,u.CYAN,2)
			u.txt("CLOAKED  •  %ds" % ceili(p.cloak),36,200,272,42,20,u.CYAN)
		elif p.spotted > 0.0:
			u.slab(Rect2(26,200,292,42),Color("691326eb"),16,u.GOLD,2)
			u.txt("SPOTTED!  Hide or blast!",36,200,272,42,19,u.GOLD)
		elif p.hidden:
			u.slab(Rect2(26,200,292,42),Color("0d523deb"),16,u.GREEN,2)
			u.txt("HIDDEN IN BUSH",36,200,272,42,20,u.GREEN)
		elif p.crouch:
			u.slab(Rect2(26,200,292,42),Color("0d474feb"),16,u.CYAN,2)
			u.txt("SNEAKING",36,200,272,42,20,u.PALE)
	if game.exploring or spec.has_minimap:
		minimap(u)
	nameplates(u)
	if game.prefs.first:
		u.draw_circle(Vector2(720,405),4,INK)
		u.draw_circle(Vector2(720,405),2.5,u.WHITE)
	if not game.started:
		u.slab(Rect2(429,629,582,87),INK,25)
		u.txt("W A S D    Move to start     •     Mouse    Look",437,636,566,40,25)
		var intro: String = "Find every district. Use Esc to bank your coins." if game.exploring else spec.intro_hint
		u.txt(intro,447,674,546,30,19,u.PALE,u.BODY)
	elif game.announce_left>0:
		u.slab(Rect2(453,202,534,48),INK,21)
		u.txt(game.announcement,470,202,500,47,24,u.GOLD)
	elif not game.exploring and game.mode == "run" and absf(angle_difference(game.view, 0.0)) > 2.0:
		u.slab(Rect2(453,202,534,48),INK,21,u.GOLD,2)
		u.txt("Facing backward! Press Q to face forward",470,202,500,47,22,u.GOLD)
	if p.knocked_out:
		u.slab(Rect2(400,262,640,56),Color("633800eb"),18,u.GOLD,3)
		u.txt("Caught in Sky Jail! Solve 1 puzzle to break free!",416,262,608,56,24,u.GOLD)
	elif not game.exploring and game.mode == "run" and p.armor_clad > 0.0 and p.armor_tier > 0:
		var clad_tier: int = clampi(int(p.armor_tier), 0, u.Kit.ARMOR_TIERS.size() - 1)
		var clad_spec: Dictionary = u.Kit.ARMOR_TIERS[clad_tier]
		var clad_border: Color = Color("ff6b2b") if clad_tier == 4 else clad_spec.trim
		var clad_bg: Color = Color("2b1b3df0") if clad_tier == 4 else Color("0d224aeb")
		u.slab(Rect2(470,256,500,56),clad_bg,18,clad_border,3)
		var clad_txt: String = str(clad_spec.name).to_upper() + "!"
		u.txt(clad_txt,488,256,356,56,25,clad_border,u.TITLE,0)
		for pip in 4:
			var cpx := 870.0 + float(pip) * 24.0
			var c_active := pip < int(p.armor_plates)
			var c_valid := pip < int(clad_spec.plates)
			var c_col: Color = clad_border if c_active else (Color("ffffff38") if c_valid else Color("ffffff12"))
			u.draw_circle(Vector2(cpx, 284.0), 8.0 if c_active else 6.5, c_col)
			if c_valid:
				u.draw_arc(Vector2(cpx, 284.0), 8.0, 0, TAU, 12, clad_border if c_active else Color("ffffff50"), 1.6)
	if not game.exploring and game.mode == "run":
		var jailed_ids: Array[int] = []
		var jailed_list: Array[String] = []
		for i in range(1, mini(4, m.runners.size())):
			if m.runners[i].knocked_out:
				jailed_ids.append(i)
				jailed_list.append(m.runners[i].name)
		if not jailed_list.is_empty():
			u.slab(Rect2(26,652,480,62),Color("633800eb"),16,u.GOLD,2)
			for idx in jailed_ids.size():
				u.runner_avatar(58 + idx * 50, 683, 46.0, jailed_ids[idx], true)
			var tx: float = 38.0 + float(jailed_ids.size()) * 50.0 + 6.0
			u.txt("Sky Jail: %s" % ", ".join(jailed_list), tx, 659, 496.0 - tx, 24, 18, u.GOLD, u.TITLE, 0)
			u.txt("Grab a Book, Key, or press E to free!", tx, 685, 496.0 - tx, 22, 15, u.WHITE, u.BODY, 0)
	u.slab(Rect2(26,726,229,56),Color("5435bb"),18,u.NAVY,3)
	u.keycap("E",41,739,41)
	u.txt("Classroom",92,731,149,45,25)
	var x := 270
	for k in game.journal.POWERS:
		if m.boosts[k]>0:
			u.slab(Rect2(x,732,155,44),INK,15)
			u.txt(game.journal.POWERS[k]+" %ds"%ceili(m.boosts[k]),x+6,731,143,45,21,u.POWER_COLORS[k])
			x+=160
	if p.sword > 0:
		var sw_col: Color = Color("ff8c42") if int(p.armor_tier) == 4 else u.CYAN
		u.slab(Rect2(x,732,142,44),INK,15,sw_col,2)
		u.txt("Sword %ds" % ceili(p.sword),x+6,731,130,45,20,sw_col)
		x+=147
	if p.pickaxe > 0:
		u.slab(Rect2(x,732,150,44),INK,15,u.GOLD,2)
		u.txt("Pickaxe %ds" % ceili(p.pickaxe),x+6,731,138,45,20,u.GOLD)
		x+=155
	if p.cloak > 0:
		u.slab(Rect2(x,732,140,44),INK,15)
		u.txt("Cloak %ds" % ceili(p.cloak),x+6,731,128,45,20,u.CYAN)
		x+=145
	if p.magnet > 0:
		u.slab(Rect2(x,732,155,44),INK,15)
		u.txt("Magnet %ds" % ceili(p.magnet),x+6,731,143,45,20,u.GREEN)
		x+=160
	if p.rush > 0:
		u.slab(Rect2(x,732,140,44),INK,15,u.GOLD,2)
		u.txt("Turbo %ds" % ceili(p.rush),x+6,731,128,45,20,u.GOLD)
		x+=145
	if game.mode == "flag" and not game.exploring:
		var ctf_hints = [["LMB/F","Blast",68],["Shift","Dash",56],["C","Sneak",32],["Space","Jump",64],["M","Map",34]]
		x = 672
		u.slab(Rect2(x,727,744,55),INK,19)
		for pair in ctf_hints:
			x+=10
			u.keycap(pair[0],x,740,pair[2])
			x+=pair[2]+6
			var ready: bool = (pair[1] != "Blast" or p.fire_cd <= 0.0) and (pair[1] != "Dash" or p.cooldown <= 0.0)
			u.txt(pair[1],x,733,66,44,20,u.WHITE if ready else Color("829bc1"),u.TITLE,0)
			x+=62
	else:
		var has_tool: bool = p.sword > 0.0 or p.pickaxe > 0.0
		var hints = ([["LMB/F","Swing",68],["Space","Jump",76],["Shift","Dash",65],["V","View",38],["M","Map",38],["Esc","Pause",51]] if has_tool else [["Space","Jump",76],["Shift","Dash",65],["V","View",38],["M","Map",38],["Esc","Pause",51]])
		x = 634 if has_tool else 766
		u.slab(Rect2(x,727,782 if has_tool else 650,55),INK,19)
		for pair in hints:
			x+=10
			u.keycap(pair[0],x,740,pair[2])
			x+=pair[2]+6
			var hint_col: Color = (Color("ff8c42") if int(p.armor_tier) == 4 else (u.CYAN if p.sword > 0.0 else u.GOLD)) if pair[1] == "Swing" else (u.WHITE if pair[1]!="Dash" or p.cooldown<=0.0 else Color("829bc1"))
			u.txt(pair[1],x,733,60,44,21 if not has_tool else 19,hint_col,u.TITLE,0)
			x+=56

static func nameplates(u):
	var game = u.g
	for a in game.sim.runners:
		if a.id==0 or a.zombie or a.knocked_out:
			continue
		var point = a.pos+Vector3.UP*2.7
		var distance = game.camera.position.distance_to(point)
		if distance < 3 or distance > 59.0 or game.camera.is_position_behind(point):
			continue
		if a.side != 1 and (a.cloak > 0.0 or (a.hidden and distance > 10.0)):
			continue
		var screen = game.camera.unproject_position(point)-u.margin
		if screen.y<175 or screen.y>706 or abs(screen.x-720)>630:
			continue
		var x = screen.x-40
		var y = screen.y-30
		u.slab(Rect2(x,y,80,30),HUD_BLUE if a.side==1 else u.RED,10,AHEAD if a.carry else INK,2)
		u.txt(a.name,x+3,y,74,30,18)
		if a.side == -1:
			if a.stun > 0.0:
				u.slab(Rect2(x + 8, y - 28, 64, 24), Color("5e4000eb"), 9, u.GOLD, 2)
				u.txt("STUN", x + 8, y - 28, 64, 24, 15, u.GOLD)
			elif a.alert >= 0.9:
				u.draw_circle(Vector2(screen.x, y - 16), 13, u.RED)
				u.draw_arc(Vector2(screen.x, y - 16), 13, 0, TAU, 16, u.GOLD, 2.0)
				u.txt("!", screen.x - 10, y - 29, 20, 26, 20, u.GOLD)
			elif a.alert >= 0.4:
				u.draw_circle(Vector2(screen.x, y - 16), 13, Color("664c00eb"))
				u.draw_arc(Vector2(screen.x, y - 16), 13, 0, TAU, 16, u.GOLD, 2.0)
				u.txt("?", screen.x - 10, y - 29, 20, 26, 20, u.GOLD)

static func minimap(u):
	var game = u.g
	var p = game.sim.player
	var track = game.track
	var center = Vector2(1310,126)
	var box = Rect2(center-Vector2(91,91),Vector2(182,182))
	u.slab(box.grow(9),INK,16)
	for surface in track.surfaces:
		if abs(surface.z-p.pos.z)>170: continue
		var size = Vector2(surface.w,surface.d)*1.45
		var origin = center + (Vector2(surface.x,surface.z)-p.flat())*1.45
		var rect = Rect2(origin-size/2,size).intersection(box)
		if rect.has_area():
			u.draw_rect(rect,Color("d4a36a") if surface.kind=="bridge" else Color("347d7b"))
	var mid_y: float = center.y + (0.0 - p.pos.z) * 1.45
	if game.mode == "flag" and mid_y >= box.position.y and mid_y <= box.end.y:
		u.draw_line(Vector2(box.position.x, mid_y), Vector2(box.end.x, mid_y), Color("ffffff90"), 2.0)
	var start_bin := floori((p.pos.z - 80.0) / 8.0)
	var end_bin := floori((p.pos.z + 80.0) / 8.0)
	for bin in range(start_bin, end_bin + 1):
		for b in track.around(bin * 8.0):
			if maxi(start_bin, floori((float(b.z) - float(b.d) * 0.5 - 0.5) / 8.0)) != bin:
				continue
			if absf(b.z-p.pos.z)>80: continue
			var dim = Vector2(b.w,b.d)*1.45
			var mid = center+(Vector2(b.x,b.z)-p.flat())*1.45
			var r = Rect2(mid-dim/2,dim).intersection(box)
			if r.has_area(): u.draw_rect(r,Color("234357") if b.h>2 else Color("dcb86a"))
		for pad in track.pads_near(bin * 8.0):
			if maxi(start_bin, floori((float(pad.z) - track.PAD_RADIUS) / 8.0)) != bin:
				continue
			var pt = center+(Vector2(pad.x,pad.z)-p.flat())*1.45
			if box.has_point(pt):
				u.draw_circle(pt,4,u.GOLD if pad.kind=="speed" else u.GREEN if pad.kind=="jump" else Color("b085ff"))
		for bush in track.bushes_near(bin * 8.0):
			if maxi(start_bin, floori((float(bush.z) - float(bush.r) - 1.0) / 8.0)) != bin:
				continue
			var bp = center+(Vector2(float(bush.x),float(bush.z))-p.flat())*1.45
			if box.has_point(bp):
				u.draw_circle(bp,3.5,Color("2df09c"))
	for item_entry in game.sim.items:
		if item_entry.taken:
			continue
		var ipos: Vector3 = item_entry.pos
		if absf(ipos.z - p.pos.z) > 80.0:
			continue
		var ip = center + (Vector2(ipos.x, ipos.z) - p.flat()) * 1.45
		if box.has_point(ip):
			var col: Color = Color("a26bff") if item_entry.kind == "cloak" else (u.GOLD if item_entry.kind == "shockwave" else Color("ff9f15"))
			u.draw_circle(ip, 3.8, col)
	for a in game.sim.runners:
		if a.id==0: continue
		if a.side != 1 and (a.cloak > 0.0 or (a.hidden and not a.carry)):
			continue
		var spot = center+(a.flat()-p.flat())*1.45
		if box.has_point(spot):
			u.draw_circle(spot,7,AHEAD if a.carry else INK)
			u.draw_circle(spot,5,u.CYAN if a.side==1 else Color("ff6278"))
	var pts = PackedVector2Array()
	for v in [Vector2(0,-12),Vector2(8,9),Vector2(0,6),Vector2(-8,9)]:
		pts.append(center+v.rotated(game.view))
	u.draw_colored_polygon(pts,AHEAD)
	u.slab(Rect2(1238,206,144,36),INK,15)
	u.txt("Map    M",1238,206,144,36,19)
