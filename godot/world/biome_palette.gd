extends RefCounted

## Single source of truth for Skybolt biome colour palettes and atmosphere.
## Shared by both the arcade sky-island renderer and the Dungeons-style world.

const BLUE := 0x1265ee
const RED := 0xf02243
const AQUA := 0x0ae7ff
const HONEY := 0xffb019
const LEMON := 0xffec6a
const WHITE := 0xfffcf4
const NAVY := 0x27365e
const TIMBER := 0x875238
const TIMBER_DARK := 0x523120
const TIMBER_WARM := 0xa86c43
const STONE := [0x9aacca, 0xbbcde4, 0xd8e3f0, 0xe9eff5, 0xc5d6e8]
const MOSS_STONE := [0x7e8a8d, 0x939ea0, 0x6f7b7f, 0xa8b2b3, 0x849188]
const ROCK := [0x535375, 0x6a7194, 0x545e80, 0x47496b]
const OAK := [0xd68744, 0xf19f4f, 0xeea355, 0xe0934c, 0xf6ab5a]
const PINES := [0x279c52, 0x289656, 0x2aae60, 0x5fce59, 0x8cdf54]
const LEAVES := [0x24994d, 0x3eaf25, 0x61cb27, 0x8ee536, 0xb7ec35]
const MAPLE := [0xc62460, 0xff5249, 0xff8334, 0xffad33, 0xffce42]
const BLOSSOM := [0xb23691, 0xe359a8, 0xff7cc4, 0xffa5dd, 0xffdfe9]

const LAND_ARCADE := {
	"castle": [0x81d32d, 0xffdc92, 0x2365dc],
	"forest": [0x6ac336, 0xffc778, 0x00b386],
	"canyon": [0xe7864c, 0xffde9d, 0xf34a2d],
	"village": [0x8dd246, 0xffdb9c, 0xff6952],
	"maze": [0x76ce3d, 0xd7e9ae, 0x139480],
	"cave": [0x586299, 0x9ca5e5, 0x684cdc],
	"crystal": [0x62c2bc, 0xc0eae4, 0xa45cee],
	"snow": [0xc8e4f6, 0x93d4ff, 0x0981df],
	"nether": [0x6b2226, 0x44222c, 0xff5a1f],
	"end": [0xd8d094, 0x2a1f3d, 0xd84cff],
}

const Bld = preload("res://world/builder.gd")

## Dungeons-style lighting per biome: fog colour and density, ambient colour and
## energy, sun colour and energy. The arcade style keeps the values in of().
const NIGHT_SKIES := {"night": 1.0, "cave": 0.9}
const MOODS := {
	"village": [0xc9e2f2, 0.0009, 0xc3cdec, 0.46, 0xffeccb, 0.56],
	"night": [0x1a2550, 0.0018, 0x6f83d8, 0.54, 0x9db4ff, 0.28],
	"castle": [0xc9e2f2, 0.0010, 0xc3cdea, 0.46, 0xffeed2, 0.55],
	"forest": [0xb9d6c4, 0.0012, 0xb4c6c8, 0.43, 0xffe9bf, 0.55],
	"maze": [0xbcdcc8, 0.0012, 0xb8cbc8, 0.44, 0xffebc4, 0.55],
	"canyon": [0xffd3aa, 0.0012, 0xd2c2da, 0.47, 0xffe4bc, 0.57],
	"snow": [0xd6e9fa, 0.0014, 0xbccff2, 0.47, 0xfff2de, 0.40],
	"cave": [0x232a52, 0.0026, 0xa8aee0, 0.48, 0xc9d2ff, 0.30],
	"crystal": [0xb0dce6, 0.0010, 0xb8c8ec, 0.44, 0xfff2e0, 0.50],
	"nether": [0x5a2620, 0.0020, 0xc2aab2, 0.52, 0xffdcc0, 0.46],
	"end": [0x2a1650, 0.0012, 0xb9b0dc, 0.46, 0xfff4f4, 0.40],
}

## Palette changes that only the Dungeons style uses. The arcade islands read of().
const SCENE := {
	"village": {"ground_base": 0x6d9439, "ground_patches": [0x648c34, 0x799f43, 0x5d8331], "cliff_top": 0x6b9238,
		"cliff_mid": 0xa9713f, "cliff_deep": [0x8d8f92, 0x7d8084, 0x9b9c9c],
		"path_stones": [0xb3ab9a, 0xc3bba9, 0x9f988a], "ruin_stones": [0x9a9c98, 0xafb0aa, 0x858883],
		"ruin_moss": 0x6f9f3c, "vine_col": 0x4f9a34, "water_col": 0x2f9fe0, "wall_cols": [0xeadbb8, 0xf2e6c8, 0xdfcda6],
		"roof_cols": [0xa0693c, 0xb07645, 0x8f5c33]},
	"castle": {"ground_base": 0x67923b, "ground_patches": [0x5d8835, 0x739d45, 0x578033], "cliff_top": 0x65903a,
		"cliff_mid": 0xa06c40, "cliff_deep": [0x868b94, 0x757b85, 0x969aa1],
		"path_stones": [0xacaeb2, 0xbcbdc0, 0x989ba1], "ruin_stones": [0x9aa0a9, 0xb0b5bc, 0x858b95],
		"ruin_moss": 0x6f9f3c, "vine_col": 0x4f9a34, "water_col": 0x2f9fe0},
	"forest": {"ground_base": 0x588132, "ground_patches": [0x4f762c, 0x638c39, 0x486c28], "cliff_top": 0x567f31,
		"cliff_mid": 0x9a673c, "cliff_deep": [0x7f8381, 0x6e7371, 0x8f9290],
		"path_stones": [0xa3a396, 0xb3b2a3, 0x8f9085], "ruin_stones": [0x91968f, 0xa6aaa1, 0x7b807a],
		"ruin_moss": 0x6b9a38, "vine_col": 0x4a8f30, "water_col": 0x23a3ad},
	"maze": {"ground_base": 0x628e36, "ground_patches": [0x598431, 0x6e9940, 0x50792d], "cliff_top": 0x608c35,
		"cliff_mid": 0x94683e, "cliff_deep": [0x7c8682, 0x6b7672, 0x8c9591],
		"path_stones": [0xb2b0a0, 0xc2bfae, 0x9d9c8e], "ruin_stones": [0x969d96, 0xaab0a8, 0x808780],
		"ruin_moss": 0x639a3a, "vine_col": 0x44902f, "water_col": 0x27b3a0},
	"canyon": {"ground_base": 0xdb9a5c, "ground_patches": [0xcd8a4d, 0xe6aa6d, 0xc07c43], "cliff_top": 0xdf9f61,
		"cliff_mid": 0xb9643a, "cliff_deep": [0xb4623d, 0x9d5133, 0xc67549],
		"path_stones": [0xc79a78, 0xd6ab88, 0xb58766], "ruin_stones": [0xc08a66, 0xd29d78, 0xa87553],
		"ruin_moss": 0xc9a35a, "vine_col": 0x93994a, "water_col": 0x2bb0bd},
	"snow": {"ground_base": 0xcfdcec, "ground_patches": [0xc0d1e6, 0xdbe6f3, 0xb4c8e0], "cliff_top": 0xd6e2f0,
		"cliff_mid": 0x8d8078, "cliff_deep": [0x7f90a8, 0x6d7f98, 0x92a2b8],
		"path_stones": [0xa9b5c6, 0xb9c4d3, 0x95a2b5], "ruin_stones": [0x9ba9bc, 0xb1bdcd, 0x8593a8],
		"water_col": 0x4fb8ee},
	"crystal": {"ground_base": 0x4fa08f, "ground_patches": [0x469483, 0x5dae9a, 0x3d8778], "cliff_top": 0x4d9d8c,
		"cliff_mid": 0x5a7f96, "cliff_deep": [0x5f7ea0, 0x506d8f, 0x7190b0],
		"path_stones": [0x9fb0c0, 0xb0c0cf, 0x8b9daf], "ruin_stones": [0x86a0b4, 0x9ab2c4, 0x728ca1],
		"ruin_moss": 0x55a898,
		"water_col": 0x35c9d8},
	"cave": {"ground_base": 0x4b5273, "ground_patches": [0x434a69, 0x565e81, 0x3b4260], "cliff_top": 0x4e5577,
		"cliff_mid": 0x4c5384, "cliff_deep": [0x4a5080, 0x3f4570, 0x565d8f],
		"path_stones": [0x8a90ac, 0x9aa0ba, 0x787e9b], "ruin_stones": [0x767c9b, 0x868cab, 0x666c8a],
		"ruin_moss": 0x3f8f9a,
		"water_col": 0x2bb4e6},
	"nether": {"ground_base": 0x6d3739, "ground_patches": [0x7a3f3f, 0x613034, 0x562a30], "cliff_top": 0x743a39,
		"cliff_mid": 0x5a3036, "cliff_deep": [0x564b55, 0x4a4049, 0x655a63],
		"path_stones": [0x8b8083, 0x9a8f90, 0x7b7174], "ruin_stones": [0x7a6f75, 0x8a7f84, 0x685e65],
		"kerb_stone": 0x3d333d, "water_col": 0xff8126, "vine_col": 0xc93a2c},
	"end": {"ground_base": 0xd9d39f, "ground_patches": [0xcec892, 0xe3ddb0, 0xc4bd88], "cliff_top": 0xdcd6a3,
		"cliff_mid": 0xc2b884, "cliff_deep": [0x7c7694, 0x6a6482, 0x8d87a4],
		"path_stones": [0xab84b6, 0xb992c4, 0x9b74a6], "ruin_stones": [0xa57db0, 0x946c9f, 0xb790c1],
		"kerb_stone": 0x7f5790},
}

static var _scenes: Dictionary = {}
static var _cache: Dictionary = {}
static var _materials: Dictionary = {}

static func mood(kind: String) -> Dictionary:
	var m: Array = MOODS.get(kind, MOODS["castle"])
	return {
		"night_sky": float(NIGHT_SKIES.get(kind, 0.0)),
		"fog_col": Color.hex((int(m[0]) << 8) | 255), "fog_density": float(m[1]),
		"ambient_col": Color.hex((int(m[2]) << 8) | 255), "ambient_energy": float(m[3]),
		"sun_col": Color.hex((int(m[4]) << 8) | 255), "sun_energy": float(m[5]),
	}

## Palette for the Dungeons style: of() plus its own retuned ground and masonry.
static func scene(kind: String) -> Dictionary:
	if not _scenes.has(kind):
		var pal: Dictionary = of(kind).duplicate()
		pal.merge(SCENE.get(kind, {}), true)
		_scenes[kind] = pal
	return _scenes[kind]

## Voxel materials per biome. Integer keys map a Bld.Mat to [default wear, accent];
## "ground", "path", "cliff" and "core" name the terrain; "by_rgb" lets shared prop
## kits that only pass a palette colour still pick up the right texture.
static func materials(kind: String) -> Dictionary:
	if _materials.has(kind):
		return _materials[kind]
	var pal := scene(kind)
	var ground: int = {
		"snow": Bld.Mat.SNOW, "canyon": Bld.Mat.SAND, "cave": Bld.Mat.ROCK,
		"nether": Bld.Mat.NYLIUM, "end": Bld.Mat.ENDSTONE,
	}.get(kind, Bld.Mat.GRASS)
	var path: int = {
		"village": Bld.Mat.COBBLE, "canyon": Bld.Mat.COBBLE, "end": Bld.Mat.PURPUR,
	}.get(kind, Bld.Mat.BRICK)
	var cliff: int = {"end": Bld.Mat.ENDSTONE, "nether": Bld.Mat.COLUMN}.get(kind, Bld.Mat.ROCK)
	var moss: int = int(pal.ruin_moss)
	var damp: float = {"nether": 0.0, "end": 0.0, "canyon": 0.10, "cave": 0.12, "crystal": 0.22}.get(kind, 0.42)
	var data := {
		"ground": ground, "path": path, "cliff": cliff,
		Bld.Mat.GRASS: [0.0, int(pal.cliff_mid)], Bld.Mat.SNOW: [0.0, int(pal.cliff_mid)],
		Bld.Mat.SAND: [0.0, int(pal.cliff_mid)], Bld.Mat.NYLIUM: [0.0, 0x6e2a2c],
		Bld.Mat.DIRT: [0.0, moss], Bld.Mat.ROCK: [damp * 0.8, moss],
		Bld.Mat.BRICK: [damp, moss], Bld.Mat.COBBLE: [damp * 0.9, moss],
		Bld.Mat.PURPUR: [0.0, 0xe866ff], Bld.Mat.ENDSTONE: [0.0, 0xc9bf86],
		Bld.Mat.OBSIDIAN: [0.0, 0xb44cff], Bld.Mat.LOG: [0.0, 0xc79a63],
		Bld.Mat.LEAF: [0.0, 0xffffff], Bld.Mat.NETHERRACK: [0.0, 0xff7a3a],
	}
	var by_rgb := {}
	for tone in [int(pal.ground_base), int(pal.cliff_top)] + pal.ground_patches:
		by_rgb[tone] = ground
	for tone in pal.cliff_deep:
		by_rgb[int(tone)] = cliff
	by_rgb[int(pal.cliff_mid)] = Bld.Mat.DIRT if kind not in ["nether", "end"] else cliff
	for tone in [int(pal.wood_dark), int(pal.wood_mid), TIMBER, TIMBER_DARK, TIMBER_WARM] + OAK \
			+ [0x985732, 0xc78145, 0x5c2b30, 0x7d3a3a, 0x6e428c, 0x9260a3, 0x8a522c, 0x693a1f]:
		by_rgb[int(tone)] = Bld.Mat.WOOD
	for tone in pal.roof_cols:
		by_rgb[int(tone)] = Bld.Mat.SHINGLE
	for tone in pal.path_stones:
		by_rgb[int(tone)] = path
	for tone in [int(pal.kerb_stone), int(of(kind).kerb_stone)] + pal.ruin_stones:
		by_rgb[int(tone)] = Bld.Mat.PURPUR if kind == "end" else Bld.Mat.BRICK
	for tone in pal.hedge_cols:
		by_rgb[int(tone)] = Bld.Mat.LEAF
	by_rgb[int(pal.trim_metal)] = Bld.Mat.METAL
	data["by_rgb"] = by_rgb
	_materials[kind] = data
	return data

static func _make(
	ground_base: int,
	ground_patches: Array[int],
	path_stones: Array[int],
	kerb_stone: int,
	cliff_top: int,
	cliff_mid: int,
	cliff_deep: Array[int],
	vine_col: int,
	water_col: int,
	water_foam: int,
	is_lava: bool,
	wood_dark: int,
	wood_mid: int,
	roof_cols: Array[int],
	wall_cols: Array[int],
	ruin_stones: Array[int],
	ruin_moss: int,
	trim_metal: int,
	flame_col: int,
	flame_core: int,
	accent_glow: int,
	tree_style: String,
	hedge_cols: Array[int],
	hedge_accent: int,
	land_key: String,
	fog_col: int,
	fog_density: float,
	ambient_col: int,
	ambient_energy: float,
	sun_col: int,
	sun_energy: float
) -> Dictionary:
	return {
		"ground_base": ground_base,
		"ground_patches": ground_patches,
		"path_stones": path_stones,
		"kerb_stone": kerb_stone,
		"cliff_top": cliff_top,
		"cliff_mid": cliff_mid,
		"cliff_deep": cliff_deep,
		"vine_col": vine_col,
		"water_col": water_col,
		"water_foam": water_foam,
		"is_lava": is_lava,
		"wood_dark": wood_dark,
		"wood_mid": wood_mid,
		"roof_cols": roof_cols,
		"wall_cols": wall_cols,
		"ruin_stones": ruin_stones,
		"ruin_moss": ruin_moss,
		"trim_metal": trim_metal,
		"flame_col": flame_col,
		"flame_core": flame_core,
		"accent_glow": accent_glow,
		"tree_style": tree_style,
		"hedge_cols": hedge_cols,
		"hedge_accent": hedge_accent,
		"land_arcade": LAND_ARCADE.get(land_key, LAND_ARCADE["castle"]),
		"fog_col": fog_col,
		"fog_density": fog_density,
		"ambient_col": ambient_col,
		"ambient_energy": ambient_energy,
		"sun_col": sun_col,
		"sun_energy": sun_energy,
	}

static func of(kind: String) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var data: Dictionary
	match kind:
		"nether":
			# Calibrated against Concept Plate 3: crisp light ash-grey basalt bridges,
			# warm crimson netherrack ledges (never dark mud!), gilded blackstone arches,
			# Crimson + glowing teal Warped fungi, and vibrant molten lava.
			data = _make(
				0x963a35, [0xa6423c, 0x8a3430, 0x7d2e2c],
				[0x96919c, 0xa8a3ad, 0x827d87], 0x453740,
				0xa83e36, 0x4f3c46, [0x42353e, 0x332830, 0x261e26],
				0xd4382c, 0xff701f, 0xffe26a, true,
				0x382830, 0x5c3636, [0x463038, 0x593a42, 0x34242b],
				[0x592f35, 0x6b383d, 0x45242a], [0x7c747e, 0x605862, 0x948c96],
				0x24c7ba, 0xf5be33, 0xff822e, 0xffe670, 0x38e8d8,
				"crimson_warped", [0xb52b2e, 0x1eb8ad, 0x38e8d8], 0xffd652,
				"nether", 0x7d3326, 0.0028, 0xffd8be, 0.86, 0xffc98c, 0.88
			)
		"end":
			# Calibrated against Concept Plate 4: warm cream-gold End-stone islands,
			# lavender Purpur brick colonnades, dark obsidian crystal spires.
			data = _make(
				0xe4dc9e, [0xdcd495, 0xebe4ab, 0xd4cb8c],
				[0xb282c2, 0x9e6ead, 0xc494d4], 0x855599,
				0xe6dea2, 0x635280, [0x2a1b42, 0x1f1333, 0x362452],
				0x0, 0xd84cff, 0xf5d6ff, false,
				0x3e2759, 0x6e418a, [0x9e6aad, 0xb07cc2, 0x845196],
				[0xe0d69a, 0xd1c78e, 0xe8dfa6], [0xb07cc2, 0x9a66ab, 0xc898d8],
				0x8a47b0, 0xe866ff, 0xf08cff, 0xfff4ff, 0xd84cff,
				"chorus", [0x783aa1, 0x9452bd, 0xae6ad1], 0xf2d9ff,
				"end", 0x2a1442, 0.0022, 0xdcc4ff, 0.78, 0xf6ecff, 0.76
			)
		"village":
			# Calibrated against Concept Plate 1: golden-hour Oakhearth Camp hub.
			data = _make(
				0x72c742, [0x67ba3a, 0x7cd149, 0x60b036],
				[0xb2b8c0, 0xc2c7ce, 0x9ea5ad], 0x848d96,
				0x6ec73e, 0x9e6842, [0x7d8694, 0x67707d, 0x565f6e],
				0x3fa336, 0x2eb6f5, 0xa8f0ff, false,
				0x543322, 0x8c563a, [0x944b2a, 0x803f22, 0xa85a34],
				[0xf0dfba, 0xf7e9ce, 0xe3cfa6], [0x9ea7b0, 0xb4bcc4, 0x889199],
				0x47ad39, 0xffc22e, 0xff822e, 0xffe878, 0x57faff,
				"oak_blossom", [0x339e38, 0x4fbd35, 0x74d945], 0xff6b8b,
				"village", 0xc4e7ff, 0.0030, 0xd6e8ff, 0.68, 0xfff2d6, 0.82
			)
		"forest":
			# Calibrated against Concept Plate 2: Creeper Woods dappled mossy clearing.
			data = _make(
				0x62b83b, [0x58ad34, 0x6cc244, 0x509e2f],
				[0xa3aab0, 0xb5bcc2, 0x90989e], 0x747e85,
				0x5eb539, 0x8f5c3a, [0x737d8a, 0x5d6773, 0x4e5763],
				0x3c9c35, 0x26b8c4, 0x96f2f7, false,
				0x523220, 0x855335, [0x634f3d, 0x785e47, 0x504032],
				[0x9ca3ab, 0xb0b7bd, 0x858e96], [0x929ba1, 0xa8b0b5, 0x7b858a],
				0x43a335, 0xffc22e, 0xff822e, 0xffe878, 0x57faff,
				"pine", [0x298c44, 0x3fad47, 0x65cc4d], 0xff8c24,
				"forest", 0xc4e8f4, 0.0032, 0xd0e6eb, 0.66, 0xfff2d4, 0.79
			)
		"snow":
			data = _make(
				0xd2e9f8, [0xbedaf0, 0xe5f4ff, 0xaacae3],
				[0x8f9fb5, 0xa3b3c7, 0x7b8ca3], 0x687991,
				0xe4f3ff, 0x7e99b5, [0x5e7694, 0x4d6480, 0x3f536b],
				0x0, 0x47bfff, 0xd4f4ff, false,
				0x4a382c, 0x755947, [0x4c688c, 0x3c5678, 0x607fa8],
				[0xdbe8f2, 0xcadceb, 0xebf5ff], [0x8f9fb5, 0xb0c0d4, 0x73849c],
				0xbedff5, 0x6cd8ff, 0x38c2ff, 0xc8f7ff, 0x5ce1ff,
				"pine", [0x278769, 0x3aa37e, 0xd2e9f8], 0x9beaff,
				"snow", 0xcbe8ff, 0.0038, 0xd8ecff, 0.68, 0xf2f7ff, 0.74
			)
		"canyon":
			data = _make(
				0xd9844c, [0xc26f3c, 0xe8995e, 0xad5e31],
				[0xb87654, 0xc98863, 0x9c5e41], 0x87442d,
				0xe89154, 0xa64e32, [0x8f3e2b, 0x753022, 0x5e251a],
				0x0, 0x2aa8c4, 0x9beeff, false,
				0x542c1a, 0x8a4d2c, [0xb54b2f, 0xc95e3a, 0x993d25],
				[0xf0be86, 0xe3a86b, 0xf5d0a2], [0xb86646, 0xd17c56, 0x994d32],
				0x1eb976, 0xffad29, 0xff6e1f, 0xffe46b, 0xffa753,
				"maple", [0x27995b, 0x36b56d, 0x1eb976], 0xff6b52,
				"canyon", 0xffd7b5, 0.0035, 0xffe0c4, 0.68, 0xfff0d0, 0.80
			)
		"cave":
			data = _make(
				0x58628c, [0x4b547a, 0x67729e, 0x414a6e],
				[0x7680a6, 0x8993b8, 0x636d91], 0x454e70,
				0x5e6996, 0x3f466e, [0x33385c, 0x282b4a, 0x1e213b],
				0x38d4c8, 0x22a8e6, 0x8cf4ff, false,
				0x3a2f4d, 0x5d4c78, [0x4a3f78, 0x594a8c, 0x382f5e],
				[0x626b94, 0x737da8, 0x515a80], [0x7680a6, 0x8d97bd, 0x5c6587],
				0x40e3cc, 0x57eeff, 0x38d9ff, 0xc7fcff, 0x64eefa,
				"oak_blossom", [0x2f5f78, 0x3d8299, 0x57eeff], 0x9c93ff,
				"cave", 0x3a3f70, 0.0036, 0x9eaaff, 0.72, 0xcad6ff, 0.68
			)
		"crystal":
			data = _make(
				0x62bfb8, [0x51aba4, 0x74cfc8, 0x45948e],
				[0x8fa8b5, 0xa5bcc7, 0x7892a1], 0x4a7787,
				0x69ccc4, 0x3b8a99, [0x2d6d85, 0x24586e, 0x1a4254],
				0x72f0d9, 0x39f7fc, 0xc4feff, false,
				0x3b355c, 0x5b528c, [0x6e4cc2, 0x8a5ee0, 0x553aa1],
				[0xbce8e8, 0xd4f2f2, 0xa1d4d9], [0x7eb4bd, 0x9cccd4, 0x6398a3],
				0x55e8c8, 0xa86bff, 0x40f2ff, 0xe8d9ff, 0x9a81ff,
				"oak_blossom", [0x3ca399, 0x54c7b8, 0xa86bff], 0x64fcff,
				"crystal", 0xc4edf0, 0.0034, 0xcff5ff, 0.68, 0xf2faff, 0.75
			)
		"maze":
			data = _make(
				0x65ba3c, [0x56a831, 0x74c949, 0x4b942c],
				[0xa4aeb5, 0xb6bfc4, 0x8e98a1], 0x6e7880,
				0x5fb038, 0x327a5b, [0x245c4c, 0x1c4a3e, 0x143830],
				0x34a846, 0x22bfa0, 0x9bf5df, false,
				0x47301e, 0x754c2e, [0x22826c, 0x1b6b59, 0x2e9e82],
				[0xdfe8c5, 0xcad6ad, 0xebf2d5], [0x8c999c, 0xa3afb3, 0x748285],
				0x42b838, 0xffd13b, 0xff8c24, 0xffef9c, 0x2ee88a,
				"oak_blossom", [0x1c8754, 0x29a65a, 0x7ad63c], 0xffd24c,
				"maze", 0xc7edd9, 0.0036, 0xd4f0e0, 0.64, 0xfff3d4, 0.76
			)
		_:
			# "castle" default
			data = _make(
				0x68bf38, [0x59ad2e, 0x77cf44, 0x4e9929],
				[0x9da7b5, 0xb2bcc9, 0x8791a1], 0x6f7b8a,
				0x64ba36, 0x8f5b3a, [0x6e7887, 0x596270, 0x48505e],
				0x3a9c32, 0x24aef5, 0x9beaff, false,
				0x4f301e, 0x825032, [0x2365dc, 0x2b75f0, 0x8c4727],
				[0xd8e0eb, 0xc7d1de, 0xe8edf5], [0x929dad, 0xaab4c2, 0x788494],
				0x42a836, 0xffbf26, 0xff7b24, 0xffe46b, 0x57faff,
				"oak_blossom", [0x2fa338, 0x4dc435, 0x74de45], 0xff5e7e,
				"castle", 0xc4e7ff, 0.0036, 0xcddfff, 0.64, 0xfff0d7, 0.76
			)
	_cache[kind] = data
	return data
