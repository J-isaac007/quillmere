extends RefCounted

const Document = preload("res://document.gd")
const Stamp = preload("res://stamp.gd")
const TYPES := ["All objects","Symbols","Trees","Mountains & hills","Labels","Paths","Rivers"]
enum Mode { REPLACE, ADD, SUBTRACT }
var ids: Array = []
var clipboard: Array = []
var paste_count := 0
var filter := 0
var lasso := false
var outline := PackedVector2Array()
var mode := Mode.REPLACE
var click_hit := -1

func matches(it: Dictionary) -> bool:
	return matches_type(it,filter)

static func matches_type(it: Dictionary, kind: int) -> bool:
	match kind:
		1: return it.layer=="symbols"
		2: return it.layer=="symbols" and it.id in [8,9,10,11]
		3: return it.layer=="symbols" and it.id in [4,5,6]
		4: return it.layer=="labels"
		5: return it.layer=="paths"
		6: return it.layer=="rivers"
	return true

func reset(idx := -1):
	ids = [idx] if idx>=0 else []
	outline.clear()

func combine(doc: Dictionary, hits: Array, operation: Mode):
	var result := {}
	if operation!=Mode.REPLACE:
		for idx in ids:
			result[idx] = true
	var layers := Document.Layers.new(doc)
	var groups := {}
	for idx in hits:
		var item: Dictionary = doc.items[idx]
		if item.has("edit_group"):
			groups[item.edit_group] = true
	if not groups.is_empty():
		for i in doc.items.size():
			var it: Dictionary = doc.items[i]
			if groups.has(it.get("edit_group")) and layers.editable(Document.Layers.owner(it)) and matches(it):
				hits.append(i)
	for idx in hits:
		if operation==Mode.SUBTRACT:
			result.erase(idx)
		else:
			result[idx] = true
	ids = result.keys()
	ids.sort()

func all_visible(doc: Dictionary, within_ids = null):
	var layers := Document.Layers.new(doc)
	ids.clear()
	for i in doc.items.size():
		var it: Dictionary = doc.items[i]
		if within_ids!=null and not within_ids.has(it.object_id): continue
		if layers.editable(Document.Layers.owner(it)) and matches(it):
			ids.append(i)

func trace(p: Vector2, step: float):
	if lasso:
		if p.distance_to(outline[-1])>=step:
			outline.append(p)
	else:
		outline.resize(2)
		outline[1] = p

func polygon() -> PackedVector2Array:
	if lasso or outline.size()<2:
		return outline
	var a := outline[0]
	var b := outline[1]
	return PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)])

static func bounds(points: PackedVector2Array) -> Rect2:
	var rect := Rect2(points[0],Vector2.ZERO)
	for p in points:
		rect = rect.expand(p)
	return rect

# Select stamps and names by anchor, routes by the same smoothed centerline as the map.
static func crosses(path: PackedVector2Array, poly: PackedVector2Array, area: Rect2) -> bool:
	if not bounds(path).intersects(area,true):
		return false
	if Geometry2D.is_point_in_polygon(path[0],poly):
		return true
	for i in range(1,path.size()):
		if not area.intersects(Rect2(path[i-1],path[i]-path[i-1]).abs(),true):
			continue
		for j in poly.size():
			if Geometry2D.segment_intersects_segment(path[i-1],path[i],poly[j-1],poly[j])!=null:
				return true
	return false

func resolve(doc: Dictionary, threshold: float):
	var layers := Document.Layers.new(doc)
	var poly := polygon()
	var area := bounds(poly)
	var hits := []
	if poly.size()<3 or area.size.x<threshold or area.size.y<threshold:
		if click_hit>=0:
			hits.append(click_hit)
	else:
		for i in doc.items.size():
			var it: Dictionary = doc.items[i]
			if not layers.editable(Document.Layers.owner(it)) or not matches(it):
				continue
			if it.has("points"):
				if crosses(Document.line(it),poly,area):
					hits.append(i)
			else:
				var p := Stamp.anchor(it)
				if area.grow(0.01).has_point(p) and Geometry2D.is_point_in_polygon(p,poly):
					hits.append(i)
	combine(doc,hits,mode)
	outline.clear()

static func extents(it: Dictionary) -> Rect2:
	if not it.has("points"):
		return Rect2(Stamp.anchor(it),Vector2.ZERO)
	var rect := Rect2(Vector2(it.points[0],it.points[1]),Vector2.ZERO)
	for i in range(2,it.points.size(),2):
		rect = rect.expand(Vector2(it.points[i],it.points[i+1]))
	return rect

func region(items: Array) -> Rect2:
	var rect := extents(items[ids[0]])
	for idx in ids:
		rect = rect.merge(extents(items[idx]))
	return rect

static func translate(item: Dictionary, source: Dictionary, delta: Vector2):
	if source.has("points"):
		for i in range(0,source.points.size(),2):
			item.points[i] = source.points[i]+delta.x
			item.points[i+1] = source.points[i+1]+delta.y
	else:
		item.x = source.x+delta.x
		item.y = source.y+delta.y

func move(items: Array, originals: Array, delta: Vector2):
	# One clamp for the whole set keeps its shape intact at the page edge.
	var rect := region(originals)
	delta = delta.clamp((-rect.position).min(Vector2.ZERO),(Document.PAGE.end-rect.end).max(Vector2.ZERO))
	for idx in ids:
		translate(items[idx],originals[idx],delta)

func copies(items: Array) -> Array:
	var result := []
	for idx in ids:
		result.append(items[idx].duplicate(true))
	return result

func copy(items: Array):
	clipboard = copies(items)
	paste_count = 0

static func next_group(items: Array) -> int:
	var next := 1
	for it in items:
		next = maxi(next,int(it.get("edit_group",0))+1)
	return next

func insert(doc: Dictionary, source: Array, offset: int):
	var first: int = doc.items.size()
	var group := next_group(doc.items)
	var groups := {}
	for old in source:
		var it: Dictionary = old.duplicate(true)
		# Copies are independent artwork, even when copied across documents.
		it.object_id = Document.Generation.new_id()
		if it.has("edit_group"):
			if not groups.has(it.edit_group):
				groups[it.edit_group] = group
				group += 1
			it.edit_group = groups[it.edit_group]
		doc.items.append(it)
	ids = range(first,doc.items.size())
	var rect := region(doc.items)
	var shift := Vector2.ONE*offset
	if rect.end.x+offset>Document.PAGE.end.x: shift.x *= -1
	if rect.end.y+offset>Document.PAGE.end.y: shift.y *= -1
	move(doc.items,doc.items,shift)

func reorder(doc: Dictionary, front: bool):
	var stack := Document.Layers.new(doc)
	var moving := []
	var fixed := []
	var chosen := {}
	for idx in ids:
		chosen[idx] = true
	for i in doc.items.size():
		if chosen.has(i):
			var item: Dictionary = doc.items[i]
			if item.layer=="symbols" and stack.auto_depth(Document.Layers.owner(item)):
				item.stamp_depth = "front" if front else "back"
			moving.append(item)
		else:
			fixed.append(doc.items[i])
	doc.items = fixed+moving if front else moving+fixed
	var first := fixed.size() if front else 0
	ids = range(first,first+moving.size())

func align(items: Array, axis: int):
	var center := region(items).get_center()
	for idx in ids:
		var item: Dictionary = items[idx]
		var shift := Vector2.ZERO
		shift[axis] = center[axis]-extents(item).get_center()[axis]
		translate(item,item,shift)

func transform_set(items: Array, scale: float, degrees: float, mirror: bool):
	var center := region(items).get_center()
	var basis := Transform2D(deg_to_rad(degrees),Vector2.ZERO)
	basis.x *= -scale if mirror else scale
	basis.y *= scale
	for idx in ids:
		var item: Dictionary = items[idx]
		if item.has("points"):
			if scale!=1.0: item.size = clampf(item.size*scale,1,340)
			for i in range(0,item.points.size(),2):
				var p := Vector2(item.points[i],item.points[i+1])
				var moved := center + basis*(p-center)
				item.points[i] = moved.x
				item.points[i+1] = moved.y
		else:
			var pos := center + basis*(Stamp.anchor(item)-center)
			if degrees!=0 or mirror:
				var key := "angle" if item.layer=="labels" else "stamp_angle"
				var angle := float(item.get(key,0))
				item[key] = wrapf(degrees+(-angle if mirror else angle),-180,180)
				if mirror and item.layer=="symbols":
					item.stamp_flip = not item.get("stamp_flip",false)
			if scale!=1.0: item.size = clampf(item.size*scale,1,340)
			Stamp.place(item,pos)

# Edit a candidate snapshot. The caller commits only after project validation.
func edit(doc: Dictionary, action: String, delta := Vector2.ZERO):
	var items: Array = doc.items
	match action:
		"delete":
			var keep := []
			var cursor := 0
			for i in items.size():
				if cursor<ids.size() and ids[cursor]==i:
					cursor += 1
				else:
					keep.append(items[i])
			doc.items = keep
			reset()
		"duplicate": insert(doc,copies(items),24)
		"paste": insert(doc,clipboard,24*(paste_count+1))
		"move": move(items,items,delta)
		"front","back": reorder(doc,action=="front")
		"auto_depth":
			for idx in ids: items[idx].erase("stamp_depth")
		"center","base":
			for idx in ids:
				var item: Dictionary = items[idx]
				if item.layer!="symbols": continue
				if action=="base": item.stamp_anchor = "base"
				else: item.erase("stamp_anchor")
		"row","column": align(items,1 if action=="row" else 0)
		"larger","smaller": transform_set(items,1.1 if action=="larger" else 1.0/1.1,0,false)
		"left","right": transform_set(items,1,-15 if action=="left" else 15,false)
		"mirror": transform_set(items,1,0,true)
		"group":
			var group := next_group(items)
			for idx in ids:
				items[idx].edit_group = group
		"ungroup":
			for idx in ids:
				items[idx].erase("edit_group")
