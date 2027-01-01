extends SceneTree
## Run headless for interactions, or pass -- --shots=/path on a real display
## to save every puzzle and each interactive model step.
const Journal = preload("res://journal.gd")
var app
var checks := 0
var errors := 0
var folder := ""

func _initialize():
	Journal.save_path = "user://visual_test_%d_%d.json" % [OS.get_process_id(),Time.get_ticks_usec()]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			folder = arg.trim_prefix("--shots=")
			if not folder.is_absolute_path() or DisplayServer.get_name()=="headless":
				printerr("Use a display and an absolute output path.")
				quit(1)
				return
			DirAccess.make_dir_recursive_absolute(folder)
	call_deferred("exercise")

func check(result: bool, label: String):
	checks += 1
	if not result:
		errors += 1
		push_error(label)

func key(code: Key):
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = true
	app._input(ev)

func mouse(point: Vector2, down: bool):
	var ev := InputEventMouseButton.new()
	ev.position = point+app.ui.margin
	ev.pressed = down
	ev.button_index = MOUSE_BUTTON_LEFT
	app._input(ev)

func frame(label: String):
	app.ui.queue_redraw()
	await process_frame
	if DisplayServer.get_name()=="headless":
		await process_frame
	else:
		await RenderingServer.frame_post_draw
	if not folder.is_empty():
		var image = root.get_texture().get_image()
		check(image.save_jpg(folder.path_join(label+".jpg"),0.94)==OK,"Save "+label)

## Nothing on the page may overlap, apart from the speaker inside each answer.
func page_is_clear(id: String) -> void:
	var targets: Dictionary = app.ui.targets
	var extras := targets.keys().filter(func(t): return not t.contains("answer"))
	check(extras.size() <= 5,"%s keeps to five controls besides the answers: %s" % [id, extras])
	var names := targets.keys()
	for i in names.size():
		for k in range(i+1,names.size()):
			if names[i] != "hear_"+names[k]:
				check(not targets[names[i]].intersects(targets[names[k]]),"%s: %s clear of %s" % [id,names[i],names[k]])

func narration_controls() -> void:
	# In-memory aliases of existing announcer clips exercise every branch
	# even when a test build ships with no optional recordings.
	var voice = app.audio
	var j = app.journal
	var original: Dictionary = voice.narration
	var line: AudioStream = voice.clips.checkpoint.duplicate()
	line.take_over_path("res://narration/test-line.mp3")
	voice.narration = {"Missing clip": "absent.mp3"}
	if DisplayServer.get_name() == "headless":
		var reader: String = voice.reader
		voice.reader = ""
		voice.say("halls")
		check(not voice.read("Missing clip") and voice.speaker.playing and voice.speaker.stream == voice.clips.halls, "An unavailable voice leaves the maze introduction playing")
		voice.reader = reader
	# A spelling activity can keep its identity even when a host renames it.
	j.question = j.bank.filter(func(item): return item.id == "e4-spell-1")[0].duplicate()
	j.question.id = "another-title"
	j.task = {"order":[0,1,2],"missed":[],"show":""}
	check(j.target_word()=="running" and not j.can_read_answer(0),"Spelling reader follows authored target")
	var q: Dictionary = j.bank.filter(func(item): return item.id == "e3-tile-1")[0].duplicate()
	q.id = "test-audio"
	q.target = "chip"
	q.correct = 0
	j.question = q
	j.task = {"order":[0,1,2],"missed":[],"support":"Solo","preview":-1,"show":""}
	voice.prompt_texts[q.id] = q.prompt
	voice.narration[j.speech(q.hint)] = "test-line.mp3"
	app.open_puzzle()
	check(not voice.prompt_clip and not voice.blend_clip and voice.speaker.stream==voice.clips.chip,"Missing files keep the target available")
	var prompt: AudioStream = voice.clips.shield.duplicate()
	var blend: AudioStream = voice.clips.jump.duplicate()
	prompt.take_over_path("res://assets/questions/test-audio.mp3")
	blend.take_over_path("res://assets/blends/chip.mp3")
	voice.prompt_texts[q.id] = "Previous wording"
	app.open_puzzle()
	check(not voice.prompt_clip and voice.speaker.stream==voice.clips.chip,"Stale prompt is silent")
	voice.prompt_texts[q.id] = q.prompt
	app.open_puzzle()
	check(voice.speaker.stream==prompt and voice.following_word=="chip","Open starts prompt before spelling target")
	voice.speaker.finished.emit()
	check(voice.speaker.stream==voice.clips.chip and voice.following_word.is_empty(),"Target follows finished prompt")
	await process_frame
	await process_frame
	var targets: Dictionary = app.ui.targets
	check(targets.has("hear_question") and targets.has("sound_out"),"The question and picture can both be heard")
	mouse(targets.hear_question.get_center(),true)
	check(voice.speaker.stream==prompt and voice.following_word=="chip","Clicking the question reads it again")
	mouse(targets.sound_out.get_center(),true)
	check(voice.speaker.stream==blend,"Clicking the picture sounds out the word")
	key(KEY_B)
	check(voice.speaker.stream==blend,"B matches the picture")
	app.action("hear_question")
	check(voice.speaker.stream==prompt,"Question replay")
	app.action("sound_out")
	check(voice.speaker.stream==blend and voice.following_word.is_empty(),"Sound out cancels the queued word")
	app.action("hear_question")
	app.ui.pointed = "answer2"
	app._update_answer_hover(0.5)
	check(voice.speaker.stream == prompt and j.task.preview == -1, "Hover leaves the question recording playing")
	voice.speaker.finished.emit()
	app._update_answer_hover(0.5)
	check(voice.speaker.stream == voice.clips.chip and j.task.preview == -1, "Hover leaves the full spelling target playing")
	voice.speaker.stop()
	app._update_answer_hover(0.1)
	check(j.task.preview == -1 and not voice.speaker.playing, "Passing over a tile keeps it quiet")
	app._update_answer_hover(0.3)
	check(j.task.preview == -1 and voice.speaker.stream == voice.clips.ship and voice.speaker.playing, "Hover reads the word without selecting or checking it")
	app.action("hear_question")
	key(KEY_3)
	voice.speaker.finished.emit()
	check(voice.speaker.stream==voice.clips.ship and j.task.preview==2,"Preview cannot be interrupted by a previous target")
	app.action("hear_question")
	app.action("topics")
	check(not voice.speaker.playing and voice.following_word.is_empty(),"Topic picker stops the prompt")
	app.back()
	await frame("help-ready")
	mouse(targets.help.get_center(),true)
	check(j.task.show=="Hint" and voice.reading==j.speech(q.hint) and voice.speaker.playing and voice.speaker.stream == line,"A hint recording takes priority over the system reader")
	app.action("hear_question")
	check(voice.reading=="" and voice.speaker.stream==prompt,"The question interrupts the hint")
	await frame("help-hint")
	mouse(targets.hear_clue.get_center(),true)
	check(voice.reading==j.speech(q.hint),"Clicking the hint reads it again")
	mouse(targets.help.get_center(),true)
	check(j.task.show=="Example" and voice.reading==j.speech(q.example),"The same button then reads the example")
	app.action("help")
	check(j.task.show=="Hint" and j.task.support=="Example","Help goes back to the hint")
	for pref in ["voice","muted"]:
		app.action("hear_question")
		app.action(pref)
		app.action("sound_out")
		app.action("hear_question")
		await process_frame
		await process_frame
		app.action("Hint")
		check(not voice.speaker.playing and voice.following_word.is_empty() and voice.reading=="",pref+" silences scheduled and requested audio")
		check(not targets.has("hear_question") and not targets.has("sound_out") and not targets.has("hear_preview") and not targets.has("hear_clue") and targets.has("help"),pref+" keeps the printed help")
		app.action(pref)
	app.action("hear_question")
	app.back()
	check(not voice.speaker.playing and voice.following_word.is_empty(),"Leaving the puzzle ends narration")
	voice.prompt_texts.erase(q.id)
	# Answers can be heard before choosing, and a miss reads its hint.
	j.question = j.bank.filter(func(item): return item.id == "m4-link-1")[0]
	j.task = {"order":[0,1,2],"missed":[],"support":"Solo","preview":-1,"step":0,"show":""}
	app.open_puzzle()
	var reader: String = voice.reader
	voice.reader = ""
	j.task.show = "Hint"
	voice.narration = {}
	voice.narration[j.speech(j.question.hint)] = "test-line.mp3"
	voice.narration[j.speech(j.answer_text(0))] = "test-line.mp3"
	await frame("recordings-only")
	check(targets.has("hear_question") and targets.has("hear_answer0") and not targets.has("hear_answer1") and targets.has("hear_clue"),"Without an English voice only recordings keep a speaker")
	app.action("hear_answer0")
	check(voice.speaker.stream == line and voice.narration_busy(), "Answer recordings work without a system voice")
	voice.reader = reader
	j.task.show = ""
	await frame("answers-heard")
	var wrong := (int(j.question.correct)+1)%3
	voice.stop()
	var motion := InputEventMouseMotion.new()
	motion.position = targets["answer"+str(wrong)].get_center() + app.ui.margin
	app._input(motion)
	app._update_answer_hover(0.4)
	check(voice.reading == j.speech(j.answer_text(wrong)) and j.task.preview == -1, "Hover reads a text answer without selecting it")
	mouse(targets["hear_answer"+str(wrong)].get_center(),true)
	check(voice.reading==j.speech(j.answer_text(wrong)) and j.task.missed.is_empty(),"An answer's speaker reads without answering")
	app.action("answer"+str(wrong))
	app.action("check_word")
	check(j.task.missed==[wrong] and voice.reading=="" and voice.speaker.playing,"A miss starts with encouragement")
	voice.speaker.finished.emit()
	check(voice.reading==j.speech(j.question.hint) and voice.speaker.stream == line,"The recorded hint follows the encouragement")
	voice.narration = original
	await frame("answers-missed")
	check(not targets.has("hear_answer"+str(wrong)),"A missed answer goes quiet")
	app.back()
	check(voice.reading=="","Leaving the puzzle ends the hint")

func voices() -> void:
	var pick := func(entries: Array) -> String:
		return app.audio.pick_voice(entries.map(func(e): return {"name":e[0],"id":e[1],"language":e[2]}))
	var joke := ["Bubbles","com.apple.speech.synthesis.voice.Bubbles","en-US"]
	var robot := ["Eddy","com.apple.eloquence.en-GB.Eddy","en-GB"]
	var daniel := ["Daniel","com.apple.voice.compact.en-GB.Daniel","en-GB"]
	var samantha := ["Samantha","com.apple.voice.compact.en-US.Samantha","en-US"]
	check(pick.call([joke,robot,daniel,samantha])==samantha[1],"Prefer the announcer's voice")
	check(pick.call([joke,robot,daniel])==daniel[1],"Prefer a natural voice")
	check(pick.call([joke,robot])==robot[1],"Accept a plain voice")
	check(pick.call([joke,["Thomas","com.apple.voice.compact.fr-FR.Thomas","fr-FR"]])=="","Never use a joke or another language")
	var enhanced := ["Samantha","com.apple.voice.enhanced.en-US.Samantha","en-US"]
	var premium := ["Serena","com.apple.voice.premium.en-GB.Serena","en-GB"]
	check(pick.call([samantha,enhanced])==enhanced[1],"Prefer a downloaded copy of the same voice")
	check(pick.call([daniel,premium])==premium[1],"Prefer a downloaded high-quality voice")
	check(pick.call([["Microsoft Hazel Desktop - English (Great Britain)","HAZEL","en-GB"],["Microsoft David Desktop","DAVID","en-US"]])=="HAZEL","Choose a clear Windows voice")

func exercise():
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	# Draw every speaker, even where no computer voice is installed.
	app.audio._find_reader()
	if app.audio.reader == "":
		app.audio.reader = "test"
	app.action("music")
	var j = app.journal
	app.classroom()
	var seen := {}
	var words := {}
	var prompts := 0
	var blends := 0
	for year in [3,4]:
		j.data.year = year
		for subject in j.POWERS:
			app.action(subject)
			app.action("topics")
			await frame(subject+str(year)+"-topics")
			for t in j.topics.size():
				app.action("topic"+str(t))
				for k in 3:
					var q = j.question
					check(not seen.has(q.id),"Unique "+q.id)
					seen[q.id] = true
					var cards: bool = q.id in ["s4-sort-1","s4-sort-3"]
					j.task.order = [2,0,1] if cards else [0,1,2]
					var correct: int = j.task.order.find(int(q.correct))
					var wrong := (correct+1)%3
					var count: int = j.data.solved
					var lines := [q.hint, q.example]
					if j.target_word().is_empty():
						lines.append_array(q.choices)
					for text in lines:
						if app.audio.narration.has(text):
							var spoken: String = j.speech(text)
							check(app.audio.narration.get(spoken) == app.audio.narration[text] and app.audio._narration_path(spoken) != "", q.id+" recorded help matches the displayed text: "+text)
					var recorded: bool = app.audio.prompt_texts.has(q.id)
					if recorded:
						prompts += 1
						var prompt = app.audio.prompt_clip
						check(prompt and prompt.resource_path=="res://assets/questions/"+q.id+".mp3" and prompt.get_length()>0,q.id+" prompt recording")
						check(app.audio.speaker.stream==prompt and app.audio.speaker.playing,q.id+" prompt plays on open")
					await frame(q.id)
					check(app.ui.targets.has("answer2"),"Three choices for "+q.id)
					page_is_clear(q.id)
					if q.id.begins_with("m4-link-"):
						check(q.choices[int(q.correct)]==["1/2","1/3","3/4"][k],q.id+" equivalent fraction")
					check(app.ui.targets.has("hear_question")==recorded,q.id+" prompt availability")
					var blend_path := "res://assets/blends/%s.mp3" % j.target_word()
					check(app.ui.targets.has("sound_out")==ResourceLoader.exists(blend_path),q.id+" blend availability")
					if app.audio.blend_clip:
						blends += 1
						app.action("sound_out")
						check(j.is_tiles() and app.audio.speaker.stream.resource_path==blend_path,q.id+" blend playback")
					if not j.target_word().is_empty():
						app.action("hear_word")
						var clip = app.audio.speaker.stream
						check(clip.resource_path.ends_with("/"+j.target_word()+".wav"),q.id+" target recording")
						check(range(3).all(func(i): return not j.can_read_answer(i)),q.id+" do not speak fragments or misspellings")
						words[j.target_word()] = true
					if j.is_tiles():
						check(j.word_for(correct)==q.target,q.id+" letters match")
						for i in 3:
							var word = j.word_for(i)
							key(KEY_1+i)
							words[word] = true
							check(app.audio.speaker.stream.resource_path.ends_with("/"+word+".wav"),word+" recording")
							check(j.task.preview==i and j.task.missed.is_empty() and j.data.solved==count,word+" free preview")
						var start = app.ui.targets["answer"+str(wrong)].get_center()
						mouse(start,true)
						mouse(Vector2(50,40),false)
						check(j.task.preview==2 and app.drag_slot==-1,q.id+" cancel a drag")
						mouse(start,true)
						mouse(start,false)
						await frame(q.id+"-try")
						check(j.task.preview==wrong,q.id+" click previews")
						var preview: Rect2 = app.ui.targets.hear_preview
						var picture: Rect2 = app.ui.targets[app.ui.picture_action()]
						var expected: String = blend_path if app.audio.blend_clip else "res://assets/words/"+q.target+".wav"
						check(not preview.intersects(picture),q.id+" separate picture and preview controls")
						mouse(picture.get_center(),true)
						check(app.audio.speaker.stream.resource_path==expected,q.id+" picture still plays the target")
						mouse(preview.get_center(),true)
						check(app.audio.speaker.stream.resource_path.ends_with("/"+j.word_for(wrong)+".wav"),q.id+" hear the word I made")
						check(j.task.preview==wrong and j.task.missed.is_empty(),q.id+" replays do not submit")
						key(KEY_ENTER)
						check(j.task.missed==[wrong] and j.task.preview==-1 and j.data.solved==count,q.id+" confirm retry")
						await frame(q.id+"-retry")
						check(not app.ui.targets.has("hear_preview"),q.id+" no stale preview after a miss")
						mouse(app.ui.targets["answer"+str(correct)].get_center(),true)
						mouse(app.ui.drop_zone().get_center(),false)
						check(j.task.preview==correct and j.data.solved==count,q.id+" drag previews")
						await frame(q.id+"-next")
						key(KEY_ENTER)
					else:
						check(app.ui.targets.has("model"),"Action on "+q.id)
						if cards:
							mouse(app.ui.targets.model.get_center(),true)
						else:
							key(KEY_B)
						check(j.task.step==1 and j.task.support=="Model" and j.task.missed.is_empty() and j.data.solved==count,q.id+" experiment")
						await frame(q.id+"-next")
						if subject=="speed" and app.ui.MODELS.Maths.action_label(q,1)!="Reset":
							var centre = app.ui.BOARD.get_center()
							mouse(centre,true)
							mouse(centre,false)
							check(j.task.step==2,q.id+" click picture")
							await frame(q.id+"-compare")
						if q.id=="m4-link-1":
							app.action("Hint")
							check(j.task.support=="Hint","Hint after picture")
							app.action("Example")
							check(j.task.support=="Example","Example after picture and hint")
						if cards:
							mouse(app.ui.targets["answer_picture"+str(wrong)].get_center(),true)
							check(j.task.preview == wrong and j.task.missed.is_empty(), q.id+" picture choice waits for Check")
							key(KEY_ENTER)
							await frame(q.id+"-retry")
							check(j.task.missed==[wrong] and not app.ui.targets.has("answer_picture"+str(wrong)),q.id+" disable both missed choices")
							mouse(app.ui.targets["answer_picture"+str(correct)].get_center(),true)
						else:
							key(KEY_1+correct)
						key(KEY_ENTER)
					check(app.state=="success" and j.data.solved==count+1,"One reward for "+q.id)
					if j.is_tiles():
						await frame(q.id+"-earned")
					if k<2:
						app.action("another")
			app.action("topic-1")
			check(not j.question.get("bonus",false),"Auto excludes extensions")
	check(seen.size()==198 and words.size()==21,"Complete visual and recorded bank")
	# Force a bonus to be the only unseen Y4 Maths topic in Auto.
	j.data.history = j.data.history.filter(func(row): return not row.id.begins_with("m4-percent-"))
	j.begin("speed")
	check(not j.question.get("bonus",false),"Bonus stays optional after regular practice")
	check(prompts==app.audio.prompt_texts.size(),"All prompt recordings reachable")
	# Replay the two misses on the opening array without first using the model.
	j.question = j.bank.filter(func(q): return q.id=="m3-array-1")[0]
	j.task = {"order":[0,1,2],"missed":[],"support":"Solo","preview":-1,"step":0,"show":""}
	app.open_puzzle()
	key(KEY_1)
	key(KEY_ENTER)
	check(j.task.show=="Hint" and j.task.step==0,"First miss keeps the array available")
	key(KEY_3)
	key(KEY_ENTER)
	await frame("array-retry")
	check(j.task.show=="Example" and j.task.step==1 and j.task.support=="Retry","Two misses open the running row totals")
	check(j.clue().contains("4, 8, 12, 16"),"The example counts the rows on screen")
	key(KEY_B)
	key(KEY_B)
	check(j.task.step == 0, "Reset returns to the opening array")
	app.action("Example")
	check(j.task.step == 1, "After Reset an example restores the row totals")
	key(KEY_B)
	check(j.task.step == 2, "The same array can still be compared by column")
	app.action("Example")
	check(j.task.step == 1, "Asking for a row example leaves the column view")
	j.task = {"order":[0,1,2],"missed":[],"support":"Solo","preview":-1,"step":0,"show":""}
	key(KEY_B)
	key(KEY_B)
	key(KEY_1)
	key(KEY_ENTER)
	check(j.task.step == 2 and j.task.show == "Hint", "A hint leaves the chosen grouping in place")
	key(KEY_3)
	key(KEY_ENTER)
	check(j.task.step == 1 and j.task.show == "Example", "Two misses restore rows before counting in fours")
	voices()
	await narration_controls()
	app.action("muted")
	for sound in app.audio.mixer:
		sound.stop()
	await create_timer(0.2).timeout
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(Journal.save_path)
	print("Skybolt classroom: %d puzzles, %d prompts, %d blends, %d words, %d checks, %d failures." % [seen.size(),prompts,blends,words.size(),checks,errors])
	quit(1 if errors else 0)
