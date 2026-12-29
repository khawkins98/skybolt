extends SceneTree

## skybolt-godot --headless --path godot --script tests/match_test.gd
## Add -- --full to play both large courses all the way through at 60 Hz.
const Track = preload("res://track.gd")
const Match = preload("res://match.gd")
const Runner = preload("res://runner.gd")
const STEP := 1.0 / 60.0
const IDLE := Vector2.ZERO
const NORTH := Vector2.UP

var errors := 0
var checks := 0
var events: Array[String] = []

func _init() -> void:
	for mode in ["flag","run"]:
		for layout in [0,1,7,1248,8127,9999]:
			var track := Track.new(mode,layout)
			_geometry(track)
			if mode=="run":
				_maze_entry(track)
		_explore(mode)
	_flags()
	_race()
	_physics()
	_support()
	if "--full" in OS.get_cmdline_user_args():
		_game("flag",true,true,1248)
		_game("flag",false,false,8127)
		_game("run",true,true,9999)
	print("Skybolt simulation: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors < 25:
			push_error(message)

func _on_cue(key: String, _msg: String, _actor: Runner) -> void:
	events.append(key)

func _geometry(t: Track) -> void:
	var flag := t.mode == "flag"
	check(t.zones.size()==(8 if flag else 18),"Unexpected district count")
	var duplicate := Track.new(t.mode,t.variant)
	check(duplicate.surfaces == t.surfaces and duplicate.blocks == t.blocks,"Layout seed changed geometry")
	var next := Track.new(t.mode,t.variant+1)
	check(next.surfaces != t.surfaces and next.blocks != t.blocks,"Successive routes are identical")
	var kinds := {}
	var names := {}
	for zone in t.zones:
		kinds[zone.kind] = true
		names[zone.name] = true
		check(t.zone_at(zone.z)==zone.name,"Name mismatch at district centre")
	check(names.size() == t.zones.size(),"District name reused on same route")
	for kind in ["castle","village","canyon","maze","cave"]:
		check(kinds.has(kind),"Missing district "+kind)
	for surface in t.surfaces:
		check(surface.y0 > -20 and surface.y1 > -20,"Scenery suspended over an unmodelled surface")
		var mid := t.height_at(surface.x, surface.z)
		check(is_equal_approx(mid,(surface.y0+surface.y1)/2.0),"Slope disagrees with visible surface")
		check(absf(surface.y1-surface.y0) <= surface.d*0.31,"Excessively steep slope")
	for item in t.pickups:
		var p: Vector3 = item.pos
		check(p.y > -20, "Pickup in void")
		for b in t.around(p.z):
			if absf(p.x-b.x) <= b.w*0.5 and absf(p.z-b.z) <= b.d*0.5:
				check(p.y > b.y+b.h, "Pickup inside obstacle at "+str(p))
	for pad in t.pads:
		for b in t.around(pad.z):
			check(absf(pad.x-b.x) > b.w*0.5+0.5 or absf(pad.z-b.z) > b.d*0.5+0.5, "Pad blocked")
	for z in range(-800 if flag else -3600,801 if flag else 1):
		for x in ([-52,0,52] if flag else [-10,-5,0,5,10]):
			check(t.height_at(x,z) > -20, "Missing lane over void")
			for b in t.around(z):
				if absf(b.x-x) < b.w*0.5+0.45 and absf(b.z-z) < b.d*0.5+0.45:
					check(b.h <= 1.5, "Unjumpable object across main route")

func _maze_entry(t: Track) -> void:
	var m := Match.new(t)
	m.explore = true
	m.runners.resize(1)
	for zone in t.zones:
		if zone.kind != "maze":
			continue
		for side in [-1,1]:
			var entry := t.safe_point(zone.z)
			m.teleport(entry.x,entry.z)
			for i in 120:
				m.tick(STEP,Vector2(side,0),false,false)
				if absf(m.player.pos.x) >= 28:
					break
			check(side*m.player.pos.x >= 28,"Maze entrance blocked in %s" % zone.name)
			for i in 150:
				m.tick(STEP,Vector2(-side,0),false,false)
				if absf(m.player.pos.x)<1: break
			check(absf(m.player.pos.x)<1,"Cannot return from %s" % zone.name)

func _explore(mode: String) -> void:
	var m := Match.new(Track.new(mode,741))
	m.explore = true
	m.runners.resize(1)
	m.teleport(0,-800 if mode == "flag" else -3601)
	m.tick(STEP,IDLE,false,false)
	check(not m.player.carry and not m.done and m.checkpoint == 0,"Exploration incorrectly advances the match")
	m.teleport(700,300)
	check(m.player.pos.y > -20,"Unsafe map warp")
	for zone in m.track.zones:
		m.teleport(0,zone.z)
		var entry := m.player.pos
		m.tick(STEP,NORTH,false,false)
		check(m.player.pos.z < entry.z, "Player stuck after warp into "+zone.name)

func _flags() -> void:
	var m := Match.new(Track.new("flag"))
	m.cue.connect(_on_cue)
	events.clear()
	m.teleport(0,-799)
	m.tick(STEP,IDLE,false,false)
	check(m.carrier(1)==m.player and "grab" in events,"First flag pickup")
	m.teleport(0,-700)
	m.player.safe = 0
	var rival := m.runners[6]
	rival.reset_to(m.player.pos)
	m.tick(STEP,IDLE,false,false)
	check(m.player.carry and m.player.stun==0,"Rookie first trip protection")
	m.teleport(0,800)
	m.tick(STEP,IDLE,false,false)
	check(m.blue==1 and not m.done and "score" in events,"First score")
	m.teleport(0,-405)
	var pip := m.runners[1]
	pip.reset_to(m.player.pos+Vector3.BACK*2)
	pip.carry = true
	m.tick(STEP,IDLE,false,false)
	check(m.carrier(1)==m.player and not pip.carry,"Team relay")
	m.teleport(0,800)
	m.tick(STEP,IDLE,false,false)
	check(m.done and m.blue==2 and events.count("finish")==1,"Second score did not finish")
	m.tick(1.0,NORTH,true,true)
	check(events.count("finish")==1,"Repeated finish on frozen round")
	m = Match.new(Track.new("flag"),false)
	rival = m.runners[4]
	rival.reset_to(m.player.pos)
	rival.carry = true
	rival.cooldown = 1.0
	m.tick(STEP,IDLE,false,false)
	check(not rival.carry and m.tags==1 and rival.stun>0,"Tagging did not save flag")
	m.teleport(0,-700)
	rival.reset_to(m.player.pos)
	rival.stun=0.0
	rival.safe=0.0
	m.player.safe=0.0
	m.player.carry=true
	m.tick(STEP,IDLE,false,true)
	check(m.player.carry,"Dash should stop tag")
	m.player.dash=0.0
	rival.reset_to(m.player.pos)
	m.tick(STEP,IDLE,false,false)
	check(not m.player.carry and m.player.pos.z < -600 and m.player.stun>0,"Standard checkpoint reset")

func _race() -> void:
	var m := Match.new(Track.new("run"),false)
	m.cue.connect(_on_cue)
	events.clear()
	for gate in range(1,18):
		m.teleport(0,-gate*200-2)
		m.tick(STEP,IDLE,false,false)
		check(m.checkpoint==gate,"Gate missed")
	check(events.count("checkpoint")==17,"Checkpoint announcement repeated")
	m.player.pos.x = 16.0
	for i in 45:
		m.tick(STEP,IDLE,false,false)
	check("splash" in events and absf(m.player.pos.z+3400)<1,"Course edge did not restore checkpoint")
	m.player.safe=0.0
	m.runners[4].reset_to(m.player.pos)
	m.tick(STEP,IDLE,false,false)
	check(m.caught==1 and m.player.safe>0 and m.player.vy>0,"Pack bounce")
	m.teleport(0,-3600.5)
	m.tick(STEP,IDLE,false,false)
	check(m.done and events.count("finish")==1,"Race finish")

func _physics() -> void:
	var t := Track.new("flag",3652)
	var m := Match.new(t)
	m.explore=true
	m.runners.resize(1)
	var other := Match.new(t)
	m.teleport(0,780)
	m.tick(STEP,IDLE,false,false)
	check(m.coins==1 and not other.stars.any(func(item):return item.taken),"Pickups leaked across replay")
	m.teleport(0,758)
	m.tick(STEP,NORTH,false,false)
	check(m.player.rush>2,"Acceleration strip missed")
	m.teleport(52,760)
	m.tick(STEP,NORTH,false,false)
	check(m.player.vy>18,"Spring pad missed")
	m.teleport(0,743)
	for i in 190:
		m.tick(STEP,NORTH,false,false)
	check(m.player.pos.z<733,"Rookie hurdle rescue failed")
	m.teleport(4,600)
	for i in 60:
		m.tick(STEP,Vector2.RIGHT,false,false)
	check(m.player.pos.x <= 6.0,"Rookie bridge edge protection")
	m.easy=false
	for i in 80:
		m.tick(STEP,Vector2.RIGHT,false,false)
	check(m.player.safe>0,"Jetpack rescue failed")

func _support() -> void:
	var m := Match.new(Track.new("flag"))
	var other := Match.new(m.track)
	m.boosts = {"jump":1.0,"speed":1.0,"shield":1.0}
	for i in 20:
		m.tick(STEP,NORTH,i==0,false)
		other.tick(STEP,NORTH,i==0,false)
	check(m.player.pos.y>other.player.pos.y+1,"Super jump not active")
	for a in m.runners:
		check(m.shield(a)==(a.side==1),"Shield applied to wrong team")
		var b := other.runners[a.id]
		var ahead := a.pos.distance_to(a.spawn)-b.pos.distance_to(b.spawn)
		check(ahead>0.1 if a.side==1 else absf(ahead)<0.001,"Running boost applied to wrong team")
	for i in 45:
		m.tick(STEP,NORTH,false,false)
	check(m.boosts.jump==0 and m.boosts.shield==0 and m.boosts.speed==0,"Timers failed to expire")

func _game(mode: String, rookie: bool, run: bool, layout: int) -> void:
	var m := Match.new(Track.new(mode,layout),rookie)
	var took_flag := 0.0
	for i in range(600*60):
		var direction := IDLE
		if run:
			direction = Vector2.DOWN if m.player.carry else NORTH
		m.tick(STEP,direction,run and i%48==0,false)
		if took_flag == 0 and m.player.carry:
			took_flag = m.elapsed
		if m.done:
			break
	check(m.done, "Autonomous round failed to finish")
	if mode == "flag":
		if run:
			check(m.player.score >= 1 and took_flag <= 120,"Rookie unable to contribute")
		else:
			check(m.blue > 0 and m.red > 0,"Both teams should show autonomous scoring")
	else:
		check(m.checkpoint == 17,"Incomplete course")
	print("Route %d %s rookie=%s active=%s ended after %.1f s. First pickup %.1f s, Blue %d, Red %d, coins %d." % [layout,mode,rookie,run,m.elapsed,took_flag,m.blue,m.red,m.coins])
