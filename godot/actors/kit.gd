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

var paint: Color
var trim: Color
var signal_colour: Color
var zombie: bool
var meshes: Dictionary = {}


func _init(side: int, chaser: bool, scarf: Color) -> void:
	zombie = chaser
	paint = VIOLET if zombie else BLUE if side == 1 else RED
	trim = scarf
	signal_colour = CYAN if side == 1 else LEMON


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
		g.box(Vector3(0,.27,0), Vector3(.30,.16,.28), SKIN)
		g.box(Vector3(.11,-.28,-.055), Vector3(.20,.15,.37), paint)
		g.box(Vector3(-.2,.03,.225), Vector3(.12,.13,.025), Color("6221a6"))
		return
	g.box(Vector3(0,-.254,0), Vector3(.68,.115,.482), NAVY)
	g.box(Vector3(0,-.263,-.247), Vector3(.16,.104,.047), SILVER)
	g.box(Vector3(0,.07,-.236), Vector3(.44,.30,.103), ICE)
	g.box(Vector3(0,.07,-.291), Vector3(.27,.161,.027), NAVY)
	g.box(Vector3(0,.07,-.307), Vector3(.20,.069,.023), signal_colour, .015,.3,.5)
	# Collar, overlap and wind knot.
	g.box(Vector3(0,.271,0), Vector3(.823,.176,.703), trim, .072,.6)
	g.box(Vector3(-.015,.207,0), Vector3(.74,.093,.658), trim, .04,.61,0,Vector3(0,.04,-.09))
	g.box(Vector3(-.10,.24,.348), Vector3(.242,.19,.175), trim,.06,.65)
	# Twin booster nozzles, recessed power strip and ceramic backpack.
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
		g.box(Vector3.ZERO,Vector3(.98,.87,.88),SKIN,.094)
		for s in [-1,1]:
			g.box(Vector3(s*.23,.088,-.445),Vector3(.239,.26,.035),Color("426214"))
			g.box(Vector3(s*.23,.095,-.47),Vector3(.182,.203,.03),ICE,.015,.4,.32)
			g.box(Vector3(.505*s,-.081,0),Vector3(.147,.219,.23),SKIN)
		g.box(Vector3(0,-.19,-.45),Vector3(.49,.229,.05),Color("341026"))
		g.box(Vector3(.037,-.257,-.477),Vector3(.202,.092,.02),Color("fe573b"))
		g.box(Vector3(-.13,-.11,-.488),Vector3(.086,.08,.019),ICE)
		g.box(Vector3(.153,-.13,-.488),Vector3(.081,.112,.019),ICE)
		g.box(Vector3(.25,.342,-.42),Vector3(.15,.089,.056),MOSS)
		g.box(Vector3(-.27,.418,.193),Vector3(.29,.06,.263),MOSS)
		return
	# Helmet shell wraps slightly around the inset visor.
	g.box(Vector3.ZERO,Vector3(1.09,.94,.953),paint,.16,.305)
	g.box(Vector3(0,-.045,-.192),Vector3(1.052,.702,.63),NAVY,.129,.19)
	g.box(Vector3(0,-.045,-.281),Vector3(1.006,.647,.526),BLACK,.122,.16)
	g.box(Vector3(0,.365,-.46),Vector3(.372,.167,.09),ICE,.035)
	g.box(Vector3(0,.408,-.031),Vector3(.29,.144,.70),paint,.057)
	g.box(Vector3(0,.04,.428),Vector3(.696,.487,.13),NAVY,.064)
	g.box(Vector3(0,.04,.46),Vector3(.612,.412,.12),paint,.055)
	g.bolt(Vector3(0,.05,.52),.341,GOLD)
	for s in [-1,1]:
		var rot := Vector3(0,s*PI*.5,0)
		g.disc(Vector3(.531*s,-.03,.026),.216,.143,ICE,rot)
		g.disc(Vector3(.613*s,-.03,.026),.165,.068,paint,rot,.27)
		g.disc(Vector3(.649*s,-.03,.026),.096,.013,NAVY,rot)
		g.disc(Vector3(.658*s,-.03,.026),.066,.022,signal_colour,rot,.26,.37)
		g.bolt(Vector3(.544*s,.224,-.23),.194,GOLD,rot)
		# Three vents on the back of the helmet.
		for i in 3:
			g.box(Vector3(.411*s,.091-.08*i,.44),Vector3(.068,.038,.06),NAVY,.012)


func eyes(g: ShapeBuilder, _hand: int) -> void:
	for s in [-1,1]:
		g.box(Vector3(s*.218,0,0),Vector3(.145,.316,.06),signal_colour,.06,.34,.92)
		g.box(Vector3(s*.205,.085,-.031),Vector3(.064,.061,.018),ICE,.03,.17,.95)


func upper_arm(g: ShapeBuilder, hand: int) -> void:
	g.box(Vector3(0,-.18,0),Vector3(.215,.333,.222),SKIN if zombie else NAVY)
	g.box(Vector3(0,-.04,0),Vector3(.288,.27,.325),paint,.065)
	if not zombie:
		g.box(Vector3(.127*hand,-.038,0),Vector3(.056,.16,.203),ICE,.022)
		g.box(Vector3(.159*hand,-.039,0),Vector3(.016,.052,.113),paint,.01)


func glove(g: ShapeBuilder, hand: int) -> void:
	if zombie:
		g.box(Vector3(0,-.065,0),Vector3(.217,.25,.237),SKIN)
		g.box(Vector3(0,-.265,0),Vector3(.32,.34,.327),SKIN,.041)
		g.box(Vector3(-hand*.159,-.211,-.066),Vector3(.119,.155,.143),SKIN)
		return
	g.box(Vector3(0,-.026,0),Vector3(.261,.226,.261),NAVY,.06)
	g.box(Vector3(0,-.152,0),Vector3(.339,.278,.348),paint,.066)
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
	g.box(Vector3(0,-.038,0),Vector3(.338,.091,.389),ICE,.025)
	g.box(Vector3(0,-.247,-.068),Vector3(.363,.222,.512),paint,.057)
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
