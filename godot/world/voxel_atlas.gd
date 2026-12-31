extends RefCounted

## Paints the pixel-material atlas used by the Dungeons voxel shader. Every tile
## covers 4 x 4 m at 16 texels per metre and wraps in both directions.
## Channels: R = luminance (0.5 neutral), G/B = surface normal, A = accent mask
## (moss, glow flecks, dirt) blended with each instance's accent colour.

enum Tile {
	GRAIN, GRASS, DIRT, ROCK, BRICK, COBBLE, WOOD, LEAF,
	SHINGLE, NETHERRACK, COLUMN, ENDSTONE, PURPUR, OBSIDIAN, BARK, STRAW,
}

const SIZE := 64
const COUNT := 16

static var _texture: Texture2DArray
static var _noise := PackedFloat32Array()

static func texture() -> Texture2DArray:
	if _texture == null:
		_build()
	return _texture

static func _hash(x: int, y: int, salt: int) -> float:
	var n := (x * 374761393 + y * 668265263 + salt * 1274126177) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1103515245) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0

## Wrapping value noise with `cells` lattice points across the tile.
static func _value(px: int, py: int, cells: int, salt: int) -> float:
	var fx := float(px) * float(cells) / float(SIZE)
	var fy := float(py) * float(cells) / float(SIZE)
	var ix := int(fx)
	var iy := int(fy)
	var tx := fx - float(ix)
	var ty := fy - float(iy)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var jx := (ix + 1) % cells
	var jy := (iy + 1) % cells
	return lerpf(lerpf(_hash(ix, iy, salt), _hash(jx, iy, salt), tx),
		lerpf(_hash(ix, jy, salt), _hash(jx, jy, salt), tx), ty)

## Wrapping cellular noise. x = distance to nearest seed, y = edge distance, z = cell tone.
static func _cells(px: int, py: int, cells: int, salt: int) -> Vector3:
	var fx := (float(px) + 0.5) * float(cells) / float(SIZE)
	var fy := (float(py) + 0.5) * float(cells) / float(SIZE)
	var ix := int(fx)
	var iy := int(fy)
	var best := 9.0
	var second := 9.0
	var tone := 0.0
	for oy in range(-1, 2):
		for ox in range(-1, 2):
			var cx := posmod(ix + ox, cells)
			var cy := posmod(iy + oy, cells)
			var dx := float(ix + ox) + 0.18 + 0.64 * _hash(cx, cy, salt) - fx
			var dy := float(iy + oy) + 0.18 + 0.64 * _hash(cx, cy, salt + 7) - fy
			# Chebyshev-leaning metric keeps the cells blocky instead of bubbly.
			var dist := maxf(absf(dx), absf(dy)) * 0.7 + sqrt(dx * dx + dy * dy) * 0.3
			if dist < best:
				second = best
				best = dist
				tone = _hash(cx, cy, salt + 13)
			elif dist < second:
				second = dist
	return Vector3(best, second - best, tone)

## x = luminance, y = height, z = accent mask.
static func _texel(tile: int, x: int, y: int) -> Vector3:
	var fine := _hash(x, y, tile * 31 + 5)
	var pair := _hash(x >> 1, y >> 1, tile * 31 + 9)
	var soft := _value(x, y, 8, tile * 31 + 1)
	match tile:
		Tile.GRASS:
			var tuft := _hash(x, y >> 1, 77)
			var blades := 0.14 if tuft > 0.80 else (-0.12 if tuft < 0.17 else 0.0)
			var block := _hash(x >> 4, y >> 4, 41) - 0.5
			return Vector3(0.48 + blades + (soft - 0.5) * 0.17 + (fine - 0.5) * 0.09 + block * 0.05,
				0.5 + blades * 1.6, 1.0 if tuft > 0.975 else 0.0)
		Tile.DIRT:
			var clod := _cells(x, y, 11, 21)
			var pebble := clod.z > 0.80 and clod.y > 0.16
			return Vector3(0.43 + (clod.z - 0.5) * 0.15 + (pair - 0.5) * 0.13 + (0.15 if pebble else 0.0),
				0.35 + minf(clod.y, 0.3) * 1.3, 0.0)
		Tile.ROCK:
			# Coursed natural stone: broken ledges, chips and deep horizontal cracks.
			var course := y >> 3
			var shift := int(_hash(0, course, 61) * 16.0)
			var stone_w := 16 if _hash(1, course, 62) > 0.45 else 32
			var sx := posmod(x + shift, SIZE)
			var ex := sx % stone_w
			var ey := y & 7
			var tone := _hash(int(float(sx) / float(stone_w)), course, 63) - 0.5
			var crack := (ey == 0 and pair > 0.18) or (ex == 0 and pair > 0.30)
			return Vector3(0.49 + tone * 0.20 + (soft - 0.5) * 0.12 + (pair - 0.5) * 0.08 - (0.19 if crack else 0.0),
				0.12 if crack else 0.66 + tone * 0.35, clampf((soft - 0.52) * 3.4, 0.0, 1.0) * (1.0 if pair > 0.35 else 0.35))
		Tile.BRICK:
			var row := y >> 3
			var bx := posmod(x + (8 if row % 2 == 1 else 0), SIZE)
			var mx := bx & 15
			var my := y & 7
			var tone := _hash(bx >> 4, row, 81) - 0.5
			var joint := mx == 0 or my == 0
			var lip := mx == 1 or my == 1
			var chip := pair > 0.91
			var lum := 0.52 + tone * 0.18 + (fine - 0.5) * 0.07 + (0.07 if lip else 0.0) - (0.21 if joint else 0.0) - (0.08 if chip else 0.0)
			var moss := clampf((soft - 0.50) * 3.2 + (0.35 if joint else 0.0), 0.0, 1.0) * (1.0 if fine > 0.24 else 0.4)
			return Vector3(lum, 0.08 if joint else (0.46 if chip else 0.72), moss)
		Tile.COBBLE:
			var cell := _cells(x, y, 6, 33)
			var joint := cell.y < 0.13
			var lum := 0.52 + (cell.z - 0.5) * 0.20 + (fine - 0.5) * 0.06 + (0.05 if cell.y > 0.4 else 0.0) - (0.18 if joint else 0.0)
			return Vector3(lum, clampf(cell.y * 1.9, 0.05, 0.85), (0.85 if joint else 0.0) * smoothstep(0.32, 0.62, soft))
		Tile.WOOD:
			# Boards run along U and are half a metre wide.
			var board := y >> 3
			var seam := (y & 7) == 0
			var end_x := int(_hash(3, board, 90) * 63.0)
			var joint := absi(x - end_x) == 0
			var streak := _value(x >> 2, y * 3 % SIZE, 16, 91 + board) - 0.5
			var nail := absi(x - end_x) == 2 and (y & 7) in [2, 6]
			var tone := _hash(9, board, 92) - 0.5
			return Vector3(0.50 + tone * 0.13 + streak * 0.16 + (fine - 0.5) * 0.05 - (0.20 if seam or joint else 0.0) - (0.16 if nail else 0.0),
				0.10 if seam or joint else 0.62 + streak * 0.3, 0.0)
		Tile.LEAF:
			# Leafy clumps about 25 cm across, with sunlit tips and dark gaps.
			var clump := _cells(x, y, 15, 44)
			var gap := clump.y < 0.12
			var tip := clump.x < 0.24
			return Vector3(0.47 + (clump.z - 0.5) * 0.22 + (0.14 if tip else 0.0) - (0.18 if gap else 0.0) + (fine - 0.5) * 0.09,
				clampf(0.9 - clump.x, 0.0, 1.0), 1.0 if tip and clump.z > 0.86 else 0.0)
		Tile.SHINGLE:
			var row := y >> 3
			var bx := posmod(x + (4 if row % 2 == 1 else 0), SIZE)
			var my := y & 7
			var tone := _hash(bx >> 3, row, 102) - 0.5
			var side := (bx & 7) == 0
			return Vector3(0.52 + tone * 0.20 + (fine - 0.5) * 0.06 + (0.05 if my in [5, 6] else 0.0) - (0.24 if my == 7 else 0.0) - (0.12 if side else 0.0),
				0.15 if side else 0.25 + float(my) * 0.09, 0.0)
		Tile.NETHERRACK:
			var vein := _cells(x, y, 9, 52)
			var pit := vein.y < 0.11
			return Vector3(0.47 + (vein.z - 0.5) * 0.17 + (pair - 0.5) * 0.17 - (0.13 if pit else 0.0),
				clampf(vein.y * 1.7, 0.1, 0.8), 1.0 if vein.z > 0.87 and vein.x < 0.30 else 0.0)
		Tile.COLUMN:
			# Basalt columns: vertical facets with staggered breaks.
			var column := x >> 3
			var mx := x & 7
			var break_y := posmod(y + int(_hash(column, 0, 71) * 64.0), 32)
			var tone := _hash(column, (y + int(_hash(column, 0, 71) * 64.0)) >> 5, 72) - 0.5
			return Vector3(0.50 + tone * 0.22 + (_hash(x, y >> 2, 73) - 0.5) * 0.12 - (0.18 if mx == 0 else 0.0) + (0.06 if mx == 2 else 0.0) - (0.15 if break_y == 0 else 0.0),
				0.1 if mx == 0 or break_y == 0 else 0.7 - absf(float(mx) - 4.0) * 0.06, 0.0)
		Tile.ENDSTONE:
			var cell := _cells(x, y, 9, 55)
			var rim := cell.y < 0.15
			return Vector3(0.52 + (cell.z - 0.5) * 0.10 + (fine - 0.5) * 0.05 - (0.085 if rim else 0.0) + (0.04 if cell.x < 0.2 else 0.0),
				clampf(cell.y * 1.6, 0.18, 0.7), 0.0)
		Tile.PURPUR:
			var mx := x & 7
			var my := y & 7
			var tone := _hash(x >> 3, y >> 3, 111) - 0.5
			var joint := mx == 0 or my == 0
			var lit := mx == 1 or my == 1
			var low := mx == 7 or my == 7
			return Vector3(0.52 + tone * 0.13 + (fine - 0.5) * 0.04 + (0.09 if lit else 0.0) - (0.05 if low else 0.0) - (0.17 if joint else 0.0),
				0.1 if joint else 0.7, 0.0)
		Tile.OBSIDIAN:
			var facet := _cells(x, y, 8, 66)
			return Vector3(0.42 + (facet.z - 0.5) * 0.34 + (pair - 0.5) * 0.14 + (0.12 if facet.y < 0.07 else 0.0),
				facet.z, 1.0 if facet.y < 0.09 and facet.z > 0.55 else 0.0)
		Tile.BARK:
			var ridge := _value(x, y >> 2, 16, 121)
			var split := _hash(x, y >> 3, 122) > 0.80
			return Vector3(0.48 + (ridge - 0.5) * 0.24 - (0.15 if split else 0.0) + (fine - 0.5) * 0.06, 0.2 if split else 0.4 + ridge * 0.4, 0.0)
		Tile.STRAW:
			var stalk := _hash(x >> 2, y, 131)
			return Vector3(0.50 + (stalk - 0.5) * 0.26 + (fine - 0.5) * 0.06, stalk, 0.0)
	return Vector3(0.5 + (pair - 0.5) * 0.07 + (soft - 0.5) * 0.05 + (fine - 0.5) * 0.03, 0.5, 0.0)

static func _build() -> void:
	var images: Array[Image] = []
	for tile in COUNT:
		var texels := PackedVector3Array()
		texels.resize(SIZE * SIZE)
		for y in SIZE:
			for x in SIZE:
				texels[y * SIZE + x] = _texel(tile, x, y)
		var bytes := PackedByteArray()
		bytes.resize(SIZE * SIZE * 4)
		for y in SIZE:
			for x in SIZE:
				var i := y * SIZE + x
				var here := texels[i]
				var du := texels[y * SIZE + (x + 1) % SIZE].y - texels[y * SIZE + posmod(x - 1, SIZE)].y
				var dv := texels[((y + 1) % SIZE) * SIZE + x].y - texels[posmod(y - 1, SIZE) * SIZE + x].y
				bytes[i * 4] = clampi(int(here.x * 255.0), 0, 255)
				bytes[i * 4 + 1] = clampi(int((0.5 - du * 0.5) * 255.0), 0, 255)
				bytes[i * 4 + 2] = clampi(int((0.5 - dv * 0.5) * 255.0), 0, 255)
				bytes[i * 4 + 3] = clampi(int(here.z * 255.0), 0, 255)
		var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, bytes)
		image.generate_mipmaps()
		images.append(image)
	_texture = Texture2DArray.new()
	_texture.create_from_images(images)
