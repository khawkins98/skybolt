extends RefCounted

## Capture the Flag building kit. Only the match owns these blocks. The same
## generated island can be reused for a second match without any cleanup.
signal layout_changed(blocks: Array[Dictionary])

const Track = preload("res://track.gd")
const Runner = preload("res://runner.gd")
const CAPACITY := 3
const DURATION := 24.0
const WIDTH := 2.4
const HEIGHT := 1.65
# Far enough ahead to clear the starting formation and allow a running jump.
const REACH := 5.5

var blocks: Array[Dictionary] = []
var _cells: Dictionary[Vector2i, Array] = {}
var _rows: Dictionary = {}
var _next_id := -2

func available() -> int:
	return CAPACITY - blocks.size()

func preview(m, aim: Vector2) -> Dictionary:
	var p: Runner = m.player
	var forward := aim.normalized() if aim.length_squared() > 0.001 else Vector2(sin(p.heading), -cos(p.heading))
	var centre := (p.flat() + forward * REACH).snapped(Vector2(0.5, 0.5))
	var at: Vector3 = m.track.ground(centre.x, centre.y)
	return {"kind": "cover", "id": _next_id, "x": at.x, "y": at.y, "z": at.z,
		"w": WIDTH, "d": WIDTH, "h": HEIGHT, "left": DURATION, "reason": _objection(m, at)}

func place(m, aim: Vector2) -> bool:
	var block := preview(m, aim)
	if block.reason != "":
		m.cue.emit("notice", block.reason, m.player)
		return false
	blocks.append(block)
	_next_id -= 1
	_rebuild(m.track)
	m.cue.emit("notice", "Cover built!  Space to jump over it", m.player)
	return true

func advance(track: Track, dt: float) -> void:
	var count := blocks.size()
	for i in range(count - 1, -1, -1):
		blocks[i].left -= dt
		if blocks[i].left <= 0.00001:
			blocks.remove_at(i)
	if blocks.size() != count:
		_rebuild(track)

func _objection(m, at: Vector3) -> String:
	var p: Runner = m.player
	var t: Track = m.track
	if m.done or p.knocked_out or p.stun > 0.0:
		return "Try building when you can move again"
	if available() == 0:
		return "Next block in %d s" % ceili(blocks[0].left)
	if at.y == Track.VOID or p.away_from_ground > 0.0:
		return "Aim at solid ground"
	var half := WIDTH * 0.5
	for dx in [-half, half]:
		for dz in [-half, half]:
			if t.height_at(at.x + dx, at.z + dz) == Track.VOID:
				return "Move away from the edge"
	var point := Vector2(at.x, at.z)
	if absf(at.z) >= t.respawn_z - 5.0 or Vector2(at.x, absf(at.z) - t.flag_z).length() < 5.0:
		return "Leave room around the flag and castle start"
	for flag in m.flags.values():
		if flag.state == "dropped" and point.distance_to(Vector2(flag.pos.x, flag.pos.z)) < 4.0:
			return "Leave room to collect the flag"
	for pad in t.pads:
		if point.distance_to(Vector2(pad.x, pad.z)) < Track.PAD_RADIUS + 1.7:
			return "Leave the pad clear"
	for item in t.items_near(at.z):
		if absf(at.x - item.pos.x) < half + 0.5 and absf(at.z - item.pos.z) < half + 0.5:
			return "Leave space for the pickup"
	for a: Runner in m.runners:
		if m.explore and a != p:
			continue
		if absf(at.x - a.pos.x) < half + 0.6 and absf(at.z - a.pos.z) < half + 0.6:
			return "Aim at an open spot"
	for z in [at.z - half, at.z, at.z + half]:
		for b in around(t, z):
			if absf(at.x - b.x) < half + b.w * 0.5 and absf(at.z - b.z) < half + b.d * 0.5:
				return "Aim at an open spot"
	if not m._has_los(p.flat(), point, p.pos.y + 1.25, at.y + 1.25):
		return "Aim at a spot you can see"
	return ""

## Sweep the entire flight step. A diagonal shot can cross a corner without
## either endpoint touching it, even on the short path out of the weapon.
func intercept(from: Vector3, to: Vector3, padding := 0.0) -> Dictionary:
	var nearest := {}
	var best := INF
	var half := WIDTH * 0.5 + padding
	# The plinth extends below ground to meet the slope of a bridge.
	var size := Vector3(half * 2.0, HEIGHT + 0.3, half * 2.0)
	for block in blocks:
		var low := Vector3(block.x - half, block.y - 0.3, block.z - half)
		var hit: Variant = AABB(low, size).intersects_segment(from, to)
		if hit != null and from.distance_squared_to(hit) < best:
			best = from.distance_squared_to(hit)
			nearest = {"pos": hit, "left": block.left}
	return nearest

## A runner's hit radius can reach around a corner before the shot gets there.
func protects(target: Runner, shot: Vector3) -> bool:
	return not blocks.is_empty() and not intercept(shot, target.pos + Vector3.UP).is_empty()

func _rebuild(track: Track) -> void:
	refresh_index(track)
	layout_changed.emit(blocks)

## Camera and placement checks share these merged cells and rows. Permanent
## edits refresh the snapshots without resending unchanged cover to Rust.
func refresh_index(track: Track) -> void:
	_cells.clear()
	_rows.clear()
	for b in blocks:
		track.index_block(b, _rows, _cells)
	for cell in _cells:
		_cells[cell].append_array(track.blocks_at(cell.x * Track.BIN_SIZE, cell.y * Track.BIN_SIZE))
	for row in _rows:
		_rows[row].append_array(track.around(row * Track.BIN_SIZE))

func blocks_at(track: Track, x: float, z: float) -> Array:
	var cell := Vector2i(floori(x / Track.BIN_SIZE), floori(z / Track.BIN_SIZE))
	if _cells.has(cell):
		return _cells[cell]
	return track.blocks_at(x, z)

func around(track: Track, z: float) -> Array:
	var row := floori(z / Track.BIN_SIZE)
	if _rows.has(row):
		return _rows[row]
	return track.around(z)
