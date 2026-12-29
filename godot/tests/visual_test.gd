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

func exercise():
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_process(false)
	app.action("music")
	var j = app.journal
	app.classroom()
	var seen := {}
	var words := {}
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
					j.task.order = [0,1,2]
					var correct := int(q.correct)
					var wrong := (correct+1)%3
					var count: int = j.data.solved
					await frame(q.id)
					check(app.ui.targets.has("answer2"),"Three choices for "+q.id)
					if q.id.begins_with("m4-link-"):
						check(not j.narration().contains("/"),q.id+" speak the fractions")
						check(q.choices[int(q.correct)]==["1/2","1/3","3/4"][k],q.id+" equivalent fraction")
					if not j.target_word().is_empty():
						var clip = app.audio.speaker.stream
						check(clip.resource_path.ends_with("/"+j.target_word()+".wav"),q.id+" target recording")
						check(j.reading_parts().size()==1,q.id+" do not speak fragments or misspellings")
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
						app.action("hear_word")
						app.action("hear_mine")
						key(KEY_ENTER)
						check(j.task.missed==[wrong] and j.task.preview==-1 and j.data.solved==count,q.id+" confirm retry")
						await frame(q.id+"-retry")
						mouse(app.ui.targets["answer"+str(correct)].get_center(),true)
						mouse(app.ui.drop_zone().get_center(),false)
						check(j.task.preview==correct and j.data.solved==count,q.id+" drag previews")
						await frame(q.id+"-next")
						key(KEY_ENTER)
					else:
						check(app.ui.targets.has("model"),"Action on "+q.id)
						key(KEY_B)
						check(j.task.step==1 and j.task.support=="Model" and j.task.missed.is_empty() and j.data.solved==count,q.id+" experiment")
						await frame(q.id+"-next")
						if subject=="speed" and app.ui.MODELS.Maths.action_label(q,1)!="Start the model again":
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
						key(KEY_1+correct)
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
	app.action("muted")
	for sound in app.audio.mixer:
		sound.stop()
	await create_timer(0.2).timeout
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(Journal.save_path)
	print("Skybolt visual classroom: %d puzzles, %d recordings, %d checks, %d failures." % [seen.size(),words.size(),checks,errors])
	quit(1 if errors else 0)
