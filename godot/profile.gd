extends RefCounted

## Owns one desktop save. The game, audio and active match share data and
## data.boosts by reference, so restore the fields once before handing them out.
const VERSION := 2
const HISTORY_LIMIT := 900

var data := {
	"version":VERSION,
	"player_name":"Lucian", "skin":0,
	"xp":0, "coins":0, "rounds":0, "solved":0, "year":3, "scarf":0,
	"easy":true, "turn":true, "quality":true, "music":true, "voice":true,
	"muted":false, "first":false, "sensitivity":1.0, "history":[], "records":{},
	"boosts":{"speed":0.0, "shield":0.0, "jump":0.0}, "route":0,
	"discoveries":{}, "fullscreen":false
}
## A protected file remains read-only. A transient write error can be retried.
var writable := true
var saved := false
var _path: String

func _init(path: String) -> void:
	_path = path
	writable = _read()
	if not writable:
		push_warning("Unreadable or unsupported Skybolt profile. Playing without saving. Original file preserved.")
	if data.route == 0:
		data.route = randi_range(1000,9999)

func _read() -> bool:
	var file := FileAccess.open(_path, FileAccess.READ)
	if not file:
		return FileAccess.get_open_error() == ERR_FILE_NOT_FOUND
	var json := JSON.new()
	var result := json.parse(file.get_as_text())
	var ok := file.get_error() == OK
	file.close()
	return ok and result == OK and _restore(json.data)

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
			if _number(stored.records[key]):
				data.records[key] = float(stored.records[key])
	if stored.get("discoveries") is Dictionary:
		for key in stored.discoveries:
			if stored.discoveries[key] is Array:
				var places := []
				for place in stored.discoveries[key]:
					if place is String and not place.is_empty() and not places.has(place):
						places.append(place)
				data.discoveries[key] = places
	return true

func write() -> void:
	saved = false
	if not writable:
		return
	# Keep the previous save intact if a write is interrupted.
	var temp := _path + ".new"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		push_warning("Could not open the Skybolt save folder.")
		return
	var ok := file.store_string(JSON.stringify(data))
	file.flush()
	ok = ok and file.get_error() == OK
	file.close()
	saved = ok and DirAccess.rename_absolute(temp,_path) == OK
	if not saved:
		if FileAccess.file_exists(temp):
			DirAccess.remove_absolute(temp)
		push_warning("Skybolt could not save progress.")
