extends RefCounted

# Keep x and y at the artwork center so old maps and older readers retain
# the exact drawing position. The anchor is the pivot for editing and depth.
const BUILDINGS := [0,1,2,3,13,15]
const CELLS = [
	Rect2(0,0,310,326),Rect2(313,88,312,249),Rect2(690,0,212,333),Rect2(947,72,307,263),
	Rect2(0,349,311,239),Rect2(313,344,312,257),Rect2(626,400,318,172),Rect2(945,380,309,217),
	Rect2(0,630,312,278),Rect2(360,621,219,299),Rect2(622,634,315,274),Rect2(939,627,315,289),
	Rect2(4,942,307,312),Rect2(318,923,301,331),Rect2(624,1050,322,182),Rect2(955,925,299,329)
]

static func dimensions(it: Dictionary) -> Vector2:
	var dims: Vector2 = CELLS[int(it.id)].size
	return dims*(float(it.size)/maxf(dims.x,dims.y))

static func offset(it: Dictionary) -> Vector2:
	if it.get("stamp_anchor","center")=="base":
		return Vector2(0,dimensions(it).y*0.5).rotated(deg_to_rad(it.get("stamp_angle",0)))
	return Vector2.ZERO

static func anchor(it: Dictionary) -> Vector2:
	return Vector2(it.x,it.y)+offset(it)

static func place(it: Dictionary, position: Vector2):
	var center := position-offset(it)
	it.x = center.x
	it.y = center.y

static func make(id: int, position: Vector2, size: float, mode: String) -> Dictionary:
	var item := {"layer":"symbols","id":id,"size":size,"name":"","note":""}
	if mode=="base" or (mode=="auto" and id in BUILDINGS):
		item.stamp_anchor = "base"
	place(item,position)
	return item

# Reorder only stamp slots. Routes in a mixed layer keep their places.
# Always use document indices as the final key, including preview indices.
static func sort_depth(indices: Array, items: Array):
	var slots := []
	var stamps := []
	var heights := {}
	for slot in indices.size():
		var idx: int = indices[slot]
		var item: Dictionary = items[idx]
		if item.layer!="symbols": continue
		slots.append(slot)
		stamps.append(idx)
		match item.get("stamp_depth","auto"):
			"back": heights[idx] = -INF
			"front": heights[idx] = INF
			_: heights[idx] = anchor(item).y
	stamps.sort_custom(func(a,b): return heights[a]<heights[b] if heights[a]!=heights[b] else a<b)
	for i in stamps.size(): indices[slots[i]] = stamps[i]
