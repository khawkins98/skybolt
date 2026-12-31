extends RefCounted

## Each grapheme gets one box, including sh, oa and igh. The illustrated diorama
## is always the target. The text below changes as the player tests a sound.
const TILES_ART = preload("res://assets/tiles.webp")
const TILE_SLOT := {"ship": 0, "hat": 1, "bug": 2, "boat": 3, "light": 4, "shop": 5}
const INK := Color("102b58")
const SKY := Color("d3f0ff")
const TEAL := Color("087f82")

static func box(index: int) -> Rect2:
	return Rect2(95+147*index,202,136,85)

static func render(u, j, listen_buttons := false) -> void:
	var q = j.question
	var slot: int = j.task.preview
	u.slab(Rect2(19, 12, 582, 178), Color("112f62") if q.target == "light" else SKY, 18)
	var idx: int = int(TILE_SLOT.get(q.target, 0))
	var src := Rect2(float(idx % 2) * 512.0, float(floori(float(idx) / 2.0)) * 288.0, 512.0, 288.0)
	var photo_x := 30 if listen_buttons else 156
	u.slab(Rect2(photo_x, 13, 308, 176), INK, 16)
	u.draw_texture_rect_region(TILES_ART, Rect2(photo_x+3, 16, 302, 170), src)
	for i in q.tiles.size():
		var r := box(i)
		var gap: bool = q.tiles[i]=="_"
		var letters: String = q.tiles[i]
		var fill := Color("edf4ff")
		if gap:
			letters = "?" if slot<0 else q.choices[j.task.order[slot]]
			fill = Color("fff1a7") if slot<0 else Color("b0f4e3")
			if u.g.drag_slot>=0 and u.drop_zone().grow(20).has_point(u.g.drag_at):
				fill = u.CYAN
		u.slab(r,fill,17,TEAL if gap else Color("a6c5e9"),5 if gap else 3)
		u.txt(letters,r.position.x+5,r.position.y-2,r.size.x-10,r.size.y,56,INK,u.BODY,1,false)
	if slot<0:
		u.txt("One sound in each box",24,293,572,48,25,INK,u.TITLE,1,false)
	else:
		u.txt(j.word_for(slot),24,289,316 if listen_buttons else 572,55,37,TEAL,u.BODY,1,false)
