extends RefCounted

## Owns one local save. The game, audio and active match share data and
## data.boosts by reference, so restore the fields once before handing them out.
const VERSION := 2
const HISTORY_LIMIT := 900
const GEAR_LIMIT := 6

var data := {
	"version":VERSION,
	"player_name":"Spark", "skin":0,
	"xp":0, "coins":0, "tokens":0, "rounds":0, "solved":0, "year":3, "scarf":0,
	"easy":true, "turn":true, "quality":true, "music":true, "voice":true,
	"muted":false, "first":false, "halls_first":true, "calm_motion":false, "sensitivity":1.0, "history":[], "records":{},
	"boosts":{"speed":0.0, "shield":0.0, "jump":0.0}, "route":0,
	"discoveries":{}, "fullscreen":false,
	"unlocked":{"outfits":[0], "hats":[0], "capes":[0]},
	"squad_gear":[
		{"outfit":0, "hat":0, "cape":0},
		{"outfit":0, "hat":0, "cape":0},
		{"outfit":0, "hat":0, "cape":0},
		{"outfit":0, "hat":0, "cape":0}
	]
}
## A protected file remains read-only. A transient write error can be retried.
var writable := true
var saved := false
var conflict := false
var _path: String
var _last_save: Variant

func _init(path: String) -> void:
	_path = path
	if OS.has_feature("web"):
		data.quality = false
	var lock := _lock()
	writable = lock != null and _read()
	if OS.has_feature("web") and not OS.is_userfs_persistent():
		writable = false
	if not writable:
		push_warning("Unreadable or unsupported Skybolt profile. Playing without saving. Original file preserved.")
	if data.route == 0:
		data.route = randi_range(1000,9999)

func _read() -> bool:
	_last_save = _disk_text(_path)
	if _last_save != null:
		return _last_save is String and _restore(_parse(_last_save))
	# Windows removes the old save before renaming its replacement. If the game
	# stopped in between, finish that rename.
	var staged: Variant = _disk_text(_path + ".new")
	if not staged is String:
		return staged == null
	var stored: Variant = _parse(staged)
	if _restore(stored):
		if DirAccess.rename_absolute(_path + ".new", _path) == OK:
			_last_save = staged
			return true
		return false
	# Start again over a half-written copy, but protect one from a newer version.
	return not stored is Dictionary

func _lock() -> SkyboltProfileLock:
	return SkyboltProfileLock.acquire(ProjectSettings.globalize_path(_path + ".lock"))

## Null is an absent file and false is a read error. Empty files are still files.
static func _disk_text(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return null if FileAccess.get_open_error() == ERR_FILE_NOT_FOUND else false
	var text := file.get_as_text()
	var ok := file.get_error() == OK
	file.close()
	return text if ok else false

static func _parse(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0

static func _whole(value: Variant) -> bool:
	return _number(value) and value == int(value)

static func _valid_entry(row: Variant) -> bool:
	if not row is Dictionary or not _whole(row.get("year")):
		return false
	for field in ["id","topic","subject","support"]:
		if not row.get(field) is String or row[field].is_empty():
			return false
	return true

func _restore(stored: Variant) -> bool:
	if not stored is Dictionary:
		return false
	# Original skybolt_v2.json files had no version field. Only migrate
	# recognisable profiles. A different schema needs its own migration.
	if stored.has("version"):
		if not _whole(stored.version) or int(stored.version) != VERSION:
			return false
	else:
		var recognized := false
		for field in data:
			if stored.has(field):
				recognized = true
				break
		if not recognized:
			return false

	if stored.get("player_name") is String:
		var cleaned: String = stored.player_name.replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges()
		if cleaned.length() >= 1 and cleaned.length() <= 18:
			data.player_name = cleaned
	if _whole(stored.get("skin")) and int(stored.skin) < 8:
		data.skin = int(stored.skin)
	for field in data:
		if data[field] is bool and stored.get(field) is bool:
			data[field] = stored[field]
	for field in ["xp","coins","rounds","solved"]:
		if _whole(stored.get(field)):
			data[field] = int(stored[field])
	if stored.has("tokens"):
		if _whole(stored.get("tokens")):
			data.tokens = int(stored.tokens)
	elif data.solved > 0:
		data.tokens = maxi(3, floori(float(data.solved) / 2.0))
	if _whole(stored.get("year")) and int(stored.year) in [3,4]:
		data.year = int(stored.year)
	if _whole(stored.get("route")) and stored.route <= 999999:
		data.route = int(stored.route)
	if _whole(stored.get("scarf")) and stored.scarf < 4:
		data.scarf = int(stored.scarf)
	if _number(stored.get("sensitivity")) and stored.sensitivity >= 0.4 and stored.sensitivity <= 1.6:
		data.sensitivity = float(stored.sensitivity)

	if stored.get("boosts") is Dictionary:
		for key in data.boosts:
			if _number(stored.boosts.get(key)):
				data.boosts[key] = float(stored.boosts[key])
	if stored.get("history") is Array:
		for row in stored.history.slice(-HISTORY_LIMIT):
			if _valid_entry(row):
				row.year = int(row.year)
				data.history.append(row)
	if stored.get("records") is Dictionary:
		for key in stored.records:
			# Earlier builds saved Boss Battle, which starts at Gate 15, as a race
			# time. No one can run 3.6 km in a minute, so let a real race replace it.
			if _number(stored.records[key]) and not (str(key).is_valid_int() and float(stored.records[key]) < 60.0):
				data.records[key] = float(stored.records[key])
	if stored.get("discoveries") is Dictionary:
		for key in stored.discoveries:
			if stored.discoveries[key] is Array:
				var places := []
				for place in stored.discoveries[key]:
					if place is String and not place.is_empty() and not places.has(place):
						places.append(place)
				data.discoveries[key] = places
	if stored.get("unlocked") is Dictionary:
		for cat in ["outfits", "hats", "capes"]:
			var clean := [0]
			var raw: Variant = stored.unlocked.get(cat)
			if raw is Array:
				for item in raw:
					if _whole(item):
						var idx := int(item)
						if idx >= 0 and idx < GEAR_LIMIT and not clean.has(idx):
							clean.append(idx)
			data.unlocked[cat] = clean
	if stored.get("squad_gear") is Array:
		var slot_map := {"outfit": "outfits", "hat": "hats", "cape": "capes"}
		for i in mini(4, stored.squad_gear.size()):
			var entry: Variant = stored.squad_gear[i]
			if not entry is Dictionary:
				continue
			for slot_key in slot_map:
				var cat: String = slot_map[slot_key]
				var raw_idx: Variant = entry.get(slot_key)
				if _whole(raw_idx):
					var idx := int(raw_idx)
					if idx >= 0 and idx < GEAR_LIMIT and data.unlocked[cat].has(idx):
						data.squad_gear[i][slot_key] = idx
	return true

func write() -> void:
	saved = false
	if not writable:
		return
	var lock := _lock()
	if not lock:
		push_warning("Skybolt could not lock the save for writing.")
		return
	var current: Variant = _disk_text(_path)
	if current is bool:
		push_warning("Skybolt could not read the save before writing.")
		return
	if current != _last_save:
		conflict = true
		writable = false
		push_warning("Skybolt found a newer save. Restart to open it.")
		return
	# Keep the previous save intact if a write is interrupted.
	var temp := _path + ".new"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		push_warning("Could not open the Skybolt save folder.")
		return
	var snapshot := JSON.stringify(data)
	var ok := file.store_string(snapshot)
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	saved = ok and DirAccess.rename_absolute(temp,_path) == OK
	if saved:
		_last_save = snapshot
	else:
		# On Windows a failed rename can leave the new file as the only copy.
		if FileAccess.file_exists(temp) and FileAccess.file_exists(_path):
			DirAccess.remove_absolute(temp)
		push_warning("Skybolt could not save progress.")
