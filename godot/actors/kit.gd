extends RefCounted

## Shared meshes for articulated couriers and chasers. Godot's -Z is forward.
const ShapeBuilder = preload("geometry.gd")
const NAVY := Color("102458")
const BLACK := Color("060e27")
const ICE := Color("f6fbff")
const SILVER := Color("b0c9e6")
const GOLD := Color("ffbf16")
const LEMON := Color("ffe85d")
const BLUE := Color("0960f4")
const RED := Color("ff233f")
const CYAN := Color("57faff")
const ORANGE := Color("ff9f15")
const SKIN := Color("91d826")
const MOSS := Color("639b15")
const VIOLET := Color("8131c5")
const SCARVES := [GOLD, Color("80ff06"), Color("ff54bd"), Color("9b58ff")]
const SKINS := [
	{"name": "Sky", "paint": BLUE, "signal": CYAN},
	{"name": "Ranger", "paint": Color("17b86a"), "signal": LEMON},
	{"name": "Solar", "paint": Color("f59b14"), "signal": CYAN},
	{"name": "Star", "paint": Color("8a44f5"), "signal": CYAN},
	{"name": "Blaze", "paint": Color("f4552b"), "signal": LEMON},
	{"name": "Frost", "paint": Color("dceeff"), "signal": Color("2294ff")},
]
const ARMOR_TIERS := [
	{"name": "Recruit", "short": "Recruit", "plates": 0, "pace": 1.00, "primary": Color("0960f4"), "trim": Color("57faff"), "glow": Color.BLACK, "metal": 0.0, "blade": Color("b0c9e6"), "blade_glow": Color("57faff")},
	{"name": "Iron Armor", "short": "Iron", "plates": 1, "pace": 1.03, "primary": Color("cfd9e6"), "trim": Color("8fa5c4"), "glow": Color("4a6380"), "metal": 0.48, "blade": Color("e2edf8"), "blade_glow": Color("8ad4ff")},
	{"name": "Gold Armor", "short": "Gold", "plates": 2, "pace": 1.06, "primary": Color("ffbf16"), "trim": Color("fff08a"), "glow": Color("9a6200"), "metal": 0.65, "blade": Color("ffd230"), "blade_glow": Color("fff39c")},
	{"name": "Diamond Armor", "short": "Diamond", "plates": 3, "pace": 1.09, "primary": Color("2be4ff"), "trim": Color("b3fcff"), "glow": Color("0b79a8"), "metal": 0.72, "blade": Color("3cf2ff"), "blade_glow": Color("b8ffff")},
	{"name": "Netherite Armor", "short": "Netherite", "plates": 4, "pace": 1.12, "primary": Color("2b2333"), "trim": Color("ff6b2b"), "glow": Color("9d28f5"), "metal": 0.86, "blade": Color("382a45"), "blade_glow": Color("ff6b2b")},
]
const OUTFITS := [
	{"name": "Classic", "short": "Classic", "cost": 0, "color": Color("3b82f6"), "accent": Color("ffdb27")},
	{"name": "Explorer", "short": "Explorer", "cost": 1, "color": Color("c28e54"), "accent": Color("7d4f24")},
	{"name": "Cyber Ninja", "short": "Ninja", "cost": 2, "color": Color("1f263b"), "accent": Color("57faff")},
	{"name": "Royal Knight", "short": "Knight", "cost": 2, "color": Color("cfd9e6"), "accent": Color("ffbf16")},
	{"name": "Space Captain", "short": "Captain", "cost": 3, "color": Color("eef5ff"), "accent": Color("dd234b")},
	{"name": "Shadow Dragon", "short": "Dragon", "cost": 4, "color": Color("3b1d5a"), "accent": Color("ff6b2b")},
]
const HATS := [
	{"name": "None", "short": "None", "cost": 0, "color": Color("5f7ea8"), "accent": Color("94b8de")},
	{"name": "Royal Crown", "short": "Crown", "cost": 1, "color": Color("ffbf16"), "accent": Color("ff2e54")},
	{"name": "Wizard Hat", "short": "Wizard", "cost": 1, "color": Color("5d35d6"), "accent": Color("ffe85d")},
	{"name": "Knight Plume", "short": "Plume", "cost": 2, "color": Color("ff2e54"), "accent": Color("cfd9e6")},
	{"name": "Dino Hood", "short": "Dino", "cost": 2, "color": Color("1fd16b"), "accent": Color("a6ff4f")},
	{"name": "Dragon Horns", "short": "Horns", "cost": 3, "color": Color("2b2333"), "accent": Color("ff6b2b")},
]
const CAPES := [
	{"name": "None", "short": "None", "cost": 0, "color": Color("5f7ea8"), "accent": Color("94b8de"), "cloth": false},
	{"name": "Hero Cape", "short": "Hero", "cost": 1, "color": Color("b80c2a"), "accent": Color("ffbf16"), "cloth": true},
	{"name": "Star Cape", "short": "Star", "cost": 2, "color": Color("3920a8"), "accent": Color("ffe85d"), "cloth": true},
	{"name": "Jet Wings", "short": "Jet", "cost": 2, "color": Color("38bdf8"), "accent": Color("0e2d6d"), "cloth": false},
	{"name": "Flame Cape", "short": "Flame", "cost": 3, "color": Color("d94800"), "accent": Color("ffe85d"), "cloth": true},
	{"name": "Dragon Wings", "short": "Dragon", "cost": 4, "color": Color("6b21a8"), "accent": Color("ff6b2b"), "cloth": false},
]
const SETS := [
	{"name": "Sky Hero", "outfit": 0, "hat": 0, "cape": 1, "skin": 0, "discount": 0},
	{"name": "Jungle Dino", "outfit": 1, "hat": 4, "cape": 1, "skin": 1, "discount": 1},
	{"name": "Star Wizard", "outfit": 2, "hat": 2, "cape": 2, "skin": 3, "discount": 1},
	{"name": "Royal Champion", "outfit": 3, "hat": 1, "cape": 1, "skin": 2, "discount": 1},
	{"name": "Space Ace", "outfit": 4, "hat": 3, "cape": 3, "skin": 5, "discount": 2},
	{"name": "Shadow Dragon", "outfit": 5, "hat": 5, "cape": 5, "skin": 4, "discount": 3},
]

var paint: Color
var accent_paint: Color
var trim: Color
var signal_colour: Color
var body_scale := Vector3.ONE
var zombie: bool
var creeper := false
var variant := 0
var skin_tone := SKIN
var pants_colour := Color("6d28d9")
var trim_dark := Color("0f4478")
var eye_patch := false
var meshes: Dictionary = {}


func _init(side: int, chaser: bool, scarf: Color, skin_index := -1, character_variant := 0, giant_zombie := false, is_creeper := false) -> void:
	zombie = chaser
	creeper = is_creeper
	variant = character_variant
	trim = scarf
	accent_paint = BLUE
	body_scale = Vector3.ONE
	if creeper:
		zombie = true
		skin_tone = Color("3dc73a")
		paint = Color("3dc73a")
		trim_dark = Color("238022")
		pants_colour = Color("2da62b")
		body_scale = Vector3(0.96, 1.04, 0.96)
		signal_colour = Color("163a15")
	elif zombie:
		if giant_zombie:
			variant = 4
			body_scale = Vector3(2.35, 2.35, 2.35)
			skin_tone = Color("54ad24")
			paint = Color("1864ab")
			trim_dark = Color("0f4478")
			pants_colour = Color("5b21b6")
			signal_colour = Color("ff4b2b")
		else:
			match posmod(variant, 4):
				0:
					skin_tone = SKIN
					paint = Color("1c7ed6")
					trim_dark = Color("11508a")
					pants_colour = Color("6d28d9")
				1:
					skin_tone = Color("68b832")
					paint = Color("228be6")
					trim_dark = Color("145896")
					pants_colour = Color("7c3aed")
				2:
					skin_tone = Color("4ec47a")
					paint = Color("1971c2")
					trim_dark = Color("0e467a")
					pants_colour = Color("5b21b6")
					eye_patch = true
				_:
					skin_tone = Color("6ecfd6")
					paint = Color("339af0")
					trim_dark = Color("1a5c96")
					pants_colour = Color("7048e8")
			signal_colour = LEMON
	elif side == 1 and skin_index >= 0:
		var skin: Dictionary = SKINS[posmod(skin_index, SKINS.size())]
		paint = skin.paint
		accent_paint = skin.paint.lightened(0.15)
		signal_colour = skin.signal
	elif side == 1:
		match posmod(variant, 4):
			1:
				# Pip: nimble turquoise-mint scout with neon lime accents & scarf.
				paint = Color("00c4a7")
				accent_paint = Color("80ff06")
				signal_colour = CYAN
				trim = Color("80ff06")
				body_scale = Vector3(0.92, 0.88, 0.92)
			2:
				# Nova: tall electric-violet tech specialist with gold & berry-pink scarf.
				paint = Color("7b3ff2")
				accent_paint = GOLD
				signal_colour = GOLD
				trim = Color("ff54bd")
				body_scale = Vector3(0.97, 1.07, 0.97)
			3:
				# Jet: broad pearl-white & cobalt rocket ace with orange scarf.
				paint = Color("e4f2ff")
				accent_paint = Color("0c6ff5")
				signal_colour = Color("5bff99")
				trim = Color("ff7d24")
				body_scale = Vector3(1.06, 1.02, 1.04)
			_:
				paint = BLUE
				accent_paint = GOLD
				signal_colour = CYAN
	else:
		match posmod(variant, 4):
			1:
				paint = Color("d91b4b")
				accent_paint = Color("ffdb27")
				signal_colour = GOLD
				trim = Color("ff7a59")
				body_scale = Vector3(0.92, 0.90, 0.92)
			2:
				paint = Color("e82c74")
				accent_paint = Color("ffd54f")
				signal_colour = CYAN
				trim = Color("ffb84d")
				body_scale = Vector3(0.97, 1.05, 0.97)
			3:
				paint = Color("ff5722")
				accent_paint = Color("8a1538")
				signal_colour = LEMON
				trim = Color("ffd54f")
				body_scale = Vector3(1.06, 1.02, 1.04)
			_:
				paint = RED
				accent_paint = GOLD
				signal_colour = LEMON
				trim = ORANGE


func make(parent: Node3D, part: StringName, p: Vector3, mat: Material, hand := 0) -> MeshInstance3D:
	var key := str(part, hand)
	if not meshes.has(key):
		var g := ShapeBuilder.new()
		call(part, g, hand)
		meshes[key] = g.bake()
	var m := MeshInstance3D.new()
	m.mesh = meshes[key]
	m.material_override = mat
	m.position = p
	m.name = key
	parent.add_child(m)
	return m


func body(g: ShapeBuilder, _hand: int) -> void:
	if creeper:
		g.box(Vector3.ZERO, Vector3(.54, .92, .42), paint, .04)
		g.box(Vector3(-.14, .22, -.21), Vector3(.16, .16, .03), trim_dark, .01)
		g.box(Vector3(.16, -.08, -.21), Vector3(.14, .18, .03), Color("68e660"), .01)
		g.box(Vector3(-.08, -.28, -.21), Vector3(.20, .14, .03), trim_dark, .01)
		g.box(Vector3(.12, .20, .21), Vector3(.16, .18, .03), trim_dark, .01)
		g.box(Vector3(-.14, -.16, .21), Vector3(.14, .16, .03), Color("68e660"), .01)
		return
	g.box(Vector3.ZERO, Vector3(.66,.59,.46), paint, .074)
	if zombie:
		g.box(Vector3(0,.27,0), Vector3(.30,.16,.28), skin_tone)
		g.box(Vector3(0,-.275,0), Vector3(.67,.11,.47), pants_colour, .02)
		g.box(Vector3(.11,-.28,-.055), Vector3(.20,.15,.37), pants_colour)
		g.box(Vector3(-.2,.03,.225), Vector3(.12,.13,.025), trim_dark)
		return
	g.box(Vector3(0,-.254,0), Vector3(.68,.115,.482), NAVY)
	g.box(Vector3(0,-.263,-.247), Vector3(.16,.104,.047), SILVER)
	g.box(Vector3(0,.07,-.236), Vector3(.44,.30,.103), ICE)
	g.box(Vector3(0,.07,-.291), Vector3(.27,.161,.027), NAVY)
	g.box(Vector3(0,.07,-.307), Vector3(.20,.069,.023), signal_colour, .015,.3,.5)
	var v_kind := posmod(variant, 4)
	if v_kind == 1:
		g.box(Vector3(0, -.11, -.245), Vector3(.44, .065, .04), accent_paint, .01, .22, .35)
	elif v_kind == 2:
		g.box(Vector3(0, -.11, -.245), Vector3(.44, .065, .04), accent_paint, .01, .22, .35)
	elif v_kind == 3:
		for s in [-1, 1]:
			g.box(Vector3(.17*s, -.08, -.245), Vector3(.08, .28, .04), accent_paint, .01, .22)
	# Collar, overlap and wind knot.
	g.box(Vector3(0,.271,0), Vector3(.823,.176,.703), trim, .072,.6)
	g.box(Vector3(-.015,.207,0), Vector3(.74,.093,.658), trim, .04,.61,0,Vector3(0,.04,-.09))
	g.box(Vector3(-.10,.24,.348), Vector3(.242,.19,.175), trim,.06,.65)
	# Unique backpacks per teammate silhouette, kept clear of the scarf ribbon.
	if v_kind == 1:
		# Pip / Rex: chunky round explorer dome pack with glowing gauge ring.
		g.disc(Vector3(0, .01, .30), .24, .22, ICE, Vector3.ZERO, .22)
		g.disc(Vector3(0, .01, .35), .255, .06, accent_paint, Vector3.ZERO, .18, .62)
		g.disc(Vector3(0, .01, .42), .17, .08, paint, Vector3.ZERO, .25)
		for s in [-1, 1]:
			var r_pod := Vector3(PI*.5, 0, 0)
			g.disc(Vector3(.22*s, -.10, .31), .078, .20, NAVY, r_pod, .24)
			g.disc(Vector3(.22*s, -.20, .31), .054, .025, signal_colour, r_pod, .2, .68)
	elif v_kind == 2:
		# Nova / Ruby: star-radar tech pack with glowing diamond beacon & golden sensor fins.
		g.box(Vector3(0, .01, .28), Vector3(.46, .34, .16), NAVY, .03)
		g.box(Vector3(0, .02, .35), Vector3(.38, .27, .10), ICE, .02)
		g.box(Vector3(0, .02, .415), Vector3(.17, .17, .04), accent_paint, .02, .15, .72, Vector3(0, 0, PI*.25))
		for s in [-1, 1]:
			g.box(Vector3(.35*s, .14, .32), Vector3(.08, .38, .12), accent_paint, .02, .24, .18, Vector3(-.22, 0, -s*.42))
			g.box(Vector3(.43*s, .32, .35), Vector3(.09, .09, .09), signal_colour, .03, .16, .75)
			var r_nova := Vector3(PI*.5, 0, 0)
			g.disc(Vector3(.20*s, -.09, .29), .082, .22, NAVY, r_nova, .22)
			g.disc(Vector3(.20*s, -.20, .29), .054, .02, accent_paint, r_nova, .2, .65)
	elif v_kind == 3:
		# Jet / Ace: twin swept rocket wings with glowing wingtip thrusters.
		g.box(Vector3(0, .02, .27), Vector3(.48, .34, .16), NAVY, .03)
		g.box(Vector3(0, .03, .34), Vector3(.36, .26, .10), accent_paint, .02, .22)
		g.box(Vector3(0, .02, .40), Vector3(.16, .16, .03), signal_colour, .01, .16, .72)
		for s in [-1, 1]:
			var rot_w := Vector3(0.18, -s*.28, s*.36)
			g.box(Vector3(.49*s, .10, .33), Vector3(.58, .14, .36), accent_paint, .035, .24, 0, rot_w)
			g.box(Vector3(.48*s, .155, .33), Vector3(.44, .055, .22), ICE, .02, .20, 0, rot_w)
			g.box(Vector3(.76*s, .25, .38), Vector3(.09, .28, .28), accent_paint, .025, .22, 0, Vector3(-.18, 0, -s*.10))
			g.disc(Vector3(.77*s, .14, .48), .085, .22, NAVY, Vector3(PI*.5, 0, 0), .22)
			g.disc(Vector3(.77*s, .14, .59), .066, .04, signal_colour, Vector3.ZERO, .18, .78)
			var r_jet := Vector3(PI*.5, 0, 0)
			g.disc(Vector3(.25*s, -.07, .31), .112, .30, NAVY, r_jet, .22)
			g.disc(Vector3(.25*s, -.21, .31), .088, .05, SILVER, r_jet)
			g.disc(Vector3(.25*s, -.24, .31), .065, .022, signal_colour, r_jet, .2, .75)
	else:
		# Classic Lucian twin jetpack.
		g.box(Vector3(0,.022,.265), Vector3(.456,.332,.15), NAVY)
		g.box(Vector3(0,.034,.315), Vector3(.358,.268,.108), ICE)
		g.box(Vector3(0,.006,.374), Vector3(.238,.067,.021), signal_colour,.006,.35,.65)
		for s in [-1,1]:
			var rot := Vector3(PI*.5,0,0)
			g.disc(Vector3(.24*s,-.05,.269),.094,.268,NAVY,rot,.22)
			g.disc(Vector3(.24*s,-.181,.269),.076,.046,SILVER,rot)
			g.disc(Vector3(.24*s,-.202,.269),.055,.019,signal_colour,rot,.23,.7)


func helmet(g: ShapeBuilder, _hand: int) -> void:
	if creeper:
		var dark_face := Color("0a170a")
		g.box(Vector3.ZERO, Vector3(.84, .84, .84), paint, .04)
		g.box(Vector3(-.22, .28, -.42), Vector3(.18, .14, .03), trim_dark, .01)
		g.box(Vector3(.24, .30, -.42), Vector3(.14, .16, .03), Color("68e660"), .01)
		g.box(Vector3(-.26, -.22, .42), Vector3(.18, .18, .03), trim_dark, .01)
		g.box(Vector3(.20, .18, .42), Vector3(.16, .14, .03), Color("68e660"), .01)
		# Classic Creeper frown face on -Z.
		for s in [-1.0, 1.0]:
			g.box(Vector3(s * .20, .13, -.43), Vector3(.20, .20, .04), dark_face)
			g.box(Vector3(s * .16, -.21, -.43), Vector3(.11, .28, .04), dark_face)
		g.box(Vector3(0.0, -.09, -.43), Vector3(.22, .24, .04), dark_face)
		return
	if zombie:
		g.box(Vector3.ZERO,Vector3(.98,.87,.88),skin_tone,.094)
		for s in [-1,1]:
			g.box(Vector3(s*.23,.088,-.445),Vector3(.239,.26,.035),skin_tone.darkened(0.45))
			if eye_patch and s == -1:
				g.box(Vector3(s*.23,.095,-.475),Vector3(.23,.24,.04),NAVY,.02)
			elif variant == 4:
				g.box(Vector3(s*.23,.095,-.47),Vector3(.19,.21,.03),Color("ff5722"),.015,.22,.82)
				g.box(Vector3(s*.23,.105,-.49),Vector3(.08,.09,.02),LEMON,.01,.12,.95)
			else:
				g.box(Vector3(s*.23,.095,-.47),Vector3(.182,.203,.03),ICE,.015,.4,.32)
			g.box(Vector3(.505*s,-.081,0),Vector3(.147,.219,.23),skin_tone)
		g.box(Vector3(0,-.19,-.45),Vector3(.49,.229,.05),Color("341026"))
		g.box(Vector3(.037,-.257,-.477),Vector3(.202,.092,.02),Color("fe573b"))
		g.box(Vector3(-.13,-.11,-.488),Vector3(.086,.08,.019),ICE)
		g.box(Vector3(.153,-.13,-.488),Vector3(.081,.112,.019),ICE)
		if variant == 4:
			# Goliath Big Zombie: obsidian jagged brow crown and twin swept-back ember horns.
			var obs := Color("241536")
			var ember := Color("ff5722")
			g.box(Vector3(0, .44, 0), Vector3(1.06, .16, .94), obs, .03, .22)
			g.box(Vector3(0, .58, -.32), Vector3(.18, .28, .16), ember, .03, .12, .85, Vector3(-0.22, 0, 0))
			for s in [-1, 1]:
				g.box(Vector3(s * .28, .54, -.26), Vector3(.12, .22, .12), obs, .02, .20, 0, Vector3(-0.18, 0, -s * 0.22))
				g.box(Vector3(s * .44, .60, -.02), Vector3(.20, .34, .22), obs, .04, .18, 0, Vector3(-0.28, 0, -s * 0.36))
				g.box(Vector3(s * .58, .82, .16), Vector3(.15, .30, .18), ember, .03, .12, .84, Vector3(-0.48, 0, -s * 0.50))
			return
		match posmod(variant, 4):
			1:
				# Jaunty orange-and-white striped traffic cone.
				var tilt := Vector3(0, 0, 0.10)
				g.box(Vector3(0, .46, 0), Vector3(.88, .09, .86), Color("ff6e14"), .02, .35, 0, tilt)
				g.box(Vector3(-.02, .60, 0), Vector3(.62, .20, .62), Color("ff6e14"), .03, .32, 0, tilt)
				g.box(Vector3(-.04, .78, 0), Vector3(.46, .16, .46), ICE, .02, .22, .12, tilt)
				g.box(Vector3(-.06, .94, 0), Vector3(.30, .18, .30), Color("ff6e14"), .02, .32, 0, tilt)
				g.box(Vector3(-.08, 1.09, 0), Vector3(.16, .14, .16), Color("ff6e14"), .02, .32, 0, tilt)
			2:
				# Bright scarlet pirate bandana + side knot + eye-patch strap.
				var cloth := Color("dd234b")
				g.box(Vector3(0, .33, 0), Vector3(1.04, .24, .94), cloth, .04, .55)
				g.box(Vector3(0, .44, .03), Vector3(.96, .14, .88), cloth.darkened(0.08), .05, .55)
				g.box(Vector3(.56, .28, .06), Vector3(.20, .18, .20), cloth, .05, .55)
				g.box(Vector3(.66, .22, .22), Vector3(.12, .28, .26), cloth.darkened(0.14), .03, .55, 0, Vector3(.25, 0, -.3))
				g.box(Vector3(-.04, .18, -.46), Vector3(.94, .05, .04), NAVY, .01, .45, 0, Vector3(0, 0, -.26))
			3:
				# Golden-yellow miner hard hat with glowing cyan headlamp.
				var hat := Color("ffbf16")
				g.box(Vector3(0, .38, -.10), Vector3(1.12, .08, 1.18), hat, .03, .28)
				g.box(Vector3(0, .50, 0), Vector3(1.04, .26, .96), hat, .07, .24)
				g.box(Vector3(0, .64, 0), Vector3(.24, .10, .86), hat.lightened(0.18), .03, .22)
				g.box(Vector3(0, .51, -.49), Vector3(.28, .22, .12), NAVY, .03, .3)
				g.disc(Vector3(0, .51, -.56), .095, .06, CYAN, Vector3.ZERO, .12, .85, 12)
			_:
				g.box(Vector3(.25,.342,-.42),Vector3(.15,.089,.056),MOSS)
				g.box(Vector3(-.27,.418,.193),Vector3(.29,.06,.263),MOSS)
		return
	# Helmet shell wraps slightly around the inset visor.
	g.box(Vector3.ZERO,Vector3(1.09,.94,.953),paint,.16,.305)
	g.box(Vector3(0,-.045,-.192),Vector3(1.052,.702,.63),NAVY,.129,.19)
	g.box(Vector3(0,-.045,-.281),Vector3(1.006,.647,.526),BLACK,.122,.16)
	if posmod(variant, 4) == 0:
		g.box(Vector3(0,.365,-.46),Vector3(.372,.167,.09),ICE,.035)
		g.box(Vector3(0,.408,-.031),Vector3(.29,.144,.70),paint,.057)
	elif posmod(variant, 4) == 1:
		# Taller twin scout antennae with glowing lime/accent bulbs (Pip / Rex).
		g.box(Vector3(0,.408,-.031),Vector3(.29,.144,.70),paint,.057)
		for s in [-1, 1]:
			g.disc(Vector3(s*.26, .47, .04), .095, .06, NAVY, Vector3(PI*.5, 0, 0), .28)
			g.disc(Vector3(s*.29, .62, .04), .054, .32, ICE, Vector3(PI*.5, 0, -s*.24), .24)
			g.box(Vector3(s*.34, .81, .04), Vector3(.19, .19, .19), accent_paint, .08, .18, .78)
	elif posmod(variant, 4) == 2:
		# Bolder oversized silver-white racing goggles with golden side clasps (Nova / Ruby).
		g.box(Vector3(0, .35, 0.0), Vector3(1.14, .13, .97), NAVY, .02)
		g.box(Vector3(0, .35, -.50), Vector3(.16, .11, .09), SILVER, .02)
		for s in [-1, 1]:
			g.box(Vector3(s*.57, .35, -.14), Vector3(.08, .19, .18), accent_paint, .02, .22, .35)
			g.box(Vector3(s*.26, .35, -.50), Vector3(.37, .27, .11), ICE, .045, .22)
			g.box(Vector3(s*.26, .35, -.55), Vector3(.28, .18, .045), GOLD, .02, .12, .68)
	else:
		# Tall swept cobalt aerodynamic fin crest & brow stripe (Jet / Ace).
		g.box(Vector3(0, .365, -.46), Vector3(.42, .15, .09), accent_paint, .03)
		g.box(Vector3(0, .59, .02), Vector3(.18, .32, .84), accent_paint, .04, .24, 0, Vector3(-.20, 0, 0))
		g.box(Vector3(0, .71, .25), Vector3(.15, .18, .44), signal_colour, .03, .18, .72, Vector3(-.30, 0, 0))
	g.box(Vector3(0,.04,.428),Vector3(.696,.487,.13),NAVY,.064)
	g.box(Vector3(0,.04,.46),Vector3(.612,.412,.12),accent_paint if posmod(variant, 4) == 3 else paint,.055)
	g.bolt(Vector3(0,.05,.52),.341,GOLD)
	for s in [-1,1]:
		var rot := Vector3(0,s*PI*.5,0)
		g.disc(Vector3(.531*s,-.03,.026),.216,.143,ICE,rot)
		g.disc(Vector3(.613*s,-.03,.026),.165,.068,accent_paint if posmod(variant, 4) == 3 else paint,rot,.27)
		g.disc(Vector3(.649*s,-.03,.026),.096,.013,NAVY,rot)
		g.disc(Vector3(.658*s,-.03,.026),.066,.022,signal_colour,rot,.26,.37)
		if posmod(variant, 4) == 0:
			g.bolt(Vector3(.544*s,.224,-.23),.194,GOLD,rot)
		# Three vents on the back of the helmet.
		for i in 3:
			g.box(Vector3(.411*s,.091-.08*i,.44),Vector3(.068,.038,.06),NAVY,.012)


func eyes(g: ShapeBuilder, _hand: int) -> void:
	for s in [-1,1]:
		g.box(Vector3(s*.218,0,0),Vector3(.145,.316,.06),signal_colour,.06,.34,.92)
		g.box(Vector3(s*.205,.085,-.031),Vector3(.064,.061,.018),ICE,.03,.17,.95)


func upper_arm(g: ShapeBuilder, hand: int) -> void:
	g.box(Vector3(0,-.18,0),Vector3(.215,.333,.222),skin_tone if zombie else NAVY)
	g.box(Vector3(0,-.04,0),Vector3(.288,.27,.325),accent_paint if (not zombie and posmod(variant, 4) == 3) else paint,.065)
	if not zombie:
		g.box(Vector3(.127*hand,-.038,0),Vector3(.056,.16,.203),ICE,.022)
		g.box(Vector3(.159*hand,-.039,0),Vector3(.016,.052,.113),paint,.01)


func glove(g: ShapeBuilder, hand: int) -> void:
	if zombie:
		g.box(Vector3(0,-.065,0),Vector3(.217,.25,.237),skin_tone)
		g.box(Vector3(0,-.265,0),Vector3(.32,.34,.327),skin_tone,.041)
		g.box(Vector3(-hand*.159,-.211,-.066),Vector3(.119,.155,.143),skin_tone)
		return
	var cuff_col: Color = accent_paint if posmod(variant, 4) == 3 else paint
	g.box(Vector3(0,-.026,0),Vector3(.261,.226,.261),NAVY,.06)
	g.box(Vector3(0,-.152,0),Vector3(.339,.278,.348),cuff_col,.066)
	g.box(Vector3(0,-.074,0),Vector3(.351,.072,.361),ICE,.026)
	g.box(Vector3(0,-.19,.166),Vector3(.181,.14,.026),NAVY,.025)
	g.box(Vector3(0,-.179,.185),Vector3(.101,.044,.023),signal_colour,.008,.28,.7)
	g.box(Vector3(0,-.316,0),Vector3(.297,.18,.319),NAVY,.045)
	g.box(Vector3(-hand*.152,-.285,-.091),Vector3(.122,.19,.147),ICE,.038,.34,0,Vector3(.18,0,0))
	for f in 3:
		g.box(Vector3(0,-.349,-.116+.116*f),Vector3(.308,.161,.104),ICE,.033,.32)


func thigh(g: ShapeBuilder, _hand: int) -> void:
	g.box(Vector3(0,-.13,0),Vector3(.25,.348,.277),pants_colour if zombie else NAVY,.058)


func boot(g: ShapeBuilder, hand: int) -> void:
	if creeper:
		g.box(Vector3(0, -.18, 0), Vector3(.28, .42, .30), pants_colour, .03)
		g.box(Vector3(-.07, -.35, -.15), Vector3(.08, .09, .03), Color("163a15"))
		g.box(Vector3(.08, -.35, -.15), Vector3(.08, .09, .03), Color("163a15"))
		return
	if zombie:
		g.box(Vector3(0,-.14,0),Vector3(.26,.281,.266),pants_colour)
		g.box(Vector3(0,-.294,-.038),Vector3(.337,.192,.45),Color("321a47"))
		return
	g.box(Vector3(0,-.154,0),Vector3(.324,.351,.369),paint,.063)
	g.box(Vector3(0,-.038,0),Vector3(.338,.091,.389),accent_paint if posmod(variant, 4) == 3 else ICE,.025)
	g.box(Vector3(0,-.247,-.068),Vector3(.363,.222,.512),accent_paint if posmod(variant, 4) == 3 else paint,.057)
	g.box(Vector3(0,-.354,-.064),Vector3(.369,.098,.513),NAVY,.026)
	g.box(Vector3(.16*hand,-.144,0),Vector3(.035,.117,.15),SILVER,.02)
	g.box(Vector3(0,-.134,.183),Vector3(.207,.069,.025),signal_colour,.015,.35,.48)


static func coin() -> ArrayMesh:
	var g := ShapeBuilder.new()
	g.disc(Vector3.ZERO,.419,.103,GOLD,Vector3.ZERO,.29,.26,24)
	var points := PackedVector2Array()
	for i in 10:
		var theta := TAU * float(i)/10.0
		points.append(Vector2(sin(theta), cos(theta)) * (.273 if i%2 == 0 else .141))
	for s in [-1,1]:
		var rot := Vector3(0,0 if s==1 else PI,0)
		g.disc(Vector3(0,0,.052*s),.335,.016,Color("ed8313"),rot,.31,.175)
		g.badge(Vector3(0,0,.059*s),points.duplicate(),LEMON,.033,rot,.55)
	return g.bake()


static func item_mesh(kind: String) -> ArrayMesh:
	var g := ShapeBuilder.new()
	match kind:
		"turbo":
			g.disc(Vector3.ZERO, .52, .16, NAVY, Vector3.ZERO, .32, .05, 8)
			g.bolt(Vector3(0, 0, .09), .68, GOLD)
			g.bolt(Vector3(0, 0, -.09), .68, LEMON, Vector3(0, PI, 0))
		"aegis":
			g.disc(Vector3.ZERO, .54, .20, Color("118ef5"), Vector3.ZERO, .28, .22, 6)
			g.disc(Vector3.ZERO, .37, .26, CYAN, Vector3.ZERO, .22, .45, 6)
			g.box(Vector3.ZERO, Vector3(.18, .48, .32), ICE, .04, .2, .65)
			g.box(Vector3.ZERO, Vector3(.48, .18, .32), ICE, .04, .2, .65)
		"key":
			g.disc(Vector3(0, .38, 0), .34, .16, GOLD, Vector3.ZERO, .24, .30, 12)
			g.disc(Vector3(0, .38, 0), .17, .22, CYAN, Vector3.ZERO, .20, .55, 12)
			g.box(Vector3(0, -.16, 0), Vector3(.15, .86, .15), LEMON, .03, .24, .32)
			g.box(Vector3(.18, -.32, 0), Vector3(.26, .12, .14), GOLD, .02, .22, .26)
			g.box(Vector3(.21, -.52, 0), Vector3(.32, .13, .14), GOLD, .02, .22, .26)
		"cloak":
			g.box(Vector3.ZERO, Vector3(.48, .72, .48), Color("8a44f5"), .06, .18, .48, Vector3(0, PI * .25, 0))
			g.box(Vector3.ZERO, Vector3(.30, .46, .30), CYAN, .04, .14, .75, Vector3(0, PI * .25, PI * .25))
			g.disc(Vector3.ZERO, .62, .08, Color("66ffd8"), Vector3(0.45, 0.0, 0.35), .20, .55, 16)
		"shockwave":
			g.box(Vector3.ZERO, Vector3(.46, .46, .46), GOLD, .08, .20, .62, Vector3(PI * .25, PI * .25, 0))
			g.disc(Vector3.ZERO, .66, .08, CYAN, Vector3(PI * .5, 0, 0), .18, .65, 18)
			g.disc(Vector3.ZERO, .58, .07, ICE, Vector3(0.35, 0, PI * .25), .18, .55, 18)
		"sword":
			var tilt := Vector3(0, 0, -0.68)
			g.box(Vector3(-0.34, -0.36, 0), Vector3(.14, .34, .14), NAVY, .02, .35, 0, tilt)
			g.box(Vector3(-0.46, -0.49, 0), Vector3(.20, .14, .20), GOLD, .03, .22, .35, tilt)
			g.box(Vector3(-0.18, -0.18, 0), Vector3(.58, .12, .18), GOLD, .02, .22, .28, tilt)
			g.box(Vector3(0.18, 0.22, 0), Vector3(.22, .96, .08), Color("3cf2ff"), .02, .16, .48, tilt)
			g.box(Vector3(0.22, 0.26, 0), Vector3(.08, .86, .11), ICE, .01, .12, .72, tilt)
			g.box(Vector3(0.50, 0.56, 0), Vector3(.14, .18, .08), Color("b8ffff"), .02, .12, .80, tilt)
		"pickaxe":
			var ptilt := Vector3(0, 0, 0.55)
			g.box(Vector3(0.10, -0.12, 0), Vector3(.13, 1.05, .13), Color("8f5b34"), .02, .52, 0, ptilt)
			g.box(Vector3(-0.18, 0.34, 0), Vector3(.76, .19, .18), Color("3cf2ff"), .03, .18, .42, ptilt)
			g.box(Vector3(-0.56, 0.14, 0), Vector3(.22, .30, .16), Color("ffbf16"), .03, .20, .65, Vector3(0, 0, 0.95))
			g.box(Vector3(0.18, 0.50, 0), Vector3(.22, .30, .16), Color("ffbf16"), .03, .20, .65, Vector3(0, 0, 0.15))
		"forge":
			g.box(Vector3(0, -0.34, 0), Vector3(.88, .22, .58), Color("2b2333"), .04, .22, .15)
			g.box(Vector3(0, -0.12, 0), Vector3(.48, .26, .38), Color("3f314f"), .03, .20, .18)
			g.box(Vector3(0, 0.10, 0), Vector3(.98, .26, .48), Color("ff6b2b"), .04, .16, .58)
			g.box(Vector3(0, 0.48, 0), Vector3(.28, .28, .28), GOLD, .04, .14, .82, Vector3(PI * .25, PI * .25, 0))
		"quiver":
			_add_quiver(g, Vector3(0.0, -0.10, 0.0), 1.15)
			g.disc(Vector3(0.0, -0.04, 0.0), 0.56, 0.055, Color("42ffd6"), Vector3(PI * 0.5 + 0.35, 0.0, 0.28), 0.18, 0.68, 18)
		_:
			g.box(Vector3.ZERO, Vector3(.62, .62, .62), Color("79ff9e"), .10, .25, .38, Vector3(PI * .25, PI * .25, 0))
			g.disc(Vector3.ZERO, .58, .09, GOLD, Vector3(PI * .5, 0, 0), .24, .35, 16)
			g.disc(Vector3.ZERO, .52, .07, Color("ff54bd"), Vector3(0, 0, 0), .24, .28, 16)
	return g.bake()


static func held_tool_mesh(kind: String, tier: int) -> ArrayMesh:
	var g := ShapeBuilder.new()
	var t: Dictionary = ARMOR_TIERS[clampi(tier, 0, ARMOR_TIERS.size() - 1)]
	var blade: Color = t.blade
	var edge: Color = t.blade_glow
	var guard: Color = Color("ff6b2b") if tier == 4 else GOLD
	if kind == "sword":
		# Handle at origin; blade extends upward/forward (-Z, +Y).
		var fwd := Vector3(-0.35, 0, 0)
		g.box(Vector3(0, 0.04, 0), Vector3(.11, .34, .11), NAVY, .02, .35)
		g.box(Vector3(0, -0.14, 0), Vector3(.16, .11, .16), guard, .02, .22, .40)
		g.box(Vector3(0, 0.24, -0.06), Vector3(.48, .11, .16), guard, .02, .20, .45, fwd)
		g.box(Vector3(0, 0.80, -0.26), Vector3(.19, 1.18, .07), blade, .02, .16, .18, fwd)
		g.box(Vector3(0, 0.82, -0.27), Vector3(.08, 1.06, .10), edge, .01, .12, .72, fwd)
		g.box(Vector3(0, 1.42, -0.49), Vector3(.12, .18, .08), edge, .02, .10, .82, fwd)
	elif kind == "pickaxe":
		var fwd := Vector3(-0.28, 0, 0)
		g.box(Vector3(0, 0.38, -0.10), Vector3(.11, 1.10, .11), Color("8f5b34"), .02, .50, 0, fwd)
		g.box(Vector3(0, 0.90, -0.28), Vector3(.20, .20, .68), blade, .03, .16, .20, fwd)
		g.box(Vector3(0, 0.86, -0.66), Vector3(.16, .16, .28), edge, .02, .12, .72, Vector3(-0.62, 0, 0))
		g.box(Vector3(0, 0.88, 0.08), Vector3(.16, .16, .28), edge, .02, .12, .72, Vector3(0.22, 0, 0))
	elif kind == "bow":
		# Grip at origin, belly towards -Z and the string on the archer's side.
		g.box(Vector3.ZERO, Vector3(.13, .32, .15), NAVY, .02, .40)
		g.box(Vector3(0, 0, 0.34), Vector3(.025, 1.56, .025), ICE, .004, .30, .55)
		for s: float in [-1.0, 1.0]:
			g.box(Vector3(0, 0.17 * s, 0), Vector3(.17, .07, .19), guard, .02, .22, .40)
			g.box(Vector3(0, 0.36 * s, 0.05), Vector3(.12, .42, .12), Color("9a5f34"), .03, .46, 0, Vector3(0.28 * s, 0, 0))
			g.box(Vector3(0, 0.63 * s, 0.18), Vector3(.10, .34, .10), Color("b9783f"), .03, .46, 0, Vector3(0.56 * s, 0, 0))
			g.box(Vector3(0, 0.79 * s, 0.31), Vector3(.13, .14, .13), edge, .02, .12, .72, Vector3(0.75 * s, 0, 0))
	return g.bake()


## One arrow in flight, pointing along -Z. Chunky enough to follow from the
## raised camera.
static func arrow_mesh() -> ArrayMesh:
	var g := ShapeBuilder.new()
	_add_arrow(g, Vector3.ZERO, Vector3.ZERO, 1.0)
	return g.bake()


static func _add_arrow(g: ShapeBuilder, centre: Vector3, turn: Vector3, s: float) -> void:
	var basis := Basis.from_euler(turn)
	g.box(centre, Vector3(.08, .08, 1.16) * s, Color("d9a35c"), .015, .48, .12, turn)
	g.box(centre + basis * Vector3(0, 0, -.64) * s, Vector3(.20, .20, .24) * s, CYAN, .02, .12, .80, turn)
	g.box(centre + basis * Vector3(0, 0, -.80) * s, Vector3(.11, .11, .14) * s, ICE, .02, .10, .85, turn)
	g.box(centre + basis * Vector3(0, 0, .46) * s, Vector3(.30, .035, .30) * s, RED, .01, .42, .25, turn)
	g.box(centre + basis * Vector3(0, 0, .46) * s, Vector3(.035, .30, .30) * s, ICE, .01, .42, .25, turn)


static func _add_quiver(g: ShapeBuilder, centre: Vector3, s: float) -> void:
	var up := Vector3(PI * 0.5, 0.0, 0.0)
	for i in 4:
		var at := Vector3([-.10, .11, -.04, .06][i], .40 + .05 * (i % 2), [-.06, .02, .11, -.11][i])
		_add_arrow(g, centre + at * s, Vector3(-PI * 0.5 + .07 * (i - 1.5), 0.0, .06 * (i % 3 - 1)), .62 * s)
	g.disc(centre, 0.25 * s, 0.78 * s, Color("7a4a2a"), up, 0.10, 0.0, 12)
	g.disc(centre + Vector3(0, 0.34, 0) * s, 0.29 * s, 0.10 * s, GOLD, up, 0.18, 0.30, 12)
	g.disc(centre + Vector3(0, -0.36, 0) * s, 0.27 * s, 0.10 * s, GOLD, up, 0.18, 0.20, 12)
	g.box(centre + Vector3(0, 0.02, -0.25) * s, Vector3(.20, .20, .06) * s, CYAN, .02, .14, .70, Vector3(0, 0, PI * .25))


static func armor_overlay_mesh(tier: int) -> ArrayMesh:
	var g := ShapeBuilder.new()
	if tier <= 0:
		return g.bake()
	var t: Dictionary = ARMOR_TIERS[clampi(tier, 0, ARMOR_TIERS.size() - 1)]
	var plate: Color = t.primary
	var trim_col: Color = t.trim
	var glow_amt := 0.72 if tier == 4 else (0.48 if tier == 3 else 0.25)
	# Forged shoulder pauldrons & chest trim on torso (keeps visor/eyes 100% clear).
	for s in [-1, 1]:
		g.box(Vector3(.48 * s, .24, 0), Vector3(.30, .22, .48), plate, .04, .18, 0, Vector3(0, 0, -s * 0.20))
		g.box(Vector3(.52 * s, .33, 0), Vector3(.22, .08, .42), trim_col, .02, .12, glow_amt, Vector3(0, 0, -s * 0.20))
		if tier >= 3:
			g.box(Vector3(.62 * s, .40, 0), Vector3(.12, .24, .18), trim_col, .02, .12, glow_amt, Vector3(0, 0, -s * 0.50))
		if tier == 4:
			# Netherite molten shoulder spikes.
			g.box(Vector3(.56 * s, .50, -.12), Vector3(.10, .28, .12), Color("ff6b2b"), .02, .10, .82, Vector3(0.25, 0, -s * 0.42))
	# Chest collar plate.
	g.box(Vector3(0, .18, -.25), Vector3(.56, .10, .09), plate, .02, .18)
	g.box(Vector3(0, -.14, -.26), Vector3(.52, .08, .08), trim_col, .02, .12, glow_amt)
	# Sculpted back carapace, glowing spine core, and side/rear belt plates for clear third-person armor read.
	g.box(Vector3(0, .02, .25), Vector3(.62, .44, .08), plate, .03, .16, 0)
	g.box(Vector3(0, .04, .30), Vector3(.18, .28, .05), trim_col, .02, .12, maxf(0.32, glow_amt))
	g.box(Vector3(0, -.19, .25), Vector3(.66, .10, .08), trim_col, .02, .14, glow_amt)
	for s in [-1, 1]:
		g.box(Vector3(.35 * s, -.19, 0), Vector3(.08, .10, .50), plate, .02, .18)
		g.box(Vector3(.26 * s, .20, .24), Vector3(.14, .12, .08), trim_col, .02, .12, glow_amt)
	if tier >= 2:
		# Gold / Diamond / Netherite chest emblem.
		g.box(Vector3(0, .02, -.30), Vector3(.18, .18, .05), trim_col, .02, .12, glow_amt, Vector3(0, 0, PI * .25))
	if tier >= 3:
		# Helmet crest mounted clear above the visor (torso origin + 0.733 helmet offset).
		for s in [-1, 1]:
			var h_col: Color = Color("ff6b2b") if tier == 4 else trim_col
			g.box(Vector3(.42 * s, 1.24, -.04), Vector3(.14, .34, .16), h_col, .03, .12, glow_amt, Vector3(-0.22, 0, -s * 0.35))
			if tier == 4:
				g.box(Vector3(.50 * s, 1.42, -.12), Vector3(.11, .26, .12), GOLD, .02, .10, .86, Vector3(-0.35, 0, -s * 0.52))
	if tier == 4:
		# Netherite central brow crown spike.
		g.box(Vector3(0, 1.32, -.14), Vector3(.18, .32, .16), Color("2b2333"), .03, .16)
		g.box(Vector3(0, 1.34, -.22), Vector3(.10, .24, .06), Color("ff6b2b"), .02, .10, .85)
	return g.bake()


static func _star_poly(outer_r: float, inner_r: float, points: int = 5) -> PackedVector2Array:
	var poly := PackedVector2Array()
	for i in points * 2:
		var theta := TAU * float(i) / float(points * 2)
		var r := outer_r if i % 2 == 0 else inner_r
		poly.append(Vector2(sin(theta) * r, cos(theta) * r))
	return poly


static func _shield_poly(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-w * 0.5, h * 0.48),
		Vector2(w * 0.5, h * 0.48),
		Vector2(w * 0.5, -h * 0.04),
		Vector2(w * 0.28, -h * 0.36),
		Vector2(0.0, -h * 0.52),
		Vector2(-w * 0.28, -h * 0.36),
		Vector2(-w * 0.5, -h * 0.04),
	])


static func _tooth_poly(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-w * 0.5, h * 0.5),
		Vector2(w * 0.5, h * 0.5),
		Vector2(0.0, -h * 0.5),
	])


static func _spike_poly(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-w * 0.5, -h * 0.5),
		Vector2(w * 0.5, -h * 0.5),
		Vector2(0.0, h * 0.5),
	])


static func outfit_mesh(idx: int) -> ArrayMesh:
	var g := ShapeBuilder.new()
	match clampi(idx, 0, OUTFITS.size() - 1):
		1:
			# Explorer: full wrap-around tan field vest, 4 cargo pockets, diagonal satchel strap, canteen & back bedroll.
			var leather := Color("7d4f24")
			var leather_dk := Color("593616")
			var khaki := Color("c79458")
			var khaki_lt := Color("dfb279")
			# Full waist utility belt + brass buckle.
			g.box(Vector3(0, -.25, 0), Vector3(.76, .15, .56), leather, .03, .52)
			g.box(Vector3(0, -.25, -.29), Vector3(.20, .13, .05), GOLD, .02, .20, .26)
			g.box(Vector3(0, -.25, -.31), Vector3(.10, .06, .03), leather_dk, .01, .45)
			# Side & back wrap vest panels (open V-neck in front to keep chest emblem framed).
			for s in [-1, 1]:
				g.box(Vector3(.33 * s, .02, 0), Vector3(.10, .52, .50), khaki, .025, .58)
				g.box(Vector3(.21 * s, .02, -.245), Vector3(.24, .50, .07), khaki, .025, .56)
				g.box(Vector3(.39 * s, .22, 0), Vector3(.16, .11, .38), khaki_lt, .025, .54)
				# Chest & hip cargo pockets with flaps and brass snaps.
				g.box(Vector3(.22 * s, .11, -.29), Vector3(.15, .13, .05), khaki_lt, .02, .54)
				g.box(Vector3(.22 * s, .16, -.30), Vector3(.16, .05, .06), khaki.darkened(0.08), .015, .56)
				g.box(Vector3(.22 * s, .13, -.32), Vector3(.04, .04, .03), GOLD, .01, .22, .24)
				g.box(Vector3(.22 * s, -.09, -.29), Vector3(.16, .14, .05), khaki_lt, .02, .54)
				g.box(Vector3(.22 * s, -.07, -.32), Vector3(.04, .04, .03), GOLD, .01, .22, .24)
			# Back vest panel + rolled canvas bedroll & twin leather straps.
			g.box(Vector3(0, .02, .245), Vector3(.64, .50, .07), khaki, .025, .58)
			g.disc(Vector3(0, -.16, .34), .105, .64, khaki_lt, Vector3(0, PI * .5, 0), .58, 0, 14)
			for s in [-1, 1]:
				g.disc(Vector3(.22 * s, -.16, .34), .114, .05, leather, Vector3(0, PI * .5, 0), .52, 0, 14)
			# Cross-body satchel strap & front/back brass keeper.
			g.box(Vector3(.02, .02, -.285), Vector3(.10, .62, .05), leather, .015, .50, 0, Vector3(0, 0, 0.56))
			g.box(Vector3(.02, .02, .285), Vector3(.10, .62, .05), leather, .015, .50, 0, Vector3(0, 0, -0.56))
			# Side canteen & leather pouch.
			g.box(Vector3(.42, -.17, .02), Vector3(.16, .22, .22), leather.lightened(0.08), .03, .50)
			g.box(Vector3(.50, -.14, .02), Vector3(.04, .07, .09), GOLD, .01, .22, .25)
			g.disc(Vector3(-.42, -.17, .04), .11, .09, SILVER, Vector3(0, PI * .5, 0), .24, 0, 14)
		2:
			# Cyber Ninja: full midnight-slate armored shinobi wrap, cyan diamond core, back spine & twin ninja hilts.
			var slate := Color("1f2942")
			var dark := Color("111626")
			g.box(Vector3(0, -.24, 0), Vector3(.76, .16, .56), dark, .03, .30)
			g.box(Vector3(0, -.24, -.29), Vector3(.22, .14, .06), CYAN, .02, .12, .75)
			for s in [-1, 1]:
				g.box(Vector3(.33 * s, .02, 0), Vector3(.11, .52, .50), slate, .025, .28)
				g.box(Vector3(.20 * s, .04, -.245), Vector3(.28, .48, .07), slate, .025, .28)
				g.box(Vector3(.46 * s, .23, 0), Vector3(.28, .14, .44), dark, .03, .22, 0, Vector3(0, 0, -s * 0.24))
				g.box(Vector3(.52 * s, .30, 0), Vector3(.18, .055, .36), CYAN, .015, .12, .80, Vector3(0, 0, -s * 0.24))
				# Front armor chevrons.
				g.box(Vector3(.16 * s, .14, -.29), Vector3(.26, .06, .04), dark, .015, .22, 0, Vector3(0, 0, -s * 0.36))
				g.box(Vector3(.16 * s, -.05, -.29), Vector3(.26, .06, .04), CYAN, .015, .12, .65, Vector3(0, 0, -s * 0.36))
			# Full backplate + glowing cyan spine strip + crossed twin ninja hilts.
			g.box(Vector3(0, .02, .245), Vector3(.66, .50, .08), slate, .025, .26)
			g.box(Vector3(0, .04, .295), Vector3(.10, .38, .04), CYAN, .015, .10, .82)
			for s in [-1, 1]:
				g.box(Vector3(.14 * s, .12, .30), Vector3(.08, .66, .07), dark, .015, .24, 0, Vector3(0, 0, s * 0.56))
				g.box(Vector3(.31 * s, .37, .30), Vector3(.10, .18, .08), SILVER, .015, .18, .22, Vector3(0, 0, s * 0.56))
				g.box(Vector3(.37 * s, .46, .30), Vector3(.10, .06, .08), CYAN, .015, .12, .75, Vector3(0, 0, s * 0.56))
			# Glowing diamond core on chest.
			g.box(Vector3(0, .07, -.285), Vector3(.52, .12, .06), dark, .02, .24)
			g.box(Vector3(0, .07, -.325), Vector3(.17, .17, .05), CYAN, .02, .10, .86, Vector3(0, 0, PI * .25))
		3:
			# Royal Knight: full gleaming silver-steel cuirass, golden heraldic shield crest, oversized pauldrons & tassets.
			var steel := Color("cfd9e6")
			var steel_lt := Color("e6eef8")
			var edge := Color("8fa5c4")
			g.box(Vector3(0, -.25, 0), Vector3(.78, .15, .56), edge, .03, .20)
			# Front & rear sculpted steel cuirass plates.
			g.box(Vector3(0, .03, -.25), Vector3(.64, .50, .09), steel, .035, .16)
			g.box(Vector3(0, .03, .25), Vector3(.64, .50, .09), steel, .035, .16)
			g.box(Vector3(0, .05, .30), Vector3(.18, .34, .05), GOLD, .02, .14, .34)
			# Raised golden heraldic shield emblem on chest.
			g.badge(Vector3(0, .05, -.30), _shield_poly(.32, .34), GOLD, .045, Vector3(0, PI, 0), .35)
			g.badge(Vector3(0, .06, -.34), _shield_poly(.20, .22), BLUE, .022, Vector3(0, PI, 0), .28)
			# Belt & armored tasset skirts front & back.
			g.box(Vector3(0, -.32, -.28), Vector3(.30, .18, .08), steel_lt, .025, .16)
			g.box(Vector3(0, -.32, -.32), Vector3(.16, .11, .05), GOLD, .02, .14, .36)
			g.box(Vector3(0, -.31, .28), Vector3(.34, .16, .08), steel, .025, .16)
			for s in [-1, 1]:
				g.box(Vector3(.34 * s, .03, 0), Vector3(.12, .50, .50), steel, .03, .16)
				# Layered royal shoulder pauldrons with gold trim & rivets.
				g.box(Vector3(.48 * s, .23, 0), Vector3(.30, .22, .48), steel_lt, .045, .15, 0, Vector3(0, 0, -s * 0.22))
				g.box(Vector3(.52 * s, .33, 0), Vector3(.22, .07, .42), GOLD, .02, .12, .42, Vector3(0, 0, -s * 0.22))
				g.disc(Vector3(.58 * s, .20, -.12), .045, .04, GOLD, Vector3(0, PI * .5, 0), .14, .32, 10)
				g.disc(Vector3(.58 * s, .20, .12), .045, .04, GOLD, Vector3(0, PI * .5, 0), .14, .32, 10)
				g.box(Vector3(.28 * s, -.31, -.26), Vector3(.18, .17, .07), steel, .02, .16, 0, Vector3(0, 0, s * 0.14))
				g.box(Vector3(.28 * s, -.31, .26), Vector3(.18, .17, .07), steel, .02, .16, 0, Vector3(0, 0, s * 0.14))
			g.box(Vector3(0, .22, -.26), Vector3(.56, .10, .09), GOLD, .02, .14, .36)
		4:
			# Space Captain: full crisp white Star-Captain tunic, crimson diagonal sash, golden fringed epaulettes & star medal.
			var white := Color("eef5ff")
			var crimson := Color("dd234b")
			g.box(Vector3(0, -.24, 0), Vector3(.76, .15, .56), crimson, .03, .34)
			g.box(Vector3(0, -.24, -.29), Vector3(.22, .13, .06), GOLD, .02, .14, .38)
			# Full tunic wrap front & back with upright gold command collar.
			g.box(Vector3(0, .03, -.245), Vector3(.64, .50, .07), white, .025, .24)
			g.box(Vector3(0, .03, .245), Vector3(.64, .50, .07), white, .025, .24)
			g.box(Vector3(0, .24, -.245), Vector3(.58, .10, .08), GOLD, .02, .14, .36)
			g.box(Vector3(0, .24, .245), Vector3(.58, .10, .08), GOLD, .02, .14, .36)
			# Diagonal crimson command sash front & back.
			g.box(Vector3(0, .02, -.288), Vector3(.14, .60, .05), crimson, .015, .32, 0, Vector3(0, 0, 0.56))
			g.box(Vector3(0, .02, .288), Vector3(.14, .60, .05), crimson, .015, .32, 0, Vector3(0, 0, -0.56))
			# Raised 5-point gold star medal on chest.
			g.badge(Vector3(-.18, .10, -.29), _star_poly(.115, .052, 5), GOLD, .035, Vector3(0, PI, 0), .45)
			g.disc(Vector3(.16, .12, -.29), .055, .035, CYAN, Vector3.ZERO, .12, .78, 12)
			for s in [-1, 1]:
				g.box(Vector3(.33 * s, .02, 0), Vector3(.11, .52, .50), white, .025, .24)
				g.box(Vector3(.46 * s, .23, 0), Vector3(.28, .13, .42), GOLD, .025, .14, .42, Vector3(0, 0, -s * 0.16))
				g.box(Vector3(.57 * s, .18, 0), Vector3(.08, .10, .38), Color("e09600"), .015, .16, .28, Vector3(0, 0, -s * 0.16))
				g.box(Vector3(.50 * s, .31, -.06), Vector3(.08, .06, .09), CYAN, .015, .12, .78)
		5:
			# Shadow Dragon: full obsidian-violet scaled dragon armor, glowing ember core, spine ridges & molten shoulder spikes.
			var obs := Color("3b1d5a")
			var dark := Color("201032")
			var ember := Color("ff6b2b")
			g.box(Vector3(0, -.24, 0), Vector3(.78, .16, .56), dark, .03, .22)
			g.box(Vector3(0, -.24, -.295), Vector3(.22, .15, .06), ember, .02, .10, .82, Vector3(0, 0, PI * .25))
			g.box(Vector3(0, .03, -.25), Vector3(.66, .50, .09), obs, .03, .20)
			g.box(Vector3(0, .03, .25), Vector3(.66, .50, .09), obs, .03, .20)
			# Overlapping angled dragon-scale chest chevrons & blazing ember core.
			for row_i in 3:
				var ry := -.12 + float(row_i) * 0.14
				for s in [-1, 1]:
					g.box(Vector3(.17 * s, ry, -.295), Vector3(.24, .09, .05), dark if row_i % 2 == 0 else obs.lightened(0.08), .015, .18, 0, Vector3(0, 0, -s * 0.24))
			g.box(Vector3(0, .09, -.32), Vector3(.20, .20, .06), ember, .02, .10, .88, Vector3(0, 0, PI * .25))
			g.box(Vector3(0, .09, -.35), Vector3(.09, .09, .04), LEMON, .01, .08, .92, Vector3(0, 0, PI * .25))
			# Glowing ember spine crystals down the back.
			for k in 3:
				var sy := -.10 + float(k) * 0.16
				g.box(Vector3(0, sy, .305), Vector3(.13, .14, .07), ember, .02, .10, .85, Vector3(0.25, 0, PI * .25))
			for s in [-1, 1]:
				g.box(Vector3(.34 * s, .02, 0), Vector3(.12, .52, .52), obs, .03, .20)
				g.box(Vector3(.48 * s, .23, 0), Vector3(.30, .22, .48), obs, .04, .18, 0, Vector3(0, 0, -s * 0.24))
				g.box(Vector3(.58 * s, .42, -.04), Vector3(.13, .34, .15), ember, .02, .10, .86, Vector3(0.22, 0, -s * 0.44))
				g.box(Vector3(.45 * s, .02, -.28), Vector3(.09, .20, .08), ember, .015, .12, .72, Vector3(0, 0, s * 0.25))
			g.box(Vector3(0, .22, -.26), Vector3(.56, .11, .09), dark, .02, .20)
	return g.bake()


static func hat_mesh(idx: int) -> ArrayMesh:
	var g := ShapeBuilder.new()
	# Mounted on helmet at Vector3(0, 0.46, 0) so origin rests right on the helmet crown.
	match clampi(idx, 0, HATS.size() - 1):
		1:
			# Royal Crown: flared gold circlet, crimson velvet cushion cap, 5 sharp peaks with gold pearls & faceted gems.
			g.box(Vector3(0, .09, 0), Vector3(.96, .22, .90), GOLD, .035, .14, .34)
			g.box(Vector3(0, .01, 0), Vector3(1.02, .08, .96), Color("d98a00"), .025, .18, .22)
			# Plush crimson velvet inner cap dome.
			g.box(Vector3(0, .22, 0), Vector3(.78, .24, .72), Color("b80c2a"), .10, .58)
			for i in range(-2, 3):
				var px := float(i) * 0.205
				var h := 0.36 if i == 0 else (0.27 if absi(i) == 1 else 0.22)
				g.badge(Vector3(px, .20 + h * 0.45, -.42), _spike_poly(.19, h), GOLD, .09, Vector3(0, PI, 0), .36)
				g.disc(Vector3(px, .22 + h * 0.96, -.44), .062, .09, LEMON, Vector3.ZERO, .12, .68, 12)
				g.badge(Vector3(px, .20 + h * 0.42, .42), _spike_poly(.18, h * 0.85), GOLD, .09, Vector3.ZERO, .32)
				g.disc(Vector3(px, .20 + h * 0.85, .44), .054, .08, LEMON, Vector3.ZERO, .12, .62, 12)
			for s in [-1, 1]:
				for zi in [-1, 0, 1]:
					var sh := 0.29 if zi == 0 else 0.21
					g.badge(Vector3(s * .45, .20 + sh * 0.44, float(zi) * 0.26), _spike_poly(.19, sh), GOLD, .08, Vector3(0, -s * PI * .5, 0), .34)
					g.disc(Vector3(s * .48, .20 + sh * 0.88, float(zi) * 0.26), .052, .08, LEMON, Vector3(0, PI * .5, 0), .12, .62, 12)
				g.box(Vector3(s * .49, .10, -.02), Vector3(.06, .12, .12), Color("17b86a"), .015, .10, .74, Vector3(PI * .25, 0, 0))
				g.box(Vector3(s * .30, .10, -.46), Vector3(.11, .11, .06), CYAN, .015, .10, .78, Vector3(0, 0, PI * .25))
			g.box(Vector3(0, .10, -.47), Vector3(.16, .16, .07), RED, .02, .10, .78, Vector3(0, 0, PI * .25))
			g.box(Vector3(0, .10, .47), Vector3(.13, .13, .06), RED, .02, .10, .72, Vector3(0, 0, PI * .25))
		2:
			# Wizard Hat: wide bevelled disc brim, gold band, 5-point star buckle & curved tapered cone spire.
			var indigo := Color("5d35d6")
			var deep := Color("3b1d96")
			var brim_tilt := Vector3(-0.05, 0, 0.03)
			g.disc(Vector3(0, .03, 0), .82, .09, deep, Vector3(PI * .5, 0, 0) + brim_tilt, .40, 0, 24)
			g.disc(Vector3(0, .06, 0), .68, .05, indigo, Vector3(PI * .5, 0, 0) + brim_tilt, .40, 0, 24)
			g.disc(Vector3(0, .13, 0), .52, .14, GOLD, Vector3(PI * .5, 0, 0), .18, .38, 22)
			# Curved stacked spire tapering to a charming drooping tip.
			g.disc(Vector3(0, .30, .02), .45, .26, indigo, Vector3(PI * .5 - 0.10, 0, 0), .40, 0, 18)
			g.disc(Vector3(.02, .52, .08), .34, .28, indigo.lightened(0.05), Vector3(PI * .5 - 0.24, 0, -0.08), .38, 0, 16)
			g.disc(Vector3(.06, .74, .20), .22, .26, indigo.lightened(0.10), Vector3(PI * .5 - 0.44, 0, -0.14), .36, 0, 14)
			g.disc(Vector3(.12, .92, .38), .12, .26, deep, Vector3(PI * .5 - 0.72, 0, -0.22), .36, 0, 12)
			g.disc(Vector3(.17, 1.00, .54), .06, .18, indigo.lightened(0.14), Vector3(PI * .5 - 1.05, 0, -0.28), .34, 0, 10)
			# Extruded 5-point golden star buckle & small celestial sparkles.
			g.badge(Vector3(0, .19, -.50), _star_poly(.17, .076, 5), LEMON, .045, Vector3(0, PI, 0), .72)
			g.badge(Vector3(.28, .48, -.22), _star_poly(.085, .038, 5), CYAN, .025, Vector3(-0.2, PI - 0.65, 0), .75)
			g.badge(Vector3(-.22, .62, -.12), _star_poly(.07, .032, 5), LEMON, .025, Vector3(-0.2, PI + 0.55, 0), .72)
		3:
			# Knight Plume: silver helm crest ridge, golden clasp pedestal & lush sweeping layered crimson feather arc.
			var steel := Color("cfd9e6")
			var crimson := Color("e81c45")
			var crimson_lt := Color("ff476c")
			g.box(Vector3(0, .06, .02), Vector3(.24, .16, .88), steel, .035, .15)
			g.box(Vector3(0, .17, -.16), Vector3(.28, .14, .28), GOLD, .03, .14, .34)
			g.box(Vector3(0, .25, -.16), Vector3(.18, .08, .18), LEMON, .02, .12, .45)
			for i in 8:
				var fi := float(i)
				var u := fi / 7.0
				var py := 0.34 + sin(u * 2.55) * 0.34 - u * 0.08
				var pz := -0.15 + u * 0.92
				var tilt := -0.18 - u * 1.15
				var fw := 0.22 * (1.0 - 0.42 * absf(u - 0.38))
				var fh := 0.34 * (1.0 - 0.30 * u)
				g.box(Vector3(0, py, pz), Vector3(fw, fh, .21), crimson_lt if i % 2 == 0 else crimson, .045, .52, 0, Vector3(tilt, 0, 0))
				g.box(Vector3(0, py + 0.02, pz), Vector3(.055, fh * 0.92, .23), Color("ff92a8"), .015, .42, 0.14, Vector3(tilt, 0, 0))
		4:
			# Dino Hood: chunky wrap-around emerald hood with cheek walls, back cowl, upper snout, eyes, teeth & dorsal spikes!
			var green := Color("17c462")
			var green_dk := Color("109349")
			var lime := Color("9eff45")
			# Rounded hood dome resting atop the helmet crown.
			g.box(Vector3(0, .10, .02), Vector3(1.16, .24, 1.04), green, .08, .40)
			# Thick cheek walls & solid back cowl hugging the robot helmet (front visor stays 100% open inside!).
			for s in [-1, 1]:
				g.box(Vector3(s * .61, -.40, .14), Vector3(.15, .86, .72), green, .05, .42)
				g.box(Vector3(s * .59, -.74, -.04), Vector3(.13, .22, .38), green_dk, .04, .44)
			g.box(Vector3(0, -.40, .49), Vector3(1.22, .88, .15), green, .05, .42)
			# Chunky overhanging dino upper snout projecting above the visor.
			g.box(Vector3(0, .02, -.38), Vector3(1.14, .23, .56), green, .07, .38)
			g.box(Vector3(0, -.06, -.38), Vector3(1.06, .08, .50), green_dk, .03, .44)
			# Raised cartoon dino eye mounds + glossy white eyes + black pupils + white glints.
			for s in [-1, 1]:
				g.box(Vector3(s * .35, .18, -.32), Vector3(.30, .24, .30), green, .07, .38)
				g.disc(Vector3(s * .35, .19, -.46), .115, .06, ICE, Vector3.ZERO, .16, .10, 16)
				g.disc(Vector3(s * .35, .19, -.495), .068, .03, BLACK, Vector3.ZERO, .14, 0, 14)
				g.disc(Vector3(s * .32, .225, -.515), .024, .02, ICE, Vector3.ZERO, .10, .40, 10)
				# Dino nostrils on front snout.
				g.disc(Vector3(s * .18, .02, -.66), .045, .03, green_dk.darkened(0.35), Vector3.ZERO, .45, 0, 10)
			# Five sharp white dino teeth along the upper lip (clearly above visor eyes at y=-0.505).
			for i in range(-2, 3):
				var tx := float(i) * 0.21
				var th := 0.14 if i % 2 == 0 else 0.115
				g.badge(Vector3(tx, -.11 - th * 0.28, -.61), _tooth_poly(.145, th), ICE, .055, Vector3(0, PI, 0), .12)
			# Five chunky lime-green & gold dorsal spikes arcing over the top and down the back cowl.
			var spike_specs := [
				[Vector3(0, .30, -.16), .22, .24, -0.18],
				[Vector3(0, .34, .10), .24, .30, -0.36],
				[Vector3(0, .26, .36), .23, .28, -0.78],
				[Vector3(0, .02, .56), .21, .26, -1.28],
				[Vector3(0, -.26, .60), .19, .24, -1.52],
			]
			for si in spike_specs.size():
				var sp: Array = spike_specs[si]
				var pos_s: Vector3 = sp[0]
				var sw: float = sp[1]
				var sh: float = sp[2]
				var pitch_s: float = sp[3]
				g.badge(pos_s, _spike_poly(sw, sh), lime if si % 2 == 0 else GOLD, .14, Vector3(0.0, PI * .5, -pitch_s), .20)
		5:
			# Dragon Horns: riveted obsidian brow-crown band, glowing violet gem centerpiece & dramatic swept ember horns.
			var obs := Color("2b2333")
			var obs_lt := Color("433552")
			var ember := Color("ff6b2b")
			g.box(Vector3(0, .04, 0), Vector3(1.08, .16, .94), obs, .035, .18)
			g.box(Vector3(0, .04, -.46), Vector3(.42, .18, .08), obs_lt, .02, .16)
			g.box(Vector3(0, .12, -.50), Vector3(.20, .24, .09), Color("9d28f5"), .02, .10, .86, Vector3(-0.18, 0, PI * .25))
			for s in [-1, 1]:
				g.disc(Vector3(s * .32, .04, -.48), .045, .04, ember, Vector3.ZERO, .12, .72, 10)
				g.box(Vector3(s * .40, .22, -.02), Vector3(.22, .32, .24), obs, .045, .16, 0, Vector3(-0.26, 0, -s * 0.34))
				g.box(Vector3(s * .54, .46, .12), Vector3(.17, .32, .20), obs_lt, .035, .14, 0, Vector3(-0.48, 0, -s * 0.48))
				g.box(Vector3(s * .66, .66, .32), Vector3(.12, .30, .15), ember, .025, .10, .88, Vector3(-0.68, 0, -s * 0.56))
				g.box(Vector3(s * .73, .76, .48), Vector3(.08, .16, .09), LEMON, .02, .08, .92, Vector3(-0.82, 0, -s * 0.62))
	return g.bake()


static func cape_clasp_mesh(idx: int) -> ArrayMesh:
	var g := ShapeBuilder.new()
	match clampi(idx, 0, CAPES.size() - 1):
		1:
			# Hero Cape: royal crimson shoulder yoke + twin golden clasp medallions.
			var crimson := Color("b80c2a")
			g.box(Vector3(0, .26, .26), Vector3(.76, .12, .30), crimson, .03, .52)
			for s in [-1, 1]:
				g.box(Vector3(.30 * s, .25, -.08), Vector3(.18, .10, .44), crimson, .025, .52)
				g.disc(Vector3(.28 * s, .23, -.26), .082, .05, GOLD, Vector3.ZERO, .14, .42, 14)
		2:
			# Star Cape: deep indigo collar yoke + twin golden star clasps.
			var indigo := Color("3920a8")
			g.box(Vector3(0, .26, .26), Vector3(.76, .12, .30), indigo, .03, .48)
			for s in [-1, 1]:
				g.box(Vector3(.30 * s, .25, -.08), Vector3(.18, .10, .44), indigo, .025, .48)
				g.badge(Vector3(.28 * s, .23, -.27), _star_poly(.085, .038, 5), LEMON, .035, Vector3(0, PI, 0), .68)
		4:
			# Flame Cape: dark obsidian collar yoke + blazing ember shoulder flares.
			var obs := Color("2b1822")
			var ember := Color("ff6b2b")
			g.box(Vector3(0, .26, .26), Vector3(.78, .13, .30), obs, .03, .28)
			for s in [-1, 1]:
				g.box(Vector3(.30 * s, .25, -.08), Vector3(.19, .10, .44), obs, .025, .28)
				g.box(Vector3(.34 * s, .31, .16), Vector3(.14, .18, .16), ember, .025, .12, .82, Vector3(0.25, 0, -s * 0.35))
				g.box(Vector3(.28 * s, .23, -.26), Vector3(.10, .10, .05), ember, .015, .10, .82, Vector3(0, 0, PI * .25))
	return g.bake()


static func preview_cloth_cape_mesh(idx: int) -> ArrayMesh:
	# Smooth billowing cloth cape used solely by the store-card studio renderer.
	var g := ShapeBuilder.new()
	var c_spec: Dictionary = CAPES[clampi(idx, 0, CAPES.size() - 1)]
	var base_col: Color = c_spec.color
	var accent: Color = c_spec.accent
	var steps := 9
	var last_pos := Vector3.ZERO
	var last_pitch := 0.0
	for si in steps:
		var u := float(si) / float(steps - 1)
		var y := -0.84 * u
		var z := 0.08 + 0.40 * pow(u, 1.35)
		var w := lerpf(0.82, 1.08, u)
		var next_u := minf(1.0, float(si + 1) / float(steps - 1))
		var prev_u := maxf(0.0, float(si - 1) / float(steps - 1))
		var dz := 0.40 * (pow(next_u, 1.35) - pow(prev_u, 1.35))
		var dy := 0.84 * (next_u - prev_u)
		var pitch := -atan2(dz, maxf(dy, 0.01))
		var col: Color = base_col.lightened(0.05 * u)
		if idx == 4 and u > 0.65:
			col = base_col.lerp(Color("ff7a18"), (u - 0.65) / 0.35)
		var pos := Vector3(0.0, y, z)
		g.box(pos, Vector3(w, 0.17, 0.05), col, .018, .54, 0.25 if (idx == 4 and u > 0.65) else 0.0, Vector3(pitch, 0.0, 0.0))
		last_pos = pos
		last_pitch = pitch
	if idx == 4:
		for fi in range(-2, 3):
			var fx := float(fi) * 0.21
			var fh := 0.28 if fi == 0 else (0.22 if absi(fi) == 1 else 0.17)
			var f_pos := Vector3(fx, last_pos.y - fh * 0.36, last_pos.z + 0.09)
			g.badge(f_pos, _tooth_poly(0.24, fh), LEMON if fi % 2 == 0 else Color("ff9f15"), .045, Vector3(last_pitch, 0.0, 0.0), .76)
	else:
		g.box(last_pos + Vector3(0.0, -0.06, 0.04), Vector3(1.10, 0.085, 0.055), accent, .018, .20, .46, Vector3(last_pitch, 0.0, 0.0))
	if idx == 1:
		g.bolt(Vector3(0.0, -0.38, 0.265), 0.44, GOLD, Vector3(-0.46, 0.0, 0.0))
	elif idx == 2:
		g.badge(Vector3(0.0, -0.36, 0.265), _star_poly(.19, .084, 5), LEMON, .032, Vector3(-0.46, 0.0, 0.0), .76)
		g.badge(Vector3(-0.26, -0.60, 0.38), _star_poly(.095, .042, 5), CYAN, .026, Vector3(-0.56, 0.0, 0.0), .76)
		g.badge(Vector3(0.27, -0.18, 0.175), _star_poly(.085, .038, 5), LEMON, .026, Vector3(-0.34, 0.0, 0.0), .72)
	return g.bake()


static func cape_wing_mesh(idx: int) -> ArrayMesh:
	var g := ShapeBuilder.new()
	# Mounted on torso at Vector3(0, 0.06, 0.46), clear of every teammate backpack.
	match clampi(idx, 0, CAPES.size() - 1):
		3:
			# Jet Wings: chunky navy & cyan twin-thruster jetpack, swept aero wings & glowing exhaust rings.
			var cyan := Color("38bdf8")
			var navy := Color("0e2d6d")
			g.box(Vector3(0, .02, -.03), Vector3(.50, .34, .20), navy, .035, .20)
			g.box(Vector3(0, .06, .08), Vector3(.32, .20, .06), cyan, .02, .14, .45)
			for s in [-1, 1]:
				var wrot := Vector3(0.18, -s * 0.32, s * 0.28)
				g.box(Vector3(s * .68, .10, .08), Vector3(1.00, .13, .40), cyan, .03, .16, .28, wrot)
				g.box(Vector3(s * .66, .16, .08), Vector3(.80, .055, .22), ICE, .02, .14, .22, wrot)
				g.box(Vector3(s * 1.15, .27, .19), Vector3(.11, .34, .36), GOLD, .02, .12, .50, Vector3(-0.18, 0, -s * 0.14))
				g.disc(Vector3(s * .28, -.08, .08), .115, .34, navy, Vector3(PI * .5, 0, 0), .18)
				g.disc(Vector3(s * .28, -.25, .08), .09, .05, SILVER, Vector3(PI * .5, 0, 0), .18)
				g.disc(Vector3(s * .28, -.28, .08), .075, .03, CYAN, Vector3(PI * .5, 0, 0), .10, .90)
		5:
			# Dragon Wings: articulated obsidian-bone bat wings, finger ribs, glowing violet membranes & ember claw tips.
			var obs := Color("201032")
			var wing := Color("6b21a8")
			var ember := Color("ff6b2b")
			g.box(Vector3(0, .02, -.02), Vector3(.42, .32, .20), obs, .035, .18)
			for s in [-1, 1]:
				g.box(Vector3(s * .48, .25, .06), Vector3(.80, .13, .15), obs, .03, .16, 0, Vector3(0.15, -s * 0.26, s * 0.38))
				g.box(Vector3(s * 1.00, .40, .22), Vector3(.68, .11, .13), obs, .025, .16, 0, Vector3(0.22, -s * 0.42, s * 0.14))
				# Finger rib struts.
				g.box(Vector3(s * .66, .06, .14), Vector3(.08, .54, .09), obs, .015, .18, 0, Vector3(0.18, 0, -s * 0.22))
				g.box(Vector3(s * 1.04, .14, .28), Vector3(.07, .52, .08), obs, .015, .18, 0, Vector3(0.22, 0, -s * 0.16))
				# Broad violet membranes.
				g.box(Vector3(s * .56, -.02, .12), Vector3(.82, .48, .07), wing, .02, .20, .38, Vector3(0.16, -s * 0.28, s * 0.26))
				g.box(Vector3(s * 1.00, .10, .26), Vector3(.58, .50, .06), wing.lightened(0.08), .02, .20, .44, Vector3(0.22, -s * 0.42, s * 0.10))
				# Molten ember claw tips.
				g.box(Vector3(s * 1.28, .38, .35), Vector3(.13, .38, .11), ember, .02, .10, .86, Vector3(0.22, 0, -s * 0.28))
				g.box(Vector3(s * .84, -.20, .18), Vector3(.11, .28, .09), ember, .02, .10, .80, Vector3(0.22, 0, s * 0.14))
				g.box(Vector3(s * .48, .36, .08), Vector3(.10, .22, .10), ember, .02, .10, .82, Vector3(0.15, 0, -s * 0.32))
	return g.bake()


static func piglin_part(part: StringName, hand := 0) -> ArrayMesh:
	var g := ShapeBuilder.new()
	var skin := Color("e8a27c")
	var snout := Color("f4b593")
	var tunic := Color("6b232a")
	var dark := Color("3b1820")
	var gold := Color("ffbf16")
	var tusk := Color("fff7e0")
	match part:
		&"body":
			g.box(Vector3.ZERO, Vector3(.74, .64, .50), tunic, .06, .48)
			g.box(Vector3(0, .29, 0), Vector3(.34, .16, .30), skin)
			g.box(Vector3(0, -.26, 0), Vector3(.76, .14, .52), dark, .02)
			g.box(Vector3(0, -.26, -.26), Vector3(.26, .16, .06), gold, .02, .18, .28)
			g.box(Vector3(0, .06, -.24), Vector3(.56, .12, .06), Color("9a6539"), .02, .52, 0, Vector3(0, 0, -0.45))
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * .42, .24, 0), Vector3(.28, .20, .54), gold, .04, .18, .22)
		&"helmet":
			g.box(Vector3.ZERO, Vector3(1.06, .88, .90), skin, .08, .50)
			g.box(Vector3(0, -.12, -.49), Vector3(.56, .34, .22), snout, .05, .48)
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * .14, -.12, -.60), Vector3(.10, .14, .05), Color("3a1a18"))
				g.box(Vector3(s * .27, -.16, -.54), Vector3(.12, .26, .12), tusk, .02, .28, .12, Vector3(-0.35, 0, s * 0.22))
				g.box(Vector3(s * .24, .14, -.46), Vector3(.20, .16, .04), Color("241214"))
				g.box(Vector3(s * .24, .15, -.48), Vector3(.12, .11, .03), Color("ffc833"), .01, .16, .85)
				g.box(Vector3(s * .59, .02, .04), Vector3(.20, .56, .34), skin, .04, .50, 0, Vector3(0, 0, -s * 0.42))
				g.box(Vector3(s * .66, -.10, .04), Vector3(.08, .16, .14), gold, .02, .18, .28)
			g.box(Vector3(0, .32, -.44), Vector3(.96, .14, .10), dark, .02)
		&"upper_arm":
			g.box(Vector3(0, -.18, 0), Vector3(.28, .36, .28), skin, .03)
			g.box(Vector3(0, -.02, 0), Vector3(.34, .22, .34), tunic, .04)
		&"glove":
			g.box(Vector3(0, -.08, 0), Vector3(.30, .24, .30), gold, .03, .18, .25)
			g.box(Vector3(0, -.26, 0), Vector3(.34, .30, .34), skin, .04)
			if hand == 1:
				# Gleaming Golden Battle Axe held forward.
				g.box(Vector3(0, -.32, -.52), Vector3(.11, .11, 1.55), Color("2d1a2e"), .02, .45)
				g.box(Vector3(0, -.32, -1.24), Vector3(.16, .16, .18), gold, .03, .18, .30)
				g.box(Vector3(0, -.32, -.98), Vector3(.12, .88, .44), gold, .03, .15, .42)
				g.box(Vector3(0, -.32, -1.10), Vector3(.14, .98, .14), Color("fff29c"), .02, .12, .65)
		&"thigh":
			g.box(Vector3(0, -.13, 0), Vector3(.28, .36, .30), dark, .04)
		&"boot":
			g.box(Vector3(0, -.14, 0), Vector3(.30, .28, .32), dark, .04)
			g.box(Vector3(0, -.29, -.04), Vector3(.36, .20, .48), Color("221016"), .04)
			g.box(Vector3(0, -.18, -.16), Vector3(.28, .08, .06), gold, .02, .18, .28)
	return g.bake()


static func dragon_body_mesh() -> ArrayMesh:
	# Chasing Ender Dragon oriented with head facing -Z toward Lucian and tail +Z.
	var g := ShapeBuilder.new()
	var obsidian := Color("26173b")
	var scale_col := Color("3e2561")
	var horn := Color("6e4a9c")
	var neon := Color("ff3af2")
	g.box(Vector3(0, 0, 0), Vector3(3.4, 2.5, 7.6), obsidian, 0.22, 0.35, 0.04)
	for i in 4:
		g.box(Vector3(0, 1.55, 2.5 - i * 1.65), Vector3(0.55, 0.85, 0.95), horn, 0.06, 0.4, 0.12)
	g.box(Vector3(0, 0.9, -5.1), Vector3(1.65, 1.45, 3.3), scale_col, 0.14, 0.36, 0.05, Vector3(0.22, 0, 0))
	g.box(Vector3(0, 1.65, -7.45), Vector3(2.35, 1.9, 2.9), obsidian, 0.18, 0.32, 0.06)
	g.box(Vector3(0, 1.25, -9.2), Vector3(1.75, 1.05, 1.7), scale_col, 0.10, 0.36, 0.05)
	for s in [-1.0, 1.0]:
		g.box(Vector3(s * 0.72, 1.95, -8.95), Vector3(0.52, 0.36, 0.2), neon, 0.03, 0.15, 0.95)
		g.box(Vector3(s * 0.85, 2.85, -6.7), Vector3(0.38, 1.25, 0.42), horn, 0.05, 0.4, 0.1, Vector3(0.45, 0, -s * 0.2))
	for i in 5:
		var t := float(i)
		g.box(Vector3(0, -0.35 - t * 0.22, 4.8 + t * 1.9), Vector3(1.5 - t * 0.2, 1.25 - t * 0.16, 1.95), scale_col if i % 2 == 0 else obsidian, 0.1, 0.38, 0.05)
	return g.bake()


static func dragon_wing_mesh(side: int) -> ArrayMesh:
	var g := ShapeBuilder.new()
	var s := float(side)
	var obsidian := Color("26173b")
	var horn := Color("6e4a9c")
	var neon := Color("ff3af2")
	g.box(Vector3(s * 4.5, 0.1, 0), Vector3(9.2, 0.56, 0.72), horn, 0.06, 0.38, 0.12)
	g.box(Vector3(s * 4.4, -0.05, 2.0), Vector3(8.6, 0.24, 3.8), obsidian, 0.05, 0.42, 0.18)
	g.box(Vector3(s * 7.8, -0.02, 1.7), Vector3(3.2, 0.28, 2.9), Color("7b2cd1"), 0.05, 0.30, 0.45)
	g.box(Vector3(s * 4.4, 0.02, 3.95), Vector3(8.2, 0.30, 0.46), neon, 0.04, 0.2, 0.85)
	return g.bake()


static func npc_mesh(kind: String) -> ArrayMesh:
	var g := ShapeBuilder.new()
	var face_skin := Color("f2c6a0")
	var eye_col := Color("57faff")
	match kind:
		"blacksmith":
			var iron := Color("2b344a")
			var leather := Color("4a2c1c")
			var apron_lt := Color("69402a")
			var ember := Color("ff8822")
			# Iron-toed boots and sturdy charcoal legs.
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 0.20, 0.13, -0.04), Vector3(0.30, 0.26, 0.42), iron, 0.04, 0.28)
				g.box(Vector3(s * 0.20, 0.38, 0.0), Vector3(0.26, 0.28, 0.30), Color("3c3430"), 0.04, 0.48)
			# Stout torso, dark leather apron, brass buckle and pocket.
			g.box(Vector3(0.0, 0.86, 0.0), Vector3(0.82, 0.68, 0.54), Color("3e3740"), 0.06, 0.42)
			g.box(Vector3(0.0, 0.78, -0.28), Vector3(0.62, 0.72, 0.08), leather, 0.03, 0.55)
			g.box(Vector3(0.0, 0.56, -0.33), Vector3(0.30, 0.18, 0.04), apron_lt, 0.02, 0.55)
			g.box(Vector3(0.0, 0.90, -0.31), Vector3(0.66, 0.09, 0.06), GOLD, 0.02, 0.22, 0.22)
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 0.22, 1.08, -0.27), Vector3(0.11, 0.28, 0.07), leather, 0.02, 0.52)
			# Warm forge gloves and shoulder hammer.
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 0.54, 0.92, -0.02), Vector3(0.26, 0.46, 0.28), Color("594741"), 0.04, 0.46)
				g.box(Vector3(s * 0.54, 0.64, -0.06), Vector3(0.30, 0.24, 0.30), leather, 0.04, 0.48)
				g.box(Vector3(s * 0.54, 0.74, -0.06), Vector3(0.32, 0.08, 0.32), ember, 0.02, 0.18, 0.68)
			g.box(Vector3(0.56, 1.24, -0.02), Vector3(0.10, 0.95, 0.10), Color("7a4d2c"), 0.02, 0.50, 0.0, Vector3(-0.35, 0.0, -0.18))
			g.box(Vector3(0.64, 1.66, -0.18), Vector3(0.28, 0.30, 0.52), Color("58647d"), 0.04, 0.22, 0.12, Vector3(-0.35, 0.0, -0.18))
			g.box(Vector3(0.64, 1.66, -0.44), Vector3(0.20, 0.22, 0.06), ember, 0.02, 0.16, 0.72, Vector3(-0.35, 0.0, -0.18))
			# Head, stout beard, friendly eyes and brass forehead goggles.
			g.box(Vector3(0.0, 1.48, 0.0), Vector3(0.76, 0.62, 0.66), face_skin, 0.07, 0.48)
			g.box(Vector3(0.0, 1.24, -0.28), Vector3(0.64, 0.28, 0.24), Color("5e3622"), 0.05, 0.58)
			g.box(Vector3(0.0, 1.38, -0.34), Vector3(0.14, 0.12, 0.10), face_skin.darkened(0.06), 0.03, 0.48)
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 0.19, 1.50, -0.34), Vector3(0.12, 0.12, 0.04), NAVY, 0.02, 0.25)
				g.box(Vector3(s * 0.19, 1.51, -0.36), Vector3(0.07, 0.07, 0.03), eye_col, 0.01, 0.15, 0.75)
			g.box(Vector3(0.0, 1.72, 0.0), Vector3(0.82, 0.12, 0.70), leather, 0.03, 0.50)
			for s in [-1.0, 1.0]:
				g.disc(Vector3(s * 0.20, 1.73, -0.35), 0.14, 0.09, GOLD, Vector3.ZERO, 0.18, 0.28, 14)
				g.disc(Vector3(s * 0.20, 1.73, -0.40), 0.09, 0.04, CYAN, Vector3.ZERO, 0.12, 0.78, 14)
		"trader":
			var robe := Color("5c2499")
			var robe_dk := Color("3b1663")
			var cloak := Color("7831c7")
			# Layered violet and gold merchant robe.
			g.box(Vector3(0.0, 0.22, 0.0), Vector3(0.82, 0.44, 0.62), robe_dk, 0.05, 0.48)
			g.box(Vector3(0.0, 0.06, 0.0), Vector3(0.86, 0.10, 0.66), GOLD, 0.02, 0.20, 0.34)
			g.box(Vector3(0.0, 0.76, 0.0), Vector3(0.72, 0.74, 0.52), robe, 0.06, 0.44)
			g.box(Vector3(0.0, 0.76, -0.27), Vector3(0.20, 0.72, 0.06), GOLD, 0.02, 0.20, 0.38)
			g.box(Vector3(0.0, 0.56, 0.0), Vector3(0.76, 0.10, 0.56), GOLD, 0.02, 0.22, 0.28)
			g.box(Vector3(0.0, 1.12, 0.10), Vector3(0.88, 0.22, 0.58), cloak, 0.05, 0.48)
			# Sleeves and a full quiver held forward in the right hand.
			for s in [-1.0, 1.0]:
				var arm_rot := Vector3(-0.55 if s == 1.0 else -0.15, 0.0, s * 0.14)
				g.box(Vector3(s * 0.50, 0.86, -0.10 if s == 1.0 else 0.0), Vector3(0.26, 0.52, 0.28), cloak, 0.05, 0.46, 0.0, arm_rot)
				g.box(Vector3(s * 0.52, 0.68, -0.26 if s == 1.0 else -0.04), Vector3(0.20, 0.16, 0.20), face_skin, 0.04, 0.48)
			_add_quiver(g, Vector3(0.56, 0.92, -0.46), 0.80)
			# Head, friendly eyes and wide merchant hat.
			g.box(Vector3(0.0, 1.48, 0.0), Vector3(0.70, 0.62, 0.62), face_skin, 0.07, 0.48)
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 0.17, 1.50, -0.32), Vector3(0.11, 0.12, 0.04), NAVY, 0.02, 0.25)
				g.box(Vector3(s * 0.17, 1.51, -0.34), Vector3(0.07, 0.07, 0.03), Color("d866ff"), 0.01, 0.14, 0.78)
			g.disc(Vector3(0.0, 1.76, 0.0), 0.66, 0.09, robe_dk, Vector3(PI * 0.5, 0.0, 0.0), 0.46, 0.0, 20)
			g.disc(Vector3(0.0, 1.84, 0.0), 0.40, 0.12, GOLD, Vector3(PI * 0.5, 0.0, 0.0), 0.20, 0.34, 18)
			g.disc(Vector3(0.0, 2.04, 0.04), 0.34, 0.34, robe, Vector3(PI * 0.5 - 0.14, 0.0, 0.0), 0.44, 0.0, 16)
			g.box(Vector3(0.0, 1.88, -0.40), Vector3(0.18, 0.16, 0.06), Color("42ffd6"), 0.02, 0.16, 0.80)
		_:
			# Scout (default/fallback): emerald ranger with feathered hood, gold scarf & map scroll.
			var emerald := Color("158f55")
			var emerald_lt := Color("1cb86b")
			var hood := Color("0f7545")
			var leather := Color("6e4326")
			var parchment := Color("f7e6be")
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 0.18, 0.16, -0.04), Vector3(0.24, 0.32, 0.38), leather, 0.04, 0.52)
				g.box(Vector3(s * 0.18, 0.42, 0.0), Vector3(0.22, 0.28, 0.26), Color("36423d"), 0.04, 0.52)
			g.box(Vector3(0.0, 0.84, 0.0), Vector3(0.68, 0.66, 0.46), emerald, 0.06, 0.46)
			g.box(Vector3(0.0, 0.64, 0.0), Vector3(0.72, 0.10, 0.50), leather, 0.02, 0.52)
			g.box(Vector3(0.0, 0.64, -0.26), Vector3(0.16, 0.12, 0.05), GOLD, 0.02, 0.22, 0.30)
			# Bright gold scarf and trailing tail.
			g.box(Vector3(0.0, 1.14, 0.0), Vector3(0.78, 0.16, 0.58), GOLD, 0.05, 0.38, 0.20)
			g.box(Vector3(-0.18, 0.90, 0.30), Vector3(0.20, 0.44, 0.08), LEMON, 0.03, 0.38, 0.26, Vector3(0.22, 0.0, 0.12))
			# Arms and rolled parchment treasure map scroll in right hand.
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 0.46, 0.86, -0.06 if s == 1.0 else 0.0), Vector3(0.22, 0.50, 0.24), emerald_lt, 0.04, 0.46)
				g.box(Vector3(s * 0.46, 0.60, -0.10 if s == 1.0 else 0.0), Vector3(0.18, 0.16, 0.18), face_skin, 0.04, 0.48)
			g.disc(Vector3(0.50, 0.72, -0.28), 0.10, 0.58, parchment, Vector3(0.0, PI * 0.5, 0.0), 0.52, 0.10, 12)
			for es in [-1.0, 1.0]:
				g.disc(Vector3(0.50 + es * 0.30, 0.72, -0.28), 0.06, 0.07, leather, Vector3(0.0, PI * 0.5, 0.0), 0.50, 0.0, 10)
			g.box(Vector3(0.50, 0.72, -0.39), Vector3(0.12, 0.12, 0.05), CYAN, 0.02, 0.16, 0.80, Vector3(0.0, 0.0, PI * 0.25))
			# Head, friendly eyes and feathered ranger hood/hat.
			g.box(Vector3(0.0, 1.48, 0.0), Vector3(0.68, 0.60, 0.60), face_skin, 0.07, 0.48)
			for s in [-1.0, 1.0]:
				g.box(Vector3(s * 0.16, 1.50, -0.31), Vector3(0.11, 0.12, 0.04), NAVY, 0.02, 0.25)
				g.box(Vector3(s * 0.16, 1.51, -0.33), Vector3(0.07, 0.07, 0.03), eye_col, 0.01, 0.15, 0.78)
			g.box(Vector3(0.0, 1.76, 0.04), Vector3(0.78, 0.22, 0.70), hood, 0.06, 0.48)
			g.box(Vector3(0.0, 1.66, -0.34), Vector3(0.70, 0.10, 0.22), emerald_lt, 0.03, 0.48)
			g.box(Vector3(0.0, 1.88, 0.18), Vector3(0.52, 0.18, 0.50), emerald, 0.05, 0.48)
			g.box(Vector3(0.38, 1.98, 0.02), Vector3(0.12, 0.48, 0.18), GOLD, 0.03, 0.26, 0.42, Vector3(-0.32, 0.0, -0.35))
			g.box(Vector3(0.46, 2.16, 0.12), Vector3(0.10, 0.26, 0.14), RED, 0.02, 0.30, 0.28, Vector3(-0.46, 0.0, -0.45))
	return g.bake()


static func chest_mesh(opened: bool) -> ArrayMesh:
	var g := ShapeBuilder.new()
	var oak := Color("8f562b")
	var oak_lt := Color("b3713c")
	var iron := Color("2b344a")
	var inside := Color("2e1a0f")
	# Base chest body (y = 0.0..0.60, front clasp faces -Z).
	g.box(Vector3(0.0, 0.30, 0.0), Vector3(1.32, 0.60, 0.94), oak, 0.04, 0.52)
	g.box(Vector3(0.0, 0.30, 0.0), Vector3(1.24, 0.44, 0.97), oak_lt, 0.03, 0.50)
	for sx in [-1.0, 1.0]:
		g.box(Vector3(sx * 0.62, 0.30, 0.0), Vector3(0.12, 0.62, 0.98), iron, 0.02, 0.28)
		g.box(Vector3(sx * 0.34, 0.30, 0.0), Vector3(0.10, 0.62, 1.00), GOLD, 0.02, 0.22, 0.24)
	g.box(Vector3(0.0, 0.07, 0.0), Vector3(1.36, 0.12, 0.98), iron, 0.02, 0.28)
	g.box(Vector3(0.0, 0.54, 0.0), Vector3(1.36, 0.10, 0.98), GOLD, 0.02, 0.22, 0.26)
	# Front keyhole lockplate.
	g.box(Vector3(0.0, 0.56, -0.50), Vector3(0.26, 0.28, 0.08), GOLD, 0.02, 0.18, 0.48)
	g.box(Vector3(0.0, 0.54, -0.55), Vector3(0.08, 0.12, 0.03), iron, 0.01, 0.30)
	# Lid geometry built in hinge-local coords around back hinge (0, 0.60, 0.44).
	var hinge := Vector3(0.0, 0.60, 0.44)
	var lid_rot := Vector3(1.65, 0.0, 0.0) if opened else Vector3.ZERO
	var lid_basis := Basis.from_euler(lid_rot)
	var lid_pieces := [
		[Vector3(0.0, 0.16, -0.44), Vector3(1.34, 0.32, 0.96), oak, 0.05, 0.50, 0.0],
		[Vector3(0.0, 0.31, -0.44), Vector3(1.18, 0.12, 0.80), oak_lt, 0.04, 0.48, 0.0],
		[Vector3(-0.62, 0.17, -0.44), Vector3(0.12, 0.34, 1.00), iron, 0.02, 0.28, 0.0],
		[Vector3(0.62, 0.17, -0.44), Vector3(0.12, 0.34, 1.00), iron, 0.02, 0.28, 0.0],
		[Vector3(-0.34, 0.18, -0.44), Vector3(0.10, 0.36, 1.02), GOLD, 0.02, 0.22, 0.26],
		[Vector3(0.34, 0.18, -0.44), Vector3(0.10, 0.36, 1.02), GOLD, 0.02, 0.22, 0.26],
		[Vector3(0.0, 0.07, -0.94), Vector3(0.24, 0.18, 0.07), GOLD, 0.02, 0.18, 0.50],
	]
	for p in lid_pieces:
		g.box(hinge + lid_basis * p[0], p[1], p[2], p[3], p[4], p[5], lid_rot)
	if opened:
		# Recessed interior overflowing with golden coins and glowing gemstones.
		g.box(Vector3(0.0, 0.59, 0.0), Vector3(1.12, 0.06, 0.74), inside, 0.01, 0.75)
		var coin_spots := [
			Vector3(-0.34, 0.66, -0.10), Vector3(-0.12, 0.70, 0.05), Vector3(0.14, 0.68, -0.12),
			Vector3(0.34, 0.65, 0.08), Vector3(0.0, 0.73, -0.02), Vector3(-0.22, 0.64, -0.24),
			Vector3(0.22, 0.64, 0.20),
		]
		for ci in coin_spots.size():
			g.disc(coin_spots[ci], 0.16, 0.07, GOLD if ci % 2 == 0 else LEMON, Vector3(PI * 0.5 + 0.18 * (ci % 3 - 1), 0.2 * ci, 0.0), 0.18, 0.55, 12)
		var gems := [
			[Vector3(-0.28, 0.74, 0.14), CYAN],
			[Vector3(0.24, 0.76, -0.06), Color("d84cff")],
			[Vector3(0.02, 0.79, 0.12), RED],
			[Vector3(-0.08, 0.75, -0.20), Color("2ee88a")],
		]
		for gm in gems:
			g.box(gm[0], Vector3(0.20, 0.20, 0.20), gm[1], 0.03, 0.12, 0.85, Vector3(PI * 0.25, PI * 0.25, 0.2))
	return g.bake()
