extends SceneTree

## Frozen samples from the GDScript tracks at 469a06b. Both mirrored layouts
## must keep their geometry when the native terrain or the generator changes.
const Track = preload("res://track.gd")
const Mode = preload("res://mode.gd")
const RACE_Z := [-10, -60, -125, -155, -1589, -3011, -3579]
const VALLEY_Z := [-212, -251, -374, -446, -589, -1535, -1785]

var checks := 0
var failures := 0

func _init() -> void:
	_islands(1, -6.0)
	_islands(1248, 1.0)
	_race(1, [-0.75, 1.5, -1.125, 4.125, 0.0, 1.925, 0.525], -17.8, -0.55)
	_race(1248, [2.0, 4.0, -2.0, 4.0, -0.55, 1.925, 1.575], 17.8, 3.3)
	_valley(1, [-0.3, -0.175, 1.95, -0.4, 0.825, 0.625, -0.75], -291.304882590885, 0.911466368567)
	_valley(1248, [-0.3, 0.1, 0.0, -0.85, -0.275, 1.875, 0.0], -291.345578456095, 0.906939871412)
	print("Skybolt native terrain: %d checks, %d failures." % [checks, failures])
	quit(1 if failures else 0)

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _expect(actual: float, expected: float, label: String) -> void:
	checks += 1
	if absf(actual - expected) < 0.0000001:
		return
	failures += 1
	push_error("%s expected %.9f, got %.9f" % [label, expected, actual])

func _height(track: Track, x: float, z: float, expected: float) -> void:
	_expect(track.height_at(x, z), expected, "%s %d at (%.3f, %.3f)" % [track.mode, track.variant, x, z])

func _islands(layout: int, centre: float) -> void:
	var track := Track.new("flag", layout)
	_height(track, 0, 0, centre)
	for z in [-85, 85]:
		_height(track, 38, z, centre * 0.5)
		_height(track, -42.5, z, centre * 0.5)
		_height(track, -42.51, z, Track.VOID)
		_height(track, 6.01, z, Track.VOID)

func _race(layout: int, profile: Array, first_x: float, first_y: float) -> void:
	var track := Track.new("run", layout)
	for zone in track.zones:
		var era := 2 if zone.kind == "end" else (1 if zone.kind == "nether" else 0)
		_check(track.giant_era(zone.z) == era, "Race enemies and scenery agree in " + zone.name)
	for i in RACE_Z.size():
		_height(track, 0, RACE_Z[i], profile[i])
	_height(track, first_x, -14, first_y)
	_height(track, -first_x, -14, Track.VOID)
	# Platforms generated after the first elevation lookup must still be solid.
	for platform in track.sky_blocks:
		_height(track, platform.x, platform.z, platform.y)
	_height(track, 0, -3615.01, Track.VOID)
	_check(track._sky_block(-first_x, 3.0, -14, 2, 2), "New platform accepted before play")
	_height(track, -first_x, -14, 3.0)
	var total := track.sky_blocks.size()
	var nearby := track.sky_blocks_near(-14).size()
	_check(not track._sky_block(34, 3, -14, -1, 2), "Invalid dimensions rejected")
	var spatial := track.create_spatial({}, 0.41)
	_check(not track._sky_block(34, 3, -14, 2, 2), "A live match freezes sky platforms")
	_check(spatial != null and track.sky_blocks.size() == total and track.sky_blocks_near(-14).size() == nearby,
			"Rejected edits leave the platform list and nearby index alone")
	_height(track, 34, -14, Track.VOID)

func _valley(layout: int, profile: Array, brook_z: float, road_x: float) -> void:
	var track := Track.new("adventure", layout)
	var count := Mode.ADVENTURE_ZONES.size()
	_check(track.zones.size() == count and Mode.of("adventure").districts == count,
			"Every authored Adventure district is generated and counted once")
	_check(track.finish_gate() == count and track.warden_gate() == count - 1,
			"Boss gates follow the last two districts")
	for i in count:
		var plan: Dictionary = Mode.ADVENTURE_ZONES[i]
		var zone: Dictionary = track.zones[i]
		_expect(zone.z, -(i + 0.5) * track.checkpoint_spacing, "District %d centre" % i)
		_check(track.camp_index(zone.z) == zone.get("camp", -1) and zone.has("camp") == plan.has("scout_tip"),
				"District %d camp, scout and native safety zone agree" % i)
		if plan.has("name"):
			_check(zone.name == plan.name and zone.kind == plan.kind, "District %d keeps its authored identity" % i)
	var finish := track.gate_z(track.finish_gate())
	_height(track, 0, finish, 0.0)
	_height(track, 0, finish - 15.0, 0.0)
	_height(track, 0, finish - 15.01, Track.VOID)
	for i in VALLEY_Z.size():
		_height(track, 0, VALLEY_Z[i], profile[i])
	_expect(track.brook_z(1, 0.0), brook_z, "First dungeon brook")
	_expect(track.adventure_road_x(brook_z), road_x, "Road crossing")
	_expect(track.brook_bridges(1)[0][0], road_x, "Visible bridge")
	_expect(track.brook_offset(0.0, brook_z), Track.BRIDGE_HUMP, "Walkable bridge")
	_height(track, 128.0, -25, 0.0)
	_height(track, 128.01, -25, Track.VOID)
