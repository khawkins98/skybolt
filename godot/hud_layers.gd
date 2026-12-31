extends Control

## Pieces of the play HUD, each on its own canvas item. Godot keeps a finished
## drawing, so a piece costs next to nothing until one of its values changes.
##
## hud.gd asks for its pieces every frame, back to front, and the order of the
## calls is the drawing order. Pass numbers, text and colours to add(). Passing a
## runner or another live object would hide its changes. A piece that has to look
## at the game itself belongs in live(), which is drawn every frame.
class Piece extends "interface.gd":
	var paint: Callable
	var values: Array

	func _draw() -> void:
		draw_set_transform(margin)
		paint.callv([self] + values)

	# A page forgets its buttons before every drawing. A kept piece would lose them.
	func interact(id: String, _r: Rect2) -> bool:
		push_error("Draw the %s button on the page itself" % id)
		return false

var _used := 0
var _shown := 0

func _init() -> void:
	# The page draws its warning flash over every piece.
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()

func begin() -> void:
	_used = 0

func add(paint: Callable, values: Array = []) -> void:
	var piece := _next_piece()
	if not piece.visible or piece.paint != paint or piece.values != values:
		piece.paint = paint
		piece.values = values
		piece.queue_redraw()
		piece.show()

func live(paint: Callable) -> void:
	add(paint)
	(get_child(_used - 1) as Piece).queue_redraw()

func finish() -> void:
	for i in range(_used, _shown):
		get_child(i).hide()
	_shown = _used

func _next_piece() -> Piece:
	var page := get_parent()
	if _used == get_child_count():
		var fresh := Piece.new()
		fresh.setup(page.g)
		fresh.paints = page.paints
		add_child(fresh)
	var piece: Piece = get_child(_used)
	_used += 1
	if piece.margin != page.margin:
		piece.margin = page.margin
		piece.queue_redraw()
	return piece
