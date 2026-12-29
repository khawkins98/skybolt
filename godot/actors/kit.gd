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

var paint: Color
var accent_paint: Color
var trim: Color
var signal_colour: Color
var body_scale := Vector3.ONE
var zombie: bool
var variant := 0
var skin_tone := SKIN
var trim_dark := Color("6221a6")
var eye_patch := false
var meshes: Dictionary = {}


func _init(side: int, chaser: bool, scarf: Color, skin_index := -1, character_variant := 0) -> void:
	zombie = chaser
	variant = character_variant
	trim = scarf
	accent_paint = BLUE
	body_scale = Vector3.ONE
	if zombie:
		match posmod(variant, 4):
			0:
				skin_tone = SKIN
				paint = VIOLET
				trim_dark = Color("6221a6")
			1:
				skin_tone = Color("68b832")
				paint = Color("265c82")
				trim_dark = Color("193e5c")
			2:
				skin_tone = Color("4ec47a")
				paint = Color("b02b66")
				trim_dark = Color("7a1c47")
				eye_patch = true
			_:
				skin_tone = Color("6ecfd6")
				paint = Color("3d3478")
				trim_dark = Color("272052")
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
	g.box(Vector3.ZERO, Vector3(.66,.59,.46), paint, .074)
	if zombie:
		g.box(Vector3(0,.27,0), Vector3(.30,.16,.28), skin_tone)
		g.box(Vector3(.11,-.28,-.055), Vector3(.20,.15,.37), paint)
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
	if zombie:
		g.box(Vector3.ZERO,Vector3(.98,.87,.88),skin_tone,.094)
		for s in [-1,1]:
			g.box(Vector3(s*.23,.088,-.445),Vector3(.239,.26,.035),skin_tone.darkened(0.45))
			if eye_patch and s == -1:
				g.box(Vector3(s*.23,.095,-.475),Vector3(.23,.24,.04),NAVY,.02)
			else:
				g.box(Vector3(s*.23,.095,-.47),Vector3(.182,.203,.03),ICE,.015,.4,.32)
			g.box(Vector3(.505*s,-.081,0),Vector3(.147,.219,.23),skin_tone)
		g.box(Vector3(0,-.19,-.45),Vector3(.49,.229,.05),Color("341026"))
		g.box(Vector3(.037,-.257,-.477),Vector3(.202,.092,.02),Color("fe573b"))
		g.box(Vector3(-.13,-.11,-.488),Vector3(.086,.08,.019),ICE)
		g.box(Vector3(.153,-.13,-.488),Vector3(.081,.112,.019),ICE)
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
	g.box(Vector3(0,-.13,0),Vector3(.25,.348,.277),NAVY,.058)


func boot(g: ShapeBuilder, hand: int) -> void:
	if zombie:
		g.box(Vector3(0,-.14,0),Vector3(.26,.281,.266),NAVY)
		g.box(Vector3(0,-.294,-.038),Vector3(.337,.192,.45),Color("422346"))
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
		_:
			g.box(Vector3.ZERO, Vector3(.62, .62, .62), Color("79ff9e"), .10, .25, .38, Vector3(PI * .25, PI * .25, 0))
			g.disc(Vector3.ZERO, .58, .09, GOLD, Vector3(PI * .5, 0, 0), .24, .35, 16)
			g.disc(Vector3.ZERO, .52, .07, Color("ff54bd"), Vector3(0, 0, 0), .24, .28, 16)
	return g.bake()
