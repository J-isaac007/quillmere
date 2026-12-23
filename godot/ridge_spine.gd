extends RefCounted

# Each handle remembers where it came from on the saved ridge. Dragging one
# bend moves its neighboring stations without redistributing distant peaks.
var source := Curve2D.new()
var handles := PackedVector2Array()
var offsets := []
var dragged := -1
var edited := false
var start := Vector2.ZERO

func _init(group: Dictionary):
	var path: Array = group.get("spine",group.stroke)
	var length := 0.0
	var last := Vector2.ZERO
	for i in range(0,path.size(),2):
		var p := Vector2(path[i],path[i+1])
		source.add_point(p)
		if i>0: length += last.distance_to(p)
		last = p
		# Freehand samples can be a few pixels apart. Thin the handles on
		# first edit, while keeping every explicitly placed control point.
		if not group.has("spine") and not handles.is_empty() and i+2<path.size():
			if handles[-1].distance_to(p)<36: continue
		handles.append(p)
		offsets.append(length)

func flat() -> Array:
	var result := []
	for p in handles: result.append_array([p.x,p.y])
	return result

func project(p: Vector2) -> Vector2:
	if not edited: return source.get_closest_point(p)
	var distance := source.get_closest_offset(p)
	for i in range(1,handles.size()):
		if distance<=offsets[i]:
			var span: float = offsets[i]-offsets[i-1]
			if span<=0: return handles[i]
			return handles[i-1].lerp(handles[i],(distance-offsets[i-1])/span)
	return handles[-1]

func displacement(p: Vector2) -> Vector2:
	return project(p)-source.get_closest_point(p) if edited else Vector2.ZERO

func begin(p: Vector2, hit: float, insert: bool, remove: bool) -> bool:
	var nearest := -1
	var limit := hit
	for i in handles.size():
		var d := handles[i].distance_to(p)
		if d<=limit:
			limit = d
			nearest = i
	if nearest>=0:
		if remove:
			if handles.size()<=2: return false
			handles.remove_at(nearest)
			offsets.remove_at(nearest)
			offsets[0] = 0.0
			offsets[-1] = source.get_baked_length()
			edited = true
			return true
		dragged = nearest
		start = handles[nearest]
	elif insert and not remove:
		var at := -1
		var offset := 0.0
		for i in range(1,handles.size()):
			var a := handles[i-1]
			var b := handles[i]
			if a==b: continue
			var q := Geometry2D.get_closest_point_to_segment(p,a,b)
			if p.distance_to(q)>limit: continue
			limit = p.distance_to(q)
			at = i
			offset = lerpf(offsets[i-1],offsets[i],a.distance_to(q)/a.distance_to(b))
		if at>=0:
			handles.insert(at,p)
			offsets.insert(at,offset)
			dragged = at
			start = p
			edited = true
			return true
	return false

func finish() -> bool:
	if dragged<0: return false
	var idx := dragged
	dragged = -1
	if handles[idx]==start: return false
	for neighbor in [idx-1,idx+1]:
		if neighbor>=0 and neighbor<handles.size() and handles[neighbor].distance_to(handles[idx])<5:
			handles[idx] = start
			return false
	edited = true
	return true

func draw(canvas: Node2D, pen: float):
	canvas.draw_polyline(handles,Color("283340"),pen*3,true)
	canvas.draw_polyline(handles,Color("ffda8e"),pen*1.4,true)
	for i in handles.size():
		var radius := pen*(4.2 if i==dragged else 3.3)
		canvas.draw_circle(handles[i],radius+pen,Color("283340"),true,-1,true)
		canvas.draw_circle(handles[i],radius,Color("ffbd5e") if i==dragged else Color("fff2d7"),true,-1,true)
