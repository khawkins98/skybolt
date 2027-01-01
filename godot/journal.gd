extends RefCounted

## A puzzle is a team action. The journal only records support used, never response times.
const Profile = preload("profile.gd")
static var save_path := "user://skybolt_v2.json"
const SUBJECTS = {"speed":"Maths", "shield":"English", "jump":"Science"}
const POWERS = {"speed":"Speed", "shield":"Shield", "jump":"Super jump"}
const SECONDS = {"speed":45, "shield":35, "jump":50}

var profile := Profile.new(save_path)
var data := profile.data
var bank: Array
var pending := {}
var _door_attempts := {}
var _boss_attempts := {}
var _boss_seen: Array[String] = []
var _attempts := pending
var focus := {}
var power := "speed"
var question: Dictionary
var task: Dictionary
var topics: Array = []
var _door_slots := {}
var _last_door_answer := {}

func _init():
	bank = JSON.parse_string(FileAccess.get_file_as_string("res://assets/visuals.json"))
	bank.append_array(JSON.parse_string(FileAccess.get_file_as_string("res://assets/bank.json")))
	write()

func write() -> void:
	profile.write()

func topic_key():
	return power + str(data.year)

func choose_topic(index: int):
	focus[topic_key()] = "" if index < 0 else topics[index]
	begin(power)

## Listing topics must not start a puzzle or shuffle a new set of answers.
func browse(kind: String) -> Array:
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
	return options

func reset_boss() -> void:
	_boss_attempts.clear()
	_boss_seen.clear()

## Give every available puzzle a turn before repeating a miss. Keep classroom
## retries separate so a boss can never be hit by eliminating choices.
func begin(kind: String, maze_door := false, boss := false) -> void:
	var options := browse(kind)
	_attempts = _door_attempts if maze_door else pending
	if boss:
		_attempts = _boss_attempts
		var fresh := options.filter(func(q): return not _boss_seen.has(q.id))
		if fresh.is_empty():
			for id in _boss_seen:
				fresh = options.filter(func(q): return q.id == id)
				if not fresh.is_empty():
					break
		options = fresh
	question = _next(options, maze_door)
	if not _attempts.has(question.id):
		var order := [0,1,2]
		order.shuffle()
		if maze_door:
			var correct := int(question.correct)
			order.erase(correct)
			order.insert(_next_door_slot(str(question.choices[correct])), correct)
		_attempts[question.id] = {"order":order, "support":"Solo", "show":"", "missed":[], "step":0, "preview":-1}
	task = _attempts[question.id]
	if boss and not task.missed.is_empty():
		task.missed.clear()
		task.order.shuffle()
		task.preview = -1
		task.show = ""

func rotate_boss_question() -> void:
	_boss_seen.erase(question.id)
	_boss_seen.append(question.id)

func _next_door_slot(answer: String) -> int:
	# Each three-question window can rule out at most one slot, leaving at least one free.
	var mixed: Array = _door_slots.get_or_add("all", [])
	var subject: Array = _door_slots.get_or_add(power, [])
	var allowed: Array[int] = []
	for slot in 3:
		if mixed.count(slot) < 2 and subject.count(slot) < 2:
			allowed.append(slot)
	# A related pair such as 5 × 4 and 4 × 5 can have the same answer.
	if answer == _last_door_answer.get(power) and allowed.size() > 1:
		allowed.erase(subject.back())
	if answer == _last_door_answer.get("all") and allowed.size() > 1:
		allowed.erase(mixed.back())
	_last_door_answer[power] = answer
	_last_door_answer["all"] = answer
	var chosen: int = allowed.pick_random()
	for recent in [mixed, subject]:
		recent.append(chosen)
		if recent.size() > 3:
			recent.pop_front()
	return chosen

func _next(options: Array, maze_door := false):
	var ids := {}
	var last := {}
	var log_items := []
	var last_review := -4
	var unfinished: Dictionary = {}
	for q in options:
		# Returning to Mixed can bring back several doors. A retry takes
		# priority over a door left without making a guess.
		if maze_door and _attempts.has(q.id):
			if _attempts[q.id].get("door_retry", false):
				return q
			if unfinished.is_empty():
				unfinished = q
		ids[q.id] = q
	if not unfinished.is_empty():
		return unfinished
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
		# Display names can change while saved IDs stay stable.
		var current_topic: String = ids[log_items.back().id].topic
		# A neighbour that needed help last time waits for its own review.
		# Otherwise one tricky topic would fill half of the practice.
		for q in options:
			if q.topic == current_topic and (not last.has(q.id) or (last[q.id] < n - 3 and log_items[last[q.id]].support == "Solo")):
				return q
	if n - last_review >= 4:
		for q in options:
			if last.has(q.id) and n - last[q.id] >= 4 and log_items[last[q.id]].support != "Solo":
				return q
	# Vary fresh topics after independent success. An unfinished attempt,
	# a related retry and a due review all take precedence.
	if n > 0 and log_items.back().support == "Solo" and not _attempts.has(options.front().id):
		var previous: Dictionary = ids[log_items.back().id]
		var openers := []
		var left := {}
		for q in options:
			if last.has(q.id):
				break
			if not left.has(q.topic) and q.topic != previous.topic:
				openers.append(q)
			left[q.topic] = left.get(q.topic, 0) + 1
		# Avoid the same correct choice twice. Then take the topic with most left,
		# so none is stranded at the end with nothing to alternate with.
		var best = null
		var best_rank := 0
		for q in openers:
			var rank: int = left[q.topic] + (0 if q.choices[int(q.correct)] == previous.choices[int(previous.correct)] else 100)
			if rank > best_rank:
				best = q
				best_rank = rank
		if best != null:
			return best
	return options.front()

func help(key: String):
	task.show = key
	if key=="Example" and question.subject=="Maths":
		# Start the worked example on its first step, even after comparing columns.
		task.step = 1
	if task.support in ["Solo","Model"] or (task.support == "Hint" and key == "Example"):
		task.support = key

func is_tiles() -> bool:
	return question.has("tiles")

func target_word() -> String:
	return question.get("target","")

func word_for(slot: int) -> String:
	return "".join(question.tiles).replace("_",question.choices[task.order[slot]])

func answer(slot: int, award_boost: bool = true, quiet_door: bool = false) -> bool:
	var choice = task.order[slot]
	if task.missed.has(slot):
		return false
	if choice != int(question.correct):
		task.support = "Retry"
		if quiet_door:
			task.door_retry = true
		else:
			task.missed.append(slot)
			help("Hint" if task.missed.size() == 1 else "Example")
		return false
	data.history.append({"topic":question.topic,"year":data.year, "subject":question.subject, "id":question.id,"support":task.support})
	if data.history.size() > Profile.HISTORY_LIMIT:
		data.history.pop_front()
	_attempts.erase(question.id)
	data.solved += 1
	data.xp += 20
	data.coins += 5
	data.tokens += 1
	if award_boost:
		data.boosts[power] += SECONDS[power]
	write()
	return true

## The clue on screen, if any.
func clue() -> String:
	return "" if task.show == "" else str(question[task.show.to_lower()])

## Tile previews have a separate control for hearing the complete word.
func can_read_answer(slot: int) -> bool:
	return target_word() == "" and not task.missed.has(slot)

func answer_text(slot: int) -> String:
	return question.choices[task.order[slot]]

# Speech engines can interpret a slash as a date. Expand mathematical
# fractions only for narration, preserving the notation on the board.
const READ_FRACTIONS := {
	"75/100":"seventy five hundredths", "1/2":"one half", "2/2":"two halves",
	"1/3":"one third", "2/3":"two thirds", "1/4":"one quarter",
	"2/4":"two quarters", "3/4":"three quarters", "2/6":"two sixths",
	"6/8":"six eighths"
}
const ORDINAL_DENOMINATORS := {
	2:"half", 3:"third", 4:"quarter", 5:"fifth", 6:"sixth",
	7:"seventh", 8:"eighth", 9:"ninth", 10:"tenth", 12:"twelfth",
	100:"hundredth"
}
const SYMBOLS := {
	"___":" blank ", "×":" times ", "÷":" divided by ", "−":" minus ",
	"+":" plus ", "=":" equals ", "→":", then "
}
static var _fraction_re: RegEx

static func _speak_fraction(num: int, den: int) -> String:
	if not ORDINAL_DENOMINATORS.has(den):
		return "%d over %d" % [num, den]
	var word: String = ORDINAL_DENOMINATORS[den]
	if num != 1:
		word = "halves" if den == 2 else word + "s"
	return "%d %s" % [num, word]

## Spell out symbols that a speech engine skips or misreads.
static func speech(text: String) -> String:
	var result := text
	for fraction in READ_FRACTIONS:
		result = result.replace(fraction,READ_FRACTIONS[fraction])
	if _fraction_re == null:
		_fraction_re = RegEx.new()
		_fraction_re.compile("\\b(\\d+)/(\\d+)\\b")
	var matches := _fraction_re.search_all(result)
	for i in range(matches.size() - 1, -1, -1):
		var m := matches[i]
		var spoken := _speak_fraction(int(m.get_string(1)), int(m.get_string(2)))
		result = result.left(m.get_start()) + spoken + result.substr(m.get_end())
	for symbol in SYMBOLS:
		result = result.replace(symbol, SYMBOLS[symbol])
	return result
