extends RefCounted

const Land = preload("res://land.gd")
const Layers = preload("res://layers.gd")
const Generation = preload("res://generation.gd")
const LAYERS = Layers.BUILTINS
const PAGE = Rect2(0, 0, 1400, 1050)
const HISTORY = 60
var land := Land.new()
var data: Dictionary
var undo: Array = []
var redo: Array = []
var last_backup := ""
# Session state travels with undo snapshots, never with the saved artwork.
# Replace this set on each new stroke so older snapshots keep their own IDs.
var last_stroke := {}

static func blank(title: String) -> Dictionary:
	return {"version":1, "name":title, "terrain":[], "items":[], "hidden":[], "compass":true, "layer_stack":Layers.defaults(true)}

static func valid_number(n, low: float, high: float) -> bool:
	return (typeof(n) in [TYPE_FLOAT, TYPE_INT]) and n >= low and n <= high

static func valid_string(s, limit: int) -> bool:
	return s is String and s.length() <= limit

static func valid_points(p) -> bool:
	if not p is Array or p.size() < 2 or p.size() % 2:
		return false
	for n in p:
		if not valid_number(n,-9999,9999):
			return false
	return true

static func valid(d) -> bool:
	if not d is Dictionary or d.get("version") != 1 or not valid_string(d.get("name"),60):
		return false
	if not d.get("compass") is bool or not d.get("hidden") is Array:
		return false
	if not d.get("terrain") is Array or not d.get("items") is Array or d.items.size() >= 50000:
		return false
	for key in d.hidden:
		if not key in LAYERS:
			return false
	if not Layers.valid(d):
		return false
	var work := 0.0
	for t in d.terrain:
		if not t is Dictionary or not valid_points(t.get("points")) or not t.get("erase") is bool:
			return false
		if not valid_number(t.get("seed"),0,4294967295) or not valid_number(t.get("size"),0,340):
			return false
		if t.size != 0 and t.size < 10:
			return false
		var p: Array = t.points
		for i in range(0,p.size(),2):
			work += 1 + Vector2(p[i]-p[i-2],p[i+1]-p[i-1]).length()
			if work >= 2000000:
				return false
	for it in d.items:
		if not it is Dictionary or not valid_number(it.get("size"),1,340):
			return false
		if it.has("edit_group") and (not valid_number(it.edit_group,1,2147483647) or int(it.edit_group)!=it.edit_group):
			return false
		if it.has("stamp_anchor") and (it.get("layer")!="symbols" or it.stamp_anchor not in ["center","base"]): return false
		if it.has("stamp_depth") and (it.get("layer")!="symbols" or it.stamp_depth not in ["front","back"]): return false
		if it.get("layer") in ["rivers","paths"]:
			if not valid_points(it.get("points")) or it.get("name","") != "":
				return false
			continue
		if not valid_number(it.get("x"),-9999,9999) or not valid_number(it.get("y"),-9999,9999):
			return false
		if not valid_string(it.get("name"),60) or not valid_string(it.get("note"),4000) or it.has("points"):
			return false
		if it.get("layer") == "symbols":
			if not valid_number(it.get("stamp_angle",0),-180,180) or not it.get("stamp_flip",false) is bool:
				return false
			if not valid_number(it.get("id"),0,15) or int(it.id) != it.id:
				return false
		elif it.get("layer") == "labels":
			if not valid_number(it.get("angle"),-180,180) or not it.get("style") in ["sea","region","italic","plain"]:
				return false
		else:
			return false
	return Generation.valid(d)

static func can_store(doc: Dictionary) -> bool:
	return valid(doc) and JSON.stringify(doc,"",false,true).to_utf8_buffer().size()<=12000000

static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f or f.get_length() > 12000000:
		return {}
	var text := f.get_as_text()
	var result = JSON.parse_string(text)
	if not valid(result):
		return {}
	# An unchanged legacy file resolves to the same IDs on every open,
	# even before the user first saves the upgraded map.
	if Generation.needs_ids(result):
		Generation.identify(result,text.sha256_text().left(24))
		if not Generation.valid(result): return {}
	return result

func backup_legacy(path: String) -> bool:
	if not FileAccess.file_exists(path): return true
	var old := FileAccess.open(path,FileAccess.READ)
	if not old: return false
	if old.get_length()>12000000: return false
	var doc = JSON.parse_string(old.get_as_text())
	old.close()
	if valid(doc) and not Generation.needs_ids(doc): return true
	var backup := path+".pre-ids.bak"
	var n := 1
	while FileAccess.file_exists(backup):
		backup = path+".pre-ids.%d.bak" % n
		n += 1
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(backup))!=OK:
		return false
	var checksum := FileAccess.get_sha256(path)
	if checksum.is_empty() or checksum!=FileAccess.get_sha256(backup): return false
	last_backup = backup
	return true

func save(path: String) -> bool:
	last_backup = ""
	Generation.identify(data)
	var content := JSON.stringify(data, "", false, true)
	if content.to_utf8_buffer().size() > 12000000 or not valid(data):
		return false
	var temp := path + ".writing"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(content)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok or FileAccess.get_file_as_string(temp)!=content or read(temp).is_empty():
		return false
	if not backup_legacy(path): return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path)) == OK

func replace(next: Dictionary):
	Generation.identify(next)
	data = next
	land.rebuild(data.terrain)

func remember_stroke(first: int):
	last_stroke = {}
	for i in range(first,data.items.size()):
		last_stroke[data.items[i].object_id] = true

func commit(before: Dictionary, replacing := false) -> bool:
	if before == data:
		return false
	Generation.identify(data)
	# A file opened over a related draft already carries its own edit history.
	# Differences between the two documents aren't manual changes to the new file.
	if not replacing:
		Generation.reconcile(data,before)
	undo.push_back({"data":before,"stroke":last_stroke})
	if undo.size() > HISTORY:
		undo.pop_front()
	redo.clear()
	return true

func history(back: bool) -> bool:
	var source := undo if back else redo
	if source.is_empty():
		return false
	var target := redo if back else undo
	target.append({"data":data,"stroke":last_stroke})
	var next: Dictionary = source.pop_back()
	if next.data.terrain != data.terrain:
		land.rebuild(next.data.terrain)
	data = next.data
	last_stroke = next.stroke
	return true

static func point(it: Dictionary) -> Vector2:
	return Vector2(it.x,it.y)

static func line(it: Dictionary) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(0,it.points.size(),2):
		points.append(Vector2(it.points[i],it.points[i+1]))
	# Use the same rounded route for inking, picking and intersection tests.
	if points.size() < 3 or not it.get("layer") in ["paths","rivers"]:
		return points
	var curve := PackedVector2Array([points[0]])
	for i in range(1,points.size()-1):
		var a := curve[-1]
		var b := points[i]
		var c := (points[i]+points[i+1])/2
		var steps := clampi(ceili((a.distance_to(b)+b.distance_to(c))/7),1,10)
		for n in steps:
			var t := float(n+1)/steps
			curve.append(a.lerp(b,t).lerp(b.lerp(c,t),t))
	curve.append(points[-1])
	return curve

static func near_line(p: Vector2, path: PackedVector2Array, distance: float) -> bool:
	for i in range(1,path.size()):
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,path[i-1],path[i])) < distance*distance:
			return true
	return false

func stamp(id: int, p: Vector2, size: float):
	data.items.append({"object_id":Generation.new_id(),"layer":"symbols","id":id,"x":p.x,"y":p.y,"size":size,"name":"","note":""})

func add_bridges(road: Dictionary) -> int:
	var route := line(road)
	var crossings: Array[Vector2] = []
	var existing: Array[Vector2] = []
	for it in data.items:
		if it.layer == "symbols" and it.id == 14:
			existing.append(point(it))
		if it.layer != "rivers":
			continue
		var river := line(it)
		for i in range(1,route.size()):
			for j in range(1,river.size()):
				var crossing = Geometry2D.segment_intersects_segment(route[i-1],route[i],river[j-1],river[j])
				if crossing != null and PAGE.has_point(crossing):
					crossings.append(crossing)
	var added := 0
	for crossing in crossings:
		var clear := true
		for bridge in existing:
			if crossing.distance_to(bridge) < 32:
				clear = false
				break
		if clear:
			stamp(14,crossing,clampf(road.size * 9,38,66))
			existing.append(crossing)
			added += 1
	if added:
		data.hidden.erase("symbols")
	return added

# Cache obstacles once per stroke. Subsequent dabs check the new trees too.
var lines: Array = []
var obstacles: Array[Vector3] = []
var names: Array[Rect2] = []
var clearance := {}

func prepare_forest(label_bounds: Array[Rect2], slots = null):
	lines.clear()
	obstacles.clear()
	names = label_bounds
	for it in data.items:
		if it.layer in ["paths","rivers"]:
			if slots!=null: slots[it.object_id] = lines.size()
			lines.append([line(it),it.size * 0.5 + 3.0])
		elif it.layer == "symbols":
			if slots!=null: slots[it.object_id] = obstacles.size()
			obstacles.append(Vector3(it.x,it.y,it.size * (0.2 if it.id in [8,9,10,11] else 0.53)))

func free_ground(p: Vector2, r: float) -> bool:
	if not land.contains(p):
		return false
	for dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		if not land.contains(p+dir*r): return false
	if clearance.has("shore"):
		for i in 8:
			var dir := Vector2.from_angle(i*TAU/8.0)
			for step in range(0,ceili(clearance.shore),4):
				if not land.contains(p+dir*(r+clearance.shore-step)): return false
	for region in names:
		if region.grow(r+clearance.get("labels",0)).has_point(p):
			return false
	var gap: float = r+clearance.get("symbols",0)
	for ob in obstacles:
		if p.distance_squared_to(Vector2(ob.x,ob.y)) < pow(gap+ob.z,2):
			return false
	for route in lines:
		if near_line(p,route[0],route[1]+r+clearance.get("routes",0)):
			return false
	return true

func tree_candidate(center: Vector2, radius: float, kind: int, rng: RandomNumberGenerator) -> Array:
	var offset := Vector2.from_angle(rng.randf()*TAU) * sqrt(rng.randf()) * radius
	var p := center + offset
	var size := rng.randf_range(24,44) * (1.0-0.22*offset.length()/radius)
	if not free_ground(p,size*0.43):
		return []
	var tree := 8 if kind == 1 else 10
	if kind == 0:
		tree = 8 if rng.randf() < 0.56 else 10
	if tree == 8 and rng.randf() < 0.35:
		tree = 9
	return [tree,p,size]

func plant(center: Vector2, radius: float, density: float, kind: int, rng: RandomNumberGenerator) -> int:
	var planted: Array = []
	var count := ceili(PI * radius * radius * density / 600.0)
	for i in count:
		var tree := tree_candidate(center,radius,kind,rng)
		if not tree.is_empty():
			obstacles.append(Vector3(tree[1].x,tree[1].y,tree[2]*0.2))
			planted.append(tree)
	planted.sort_custom(func(a,b): return a[1].y < b[1].y)
	for t in planted:
		stamp(t[0],t[1],t[2])
	return planted.size()
