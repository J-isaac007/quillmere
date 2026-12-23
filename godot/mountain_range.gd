extends RefCounted

const Document = preload("res://document.gd")
const Drainage = preload("res://drainage.gd")
const MAX_STATIONS := 96
enum Scope { ALL, KEEP_RIDGE, FOOTHILLS, FORESTS }

var groups := {"Peaks":[],"Foothills":[],"Rivers":[],"Forests":[],"Passes":[]}
var model: Document
var random := RandomNumberGenerator.new()
var ridge := Curve2D.new()
var stations: Array[Dictionary] = []
var peak_size: float
var ridge_seed: int
var variations := []

static func symbol(id: int, p: Vector2, size: float) -> Dictionary:
	return {"layer":"symbols","id":id,"x":p.x,"y":p.y,"size":size,"name":"","note":""}

static func stroke(points: PackedVector2Array, layer: String, size: float) -> Dictionary:
	var flat := []
	for p in points:
		flat.append_array([p.x,p.y])
	return {"layer":layer,"points":flat,"size":size,"style":"trail" if layer=="paths" else "river"}

func items(enabled: Dictionary) -> Array:
	# Keep line stacking stable when a reroll changes the number of symbols.
	# Sorting paths and rivers together with symbols gives every line the same
	# depth, and Godot's unstable sort can then move unchanged lines.
	var selected := []
	for key in ["Rivers","Passes"]:
		if enabled.get(key,true):
			selected.append_array(groups[key])
	var symbols: Array = groups.Peaks.duplicate()
	for key in ["Foothills","Forests"]:
		if enabled.get(key,true):
			symbols.append_array(groups[key])
	# The far side of a mountain is behind it, the near side is in front.
	symbols.sort_custom(func(a,b): return a.y < b.y if a.y != b.y else a.x < b.x)
	selected.append_array(symbols)
	return selected

func generate(doc: Document, stroke_points: Array, size: float, variation: int, labels: Array[Rect2]):
	model = doc
	peak_size = size
	ridge_seed = variation
	variations.clear()
	random.seed = variation
	ridge.clear_points()
	stations.clear()
	for group in groups.values():
		group.clear()
	for i in range(0,stroke_points.size(),2):
		ridge.add_point(Vector2(stroke_points[i],stroke_points[i+1]))
	var length := ridge.get_baked_length()
	if length < 12:
		return
	model.prepare_forest(labels)
	var count := clampi(roundi(length / (size*0.56))+1,2,MAX_STATIONS)
	var phase := random.randf_range(0,TAU)
	for i in count:
		var t := float(i)/(count-1)
		var distance := length*t
		var tangent := ridge.sample_baked(maxf(0,distance-size*0.33)).direction_to(
			ridge.sample_baked(minf(length,distance+size*0.33)))
		if tangent.is_zero_approx():
			continue
		var normal := tangent.orthogonal()
		var pos := ridge.sample_baked(distance) + normal*random.randf_range(-0.085,0.085)*size
		# Taper the ends and vary heights in clusters along the hand-drawn spine.
		var height := (0.74 + 0.22*sin(PI*t) + 0.16*sin(i*1.24+phase) + random.randf_range(-0.09,0.09))*size
		if not model.free_ground(pos,height*0.34):
			height *= 0.66
		if height < 21 or not model.free_ground(pos,height*0.34):
			continue
		var too_close := false
		for previous in stations:
			if pos.distance_to(previous.p) < (height+previous.height)*0.18:
				too_close = true
				break
		if not too_close:
			stations.append({"p":pos,"normal":normal,"height":height,"index":i,"pass":false})
	if stations.is_empty():
		return
	plan_passes()
	for s in stations:
		if s.pass:
			continue
		var id := 4 if s.height > size*0.84 and random.randf()<0.72 else 5
		groups.Peaks.append(symbol(id,s.p,s.height))
		model.obstacles.append(Vector3(s.p.x,s.p.y,s.height*0.41))
	if groups.Peaks.is_empty():
		return
	plan_rivers(labels)
	plan_foothills()
	plan_forests()

# Create a separate proposal so the artist can switch back without recomputing it.
# Even excluded groups reserve space, as the artist may still switch them on.
func vary_from(original, scope: Scope, variation: int, labels: Array[Rect2]):
	assert(scope != Scope.ALL and original != self)
	model = original.model
	peak_size = original.peak_size
	ridge_seed = original.ridge_seed
	variations = original.variations.duplicate(true)
	variations.append({"scope":Document.Generation.SCOPES[scope],"seed":variation})
	ridge = original.ridge.duplicate()
	stations = original.stations.duplicate(true)
	groups = original.groups.duplicate(true)
	random.seed = variation
	model.prepare_forest(labels)
	for peak in groups.Peaks:
		model.obstacles.append(Vector3(peak.x,peak.y,peak.size*0.41))
	for path in groups.Passes:
		model.lines.append([Document.line(path),6.0])
	if scope == Scope.KEEP_RIDGE:
		groups.Rivers.clear()
		plan_rivers(labels)
	else:
		for river in groups.Rivers:
			model.lines.append([Document.line(river),river.size+3])
	if scope == Scope.FORESTS:
		for hill in groups.Foothills:
			model.obstacles.append(Vector3(hill.x,hill.y,hill.size*0.39))
	else:
		if scope == Scope.FOOTHILLS:
			for tree in groups.Forests:
				model.obstacles.append(Vector3(tree.x,tree.y,tree.size*0.24))
		groups.Foothills.clear()
		plan_foothills()
	if scope != Scope.FOOTHILLS:
		groups.Forests.clear()
		plan_forests()

func plan_passes():
	# Find low saddles with ground on both sides. The reserved gap prevents
	# later hills, trees or waterways from painting over the pass.
	var candidates: Array[Dictionary] = []
	for i in range(1,stations.size()-1):
		var s := stations[i]
		var left := stations[i-1]
		var right := stations[i+1]
		if right.index-left.index != 2 or left.p.distance_to(right.p) < peak_size*0.8:
			continue
		var normal: Vector2 = s.normal
		var route := PackedVector2Array()
		var clear := true
		for step in range(-5,6):
			var t := step/5.0
			var p: Vector2 = s.p + peak_size*(normal*t*1.1 + normal.orthogonal()*sin(t*PI*1.7)*0.09)
			if not model.free_ground(p,5):
				clear = false
				break
			route.append(p)
		if clear:
			var score: float = s.height - (left.height+right.height)*0.5
			candidates.append({"station":s,"route":route,"score":score})
	candidates.sort_custom(func(a,b): return a.score<b.score)
	var limit := mini(3, floori((stations.size()+3)/8.0))
	for option in candidates:
		if groups.Passes.size() >= limit:
			break
		var s: Dictionary = option.station
		var separate := true
		for chosen in stations:
			if chosen.pass and chosen.p.distance_to(s.p) < 4*peak_size:
				separate = false
		if not separate:
			continue
		s.pass = true
		var path := stroke(option.route,"paths",3)
		groups.Passes.append(path)
		model.lines.append([Document.line(path),6.0])

func plan_rivers(labels: Array[Rect2]):
	var drainage := Drainage.new()
	drainage.build(model,groups.Peaks,groups.Passes,labels)
	var high := stations.duplicate()
	high.sort_custom(func(a,b): return a.height>b.height)
	var max_streams := clampi(roundi(high.size()/5.0),1,4)
	var side := 1 if random.randf()<0.5 else -1
	for s in high:
		if groups.Rivers.size() >= max_streams:
			break
		if s.pass:
			continue
		for signum in [side,-side]:
			var outward: Vector2 = s.normal*signum
			var source: Vector2 = s.p + outward*s.height*0.49
			var unused := true
			for river in groups.Rivers:
				if source.distance_to(Vector2(river.points[0],river.points[1])) < 1.7*peak_size:
					unused = false
			if not unused:
				continue
			var path := drainage.to_outlet(drainage.follow(source,outward,random))
			if path.size() < 4:
				continue
			# Start beneath the peak's ink and emerge at its base.
			path.insert(0,s.p+outward*s.height*0.19)
			var river := stroke(path,"rivers",clampf(peak_size*0.052,2.4,6))
			groups.Rivers.append(river)
			var line := Document.line(river)
			model.lines.append([line,river.size+3])
			drainage.waterlines.append(line)
			side = -signum
			break

func plan_foothills():
	for s in stations:
		if s.pass:
			continue
		for side in [-1,1]:
			for trial in 3:
				var dir: Vector2 = s.normal.rotated(random.randf_range(-0.44,0.44))*side
				var p: Vector2 = s.p + dir*(s.height*0.45 + peak_size*random.randf_range(0.22,0.43))
				var size := peak_size*random.randf_range(0.36,0.62)
				if model.free_ground(p,size*0.4):
					groups.Foothills.append(symbol(6,p,size))
					model.obstacles.append(Vector3(p.x,p.y,size*0.39))
					break

func plan_forests():
	for s in stations:
		if s.pass:
			continue
		var side := -1 if random.randf()<0.5 else 1
		for direction in [side,-side]:
			var center: Vector2 = s.p + s.normal*direction*peak_size*random.randf_range(1.07,1.65)
			var before: int = groups.Forests.size()
			for attempt in 13:
				var p := center + Vector2.from_angle(random.randf()*TAU)*sqrt(random.randf())*peak_size*0.58
				var size := clampf(peak_size*random.randf_range(0.24,0.45),14,44)
				if not model.free_ground(p,size*0.46):
					continue
				var id := 8 if random.randf() < 0.72 else 9
				if p.distance_to(s.p) > peak_size*1.65:
					id = 10
				groups.Forests.append(symbol(id,p,size))
				model.obstacles.append(Vector3(p.x,p.y,size*0.24))
			if groups.Forests.size() > before:
				break
