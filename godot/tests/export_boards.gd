extends SceneTree
## Run with a display and -- --out=/absolute/path. Export only the model,
## without starting the game, reading a profile or creating a save.
const Overlay = preload("res://overlay.gd")
const BANKS := ["res://assets/visuals.json", "res://assets/bank.json"]
var _folder := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_folder = arg.trim_prefix("--out=")
	if DisplayServer.get_name() == "headless" or not _folder.is_absolute_path():
		_fail("Use a graphical display and pass -- --out=/absolute/path")
	elif DirAccess.make_dir_recursive_absolute(_folder) != OK:
		_fail("Cannot create " + _folder)
	else:
		call_deferred("_export")


func _fail(reason: String) -> void:
	printerr(reason)
	quit(1)


func _export() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(Overlay.BOARD.size)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var board := Board.new()
	board.g = {"drag_slot": -1}
	viewport.add_child(board)
	var index := {}
	var count := 0
	for path in BANKS:
		var questions: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not questions is Array or questions.is_empty():
			_fail("Invalid question bank " + path)
			return
		for q: Dictionary in questions:
			var id: String = q.id
			if not id.is_valid_filename() or index.has(id) or not Overlay.MODELS.has(q.subject):
				_fail("Invalid or duplicate question " + id)
				return
			var frames := _frames(q)
			if frames.is_empty():
				_fail("Model has no action cycle for " + id)
				return
			index[id] = frames
			board.question = q
			var last := PackedByteArray()
			for i in frames.size():
				board.step = i
				board.queue_redraw()
				await process_frame
				await RenderingServer.frame_post_draw
				var image := viewport.get_texture().get_image()
				var name := "%s-%d.webp" % [id,i]
				if image == null or image.get_size() != viewport.size or image.get_data() == last:
					_fail("Missing or repeated frame " + name)
					return
				last = image.get_data()
				if image.save_webp(_folder.path_join(name),false) != OK:
					_fail("Failed to save " + name)
					return
				frames[i].image = name
				count += 1
	var file := FileAccess.open(_folder.path_join("index.json"),FileAccess.WRITE)
	if not file or not file.store_string(JSON.stringify(index,"  ") + "\n"):
		_fail("Failed to write the board index")
		return
	file.close()
	print("Exported %d boards for %d questions to %s" % [count,index.size(),_folder])
	quit()


func _frames(q: Dictionary) -> Array[Dictionary]:
	var frames: Array[Dictionary] = []
	if q.has("tiles"):
		# Blank board, then one preview per choice in authored order.
		for i in q.choices.size()+1:
			frames.append({})
		return frames
	# Stop when the opening action returns. Include the reset button on
	# the final distinct board so the host can cycle back to frame zero.
	var model = Overlay.MODELS[q.subject]
	for i in 12:
		var label: String = model.action_label(q,i)
		if i > 0 and label == frames[0].action:
			return frames
		frames.append({"action":label})
	return []


class Board:
	extends "res://interface.gd"
	var question: Dictionary
	var step := 0
	var task := {"order":[0,1,2],"preview":-1}

	func word_for(slot: int) -> String:
		return "".join(question.tiles).replace("_",question.choices[slot])

	func _draw() -> void:
		if question.is_empty():
			return
		slab(Rect2(Vector2.ZERO,Overlay.BOARD.size),Color("fffefa"),22)
		if question.has("tiles"):
			task.preview = step-1
			Overlay.Tiles.render(self,self)
		else:
			Overlay.MODELS[question.subject].render(self,question,step)
