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

func fixture(text: String) -> void:
	var file := FileAccess.open(Journal.save_path, FileAccess.WRITE)
	check(file != null and file.store_string(text),"Write scratch profile")
	if file:
		file.close()

func _initialize() -> void:
	Journal.save_path = "user://profile_test_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	var fresh := Journal.new()
	check(fresh.profile.writable and fresh.profile.saved,"New profile persists")
	check(fresh.data.route > 0 and fresh.data.year == 3,"Fresh defaults")
	blocked_write(fresh)
	legacy_profile()
	partial_profile()
	renamed_topic()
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

func legacy_profile() -> void:
	fixture(JSON.stringify({
		"xp":250, "coins":100, "year":4, "route":1248, "scarf":1, "voice":false,
		"boosts":{"speed":12.5}, "discoveries":{"run1248":["Copper Canyon"]},
		"records":{"1248":139.25},
		"history":[{"id":"retired","year":3,"topic":"Former topic","subject":"English","support":"Hint"}]
	}))
	var j := Journal.new()
	check(j.profile.saved and j.data.version == Profile.VERSION,"Migrate unversioned save")
	check(j.data.year == 4 and j.data.route == 1248 and not j.data.voice,"Preserve settings")
	check(j.data.player_name == "Lucian" and j.data.skin == 0,"Legacy save defaults player name and skin")
	check(j.data.history[0].id == "retired","Preserve history across curriculum changes")
	check(j.data.boosts == {"speed":12.5,"shield":0.0,"jump":0.0},"Complete missing powers individually")
	var timers: Dictionary = j.data.boosts
	j.begin("shield")
	check(j.answer(j.task.order.find(int(j.question.correct))),"Award a puzzle after migration")
	check(timers.shield == 35 and j.data.xp == 270 and j.data.coins == 105,"Share timers and progress")
	timers.speed -= 0.5
	j.write()
	var reload := Journal.new()
	check(reload.data.boosts.speed == 12 and reload.data.boosts.shield == 35,"Match timer changes survive reload")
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
	check(j.data.player_name == "Lucian" and j.data.skin == 0,"Fallback invalid player name and skin")
	check(j.data.scarf == 0 and j.data.voice and j.data.sensitivity == 1.0,"Repair unsafe preferences")
	fixture(JSON.stringify({"version":Profile.VERSION, "sensitivity":0.4}))
	var calm_sens := Journal.new()
	check(is_equal_approx(calm_sens.data.sensitivity, 0.4),"Accept calm 0.4 mouse sensitivity")
	fixture(JSON.stringify({"version":Profile.VERSION, "player_name":"ABCDEFGHIJKLMNOPQRSTUVWXYZ1234", "skin":-2}))
	var bad_identity := Journal.new()
	check(bad_identity.data.player_name == "Lucian" and bad_identity.data.skin == 0,"Reject oversized name and negative skin")
	fixture(JSON.stringify({"version":Profile.VERSION, "player_name":"", "skin":1.5}))
	var empty_identity := Journal.new()
	check(empty_identity.data.player_name == "Lucian" and empty_identity.data.skin == 0,"Reject empty name and float skin")
	check(j.data.rounds == 0 and j.data.solved == 0,"Reject invalid counters")
	check(j.data.boosts == {"speed":0.0,"shield":8.0,"jump":0.0},"Validate individual timers")
	check(j.data.discoveries == {"run8":["Keep"]} and j.data.records.is_empty(),"Clean malformed world data")
	j.begin("speed")
	check(j.data.history.is_empty() and not j.question.is_empty(),"The classroom still opens")

func renamed_topic() -> void:
	fixture(JSON.stringify({"history":[{"id":"m3-groups-1","year":3,"topic":"Former title","subject":"Maths","support":"Retry"}]}))
	var j := Journal.new()
	j.begin("speed")
	check(j.question.id == "m3-groups-2","A topic rename preserves related practice after a retry")

func protected_profiles() -> void:
	for text in ['{"coins":50,','null','{"unknown":true}','{"version":99,"future":true,"coins":52}']:
		fixture(text)
		var j := Journal.new()
		check(not j.profile.writable and not j.profile.saved,"Unreadable or unsupported save is protected")
		j.begin("jump")
		check(j.answer(j.task.order.find(int(j.question.correct))),"A temporary session can still play")
		j.write()
		check(FileAccess.get_file_as_string(Journal.save_path) == text,"All writes preserve original bytes")
