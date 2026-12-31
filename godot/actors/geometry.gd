extends RefCounted

## Each rigid piece uses one indexed mesh, including the trim and badges.
## Vertices carry surface colour and a pair of roughness/emission values.
var vertices := PackedVector3Array()
var normals := PackedVector3Array()
var colours := PackedColorArray()
var surface := PackedVector2Array()
var indices := PackedInt32Array()


func vertex(p: Vector3, n: Vector3, colour: Color, finish: Vector2) -> void:
	vertices.append(p)
	normals.append(n)
	colours.append(colour)
	surface.append(finish)


func _quad(a: int, b: int, c: int, d: int) -> void:
	indices.append_array(PackedInt32Array([a, d, b, d, c, b]))


# Every rounded box shares one of two topologies. Build the bevel directions
# and index order once. Neighbouring faces meet at the same smooth vertex.
class BoxTemplate:
	var corners := PackedVector3Array()
	var directions := PackedVector3Array()
	var triangles := PackedInt32Array()

	func _init(segments: int) -> void:
		var width := segments * 2 + 2
		var grid := PackedInt32Array()
		grid.resize(width * width)
		var unique := {}
		for n: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
			var u := Vector3.RIGHT if n.y else Vector3.UP.cross(n)
			var v := n.cross(u)
			for j in width:
				var sy := -1.0 if j <= segments else 1.0
				var ty := sy * (1.0 - float(mini(j, width - 1 - j)) / segments)
				for i in width:
					var sx := -1.0 if i <= segments else 1.0
					var tx := sx * (1.0 - float(mini(i, width - 1 - i)) / segments)
					var corner := n + u * sx + v * sy
					var direction := n + u * tx + v * ty
					# Each component has a separate negative or positive half
					# of the box and a bevel coordinate from -1 to 1.
					var key := corner * 2.0 + direction
					if not unique.has(key):
						unique[key] = corners.size()
						corners.append(corner)
						directions.append(direction.normalized())
					var k := j * width + i
					grid[k] = unique[key]
					if i and j:
						triangles.append_array(PackedInt32Array([grid[k-width-1], grid[k-1], grid[k-width],
								grid[k-1], grid[k], grid[k-width]]))


static var _small_box := BoxTemplate.new(1)
static var _round_box := BoxTemplate.new(2)


func box(pos: Vector3, size: Vector3, colour: Color, radius := 0.035,
		rough := 0.36, glow := 0.0, rotation := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(rotation)
	var r := minf(radius, minf(size.x, minf(size.y, size.z)) * 0.48)
	var extent := size * 0.5 - Vector3.ONE * r
	var template := _round_box if r >= 0.10 else _small_box
	var finish := Vector2(rough, glow)
	var start := vertices.size()
	for i in template.corners.size():
		var local := template.directions[i]
		var p := template.corners[i] * extent + local * r
		var tint := colour * (0.945 + p.y / size.y * 0.11)
		vertex(pos + basis * p, basis * local, tint, finish)
	for index in template.triangles:
		indices.append(start + index)


## Bevelled cylinder with local axis pointing along +Z.
func disc(pos: Vector3, radius: float, thickness: float, colour: Color, rotation := Vector3.ZERO,
		rough := 0.32, glow := 0.0, sides := 20) -> void:
	var basis := Basis.from_euler(rotation)
	var finish := Vector2(rough, glow)
	var h := thickness * 0.5
	var bevel := minf(radius * 0.20, h * 0.46)
	var radii := [radius - bevel, radius, radius, radius - bevel]
	var z := [h, h - bevel, -h + bevel, -h]
	var forward := [0.86, 0.18, -0.18, -0.86]
	# One centre per cap. Collapsing a full ring onto the axis would leave
	# one degenerate triangle per side and cap in every rendered instance.
	var front := vertices.size()
	var back := front + 1
	vertex(pos + basis.z * h, basis.z, colour, finish)
	vertex(pos - basis.z * h, -basis.z, colour, finish)
	var start := vertices.size()
	for j in radii.size():
		for i in sides:
			var angle := TAU * float(i) / sides
			var ray := Vector3(cos(angle), sin(angle), 0)
			var nz: float = forward[j]
			var normal := ray * sqrt(1.0 - nz * nz) + Vector3.BACK * nz
			vertex(pos + basis * (ray * radii[j] + Vector3.BACK * z[j]), basis * normal, colour, finish)
			var idx := start + j * sides + i
			var next := idx + 1 if i + 1 < sides else idx + 1 - sides
			if j:
				_quad(idx - sides, idx, next, next - sides)
			else:
				indices.append_array(PackedInt32Array([front, next, idx]))
			if j == radii.size() - 1:
				indices.append_array(PackedInt32Array([idx, next, back]))


## Raised badges with vertical side walls. Polygon faces along +Z.
func badge(pos: Vector3, shape: PackedVector2Array, colour: Color, depth := 0.022,
		rotation := Vector3.ZERO, glow := 0.16) -> void:
	var basis := Basis.from_euler(rotation)
	var finish := Vector2(0.3, glow)
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var normal := basis * Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		var idx := vertices.size()
		for p in [Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(b.x, b.y, depth), Vector3(a.x, a.y, depth)]:
			vertex(pos + basis * p, normal, colour * 0.75, finish)
		_quad(idx, idx + 1, idx + 2, idx + 3)
	var triangles := Geometry2D.triangulate_polygon(shape)
	for j in range(triangles.size() - 1, -1, -1):
		var p := shape[triangles[j]]
		indices.append(vertices.size())
		vertex(pos + basis * Vector3(p.x, p.y, depth), basis.z, colour, finish)


func bolt(pos: Vector3, size: float, colour: Color, rotation := Vector3.ZERO) -> void:
	var points := PackedVector2Array([
		Vector2(0.015, 0.5), Vector2(0.35, 0.5), Vector2(0.07, 0.10),
		Vector2(0.40, 0.10), Vector2(-0.2, -0.54), Vector2(-0.07, -0.09), Vector2(-0.40, -0.09)
	])
	for i in points.size():
		points[i] *= size
	badge(pos, points, colour, 0.022, rotation, 0.24)


func bake() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colours
	data[Mesh.ARRAY_TEX_UV] = surface
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh
