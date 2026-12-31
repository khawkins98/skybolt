extends RefCounted

const Mode = preload("mode.gd")
const Guide = preload("adventure_guide.gd")
const AdventureMap = preload("adventure_map.gd")
const Workbench = preload("workbench.gd")
const INK := Color("061944ed")
const HUD_BLUE := Color("1464d9")
const AHEAD := Color("ffdd3d")
const FIRE := Color("ff8a2a")
const PLACES: Array[String] = ["1st", "2nd", "3rd", "4th"]
const MAP := Rect2(1178, 22, 236, 204)
const CARD_LINE := Rect2(1184, 299, 224, 38)
const MEDALS: Array[Color] = [Color("ffcf33"), Color("d7e2f2"), Color("e39a5c"), Color("9db4d6")]

## Runs for every frame of play. The calls below are the drawing order, back to
## front. add() keeps a piece until its values change, and live() never does.
static func render(u) -> void:
	var game = u.g
	var hud = u.hud
	hud.begin()
	if game.show_fps:
		hud.add(_tag, [Rect2(984, 26, 152, 40), INK, u.NAVY, "%d fps" % Engine.get_frames_per_second(), 20, u.PALE, 14, 0, 6.0])
	if game.mode == "halls":
		u.HallHUD.render(u)
	elif game.sim.giant_turn() > 0.2:
		hud.live(_giant_moment)
	else:
		_play(u, hud)
	hud.finish()

static func _play(u, hud) -> void:
	var game = u.g
	var spec: Dictionary = Mode.of(game.mode)
	var m = game.sim
	var p = m.player
	var position: Vector3 = p.pos
	var track = game.track
	var carrier = m.carrier(1)
	var target = Vector3(0,0,-track.flag_z)
	var goal = "Take the red flag"
	if game.exploring:
		var next = mini(game.active_zone+1,track.zones.size()-1)
		target = track.ground(0,track.zones[next].z)
		goal = "Explore • "+str(game.travel_seen.size())+" of "+str(track.zones.size())+" discovered"
		if game.mode == "adventure":
			goal = "%d of %d districts found" % [game.travel_seen.size(), track.zones.size()]
		if game.travel_seen.size() == track.zones.size():
			goal = "All districts found!   Esc to finish"
		hud.add(_free_roam)
	else:
		match game.mode:
			"flag":
				if p.held_flag == -1:
					goal = "Return red flag to blue base!"
					target.z = track.flag_z
				elif p.held_flag == 1:
					goal = "Return our blue flag home!"
					target.z = track.flag_z
				elif m.flags[1].state == "dropped":
					goal = "Grab our dropped blue flag!"
					target = m.flag_world_pos(1)
				elif m.flags[-1].state == "dropped":
					goal = "Grab the dropped red flag!"
					target = m.flag_world_pos(-1)
				elif m.flags[1].state == "carried" and m.flags[1].owner != null and m.flags[1].owner.side == -1:
					goal = "Stop " + m.flags[1].owner.name + "! Save our flag!"
					target = m.flags[1].owner.pos
				elif m.flags[-1].state == "carried" and m.flags[-1].owner != null and m.flags[-1].owner.side == -1:
					goal = "Chase " + m.flags[-1].owner.name + "! Snatch red flag!"
					target = m.flags[-1].owner.pos
				elif carrier:
					goal = ("Meet "+carrier.name+" for a hand-off") if carrier.pos.z < -track.flag_z * 0.35 else ("Guard "+carrier.name+"!")
					target = carrier.pos
				hud.add(_score, [m.blue, m.red])
			"run":
				target.z = -minf(track.race_length,(m.checkpoint+1)*track.checkpoint_spacing)
				goal = "Next checkpoint" if m.checkpoint<17 else "Finish line!"
				if m.boss_rush:
					var second: bool = m.defeated_bosses.has("warden")
					goal = "Ender Dragon" if second else "Deep Warden"
					hud.add(_tag, [Rect2(513,22,414,62), INK, u.NAVY, "Boss 2 of 2" if second else "Boss 1 of 2", 30, u.GOLD, 20, 0, 12.0])
				else:
					hud.add(_checkpoints, [m.checkpoint+1])
					hud.add(_bar, [-position.z/track.race_length,585,43,222,21,u.GREEN])
				_pursuit(u, hud, m, position)
			"adventure":
				var in_camp: bool = track.is_safe_camp(position.z)
				var c_idx: int = track.camp_index(position.z)
				var adv_len: float = maxf(1.0, track.course_length())
				var adv_frac: float = clampf(-position.z / adv_len, 0.0, 1.0)
				var stg: int = clampi(int(m.giant_era()) + 1, 1, 3)
				var stg_names: Array[String] = ["", "Overworld", "Nether", "End"]
				var stage_text: String = ("Safe village %d" % (maxi(0, c_idx) + 1)) if in_camp else ("Stage %d • %s" % [stg, stg_names[stg]])
				var stage_col: Color = u.GREEN if in_camp else (Color("ff8c42") if stg == 2 else (Color("e07aff") if stg == 3 else u.CYAN))
				var stage_border: Color = u.GREEN if in_camp else (Color("ff5c2b") if stg == 2 else (Color("d84cff") if stg == 3 else INK))
				hud.add(_journey, [stage_text, stage_col, stage_border, 2 if (in_camp or stg >= 2) else 0, roundi(adv_frac * 100.0)])
				hud.add(_bar, [adv_frac, 694, 42, 188, 21, stage_col])
			_:
				push_error("Unknown Skybolt mode: " + game.mode)
	var pinned: bool = game.mode == "adventure" and game.marked_place >= 0
	var show_route: bool = game.mode == "adventure" and (pinned or not game.exploring)
	if show_route:
		var step := Guide.objective(m, game.marked_place)
		goal = step.name
		target = step.target
	var delta = target-position
	var heading: float = atan2(delta.x,-delta.z)-game.screen_heading()
	if game.camera and Mode.of(game.mode).get("isometric", false):
		# The slanted view squashes distance, so take the angle from the screen itself.
		var ahead := Vector3(delta.x, 0.0, delta.z).normalized() * 6.0
		heading = (game.camera.unproject_position(position + ahead) - game.camera.unproject_position(position)).angle() + PI * 0.5
	var dist = roundi(Vector2(delta.x,delta.z).length())
	var title: String = goal if game.exploring and not pinned else "%s    •    %d m" % [goal, dist]
	if show_route:
		hud.add(_route, [title])
		hud.add(_pointer, [Vector2(510, 120), Guide.screen_angle(game.camera, position, target), u.CYAN])
	else:
		hud.add(_goal, [title, not game.exploring])
		if not game.exploring:
			hud.add(_pointer, [Vector2(720, 165), heading, AHEAD])
	if game.mode == "adventure":
		_detour_panel(u, hud, position)
	hud.add(_region, [track.zone_at(position.z)])
	var amount := 0.0
	match game.mode:
		"flag":
			amount = (track.base_z-position.z)/(2*track.base_z)
		"run":
			amount = -position.z/track.race_length
		"adventure":
			amount = -position.z/maxf(1.0, track.course_length())
		_:
			push_error("Unknown Skybolt mode: " + game.mode)
	hud.add(_bar, [amount,47,63,248,13,u.REGION_COLORS.get(track.zone_kind(position.z), u.CYAN)])
	if game.mode == "adventure" and not game.exploring:
		hud.add(_wallet, ["Gold %d • Bank %d" % [int(m.run_gold), int(game.prefs.coins)], 20])
	else:
		hud.add(_wallet, ["Bank %d    •    Run +%d" % [game.prefs.coins,m.coins], 21])
	if not game.exploring:
		var max_hp := maxi(1, int(p.max_hp))
		var hp := clampi(int(p.hp), 0, max_hp)
		# The last heart throbs, so only then does this piece change every frame.
		var pulse := (0.68 + 0.32 * sin(game.timer * 10.0)) if hp == 1 else 1.0
		if game.mode == "flag":
			hud.add(_lives, [hp, max_hp, pulse])
			_cover_story(u, hud, m, position)
		else:
			hud.add(_hearts, [hp, max_hp, pulse])
			hud.add(_armor, [clampi(int(p.armor_tier), 0, u.Kit.ARMOR_TIERS.size() - 1), int(p.armor_plates)])
		if game.mode == "adventure":
			hud.add(_gear, [int(p.sword_tier), int(p.pickaxe_tier), int(p.arrows)])
			if float(p.oiled) > 0.0:
				var oil_col: Color = u.CYAN.lerp(Color("e84cff"), 0.5 + 0.5 * sin(game.timer * 10.0))
				hud.add(_tag, [Rect2(26, 302, 292, 40), Color("2b124aeb"), oil_col, "OILED! Slippery glide", 18, oil_col])
	if game.exploring or spec.has_minimap:
		_minimap(u, hud)
	hud.live(_world)
	_messages(u, hud, spec)
	_controls(u, hud)

## Everything that follows the camera, from name tags to the aim marker.
static func _world(u) -> void:
	var game = u.g
	var spec: Dictionary = Mode.of(game.mode)
	var m = game.sim
	var p = m.player
	var position: Vector3 = p.pos
	if not game.exploring and game.mode == "flag":
		flag_glow(u)
	nameplates(u)
	item_labels(u)
	loot_labels(u)
	if game.first_view():
		u.draw_circle(Vector2(720,405),4,INK)
		u.draw_circle(Vector2(720,405),2.5,u.WHITE)
	if spec.isometric and not p.knocked_out:
		var head: Vector2 = game.camera.unproject_position(position + Vector3.UP * 2.8) - u.margin
		var marker := PackedVector2Array([head + Vector2(-11, -14), head + Vector2(11, -14), head])
		u.draw_colored_polygon(marker, u.GOLD)
		u.draw_polyline(PackedVector2Array([marker[0], marker[1], head, marker[0]]), INK, 2.5, true)
		if not game.started:
			u.slab(Rect2(head.x - 34, head.y - 42, 68, 28), u.GOLD, 10, INK, 2)
			u.txt("YOU", head.x - 34, head.y - 42, 68, 28, 17, u.NAVY)
	if game.mode == "adventure" and game.iso_aim_valid and game.camera:
		if not game.camera.is_position_behind(game.iso_aim_world):
			var rp: Vector2 = game.camera.unproject_position(game.iso_aim_world) - u.margin
			if rp.x > 40.0 and rp.x < 1400.0 and rp.y > 40.0 and rp.y < 760.0:
				var aim_col: Color = u.GOLD if game.fire else u.CYAN
				if game.harvest_target.is_empty():
					var distant: String = m.workshop.distant_label(m, game.camera.global_position, game.iso_aim_world)
					if distant != "":
						aim_col = Color("a6b0bd")
						u.slab(Rect2(586, 577, 268, 42), INK, 16, u.PALE, 2)
						u.txt(distant + "  •  Step closer", 594, 577, 252, 42, 21, u.PALE)
				u.draw_arc(rp, 16.0, 0.0, TAU, 24, Color(aim_col.r, aim_col.g, aim_col.b, 0.78), 2.5, true)
				u.draw_circle(rp, 3.0, aim_col)

## News, warnings and the gauges in the middle of the screen.
static func _messages(u, hud, spec: Dictionary) -> void:
	var game = u.g
	var m = game.sim
	var p = m.player
	if not game.started:
		var start_ctrl := "WASD to explore   •   M to pick a place" if game.mode == "adventure" else "W A S D    Move to start     •     Mouse    Look"
		var intro: String = spec.intro_hint
		if game.mode == "adventure":
			intro = "Hold click on a nearby tree or rock   •   C to craft"
			if game.marked_place >= 0:
				intro = "Hold Q to follow your pin   •   WASD to steer away"
		elif game.exploring:
			intro = "Find every district. Use Esc to bank your coins."
		elif m.boss_rush:
			intro = "Run to the boss   •   Each puzzle lands a hit"
		hud.add(_start, [start_ctrl, 23 if game.mode == "adventure" else 25, intro, 18 if (m.boss_rush or game.mode == "adventure") else 19])
	elif game.announce_left>0:
		hud.add(_news, [game.announcement, 24, 0])
	elif not game.exploring and game.mode == "run" and absf(angle_difference(game.view, 0.0)) > 2.0:
		hud.add(_news, ["Q to face forward", 22, 2])
	var center_y := 256.0 if game.announce_left > 0.0 else 202.0
	if not game.exploring and game.mode in ["run", "adventure"] and p.armor_clad > 0.0 and p.armor_tier > 0:
		hud.add(_forged, [center_y, clampi(int(p.armor_tier), 0, u.Kit.ARMOR_TIERS.size() - 1), int(p.armor_plates)])
		center_y += 64.0
	if not game.exploring and game.mode == "adventure" and float(p.slow_timer) > 0.0 and not p.knocked_out:
		var spulse := 0.5 + 0.5 * sin(game.timer * 12.0)
		var scol: Color = u.GOLD.lerp(u.RED, spulse)
		hud.add(_tag, [Rect2(420, center_y, 600, 44), Color("4f240aeb").lerp(Color("5c0f1eeb"), spulse * 0.6), scol, "Grabbed! Shift to escape", 20, scol, 18, 2, 14.0])
		center_y += 52.0
	if p.knocked_out:
		hud.add(_tag, [Rect2(400, center_y, 640, 56), Color("633800eb"), u.GOLD, "Sky Jail   •   Solve a puzzle to escape", 24, u.GOLD, 18, 3, 16.0])
	elif not game.exploring and game.mode == "flag" and m.boosts.shield > 0.0 and p.stun > 0.0:
		hud.add(_tag, [Rect2(508, center_y, 424, 48), INK, u.CYAN, "Shield on  •  Move in %.1f s" % p.stun, 24, u.CYAN, 18, 3, 12.0])
	elif not game.exploring and game.mode == "flag" and p.zapped > 0.0:
		hud.add(_zapped, [center_y, game.timer, "ZAPPED!  %.1fs" % p.zapped, u.data.calm_motion])
	elif not game.exploring and game.mode == "flag" and p.stun > 0.0:
		hud.add(_tag, [Rect2(580, center_y, 280, 44), Color("5e3800eb"), u.GOLD, "STUNNED!  %.1fs" % p.stun, 22, u.GOLD, 16, 2, 0.0])
	if not game.exploring and game.mode == "adventure":
		var jailed_ids: Array[int] = []
		var jailed_list: Array[String] = []
		for i in range(1, mini(m.squad, m.runners.size())):
			if m.runners[i].knocked_out:
				jailed_ids.append(i)
				jailed_list.append(m.runners[i].name)
		if not jailed_list.is_empty():
			hud.add(_jail, [jailed_ids, ", ".join(jailed_list)])
	var real_sh: float = float(m.boosts.shield)
	if real_sh > 0.0 and game.started:
		var fading: bool = real_sh <= 5.0
		var flick: float = 0.72 + 0.28 * sin(game.timer * 12.0) if fading else 1.0
		var sh_txt_col: Color = Color("ffe36e") if fading else u.CYAN
		hud.add(_shield, [("SHIELD FADING!  %ds" if fading else "SHIELD  %ds") % ceili(real_sh), Color("4a2e00eb") if fading else INK, Color(1.0, 0.78, 0.22, flick) if fading else u.CYAN, sh_txt_col])
		hud.add(_bar, [clampf(real_sh / 35.0, 0.0, 1.0), 738, 682, 144, 16, sh_txt_col])
	elif float(p.safe) >= 1.2 and game.started:
		var safe_left: float = float(p.safe)
		hud.add(_safe, [ceili(safe_left)])
		hud.add(_bar, [clampf(safe_left / 5.0, 0.0, 1.0), 716, 681, 118, 14, u.CYAN])

## The bottom row, and the powers and gear that are running out.
static func _controls(u, hud) -> void:
	var game = u.g
	var m = game.sim
	var p = m.player
	hud.add(_classroom, [game.on_pad])
	var chips: Array[Array] = []
	for k in game.journal.POWERS:
		# The shield gauge above already shows its own countdown.
		if m.boosts[k] > 0 and not (k == "shield" and game.started):
			chips.append(["%s %ds" % [game.journal.POWERS[k], ceili(m.boosts[k])], u.POWER_COLORS[k]])
	if p.sword > 0:
		chips.append(["Sword %ds" % ceili(p.sword), Color("ff8c42") if int(p.armor_tier) == 4 else u.CYAN])
	if p.pickaxe > 0:
		chips.append(["Pickaxe %ds" % ceili(p.pickaxe), u.GOLD])
	if p.rod > 0:
		chips.append(["Fire x%d" % p.rod, FIRE])
	if game.mode == "flag":
		if p.sword_tier >= 2:
			chips.append(["Sword", u.CYAN])
		if p.arrows > 0:
			chips.append(["Arrows %d" % p.arrows, u.CYAN])
		if p.guard > 0.0:
			chips.append(["Shield %ds" % ceili(p.guard), u.CYAN])
	if p.cloak > 0:
		chips.append(["Cloak %ds" % ceili(p.cloak), u.CYAN])
	if p.magnet > 0:
		chips.append(["Magnet %ds" % ceili(p.magnet), u.GREEN])
	if p.rush > 0:
		chips.append(["Turbo %ds" % ceili(p.rush), u.GOLD])
	if not chips.is_empty():
		hud.add(_chips, [chips, 154.0 if game.exploring else (254.0 if game.mode == "run" else (348.0 if game.mode == "adventure" else 296.0))])
	if game.mode == "adventure":
		_gathering(u, hud, m, game.harvest_target)
	elif game.mode == "flag":
		var ready: int = m.cover.available()
		hud.add(_cover, ["Cover   %d / %d" % [ready, m.cover.CAPACITY] if ready > 0 else "Cover in %d s" % ceili(m.cover.blocks[0].left), ready > 0])
	if game.mode == "flag" and not game.exploring:
		hud.add(_flag_keys, [p.fire_cd <= 0.0, p.cooldown <= 0.0, p.arrows > 0])
	elif game.mode == "adventure":
		hud.add(_adventure_keys, [game.marked_place >= 0, p.arrows > 0, p.cooldown <= 0.0])
	else:
		hud.add(_run_keys, [game.exploring, p.rod > 0 and p.sword <= 0.0, p.sword > 0.0, p.cooldown <= 0.0])

# --- Pieces. Each one draws from its arguments alone. ---

## A rounded label with one line of text.
static func _tag(u, box: Rect2, fill: Color, rim: Color, text: String, px: int, color: Color, radius := 16, width := 2, inset := 10.0) -> void:
	u.slab(box, fill, radius, rim, width)
	u.txt(text, box.position.x + inset, box.position.y, box.size.x - inset * 2.0, box.size.y, px, color)

static func _bar(u, amount: float, x: float, y: float, w: float, h: float, color: Color) -> void:
	u.progress(amount, x, y, w, h, color)

static func _free_roam(u) -> void:
	u.slab(Rect2(551,24,338,59),INK,19)
	u.txt("Free roam",555,24,330,55,32,u.GOLD)

static func _score(u, blue: int, red: int) -> void:
	u.slab(Rect2(541,24,358,64),INK,20)
	u.slab(Rect2(545,27,146,56),HUD_BLUE,16)
	u.slab(Rect2(749,27,146,56),u.RED,16)
	u.txt("Blue    "+str(blue),551,29,133,50,31)
	u.txt("VS",694,25,52,61,24,u.GOLD)
	u.txt(str(red)+"    Red",749,28,144,52,31)

static func _checkpoints(u, reached: int) -> void:
	u.slab(Rect2(513,22,414,62),INK,20)
	u.sprite(1,519,26,54)
	u.txt("%d / 18" % reached,819,27,94,49,22)

static func _mirror(u, picture: Texture2D) -> void:
	u.slab(Rect2(1164,20,251,144),INK,8)
	u.draw_texture_rect(picture,Rect2(1168,24,243,136),false)

static func _journey(u, stage: String, color: Color, rim: Color, width: int, percent: int) -> void:
	u.slab(Rect2(476, 22, 488, 62), INK, 20, rim, width)
	u.txt(stage, 492, 22, 194, 62, 21, color, u.TITLE, 0)
	u.txt("%d%%" % percent, 890, 22, 62, 62, 20, u.WHITE)

static func _route(u, title: String) -> void:
	u.slab(Rect2(476, 97, 488, 46), INK, 22)
	u.txt(title, 532, 98, 408, 43, 22)

static func _goal(u, title: String, arrow: bool) -> void:
	u.slab(Rect2(514, 97, 412, 46), INK, 22)
	u.txt(title, 526, 98, 388, 43, 23)
	if arrow:
		u.draw_circle(Vector2(720, 165), 17, INK)

static func _region(u, area: String) -> void:
	u.slab(Rect2(25,23,292,64),INK,18)
	u.txt(area,38,27,267,36,26)

static func _wallet(u, text: String, px: int) -> void:
	u.slab(Rect2(26,99,292,47),INK,21)
	u.sprite(3,27,98,48)
	u.txt(text,79,99,226,46,px)

static func _hearts(u, hp: int, max_hp: int, pulse: float) -> void:
	var low := hp == 1
	u.slab(Rect2(26, 154, 292, 42), Color("4a1020eb") if low else INK, 16, Color(1.0, 0.25, 0.35, pulse) if low else INK, 2)
	u.txt("Hearts  %d/%d" % [hp, max_hp], 38, 154, 150, 42, 18, Color("ff8096") if low else u.WHITE, u.TITLE, 0)
	for hi in max_hp:
		_draw_heart(u, 226.0 + float(hi) * 28.0, 175.0, 10.5, hi < hp, pulse)

static func _lives(u, hp: int, max_hp: int, pulse: float) -> void:
	var low := hp == 1
	u.slab(Rect2(26, 154, 292, 44), Color("4a1020eb") if low else INK, 16, Color(1.0, 0.25, 0.35, pulse) if low else INK, 2)
	u.txt("Lives  %d/%d" % [hp, max_hp], 38, 154, 150, 44, 19, Color("ff8096") if low else u.WHITE, u.TITLE, 0)
	for hi in max_hp:
		_draw_heart(u, 212.0 + float(hi) * 35.0, 176.0, 13.0, hi < hp, pulse)

static func _armor(u, a_tier: int, plates: int) -> void:
	var t_spec: Dictionary = u.Kit.ARMOR_TIERS[a_tier]
	var max_plates: int = int(t_spec.plates)
	var border_col: Color = Color("ff6b2b") if a_tier == 4 else (t_spec.trim if a_tier > 0 else INK)
	var bg_col: Color = Color("2b1b3deb") if a_tier == 4 else INK
	u.slab(Rect2(26,202,292,46),bg_col,16,border_col,2)
	var label_col: Color = Color("ff9f66") if a_tier == 4 else (t_spec.trim if a_tier > 0 else u.PALE)
	var label_txt: String = t_spec.name if a_tier > 0 else "Armor: Recruit"
	u.txt(label_txt,38,202,180,46,18,label_col,u.TITLE,0)
	for pip in 4:
		var px := 228.0 + float(pip) * 20.0
		var active_pip := pip < plates
		var valid_pip := pip < max_plates
		var pip_col: Color = (Color("ff6b2b") if a_tier == 4 else t_spec.trim) if active_pip else (Color("ffffff35") if valid_pip else Color("ffffff12"))
		u.draw_circle(Vector2(px, 225.0), 6.5 if active_pip else 5.5, pip_col)
		if valid_pip:
			u.draw_arc(Vector2(px, 225.0), 6.5, 0, TAU, 12, border_col if active_pip else Color("ffffff45"), 1.5)

static func _gear(u, sword: int, pick: int, arrows: int) -> void:
	u.slab(Rect2(26, 254, 292, 42), INK, 16, u.CYAN if arrows > 0 else u.RED, 2)
	u.txt("Sword T%d  •  Pick T%d  •  Arrows %d" % [sword, pick, arrows], 34, 254, 276, 42, 17, u.CYAN if arrows > 0 else u.PALE)

static func _start(u, moves: String, moves_px: int, intro: String, intro_px: int) -> void:
	u.slab(Rect2(400,629,640,87),INK,25)
	u.txt(moves,412,636,616,40,moves_px)
	u.txt(intro,418,674,604,30,intro_px,u.PALE,u.BODY)

static func _news(u, text: String, px: int, width: int) -> void:
	u.slab(Rect2(453,202,534,48),INK,21,u.GOLD,width)
	u.txt(text,470,202,500,47,px,u.GOLD)

static func _forged(u, y: float, tier: int, plates: int) -> void:
	var clad_spec: Dictionary = u.Kit.ARMOR_TIERS[tier]
	var clad_border: Color = Color("ff6b2b") if tier == 4 else clad_spec.trim
	var clad_bg: Color = Color("2b1b3df0") if tier == 4 else Color("0d224aeb")
	u.slab(Rect2(470, y, 500, 56), clad_bg, 18, clad_border, 3)
	u.txt(str(clad_spec.name).to_upper() + "!", 488, y, 356, 56, 25, clad_border, u.TITLE, 0)
	for pip in 4:
		var cpx := 870.0 + float(pip) * 24.0
		var c_active := pip < plates
		var c_valid := pip < int(clad_spec.plates)
		var c_col: Color = clad_border if c_active else (Color("ffffff38") if c_valid else Color("ffffff12"))
		u.draw_circle(Vector2(cpx, y + 28.0), 8.0 if c_active else 6.5, c_col)
		if c_valid:
			u.draw_arc(Vector2(cpx, y + 28.0), 8.0, 0, TAU, 12, clad_border if c_active else Color("ffffff50"), 1.6)

static func _zapped(u, y: float, time: float, text: String, calm: bool) -> void:
	if not calm:
		u.draw_rect(Rect2(-u.margin, u.size), Color(0.30, 0.92, 1.0, 0.20 * (0.65 + 0.35 * sin(time * 24.0))))
	var sc := Vector2(720.0, y + 106.0)
	for ring_i in 2:
		var pts := PackedVector2Array()
		var base_a: float = time * 7.0 + float(ring_i) * PI
		for k in 28:
			var frac := float(k) / 27.0
			var ang := base_a + frac * TAU * 1.65
			var rad := 8.0 + frac * 42.0
			pts.append(sc + Vector2(cos(ang), sin(ang)) * rad)
		u.draw_polyline(pts, u.CYAN if ring_i == 0 else u.GOLD, 4.5, true)
	u.slab(Rect2(560, y, 320, 48), Color("0a2e5ceb"), 18, u.CYAN, 3)
	u.txt(text, 560, y, 320, 48, 24, u.GOLD)

static func _jail(u, ids: Array, names: String) -> void:
	u.slab(Rect2(26,652,480,62),Color("633800eb"),16,u.GOLD,2)
	for idx in ids.size():
		u.runner_avatar(58 + idx * 50, 683, 46.0, ids[idx], true)
	var tx: float = 38.0 + float(ids.size()) * 50.0 + 6.0
	u.txt("Sky Jail: %s" % names, tx, 659, 496.0 - tx, 24, 18, u.GOLD, u.TITLE, 0)
	u.txt("E for rescue or find a key", tx, 685, 496.0 - tx, 22, 15, u.WHITE, u.BODY, 0)

static func _shield(u, text: String, fill: Color, rim: Color, color: Color) -> void:
	u.slab(Rect2(540, 668, 360, 44), fill, 16, rim, 2)
	u.txt(text, 554, 668, 178, 44, 18, color, u.TITLE, 0)

static func _safe(u, seconds: int) -> void:
	u.slab(Rect2(590, 668, 260, 40), INK, 16, u.CYAN, 2)
	u.txt("SAFE  %ds" % seconds, 602, 668, 108, 40, 18, u.CYAN, u.TITLE, 0)

static func _classroom(u, on_pad: bool) -> void:
	u.slab(Rect2(26,726,229,56),Color("5435bb"),18,u.GOLD if on_pad else u.NAVY,3)
	u.keycap("E",41,739,41)
	u.txt("Classroom",92,729,149,32,23,u.GOLD if on_pad else u.WHITE)
	u.txt("Try a puzzle" if on_pad else "Boosts & help",92,757,149,20,14,u.PALE,u.BODY)

static func _chips(u, chips: Array, top: float) -> void:
	for i in chips.size():
		_tag(u, Rect2(26.0 + float(i % 2) * 149.0, top + float(i / 2) * 44.0, 143, 38), INK, chips[i][1], chips[i][0], 19, chips[i][1], 14, 2, 6.0)

static func _cover(u, label: String, ready: bool) -> void:
	u.slab(Rect2(266, 727, 238, 55), INK, 18)
	u.keycap("B", 278, 740, 38)
	u.txt(label, 324, 727, 168, 55, 22, u.CYAN if ready else u.GOLD)

static func _flag_keys(u, can_blast: bool, can_dash: bool, can_shoot: bool) -> void:
	var ctf_hints = [["Click/F","Blast",68],["Shift","Dash",56],["R","Bow",24],["C","Sneak",24],["Space","Jump",64],["M","Map",34]]
	var x := 666
	u.slab(Rect2(x,727,750,55),INK,19)
	for pair in ctf_hints:
		x+=10
		u.keycap(pair[0],x,740,pair[2])
		x+=pair[2]+6
		var ready: bool = (pair[1] != "Blast" or can_blast) and (pair[1] != "Dash" or can_dash) and (pair[1] != "Bow" or can_shoot)
		u.txt(pair[1],x,733,66,44,20,u.WHITE if ready else Color("829bc1"),u.TITLE,0)
		x+=62

static func _adventure_keys(u, pinned: bool, can_shoot: bool, can_dodge: bool) -> void:
	var adv_hints := [
		["Hold Q", "Pin" if pinned else "Road", 60, 42],
		["Click/F", "Swing", 66, 50],
		["R/RMB", "Bow", 58, 32],
		["Shift", "Dodge", 52, 50],
		["Space", "Jump", 58, 46],
		["V", "Zoom", 24, 46],
		["M", "Map", 24, 38],
	]
	u.slab(Rect2(646, 727, 770, 55), INK, 19)
	var hx := 656.0
	for pair in adv_hints:
		var kw: float = float(pair[2])
		var lw: float = float(pair[3])
		u.keycap(pair[0], hx, 740, kw)
		hx += kw + 5.0
		var hcol: Color = u.WHITE
		if pair[0] == "Hold Q":
			hcol = u.CYAN
		elif pair[1] == "Bow":
			hcol = u.CYAN if can_shoot else Color("829bc1")
		elif pair[1] == "Dodge" and not can_dodge:
			hcol = Color("829bc1")
		u.txt(pair[1], hx, 733, lw, 44, 16, hcol, u.TITLE, 0)
		hx += lw + 8.0

static func _run_keys(u, exploring: bool, has_fire: bool, has_sword: bool, can_dash: bool) -> void:
	var hints = [["Click/F", "Fire" if has_fire else "Swing", 68], ["Space", "Jump", 76], ["Shift", "Dash", 65], ["Q", "Turn", 38], ["V", "View", 38], ["M", "Map", 38], ["Esc", "Pause", 51]]
	if exploring:
		hints.pop_front()
	var hints_wide := 10
	for pair in hints:
		hints_wide += int(pair[2]) + 72
	var x := 1416 - hints_wide
	u.slab(Rect2(x,727,1416-x,55),INK,19)
	for pair in hints:
		x+=10
		u.keycap(pair[0],x,740,pair[2])
		x+=pair[2]+6
		var hint_col: Color = (FIRE if has_fire else (u.CYAN if has_sword else u.GOLD)) if pair[0] == "Click/F" else (u.WHITE if pair[1]!="Dash" or can_dash else Color("829bc1"))
		u.txt(pair[1],x,733,60,44,21 if exploring else 19,hint_col,u.TITLE,0)
		x+=56

static func _bag(u, can_craft: bool, amounts: Array) -> void:
	u.slab(Rect2(265, 727, 371, 55), INK, 18, u.CYAN if can_craft else u.NAVY, 2)
	u.keycap("C", 276, 740, 36)
	u.txt("Craft" if can_craft else "Bag", 319, 727, 57, 55, 21, u.CYAN if can_craft else u.PALE)
	for i in amounts.size():
		var x := 396.0 + 61.0 * i
		Workbench.block(u, Workbench.MATERIALS[i], Vector2(x, 754), 28.0)
		u.txt(amounts[i], x + 14, 728, 32, 54, 19)

static func _harvest(u, resource: String, label: String, progress: float, color: Color) -> void:
	var y := 591.0
	u.slab(Rect2(588, y, 264, 62), INK, 16, color, 2)
	Workbench.block(u, resource, Vector2(618, y + 31), 38.0)
	u.txt(label + "   •   Hold click / F", 642, y + 4, 199, 32, 18)
	u.progress(progress, 648, y + 37, 187, 14, color)

## Who is winning, best first, with everyone's hearts.
static func _standings(u, rows: Array, mine: int) -> void:
	u.slab(Rect2(1164, 231, 251, 146), INK, 16)
	for i in rows.size():
		var id: int = rows[i][0]
		var out: bool = rows[i][4]
		var y := 236.0 + float(i) * 34.0
		if i == mine:
			u.slab(Rect2(1168, y, 243, 33), Color("1b56b8"), 11, u.GOLD, 2)
		u.txt(PLACES[i], 1174, y, 40, 33, 18, MEDALS[i], u.TITLE, 0)
		u.runner_avatar(1231, y + 16.5, 25.0, id, out)
		u.txt("You" if i == mine else rows[i][1], 1250, y, 66, 33, 18, u.WHITE, u.TITLE, 0)
		if out and i != mine:
			u.txt("Next gate", 1318, y, 90, 33, 15, u.GOLD, u.BODY)
			continue
		for heart in int(rows[i][3]):
			_draw_heart(u, 1340.0 + float(heart) * 24.0, y + 17.0, 8.5, heart < rows[i][2], 1.0)
	u.slab(Rect2(26, 632, 152, 80), INK, 20, MEDALS[mine], 3)
	u.txt(PLACES[mine], 34, 632, 136, 56, 46, MEDALS[mine])
	u.txt("of %d" % rows.size(), 34, 682, 136, 24, 16, u.PALE, u.BODY)

static func _pointer(u, center: Vector2, angle: float, color: Color) -> void:
	var points := PackedVector2Array()
	for v in [Vector2(0, -16), Vector2(14, -1), Vector2(5, -1), Vector2(5, 14),
			Vector2(-5, 14), Vector2(-5, -1), Vector2(-14, -1)]:
		points.append(center + v.rotated(angle))
	u.draw_colored_polygon(points, color)

## The box under the map. Each line is its text, place and colour.
static func _card(u, tint: Color, height: int, caption: String, px: int, lines: Array) -> void:
	u.slab(Rect2(1174, 268, 244, height), INK, 16, tint, 2)
	u.txt(caption, 1184, 272, 224, 29, px, tint)
	for line in lines:
		var r: Rect2 = line[1]
		u.txt(line[0], r.position.x, r.position.y, r.size.x, r.size.y, 19, line[2])

static func _map_frame(u, picture: Texture2D) -> void:
	u.slab(Rect2(1174, 18, 244, 212), INK, 14, u.CYAN, 2)
	u.draw_rect(Rect2(1178, 18, 236, 4), u.RED)
	u.draw_rect(Rect2(1178, 226, 236, 4), HUD_BLUE)
	if picture:
		u.draw_texture_rect(picture, MAP, false)

# --- What goes into them ---

## The mirror, how close the nearest monster is, and the race itself.
static func _pursuit(u, hud, m, position: Vector3) -> void:
	var gap := INF
	var closest_giant := false
	for a in m.runners:
		if a.zombie and a.flung <= 0.0 and a.pos.z >= position.z - 2.0:
			var d := position.distance_to(a.pos)
			if a.giant and d <= 30.0:
				gap = d
				closest_giant = true
				break
			if d < gap:
				gap = d
				closest_giant = a.giant
	if u.g.rear_view:
		hud.add(_mirror, [u.g.rear_view.get_texture()])
	var pursuer: String = m.giant_name() if closest_giant else ["Zombies", "Piglins", "Endermen"][m.giant_era()]
	if m.boss_rush:
		pursuer = "Behind"
	var z_label := "Clear behind!" if gap == INF else ("%s   %d m" % [pursuer, roundi(gap)])
	var z_col: Color = u.RED if (closest_giant and gap <= 15.0) else (u.GREEN if (gap == INF or gap > 10.0) else u.GOLD)
	hud.add(_tag, [Rect2(1184,141,212,43), INK, u.NAVY, z_label, 18 if closest_giant else 19, z_col, 22, 0, 8.0])
	if m.boss_rush:
		return
	var tier: int = m.zone_tier(position.z)
	var stage_col: Color = Color("ff8c42") if tier == 2 else (Color("e07aff") if tier == 3 else u.PALE)
	var stage_border: Color = Color("ff5c2b") if tier == 2 else (Color("d84cff") if tier == 3 else INK)
	hud.add(_tag, [Rect2(1176,189,228,34), INK, stage_border, "Stage %d • %s" % [1 if tier < 2 else tier, m.TIER_NAMES[tier]], 17, stage_col, 15, 2 if tier >= 2 else 0, 8.0])
	var order: Array = m.race.standings(m)
	hud.add(_standings, [order.map(func(a): return [a.id, a.name, a.hp, a.max_hp, a.knocked_out]), order.find(m.player)])

## Whose turf this is, and whether anyone can see the player.
static func _cover_story(u, hud, m, position: Vector3) -> void:
	var p = m.player
	var turf_txt := "Red Turf  •  Danger!"
	var turf_col: Color = Color("ff8096")
	var turf_border: Color = u.RED
	var turf_bg: Color = Color("561224eb")
	if position.z >= 0.0:
		if m.flags[1].state != "home":
			turf_txt = "Blue Side  •  Flag Taken!"
		elif m.boosts.shield <= 0.0 and (p.zapped > 0.0 or p.regen_wait > 6.0):
			turf_txt = "Blue Side  •  Under fire!"
		elif p.spotted > 0.0:
			turf_txt = "Blue Side  •  Alert!"
			turf_col = u.GOLD
			turf_border = u.GOLD
			turf_bg = Color("52360aeb")
		else:
			turf_txt = "Blue Side  •  Home turf"
			turf_col = u.CYAN
			turf_border = u.CYAN
			turf_bg = INK
	hud.add(_tag, [Rect2(26, 204, 292, 38), turf_bg, turf_border, turf_txt, 19, turf_col])
	var below := Rect2(26, 248, 292, 42)
	if p.cloak > 0.0:
		hud.add(_tag, [below, Color("35176eeb"), u.CYAN, "CLOAKED  •  %ds" % ceili(p.cloak), 20, u.CYAN])
	elif p.spotted > 0.0:
		hud.add(_tag, [below, Color("691326eb"), u.GOLD, "SPOTTED!  Hide or blast!", 19, u.GOLD])
	elif p.hidden:
		hud.add(_tag, [below, Color("0d523deb"), u.GREEN, "HIDDEN IN BUSH", 20, u.GREEN])
	elif p.crouch:
		hud.add(_tag, [below, Color("0d474feb"), u.CYAN, "SNEAKING", 20, u.PALE])

static func _gathering(u, hud, m, target: Dictionary) -> void:
	var shop = m.workshop
	hud.add(_bag, [shop.can_craft(m), Workbench.MATERIALS.map(func(key): return shop.materials[key])])
	if not target.is_empty():
		hud.add(_harvest, [target.resource, shop.label(target), float(shop.damage.get(target.id, 0)) / shop.strength(target), shop.COLORS[target.resource]])

## Big letters for the seconds when the camera has swung round to the giant.
static func _giant_moment(u) -> void:
	var game = u.g
	var m = game.sim
	var turned: float = m.giant_turn()
	var beat := 1.0 + 0.05 * sin(game.timer * 13.0)
	var tint: Color = [Color("8dff6a"), Color("ff9a3c"), Color("e28bff")][clampi(m.giant_era(), 0, 2)]
	u.slab(Rect2(420, 30, 600, 54), INK, 21, tint, 3)
	u.txt("%s is right behind you!" % m.giant_name(), 436, 30, 568, 54, 28, tint)
	var call_out := "RUN, %s!" % str(game.prefs.player_name).to_upper()
	u.txt(call_out, 220, 676.0 + 60.0 * (1.0 - turned), 1000, 110, roundi(84.0 * beat * turned) + 1, tint)

static func _detour_panel(u, hud, pos: Vector3) -> void:
	var game = u.g
	# Off the road, or in a village before reaching the shops, give
	# priority to discoveries. An explicit map choice wins everywhere.
	var zone: int = game.track.zone_index(pos.z)
	var near_fork: bool = game.track.is_safe_camp(pos.z) and -pos.z - zone * game.track.checkpoint_spacing < 62.0
	if game.marked_place >= 0 or game.exploring or near_fork or absf(pos.x) > 36.5:
		_explore_panel(u, hud, pos, zone)
		return
	var option := Guide.detour(game.sim)
	if option.is_empty():
		_explore_panel(u, hud, pos, zone)
		return
	var camp := not option.has("opened")
	var tint: Color = u.GREEN if camp else u.GOLD
	var caption: String = "Optional stop" if camp else "Chests   %d / %d" % [option.opened, option.total]
	if option.has("target"):
		var point: Vector3 = option.target
		var distance := roundi(Vector2(point.x - pos.x, point.z - pos.z).length())
		hud.add(_card, [tint, 76, caption, 18, [["%s   %d m" % [option.name, distance], Rect2(1220, 299, 186, 38), u.WHITE]]])
		hud.add(_pointer, [Vector2(1200, 319), Guide.screen_angle(game.camera, pos, point), tint])
	else:
		hud.add(_card, [tint, 76, caption, 18, [["All chests found!", CARD_LINE, u.WHITE]]])

static func _explore_panel(u, hud, pos: Vector3, zone: int) -> void:
	var game = u.g
	if game.marked_place >= 0:
		hud.add(_card, [u.CYAN, 76, "Hold Q to follow pin", 19, [["WASD to explore", CARD_LINE, u.WHITE]]])
		return
	var choices: Array[Dictionary] = []
	var found := 0
	var total := 0
	for place in game.track.places:
		if place.zone != zone:
			continue
		total += 1
		if game.sim.found_places.has(place.id):
			found += 1
			if place.has("stash") and not game.sim.stars[place.stash].taken and pos.distance_to(place.pos) < 19.0:
				var clue := "between the cottages!" if place.kind == "hamlet" else "through the trees!"
				hud.add(_card, [u.GOLD, 76, "Follow the coins", 19, [[clue, CARD_LINE, u.WHITE]]])
				return
		else:
			choices.append(place)
	var caption := "Stars here   %d / %d" % [found, total]
	choices.sort_custom(func(a, b): return pos.distance_squared_to(a.pos) < pos.distance_squared_to(b.pos))
	var lines := []
	if choices.is_empty():
		lines.append(["All stars found!", CARD_LINE, u.GREEN])
	var nearest := choices.slice(0, 2)
	for i in nearest.size():
		var point: Vector3 = nearest[i].pos
		var distance := roundi(Vector2(point.x - pos.x, point.z - pos.z).length())
		lines.append(["%s   %d m" % [nearest[i].name, distance], Rect2(1220, 301 + i * 33, 186, 36), u.WHITE])
	hud.add(_card, [u.GOLD, 109 if nearest.size() == 2 else 76, caption, 18, lines])
	for i in nearest.size():
		hud.add(_pointer, [Vector2(1200, 319 + i * 33), Guide.screen_angle(game.camera, pos, nearest[i].pos), u.GOLD])

static func _in_hud_zone(sp: Vector2, game) -> bool:
	if Rect2(14.0, 14.0, 324.0, 348.0).has_point(sp):
		return true
	if Rect2(1148.0, 10.0, 286.0, 302.0 if game.mode == "flag" else 392.0).has_point(sp):
		return true
	var top_h: float = 315.0 if game.announce_left > 0.0 else 210.0
	if Rect2(396.0, 14.0, 648.0, top_h).has_point(sp):
		return true
	return false

## What a friend is saying, in a white bubble above their head.
static func _speech(u, at: Vector2, line: String, fade: float) -> void:
	var width: float = u.TITLE.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 28.0
	var paper := Color(1.0, 1.0, 1.0, 0.95 * fade)
	u.slab(Rect2(at.x - width * 0.5, at.y - 38.0, width, 32.0), paper, 14)
	u.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -7), at + Vector2(8, -7), at + Vector2(0, 5)]), paper)
	u.txt(line, at.x - width * 0.5, at.y - 38.0, width, 32.0, 18, Color(0.05, 0.12, 0.27, fade), u.TITLE, 1, false)

static func nameplates(u):
	var game = u.g
	if game.sim.giant_turn() > 0.0:
		return
	var speech: Array[Callable] = []
	for a in game.sim.runners:
		if a.id==0 or a.knocked_out:
			continue
		if a.zombie:
			if game.mode != "adventure" or a.flung > 0.0:
				continue
			var player = game.sim.player
			var ready: bool = player.swing <= 0.0 and player.stun <= 0.0 and not player.knocked_out
			var in_reach: bool = ready and game.sim.sword_can_hit(player, a, game.iso_aim_direction)
			var show_bar: bool = in_reach or a.giant or a.hp < a.max_hp
			if not show_bar and a.windup <= 0.0:
				continue
			var zpt: Vector3 = a.pos + Vector3.UP * (5.2 if a.giant else 2.55)
			if game.camera.is_position_behind(zpt):
				continue
			var zsp: Vector2 = game.camera.unproject_position(zpt) - u.margin
			if a.windup > 0.0 and absf(zsp.x - 720.0) < 700.0 and zsp.y > 20.0 and zsp.y < 790.0:
				# About to strike: shown even through trees, walls and panels.
				_warning(u, zsp + Vector2(0.0, -46.0 if a.giant else -20.0))
			if not show_bar:
				continue
			# Keep a giant's bar below the messages instead of losing it behind them.
			if a.giant and absf(zsp.x - 720.0) < 324.0 and zsp.y > -60.0:
				zsp.y = maxf(zsp.y, (315.0 if game.announce_left > 0.0 else 210.0) + 48.0)
			if zsp.y < 100.0 or zsp.y > 710.0 or absf(zsp.x - 720.0) > 650.0 or _in_hud_zone(zsp, game):
				continue
			var bw_z := 92.0 if a.giant else 54.0
			var bh_z := 12.0 if a.giant else 8.0
			var frac_z := clampf(float(a.hp) / float(maxi(1, int(a.max_hp))), 0.0, 1.0)
			if a.giant:
				u.slab(Rect2(zsp.x - bw_z * 0.5 - 6.0, zsp.y - 28.0, bw_z + 12.0, 20.0), INK, 8, u.GOLD, 1)
				u.txt(game.sim.giant_name(), zsp.x - bw_z * 0.5 - 6.0, zsp.y - 28.0, bw_z + 12.0, 20.0, 12, u.GOLD)
			if in_reach:
				u.slab(Rect2(zsp.x - bw_z * 0.5 - 4, zsp.y - bh_z * 0.5 - 3, bw_z + 8, bh_z + 6), u.GOLD, 6)
			u.slab(Rect2(zsp.x - bw_z * 0.5, zsp.y - bh_z * 0.5, bw_z, bh_z), INK, 4)
			u.slab(Rect2(zsp.x - bw_z * 0.5 + 2.0, zsp.y - bh_z * 0.5 + 2.0, maxf(2.0, (bw_z - 4.0) * frac_z), bh_z - 4.0), Color("ff9f15") if a.giant else u.RED, 3)
			continue
		var point = a.pos+Vector3.UP*2.7
		var distance: float = game.sim.player.pos.distance_to(point) if game.mode == "adventure" else game.camera.position.distance_to(point)
		var speaking: bool = a.say_left > 0.0
		if (distance < 3 and not speaking) or distance > 59.0 or game.camera.is_position_behind(point):
			continue
		if a.side != 1 and (a.cloak > 0.0 or (a.hidden and distance > 10.0)):
			continue
		# Name tags over a fight hide the monsters, so drop them until it ends.
		if game.mode == "adventure" and not speaking and game.sim.runners.any(func(z): return z.zombie and z.flung <= 0.0 and z.flat().distance_to(a.flat()) < 11.0):
			continue
		var screen = game.camera.unproject_position(point)-u.margin
		if screen.y<175 or screen.y>706 or abs(screen.x-720)>630 or _in_hud_zone(screen, game):
			continue
		if speaking:
			speech.append(_speech.bind(u, screen, a.say, clampf(a.say_left * 5.0, 0.0, 1.0)))
			continue
		var x = screen.x-40
		var y = screen.y-30
		u.slab(Rect2(x,y,80,30),HUD_BLUE if a.side==1 else u.RED,10,AHEAD if a.carry else INK,2)
		u.txt(a.name,x+3,y,74,30,18)
		if game.mode == "flag" and not game.exploring:
			var m_hp := maxi(1, int(a.max_hp))
			var c_hp := clampi(int(a.hp), 0, m_hp)
			var bar_col: Color = u.GREEN if c_hp >= 3 else (u.GOLD if c_hp == 2 else u.RED)
			var bw := (76.0 - float(m_hp - 1) * 3.0) / float(m_hp)
			u.slab(Rect2(x, y + 31, 80, 9), INK, 4)
			for hi in m_hp:
				u.draw_rect(Rect2(x + 2.0 + float(hi) * (bw + 3.0), y + 33.0, bw, 5.0), bar_col if hi < c_hp else Color("ffffff25"))
		elif game.mode == "run" and not game.exploring:
			for hi in int(a.max_hp):
				_draw_heart(u, screen.x + (float(hi) - float(a.max_hp - 1) * 0.5) * 23.0, y + 42.0, 8.5, hi < a.hp, 1.0)
			if a.windup > 0.0:
				_warning(u, Vector2(screen.x, y - 18.0))
		if a.side == -1:
			if a.stun > 0.0:
				var sc_n := Vector2(screen.x, y - 42.0)
				for ring_j in 2:
					var spts := PackedVector2Array()
					var ang0: float = game.timer * 8.5 + float(ring_j) * PI
					for sk in 14:
						var frac := float(sk) / 13.0
						var ang := ang0 + frac * TAU * 1.3
						spts.append(sc_n + Vector2(cos(ang), sin(ang)) * (3.0 + frac * 11.0))
					u.draw_polyline(spts, u.CYAN if ring_j == 0 else u.GOLD, 2.2, true)
				var is_zapped: bool = a.zapped > 0.0
				u.slab(Rect2(x - 6, y - 28, 92, 24), Color("0a3466eb") if is_zapped else Color("5e4000eb"), 9, u.CYAN if is_zapped else u.GOLD, 2)
				u.txt("ZAPPED!" if is_zapped else "STUN", x - 6, y - 28, 92, 24, 14, u.CYAN if is_zapped else u.GOLD)
			elif a.alert >= 0.9:
				u.draw_circle(Vector2(screen.x, y - 16), 13, u.RED)
				u.draw_arc(Vector2(screen.x, y - 16), 13, 0, TAU, 16, u.GOLD, 2.0)
				u.txt("!", screen.x - 10, y - 29, 20, 26, 20, u.GOLD)
			elif a.alert >= 0.4:
				u.draw_circle(Vector2(screen.x, y - 16), 13, Color("664c00eb"))
				u.draw_arc(Vector2(screen.x, y - 16), 13, 0, TAU, 16, u.GOLD, 2.0)
				u.txt("?", screen.x - 10, y - 29, 20, 26, 20, u.GOLD)
	# Friends speak over every bar and name tag.
	for line in speech:
		line.call()

## About to strike.
static func _warning(u, at: Vector2) -> void:
	u.draw_circle(at, 15.0, u.RED)
	u.draw_arc(at, 15.0, 0, TAU, 18, u.WHITE, 2.5, true)
	u.txt("!", at.x - 12.0, at.y - 15.0, 24, 30, 24, u.WHITE)

static func loot_labels(u) -> void:
	var game = u.g
	var last_reward_y := INF
	for f in game.floaters:
		if game.camera.is_position_behind(f.pos):
			continue
		var at: Vector2 = game.camera.unproject_position(f.pos) - u.margin
		var age: float = 0.9 - f.left
		at.y -= age * 46.0
		if f.get("gather", false):
			# Keep the reward clear of the player's head and the last pickup.
			var hero: Vector2 = game.camera.unproject_position(game.sim.player.pos) - u.margin
			at.y = minf(at.y, minf(hero.y - 80.0 - age * 46.0, last_reward_y - 29.0))
			last_reward_y = at.y
		var baseline := (at + Vector2(-140, 3)).round()
		var opacity := clampf(f.left * 3.0, 0.0, 1.0)
		u.draw_string_outline(u.TITLE, baseline, f.text, HORIZONTAL_ALIGNMENT_CENTER, 280, 23, 6, Color(INK, opacity))
		u.draw_string(u.TITLE, baseline, f.text, HORIZONTAL_ALIGNMENT_CENTER, 280, 23, Color(u.GOLD, opacity))

static func item_labels(u) -> void:
	var game = u.g
	if game.sim.giant_turn() > 0.0:
		return
	var labels := {
		"shockwave": ["BLAST WAVE", u.GOLD],
		"cloak": ["STEALTH CLOAK", Color("a26bff")],
		"turbo": ["TURBO", Color("ff9f15")],
		"sword": ["SWORD", u.CYAN],
		"pickaxe": ["PICKAXE", u.GOLD],
		"forge": ["ARMOR FORGE", Color("ff6b2b")],
		"aegis": ["BLAST SHIELD", u.CYAN],
		"magnet": ["COIN MAGNET" if game.mode == "run" else "TEAM CORE", u.GREEN],
		"apple": ["APPLE", u.GREEN],
		"bread": ["BREAD", u.GREEN],
		"chicken": ["CHICKEN", u.GREEN],
		"bow": ["BOW", u.CYAN],
		"guard": ["SHIELD", u.CYAN],
		"key": ["SKY KEY", u.GOLD],
		"quiver": ["ARROWS", u.CYAN],
	}
	var iso: bool = game.mode == "adventure"
	var eye: Vector3 = game.sim.player.pos if iso else game.camera.global_position
	for id in game.party.nearby_item_ids():
		var entry: Dictionary = game.sim.items[id]
		if entry.taken:
			continue
		var ipos: Vector3 = entry.pos + Vector3.UP * 1.15
		var distance_sq := eye.distance_squared_to(ipos)
		if (not iso and distance_sq < 2.5 * 2.5) or distance_sq > 28.0 * 28.0 or game.camera.is_position_behind(ipos):
			continue
		var sp: Vector2 = game.camera.unproject_position(ipos) - u.margin
		if sp.x < 70.0 or sp.x > 1370.0 or sp.y < 140.0 or sp.y > 670.0 or _in_hud_zone(sp, game):
			continue
		var spec: Array = labels.get(str(entry.kind), [str(entry.kind).to_upper(), u.WHITE])
		var ltxt: String = str(spec[0])
		var lcol: Color = spec[1]
		var lw: float = clampf(float(ltxt.length()) * 9.5 + 24.0, 74.0, 148.0)
		u.slab(Rect2(sp.x - lw * 0.5, sp.y - 13.0, lw, 24.0), INK, 10, lcol, 2)
		u.txt(ltxt, sp.x - lw * 0.5, sp.y - 13.0, lw, 24.0, 13, lcol)
	if game.mode == "adventure":
		for place in game.track.places:
			if game.sim.found_places.has(place.id) and game.marked_place != place.id:
				continue
			var distance: float = game.sim.player.pos.distance_to(place.pos)
			if distance > 29 or distance < 5 or game.camera.is_position_behind(place.pos):
				continue
			var point: Vector2 = game.camera.unproject_position(place.pos + Vector3.UP * 3.5) - u.margin
			if point.x < 105 or point.x > 1335 or point.y < 140 or point.y > 670 or _in_hud_zone(point, game):
				continue
			var tint: Color = u.CYAN if game.marked_place == place.id else u.GOLD
			u.slab(Rect2(point.x - 100, point.y - 16, 200, 32), INK, 11, tint, 2)
			AdventureMap.star(u, point + Vector2(-81, 0), 11, tint)
			u.txt(place.name, point.x - 65, point.y - 16, 155, 32, 17)
		var npc_specs := {
			"blacksmith": ["BLACKSMITH", Color("ff9f43")],
			"trader": ["ARROW TRADER", u.CYAN],
			"scout": ["VILLAGE SCOUT", u.GREEN],
		}
		for npc in game.track.npcs:
			var npos: Vector3 = (npc.pos if npc.has("pos") else Vector3(float(npc.get("x", 0.0)), float(npc.get("y", 0.0)), float(npc.get("z", 0.0)))) + Vector3.UP * 2.35
			var ndist: float = game.sim.player.pos.distance_to(npos)
			if ndist > 28.0 or game.camera.is_position_behind(npos):
				continue
			var nsp: Vector2 = game.camera.unproject_position(npos) - u.margin
			if nsp.x < 70.0 or nsp.x > 1370.0 or nsp.y < 140.0 or nsp.y > 670.0 or _in_hud_zone(nsp, game):
				continue
			var nkind: String = str(npc.get("kind", npc.get("type", "scout")))
			var nspec: Array = npc_specs.get(nkind, ["VILLAGER", u.GOLD])
			var ntxt: String = str(nspec[0])
			var ncol: Color = nspec[1]
			var nw: float = clampf(float(ntxt.length()) * 9.5 + 24.0, 88.0, 158.0)
			u.slab(Rect2(nsp.x - nw * 0.5, nsp.y - 13.0, nw, 26.0), INK, 10, ncol, 2)
			u.txt(ntxt, nsp.x - nw * 0.5, nsp.y - 13.0, nw, 26.0, 14, ncol)
		var chest_list: Array = game.sim.chests if not game.sim.chests.is_empty() else game.track.chests
		for ch in chest_list:
			if ch.get("opened", ch.get("taken", false)):
				continue
			var cpos: Vector3 = (ch.pos if ch.has("pos") else Vector3(float(ch.get("x", 0.0)), float(ch.get("y", 0.0)), float(ch.get("z", 0.0)))) + Vector3.UP * 1.35
			var cdist: float = game.sim.player.pos.distance_to(cpos)
			if cdist > 28.0 or game.camera.is_position_behind(cpos):
				continue
			var csp: Vector2 = game.camera.unproject_position(cpos) - u.margin
			if csp.x < 70.0 or csp.x > 1370.0 or csp.y < 140.0 or csp.y > 670.0 or _in_hud_zone(csp, game):
				continue
			var ctxt := "WALK TO OPEN" if cdist < 10.0 else "TREASURE CHEST"
			var cw := 158.0
			u.slab(Rect2(csp.x - cw * 0.5, csp.y - 13.0, cw, 24.0), INK, 10, u.GOLD, 2)
			u.txt(ctxt, csp.x - cw * 0.5, csp.y - 13.0, cw, 24.0, 13, u.GOLD)

static func _draw_heart(u, cx: float, cy: float, sz: float, filled: bool, pulse: float) -> void:
	var pts := PackedVector2Array([
		Vector2(cx, cy + sz * 0.85),
		Vector2(cx - sz * 0.95, cy - sz * 0.05),
		Vector2(cx - sz * 0.95, cy - sz * 0.52),
		Vector2(cx - sz * 0.48, cy - sz * 0.88),
		Vector2(cx, cy - sz * 0.42),
		Vector2(cx + sz * 0.48, cy - sz * 0.88),
		Vector2(cx + sz * 0.95, cy - sz * 0.52),
		Vector2(cx + sz * 0.95, cy - sz * 0.05),
	])
	if filled:
		u.draw_colored_polygon(pts, Color(0.95, 0.16, 0.28, pulse))
		u.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1.0, 0.72, 0.78, pulse), 1.6, true)
		u.draw_circle(Vector2(cx - sz * 0.36, cy - sz * 0.34), sz * 0.16, Color(1.0, 1.0, 1.0, 0.65))
	else:
		u.draw_colored_polygon(pts, Color(1.0, 1.0, 1.0, 0.12))
		u.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1.0, 1.0, 1.0, 0.32), 1.5, true)

static func _draw_red_head(u, cx: float, cy: float, sz: float, highlight: bool) -> void:
	var r := sz * 0.5
	u.slab(Rect2(cx - r - 2.0, cy - r - 2.0, sz + 4.0, sz + 4.0), u.GOLD if highlight else Color.WHITE, maxi(6, int(sz * 0.28)), u.GOLD if highlight else u.NAVY, 2)
	u.slab(Rect2(cx - r, cy - r, sz, sz), Color("dd234b"), maxi(5, int(sz * 0.22)))
	u.slab(Rect2(cx - r + 3.0, cy - r + sz * 0.28, sz - 6.0, sz * 0.44), u.NAVY, 4)
	var eye_y := cy + sz * 0.005
	u.draw_rect(Rect2(cx - sz * 0.20, eye_y - sz * 0.10, sz * 0.13, sz * 0.20), u.GOLD)
	u.draw_rect(Rect2(cx + sz * 0.07, eye_y - sz * 0.10, sz * 0.13, sz * 0.20), u.GOLD)

static func _draw_mini_flag(u, cx: float, cy: float, fside: int, pulsing: bool) -> void:
	var col: Color = HUD_BLUE if fside == 1 else u.RED
	var rim: Color = u.GOLD if pulsing else Color.WHITE
	u.draw_line(Vector2(cx - 5.0, cy + 9.0), Vector2(cx - 5.0, cy - 9.0), rim, 2.5)
	var tri := PackedVector2Array([Vector2(cx - 4.0, cy - 9.0), Vector2(cx + 8.0, cy - 4.0), Vector2(cx - 4.0, cy + 1.0)])
	u.draw_colored_polygon(tri, col)
	u.draw_polyline(tri + PackedVector2Array([tri[0]]), rim, 1.5, true)

static func _project_overview(cam: Camera3D, vp_size: Vector2, inner: Rect2, world_pos: Vector3, clamp_edge: bool) -> Vector2:
	if cam.is_position_behind(world_pos):
		if not clamp_edge:
			return Vector2(-9999.0, -9999.0)
		var sx_b := clampf(inner.position.x + inner.size.x * 0.5 + (world_pos.x - cam.global_position.x) * 1.4, inner.position.x + 14.0, inner.end.x - 14.0)
		return Vector2(sx_b, inner.end.y - 14.0)
	var raw := cam.unproject_position(world_pos)
	var mapped := Vector2(inner.position.x + raw.x / vp_size.x * inner.size.x, inner.position.y + raw.y / vp_size.y * inner.size.y)
	if clamp_edge:
		return Vector2(clampf(mapped.x, inner.position.x + 14.0, inner.end.x - 14.0), clampf(mapped.y, inner.position.y + 14.0, inner.end.y - 14.0))
	if not inner.grow(-6.0).has_point(mapped):
		return Vector2(-9999.0, -9999.0)
	return mapped

static func flag_glow(u) -> void:
	var game = u.g
	var m = game.sim
	var p = m.player
	var track = game.track
	var pulse := 0.66 + 0.34 * sin(game.timer * 5.8)
	var alerts: Array[Dictionary] = []
	for fside in [1, -1]:
		var f: Dictionary = m.flags[fside]
		if f.state == "home":
			continue
		if p.held_flag == fside:
			alerts.append({
				"target": Vector3(0.0, 0.0, track.flag_z),
				"color": Color("38e8ff") if fside == -1 else u.GOLD,
				"label": "SCORE!  %d m" if fside == -1 else "RETURN!  %d m",
				"fside": fside,
			})
		elif fside == 1:
			alerts.append({
				"target": m.flag_world_pos(1),
				"color": Color("ff3054"),
				"label": "OUR FLAG!  %d m",
				"fside": 1,
			})
		else:
			var by_red: bool = f.state == "carried" and f.owner != null and f.owner.side == -1
			alerts.append({
				"target": m.flag_world_pos(-1),
				"color": Color("ffcf2b"),
				"label": "STEAL BACK!  %d m" if by_red else "RED FLAG!  %d m",
				"fside": -1,
			})
	for al in alerts:
		var target: Vector3 = al.target
		var col: Color = al.color
		var dx: float = target.x - p.pos.x
		var dz: float = target.z - p.pos.z
		var dist := roundi(Vector2(dx, dz).length())
		var label: String = str(al.label) % dist
		var rel := wrapf(atan2(dx, -dz) - game.view, -PI, PI)
		var left_side: float = -u.margin.x
		var top_side: float = -u.margin.y
		var sw: float = u.size.x
		var sh: float = u.size.y
		var band_depths := [22.0, 42.0, 66.0, 90.0, 116.0]
		var band_alphas := [0.26, 0.16, 0.10, 0.055, 0.025]
		var edge_pos := Vector2(720.0, 180.0)
		var arrow_ang := 0.0
		if absf(rel) > 2.2:
			for bi in 5:
				var d: float = band_depths[bi]
				u.draw_rect(Rect2(left_side, top_side + sh - d, sw, d), Color(col.r, col.g, col.b, band_alphas[bi] * pulse))
			edge_pos = Vector2(720.0, 686.0)
			arrow_ang = PI
		elif rel < -0.45:
			for bi in 5:
				var d: float = band_depths[bi]
				u.draw_rect(Rect2(left_side, top_side, d, sh), Color(col.r, col.g, col.b, band_alphas[bi] * pulse))
			edge_pos = Vector2(82.0, 405.0)
			arrow_ang = -PI * 0.5
		elif rel > 0.45:
			for bi in 5:
				var d: float = band_depths[bi]
				u.draw_rect(Rect2(left_side + sw - d, top_side, d, sh), Color(col.r, col.g, col.b, band_alphas[bi] * pulse))
			edge_pos = Vector2(1358.0, 405.0)
			arrow_ang = PI * 0.5
		else:
			for bi in 5:
				var d: float = band_depths[bi] * 0.72
				u.draw_rect(Rect2(left_side, top_side, sw, d), Color(col.r, col.g, col.b, band_alphas[bi] * pulse))
			edge_pos = Vector2(720.0 + clampf(rel * 480.0, -340.0, 340.0), 192.0)
			arrow_ang = rel
		var badge_w := 184.0
		var bx := clampf(edge_pos.x - badge_w * 0.5, 22.0, 1418.0 - badge_w)
		var by := clampf(edge_pos.y - 20.0, 174.0, 692.0)
		u.slab(Rect2(bx, by, badge_w, 40.0), Color(0.03, 0.10, 0.27, 0.90), 16, Color(col.r, col.g, col.b, 0.95), 3)
		_draw_mini_flag(u, bx + 20.0, by + 20.0, int(al.fside), true)
		u.txt(label, bx + 32.0, by, badge_w - 40.0, 40.0, 16, col, u.TITLE, 1)
		var ap := PackedVector2Array()
		var tip := Vector2(bx + badge_w * 0.5, by - 14.0 if absf(rel) <= 2.2 else by + 54.0)
		for v in [Vector2(0, -10), Vector2(9, 7), Vector2(0, 3), Vector2(-9, 7)]:
			ap.append(tip + v.rotated(arrow_ang))
		u.draw_colored_polygon(ap, Color(col.r, col.g, col.b, 0.95))
		var marker_world := target + Vector3.UP * 4.6
		if not game.camera.is_position_behind(marker_world):
			var sp: Vector2 = game.camera.unproject_position(marker_world) - u.margin
			if sp.x > 40.0 and sp.x < 1400.0 and sp.y > 90.0 and sp.y < 710.0:
				var dia := PackedVector2Array([sp + Vector2(0, -16), sp + Vector2(13, 0), sp + Vector2(0, 16), sp + Vector2(-13, 0)])
				u.draw_colored_polygon(dia, Color(col.r, col.g, col.b, 0.35 * pulse))
				u.draw_polyline(dia + PackedVector2Array([dia[0]]), Color(col.r, col.g, col.b, 0.95), 2.5, true)
				_draw_mini_flag(u, sp.x + 1.0, sp.y, int(al.fside), true)

static func _minimap(u, hud) -> void:
	var game = u.g
	var ready: bool = game.map_view and game.map_camera
	hud.add(_map_frame, [game.map_view.get_texture() if ready else null])
	if ready:
		hud.live(_map_icons)
	hud.add(_tag, [Rect2(1218, 226, 156, 32), INK, u.NAVY, "Map  ·  M" if game.mode == "adventure" else "Overview  ·  M", 17, u.WHITE, 14, 0, 0.0])

static func _map_icons(u) -> void:
	var game = u.g
	var p = game.sim.player
	var inner := MAP
	var vp_size := Vector2(game.map_view.size)
	var cam: Camera3D = game.map_camera
	# Project mode-specific landmarks first so runner heads stay clear on top.
	if game.mode == "flag":
		for fside in [1, -1]:
			var f: Dictionary = game.sim.flags[fside]
			if f.state == "carried":
				continue
			var fpos := _project_overview(cam, vp_size, inner, game.sim.flag_world_pos(fside) + Vector3.UP * 2.0, true)
			if fpos.x > -1000.0:
				var ring_c: Color = u.GOLD if f.state == "dropped" else (u.CYAN if fside == 1 else Color("ff8096"))
				u.draw_circle(fpos, 11.0 if f.state == "dropped" else 9.0, Color(ring_c.r, ring_c.g, ring_c.b, 0.42 if f.state == "dropped" else 0.25))
				_draw_mini_flag(u, fpos.x + 1.0, fpos.y, fside, f.state == "dropped")
	elif game.mode == "adventure":
		var zone: int = game.track.zone_index(p.pos.z)
		for place in game.track.places:
			var marked: bool = place.id == game.marked_place
			if not marked and (place.zone != zone or game.sim.found_places.has(place.id)):
				continue
			var star := _project_overview(cam, vp_size, inner, place.pos, marked)
			if star.x > -1000.0:
				u.draw_circle(star, 12, INK)
				AdventureMap.star(u, star, 11, u.CYAN if marked else u.GOLD)
		var ch_list: Array = game.sim.chests if not game.sim.chests.is_empty() else game.track.chests
		for ch in ch_list:
			if ch.get("opened", false):
				continue
			var chp := _project_overview(cam, vp_size, inner, ch.pos + Vector3.UP * 0.6, false)
			if chp.x > -1000.0:
				u.draw_rect(Rect2(chp.x - 5.0, chp.y - 5.0, 10.0, 10.0), u.GOLD)
				u.draw_rect(Rect2(chp.x - 3.0, chp.y - 3.0, 6.0, 6.0), Color("8a4d0e"))
		var npc_cols := {"blacksmith": Color("ff9f43"), "trader": Color("d86bff"), "scout": u.CYAN}
		for npc in game.track.npcs:
			var np := _project_overview(cam, vp_size, inner, npc.pos + Vector3.UP * 1.0, false)
			if np.x > -1000.0:
				var nc: Color = npc_cols.get(str(npc.kind), u.GREEN)
				var dia := PackedVector2Array([np + Vector2(0, -7), np + Vector2(7, 0), np + Vector2(0, 7), np + Vector2(-7, 0)])
				u.draw_colored_polygon(dia, nc)
				u.draw_polyline(dia + PackedVector2Array([dia[0]]), u.NAVY, 1.5, true)
		for a in game.sim.runners:
			if not a.zombie or a.flung > 0.0:
				continue
			var zp := _project_overview(cam, vp_size, inner, a.pos + Vector3.UP * 1.2, false)
			if zp.x > -1000.0:
				if a.giant:
					u.draw_circle(zp, 8.5, Color("ff5c2b"))
					u.draw_arc(zp, 8.5, 0, TAU, 16, u.GOLD, 2.0)
				else:
					u.draw_circle(zp, 4.5, u.RED)
	# Red rivals first (CTF), then Blue teammates, then Lucian on top.
	if game.mode == "flag":
		for a in game.sim.runners:
			if a.side != -1 or a.cloak > 0.0 or (a.hidden and not a.carry):
				continue
			var rp := _project_overview(cam, vp_size, inner, a.pos + Vector3.UP * 1.6, a.held_flag != 0)
			if rp.x > -1000.0:
				_draw_red_head(u, rp.x, rp.y, 24.0, a.held_flag != 0)
				if a.held_flag != 0:
					_draw_mini_flag(u, rp.x + 14.0, rp.y - 10.0, a.held_flag, true)
	for a in game.sim.runners:
		if a.side != 1 or a.id == 0 or a.id >= game.sim.squad:
			continue
		var bp := _project_overview(cam, vp_size, inner, a.pos + Vector3.UP * 1.6, a.held_flag != 0)
		if bp.x > -1000.0:
			u.draw_circle(bp, 14.5, u.GOLD if a.held_flag != 0 else u.CYAN)
			u.runner_avatar(bp.x, bp.y, 25.0, a.id, false)
			if a.held_flag != 0:
				_draw_mini_flag(u, bp.x + 14.0, bp.y - 10.0, a.held_flag, true)
	var pp := _project_overview(cam, vp_size, inner, p.pos + Vector3.UP * 1.6, true)
	if pp.x > -1000.0:
		var wedge := PackedVector2Array()
		var facing: float = game.view
		if game.mode == "adventure":
			facing = (p.swing_heading if p.swing > 0 else p.heading) - game.screen_heading()
		for v in [Vector2(0, -24), Vector2(8, -12), Vector2(-8, -12)]:
			wedge.append(pp + v.rotated(facing))
		u.draw_colored_polygon(wedge, AHEAD)
		u.draw_circle(pp, 19.0, AHEAD)
		u.runner_avatar(pp.x, pp.y, 32.0, 0, false)
		if p.held_flag != 0:
			_draw_mini_flag(u, pp.x + 17.0, pp.y - 13.0, p.held_flag, true)
