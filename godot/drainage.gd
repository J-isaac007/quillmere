extends RefCounted

# A coarse drainage field. Flood inland from real water and sheet boundaries.
# Every downstream step must reduce the distance by one, preventing loops.
const Document = preload("res://document.gd")
const CELL := 14
const GRID := Rect2i(0,0,100,75)
const NEIGHBORS := [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT,
	Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]
var model: Document
var levels := {}
var exits := {}
var blocked := {}
var waterlines: Array[PackedVector2Array] = []

static func cell(p: Vector2) -> Vector2i:
	return Vector2i((p / CELL).floor())

static func center(q: Vector2i) -> Vector2:
	return (Vector2(q) + Vector2(0.5,0.5)) * CELL

func block(rect: Rect2):
	var a := cell(rect.position).max(Vector2i.ZERO)
	var b := cell(rect.end).min(GRID.end-Vector2i.ONE)
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			blocked[Vector2i(x,y)] = true

func build(doc: Document, peaks: Array, passes: Array, labels: Array[Rect2]):
	model = doc
	for it in doc.data.items:
		if it.layer == "symbols" and not it.id in [8,9,10,11,14]:
			var dim := Vector2.ONE * float(it.size) * 0.8
			block(Rect2(Document.point(it)-dim/2,dim))
		elif it.layer == "rivers":
			waterlines.append(Document.line(it))
	for rect in labels:
		block(rect)
	for peak in peaks:
		var dim := Vector2.ONE * float(peak.size) * 0.62
		block(Rect2(Document.point(peak)-dim/2,dim))
	for path in passes:
		for p in Document.line(path):
			blocked[cell(p)] = true
	var queue: Array[Vector2i] = []
	for y in GRID.size.y:
		for x in GRID.size.x:
			var q := Vector2i(x,y)
			if blocked.has(q):
				continue
			var p := center(q)
			if not doc.land.contains(p):
				exits[q] = p
			elif x == 0 or y == 0 or x == GRID.end.x-1 or y == GRID.end.y-1:
				if x == 0 or x == GRID.end.x-1:
					p.x = 0 if x == 0 else Document.PAGE.end.x
				if y == 0 or y == GRID.end.y-1:
					p.y = 0 if y == 0 else Document.PAGE.end.y
				exits[q] = p
	for river in waterlines:
		for i in range(1,river.size()):
			var samples := maxi(1,ceili(river[i-1].distance_to(river[i]) / 5.0))
			for j in samples+1:
				var p := river[i-1].lerp(river[i],float(j)/samples)
				var q := cell(p)
				if GRID.has_point(q) and not blocked.has(q):
					exits[q] = p
	for q in exits:
		queue.append(q)
		levels[q] = 0
	var head := 0
	while head < queue.size():
		var q := queue[head]
		head += 1
		for d in NEIGHBORS:
			var neighbor: Vector2i = q+d
			if GRID.has_point(neighbor) and not levels.has(neighbor) and not blocked.has(neighbor):
				levels[neighbor] = levels[q]+1
				queue.append(neighbor)

func follow(source: Vector2, outward: Vector2, random: RandomNumberGenerator) -> PackedVector2Array:
	var q := cell(source)
	var route := PackedVector2Array()
	if levels.get(q,0) < 3 or not model.land.contains(source):
		return route
	route.append(source)
	var direction := outward
	while levels[q] > 0:
		var best := -INF
		var next := q
		for d in NEIGHBORS:
			var neighbor: Vector2i = q+d
			if levels.get(neighbor,-1) != levels[q]-1:
				continue
			var v := Vector2(d).normalized()
			var score := direction.dot(v)*0.8 + outward.dot(v)*0.4 + random.randf_range(-0.46,0.46)
			if score > best:
				best = score
				next = neighbor
		if next == q or (route.size() == 1 and Vector2(next-q).dot(outward) < -0.25):
			return PackedVector2Array()
		direction = Vector2(next-q).normalized()
		q = next
		var p := center(q) + direction.orthogonal() * random.randf_range(-3,3)
		if exits.has(q):
			p = exits[q]
		route.append(p)
	return route

# Stop on the first bank, including narrow inlets that fall between grid cells.
# Snap tributaries to the actual parent line rather than its cell center.
func to_outlet(path: PackedVector2Array) -> PackedVector2Array:
	if path.is_empty():
		return path
	var result := PackedVector2Array([path[0]])
	for i in range(1,path.size()):
		var a := path[i-1]
		var b := path[i]
		var hit := b
		for river in waterlines:
			for j in range(1,river.size()):
				var crossing = Geometry2D.segment_intersects_segment(a,hit,river[j-1],river[j])
				if crossing != null:
					hit = crossing
		var steps := maxi(1,ceili(a.distance_to(hit)))
		for j in range(1,steps+1):
			var p := a.lerp(hit,float(j)/steps)
			if not model.land.contains(p):
				result.append(p)
				return result
		result.append(hit)
		if hit != b:
			break
	return result
