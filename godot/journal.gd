extends RefCounted

## A puzzle is a team action. The journal only records support used, never response times.
static var save_path := "user://skybolt_v2.json"
const SUBJECTS = {"speed":"Maths", "shield":"English", "jump":"Science"}
const POWERS = {"speed":"Speed", "shield":"Shield", "jump":"Super jump"}
const SECONDS = {"speed":45, "shield":35, "jump":50}

var data = {
	"xp":0, "coins":0, "rounds":0, "solved":0, "year":3, "scarf":0,
	"easy":true, "turn":true, "quality":true, "music":true, "voice":true,
	"muted":false, "first":false, "sensitivity":1.0, "history":[], "records":{},
	"boosts":{"speed":0.0, "shield":0.0, "jump":0.0}, "route":0,
	"discoveries":{}, "fullscreen":false
}
var bank: Array
var pending := {}
var focus := {}
var power := "speed"
var question: Dictionary
var task: Dictionary
var topics: Array = []

func _init():
	bank = JSON.parse_string(FileAccess.get_file_as_string("res://assets/visuals.json"))
	bank.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://assets/bank.json")))
	if FileAccess.file_exists(save_path):
		var stored = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if stored is Dictionary:
			for k in data:
				if stored.has(k):
					data[k] = stored[k]
	for k in ["year","xp","coins","route","solved","scarf","rounds"]:
		data[k] = int(data[k])
	if data.route <= 0:
		data.route = randi_range(1000,9999)
	write()

func write():
	# Keep the previous save intact if a write is interrupted.
	var temp = save_path + ".new"
	var file = FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		push_warning("Could not open the Skybolt save folder.")
		return
	file.store_string(JSON.stringify(data))
	file.flush()
	var ok = file.get_error() == OK
	file.close()
	if not ok or DirAccess.rename_absolute(temp,save_path) != OK:
		push_warning("Skybolt could not save progress.")

func topic_key():
	return power + str(data.year)

func choose_topic(index: int):
	focus[topic_key()] = "" if index < 0 else topics[index]
	begin(power)

func begin(kind: String):
	power = kind
	var options := []
	topics.clear()
	for q in bank:
		if int(q.year) == data.year and q.subject == SUBJECTS[power]:
			if not topics.has(q.topic):
				topics.append(q.topic)
			var chosen = focus.get(topic_key(),"")
			if chosen == q.topic or (chosen == "" and not q.get("bonus",false)):
				options.append(q)
	question = _next(options)
	if not pending.has(question.id):
		var order := [0,1,2]
		order.shuffle()
		pending[question.id] = {"order":order, "support":"Solo", "show":"", "missed":[], "step":0, "preview":-1}
	task = pending[question.id]

func _next(options: Array):
	var ids := {}
	var last := {}
	var log_items := []
	var last_review := -4
	for q in options:
		ids[q.id] = q
	for item in data.history:
		if ids.has(item.id):
			var old = last.get(item.id,-1)
			if old >= 0 and log_items.size() - old >= 4 and log_items[old].support != "Solo":
				last_review = log_items.size()
			last[item.id] = log_items.size()
			log_items.append(item)
	options.sort_custom(func(a,b):
		var na = last.get(a.id,-1)
		var nb = last.get(b.id,-1)
		return bank.find(a) < bank.find(b) if na == nb else na < nb)
	var n = log_items.size()
	if n > 0 and log_items.back().support == "Retry":
		for q in options:
			if q.topic == log_items.back().topic and (not last.has(q.id) or last[q.id] < n - 3):
				return q
	if n - last_review >= 4:
		for q in options:
			if last.has(q.id) and n - last[q.id] >= 4 and log_items[last[q.id]].support != "Solo":
				return q
	return options.front()

func help(key: String):
	task.show = key
	if task.support in ["Solo","Model"] or (task.support == "Hint" and key == "Example"):
		task.support = key

func is_tiles() -> bool:
	return question.has("tiles")

func target_word() -> String:
	if question.id.begins_with("e4-spell-"):
		return question.choices[int(question.correct)]
	return question.get("target","")

func word_for(slot: int) -> String:
	return "".join(question.tiles).replace("_",question.choices[task.order[slot]])

func answer(slot: int) -> bool:
	var choice = task.order[slot]
	if task.missed.has(slot):
		return false
	if choice != int(question.correct):
		task.missed.append(slot)
		task.support = "Retry"
		task.show = "Hint" if task.missed.size() == 1 else "Example"
		return false
	data.history.append({"topic":question.topic,"year":data.year, "subject":question.subject, "id":question.id,"support":task.support})
	if data.history.size() > 900:
		data.history.pop_front()
	pending.erase(question.id)
	data.solved += 1
	data.xp += 20
	data.coins += 5
	data.boosts[power] += SECONDS[power]
	write()
	return true

func reading_parts() -> Array[Dictionary]:
	# Preserve the shuffled answer numbers and skip choices already ruled out.
	var parts: Array[Dictionary] = [{"label":"Question","text":question.prompt}]
	if task.show != "":
		parts.append({"label":task.show,"text":question[task.show.to_lower()]})
	# Only pronounce real words. Tile fragments and erroneous spellings
	# can mislead readers if passed to system speech.
	if target_word() != "":
		return parts
	for slot in task.order.size():
		if not task.missed.has(slot):
			parts.append({"label":"Choice %d" % (slot+1),"text":question.choices[task.order[slot]]})
	return parts

# Speech engines can interpret a slash as a date. Expand mathematical
# fractions only for narration, preserving the notation on the board.
const READ_FRACTIONS := {
	"75/100":"seventy five hundredths", "1/2":"one half", "2/2":"two halves",
	"1/3":"one third", "2/3":"two thirds", "1/4":"one quarter",
	"2/4":"two quarters", "3/4":"three quarters", "2/6":"two sixths",
	"6/8":"six eighths"
}

func narration(index := -1) -> String:
	var result := ""
	var parts := reading_parts()
	for i in parts.size():
		if index >= 0 and index != i:
			continue
		var part := parts[i]
		result += part.label + ". " + part.text + ". "
	for fraction in READ_FRACTIONS:
		result = result.replace(fraction,READ_FRACTIONS[fraction])
	return result.replace("×"," times ").replace("÷"," divided by ").replace("___"," blank ").replace("−"," minus ")
