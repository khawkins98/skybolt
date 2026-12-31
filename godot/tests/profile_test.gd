extends SceneTree

## Warnings are expected for deliberately blocked writes and protected files.
const Journal = preload("res://journal.gd")
const Profile = preload("res://profile.gd")
var checks := 0
var errors := 0

func check(result: bool, label: String) -> void:
	checks += 1
	if not result:
		errors += 1
		push_error(label)

func fixture(text: String, path := Journal.save_path) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	check(file != null and file.store_string(text),"Write scratch profile")
	if file:
		file.close()

func _initialize() -> void:
	Journal.save_path = "user://profile_test_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	var fresh := Journal.new()
	check(fresh.profile.writable and fresh.profile.saved,"New profile persists")
	check(fresh.data.route > 0 and fresh.data.year == 3,"Fresh defaults")
	check(fresh.data.tokens == 0 and fresh.data.unlocked == {"outfits":[0], "hats":[0], "capes":[0]} and fresh.data.squad_gear.size() == 4,"Fresh store and squad gear defaults")
	blocked_write(fresh)
	concurrent_write()
	interrupted_replacement()
	legacy_profile()
	partial_profile()
	store_profile()
	renamed_topic()
	tricky_topic()
	mixed_topics()
	separate_attempts()
	protected_profiles()
	check(DirAccess.remove_absolute(Journal.save_path) == OK,"Remove scratch profile")
	print("Skybolt profile: %d checks, %d failures." % [checks, errors])
	quit(1 if errors else 0)

func blocked_write(j: Journal) -> void:
	# Block only the temporary path so the existing profile remains readable.
	var temp := Journal.save_path + ".new"
	var original := FileAccess.get_file_as_string(Journal.save_path)
	check(DirAccess.make_dir_absolute(temp) == OK,"Block the staging file")
	j.data.coins = 30
	j.write()
	check(j.profile.writable and not j.profile.saved,"Report a retryable write failure")
	check(FileAccess.get_file_as_string(Journal.save_path) == original,"Keep the last good save")
	check(DirAccess.remove_absolute(temp) == OK,"Unblock the staging file")
	j.write()
	check(j.profile.saved and Journal.new().data.coins == 30,"Save the outstanding reward after recovery")

func concurrent_write() -> void:
	var path := Journal.save_path
	var current := Profile.new(path)
	var stale := Profile.new(path)
	var lock := SkyboltProfileLock.acquire(ProjectSettings.globalize_path(path + ".lock"))
	check(lock != null, "Acquire a competing write lock")
	current.data.coins += 5
	current.write()
	check(not current.saved and current.writable, "A competing lock allows a later retry")
	lock = null
	current.write()
	check(current.saved, "Closing the lock allows the save")
	stale.data.muted = true
	stale.write()
	var reloaded := Profile.new(path)
	check(stale.conflict and not stale.saved and not stale.writable, "A stale session reports the newer save")
	check(reloaded.data.coins == current.data.coins and not reloaded.data.muted, "Keep the newer profile intact")

## Windows removes the old save before its replacement takes the name.
func interrupted_replacement() -> void:
	var path := Journal.save_path
	var staged := path + ".new"
	var newer := JSON.stringify({"version":Profile.VERSION, "coins":90})
	fixture(JSON.stringify({"version":Profile.VERSION, "coins":60}))
	fixture(newer, staged)
	check(Profile.new(path).data.coins == 60,"A good save wins over its replacement")
	fixture('{"coins":60,')
	var damaged := Profile.new(path)
	damaged.write()
	check(not damaged.writable and FileAccess.get_file_as_string(path) == '{"coins":60,',"A damaged save stays protected beside a replacement")
	DirAccess.remove_absolute(path)
	var found := Profile.new(path)
	check(found.writable and found.data.coins == 90,"Recover a replacement left on its own")
	check(FileAccess.get_file_as_string(path) == newer and not FileAccess.file_exists(staged),"Finish the rename before writing again")
	DirAccess.remove_absolute(path)
	var future := '{"version":99,"coins":90}'
	fixture(future, staged)
	var older := Profile.new(path)
	older.write()
	check(not older.writable and FileAccess.get_file_as_string(staged) == future and not FileAccess.file_exists(path),"Protect a replacement from a newer version")
	fixture(newer.left(-4), staged)
	var restarted := Profile.new(path)
	check(restarted.writable and restarted.data.coins == 0,"Start again after a damaged replacement")
	# A folder with the save's name blocks recovery. Keep the staged copy.
	fixture(newer, staged)
	check(DirAccess.make_dir_absolute(path) == OK,"Block the final rename")
	var blocked := Profile.new(path)
	blocked.write()
	check(not blocked.saved and FileAccess.get_file_as_string(staged) == newer,"A failed recovery keeps the only copy")
	check(DirAccess.remove_absolute(path) == OK,"Unblock the final rename")
	check(Profile.new(path).data.coins == 90,"The kept copy loads next time")

func separate_attempts() -> void:
	fixture(JSON.stringify({"version":Profile.VERSION}))
	var journal := Journal.new()
	journal.begin("speed")
	var id: String = journal.question.id
	var correct: int = journal.task.order.find(int(journal.question.correct))
	var wrong := (correct + 1) % 3
	journal.answer(wrong)
	journal.task.preview = correct
	journal.begin("speed", true)
	check(journal.question.id == id and journal.task.missed.is_empty() and journal.task.show == "" and journal.task.preview == -1, "The same question opens fresh at a maze door")
	var door_correct: int = journal.task.order.find(int(journal.question.correct))
	journal.help("Example")
	journal.answer((door_correct + 1) % 3, false, true)
	journal.begin("speed")
	check(journal.question.id == id and journal.task.missed == [wrong] and journal.task.show == "Hint" and journal.task.preview == correct, "The classroom keeps its own attempt")
	check(journal.answer(correct), "Solving the classroom attempt pays out")
	journal.begin("speed", true)
	check(journal.question.id == id and journal.task.show == "Example" and journal.task.door_retry, "The door keeps its order and help after a classroom solve")
	check(journal.answer(door_correct, false, true) and journal.data.history.size() == 2, "Both solves enter the shared history")

func legacy_profile() -> void:
	fixture(JSON.stringify({
		"xp":250, "coins":100, "year":4, "route":1248, "scarf":1, "voice":false,
		"boosts":{"speed":12.5}, "discoveries":{"run1248":["Copper Canyon"]},
		"records":{"1248":139.25, "55":0.8, "adv_55":48.5, "sprint_55":15.5},
		"history":[{"id":"retired","year":3,"topic":"Former topic","subject":"English","support":"Hint"}]
	}))
	var j := Journal.new()
	check(j.profile.saved and j.data.version == Profile.VERSION,"Migrate unversioned save")
	check(j.data.year == 4 and j.data.route == 1248 and not j.data.voice,"Preserve settings")
	check(j.data.player_name == "Spark" and j.data.skin == 0,"Legacy save defaults player name and skin")
	check(j.data.history[0].id == "retired","Preserve history across curriculum changes")
	check(j.data.boosts == {"speed":12.5,"shield":0.0,"jump":0.0},"Complete missing powers individually")
	var timers: Dictionary = j.data.boosts
	j.begin("shield")
	check(j.answer(j.task.order.find(int(j.question.correct))),"Award a puzzle after migration")
	check(timers.shield == 35 and j.data.xp == 270 and j.data.coins == 105 and j.data.tokens == 1,"Share timers, coins, XP and tokens")
	timers.speed -= 0.5
	j.write()
	var reload := Journal.new()
	check(reload.data.boosts.speed == 12 and reload.data.boosts.shield == 35,"Match timer changes survive reload")
	check(not reload.data.records.has("55") and reload.data.records.adv_55 == 48.5,"Drop impossible race times left by Boss Battle")
	check(reload.data.records.get("sprint_55") == 15.5, "Short times in other scenarios survive race migration")
	check(reload.data.records["1248"] == 139.25 and reload.data.discoveries.run1248 == ["Copper Canyon"],"Preserve world data")
	check(reload.data.scarf == 1 and reload.data.history.size() == 2,"Preserve locker and new work")
	check(not FileAccess.file_exists(Journal.save_path + ".new"),"Successful saves leave no temporary file")
	reload.data.player_name = "  Sky\tBolt\n "
	reload.data.skin = 3
	reload.write()
	var named := Journal.new()
	check(named.data.player_name == "Sky Bolt" and named.data.skin == 3,"Persist sanitized player name and skin")

func partial_profile() -> void:
	fixture(JSON.stringify({
		"version":Profile.VERSION, "coins":75, "year":5, "route":-1, "scarf":99,
		"player_name":"   ", "skin":99,
		"voice":"false", "sensitivity":null, "rounds":-3, "solved":2.5,
		"history":[null, {"id":"missing_fields"}],
		"boosts":{"jump":"ten", "speed":-1, "shield":8}, "records":{"7":"bad"},
		"discoveries":{"flag4":false,"run8":["Keep",42,"Keep"]}
	}))
	var j := Journal.new()
	check(j.data.coins == 75 and j.data.year == 3 and j.data.route > 0,"Repair only invalid fields")
	check(j.data.player_name == "Spark" and j.data.skin == 0,"Fallback invalid player name and skin")
	check(j.data.scarf == 0 and j.data.voice and j.data.sensitivity == 1.0,"Repair unsafe preferences")
	fixture(JSON.stringify({"version":Profile.VERSION, "sensitivity":0.4}))
	var calm_sens := Journal.new()
	check(is_equal_approx(calm_sens.data.sensitivity, 0.4),"Accept calm 0.4 mouse sensitivity")
	fixture(JSON.stringify({"version":Profile.VERSION, "player_name":"ABCDEFGHIJKLMNOPQRSTUVWXYZ1234", "skin":-2}))
	var bad_identity := Journal.new()
	check(bad_identity.data.player_name == "Spark" and bad_identity.data.skin == 0,"Reject oversized name and negative skin")
	fixture(JSON.stringify({"version":Profile.VERSION, "player_name":"", "skin":1.5}))
	var empty_identity := Journal.new()
	check(empty_identity.data.player_name == "Spark" and empty_identity.data.skin == 0,"Reject empty name and float skin")
	check(j.data.rounds == 0 and j.data.solved == 0,"Reject invalid counters")
	check(j.data.boosts == {"speed":0.0,"shield":8.0,"jump":0.0},"Validate individual timers")
	check(j.data.discoveries == {"run8":["Keep"]} and j.data.records.is_empty(),"Clean malformed world data")
	j.begin("speed")
	check(j.data.history.is_empty() and not j.question.is_empty(),"The classroom still opens")

func store_profile() -> void:
	fixture(JSON.stringify({"version":Profile.VERSION, "solved":13, "coins":75}))
	var retro := Journal.new()
	check(retro.data.tokens == 6,"Existing learners with 13 puzzles receive 6 starter tokens")
	fixture(JSON.stringify({"version":Profile.VERSION, "solved":2, "coins":20}))
	var retro_min := Journal.new()
	check(retro_min.data.tokens == 3,"Existing learners with solved puzzles receive at least 3 starter tokens")
	fixture(JSON.stringify({"version":Profile.VERSION, "solved":13, "tokens":0}))
	var spent := Journal.new()
	check(spent.data.tokens == 0,"Explicit zero tokens is preserved and not re-granted")
	fixture(JSON.stringify({
		"version":Profile.VERSION,
		"tokens":4,
		"unlocked":{"outfits":[0, 2, 99, -1, 1.5], "hats":[1, 1], "capes":[0, 5]},
		"squad_gear":[
			{"outfit":2, "hat":1, "cape":3},
			{"outfit":4, "hat":99, "cape":5},
			"bad_entry",
			{"outfit":-1, "hat":1.5, "cape":0}
		]
	}))
	var repaired := Journal.new()
	check(repaired.data.tokens == 4,"Persist valid tokens")
	check(repaired.data.unlocked.outfits == [0, 2] and repaired.data.unlocked.hats == [0, 1] and repaired.data.unlocked.capes == [0, 5],"Sanitize unlocked lists and always keep default 0")
	check(repaired.data.squad_gear[0] == {"outfit":2, "hat":1, "cape":0},"Locked equipped cape falls back to 0")
	check(repaired.data.squad_gear[1] == {"outfit":0, "hat":0, "cape":5},"Locked outfit and invalid hat fall back to 0")
	check(repaired.data.squad_gear[2] == {"outfit":0, "hat":0, "cape":0},"Malformed squad entry falls back to defaults")
	check(repaired.data.squad_gear[3] == {"outfit":0, "hat":0, "cape":0},"Negative and float gear indices fall back to 0")
	repaired.write()
	var reloaded := Journal.new()
	check(reloaded.data.tokens == 4 and reloaded.data.squad_gear[0].hat == 1 and reloaded.data.squad_gear[1].cape == 5,"Store tokens, unlocks and squad gear survive reload")

func renamed_topic() -> void:
	fixture(JSON.stringify({"history":[{"id":"m3-groups-1","year":3,"topic":"Former title","subject":"Maths","support":"Retry"}]}))
	var j := Journal.new()
	j.begin("speed")
	check(j.question.id == "m3-groups-2","A topic rename preserves related practice after a retry")

## The browser has the same check in tests/practice.test.ts.
func mixed_topics() -> void:
	for list in ["speed 3", "speed 4", "shield 3", "shield 4", "jump 3", "jump 4"]:
		var power: String = list.get_slice(" ", 0)
		var j := Journal.new()
		j.profile.writable = false
		j.data.history = []
		j.data.year = int(list.get_slice(" ", 1))
		var size: int = j.browse(power).size()
		var seen := {}
		var repeats := 0
		var previous := ""
		# The second lap repeats the order of the first.
		for i in size * 2:
			j.begin(power)
			seen[j.question.id] = true
			repeats += int(j.question.topic == previous)
			previous = j.question.topic
			j.answer(j.task.order.find(int(j.question.correct)))
		check(repeats == 0 and seen.size() == size,"Right answers mix the %s topics (%d repeats)" % [list, repeats])

## The browser has the same check in tests/practice.test.ts.
func tricky_topic() -> void:
	for support in [["Retry"], ["Hint", "Retry"]]:
		var j := Journal.new()
		j.profile.writable = false
		j.data.history = []
		j.begin("speed")
		var tricky: String = j.question.topic
		var topics: Array[String] = []
		var seen := {}
		var tries := 0
		for i in 48:
			j.begin("speed")
			topics.append(j.question.topic)
			seen[j.question.id] = true
			var slot: int = j.task.order.find(int(j.question.correct))
			if j.question.topic == tricky:
				if support[tries % support.size()] == "Retry":
					j.answer((slot + 1) % 3)
				else:
					j.help("Hint")
				tries += 1
			j.answer(slot)
		check(topics.slice(0, 3).count(tricky) == 3,"A miss leads to related practice first")
		var most := 0
		for i in range(3, topics.size() - 3):
			most = maxi(most, topics.slice(i, i + 4).count(tricky))
		check(most == 1 and topics.slice(3).count(tricky) >= 9,"A tricky topic returns once in four answers (most: %d)" % most)
		check(seen.size() == j.browse("speed").size(),"A tricky topic leaves room for every other question")

func protected_profiles() -> void:
	for text in ['{"coins":50,','null','{"unknown":true}','{"version":99,"future":true,"coins":52}']:
		fixture(text)
		var j := Journal.new()
		check(not j.profile.writable and not j.profile.saved,"Unreadable or unsupported save is protected")
		j.begin("jump")
		check(j.answer(j.task.order.find(int(j.question.correct))),"A temporary session can still play")
		j.write()
		check(FileAccess.get_file_as_string(Journal.save_path) == text,"All writes preserve original bytes")
