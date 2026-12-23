extends RefCounted

const Document = preload("res://document.gd")
const Generation = Document.Generation
const Mountains = preload("res://mountain_range.gd")
const Controls = preload("res://terrain_controls.gd")
const Drainage = preload("res://drainage.gd")

# One proposal per preview. Only geometry on existing members can change.
# Keeping each slot reserved until it moves lets a crowded member stay put.
var proposal := Document.new()
var random := RandomNumberGenerator.new()
var changed := {}
var changed_indices := []
var skipped := {}
var endpoints := 0
var group: Dictionary
var targets := {}
var peaks := []
var passes := []
var slots := {}
var controls: Controls
var settings_changed := false

func build(model: Document, stack, labels: Array[Rect2], key: String, scope: String, selection: Array, variation: int, options: Controls = null):
	proposal.land = model.land
	proposal.data = model.data.duplicate(true)
	group = proposal.data.generation_groups[key]
	controls = options if options else Controls.new(group)
	controls.store(group)
	settings_changed = group!=model.data.generation_groups[key]
	proposal.clearance = controls.margins
	random.seed = variation
	var selected := {}
	for index in selection:
		selected[model.data.items[index].object_id] = true
	for item in proposal.data.items:
		var uid: String = item.object_id
		var role: String = group.members.get(uid,"")
		if role=="Peaks": peaks.append(item)
		if role=="Passes": passes.append(item)
		if role=="" or (scope=="selection" and not selected.has(uid)): continue
		if scope not in ["all","selection",role]: continue
		if not in_mask(item):
			skip("Outside mask")
		elif group.edited.has(uid) or item.get("name","")!="" or item.get("note","")!="":
			skip("Hand edited")
		elif Generation.pinned(group,uid):
			skip("Pinned")
		elif not stack.editable(Document.Layers.owner(item)):
			skip("Locked or hidden")
		else:
			if not targets.has(role): targets[role] = []
			targets[role].append(item)
			endpoints += int(Generation.pinned(group,uid,"source")) + int(Generation.pinned(group,uid,"outlet"))
	if targets.is_empty(): return
	proposal.prepare_forest(labels,slots)
	if controls.spine and controls.spine.edited:
		# A hill or tree that is itself moving should not block a new summit.
		# Move these first, keeping all protected or out-of-scope marks reserved.
		for role in ["Foothills","Forests"]:
			for item in targets.get(role,[]):
				var pos := Document.point(item)
				if controls.spine.displacement(pos).length()<1: continue
				vary_symbol(item,role,slots[item.object_id],true)
	for role in ["Peaks","Passes","Rivers","Foothills","Forests"]:
		if role=="Peaks" or role=="Passes":
			# Ridge stations deliberately overlap. Restore normal clearance
			# before placing anything on the flanks.
			for peak in peaks:
				proposal.obstacles[slots[peak.object_id]] = Vector3(peak.x,peak.y,peak.size*(0.18 if role=="Peaks" else 0.41))
		for item in targets.get(role,[]):
			var slot: int = slots[item.object_id]
			if item.layer=="symbols":
				vary_symbol(item,role,slot)
			else:
				vary_line(item,slot)
	# Count the final differences once, including early relocations.
	var remaining := 0
	for items in targets.values(): remaining += items.size()
	for i in proposal.data.items.size():
		var item: Dictionary = proposal.data.items[i]
		if item==model.data.items[i]: continue
		changed_indices.append(i)
		var role: String = group.members[item.object_id]
		changed[role] = changed.get(role,0)+1
		remaining -= 1
	if remaining: skipped["No clear alternative"] = remaining

func skip(reason: String):
	skipped[reason] = skipped.get(reason,0)+1

func in_mask(item: Dictionary) -> bool:
	if controls.mask.strokes.is_empty(): return true
	if item.has("points"): return controls.mask.covers(Document.line(item))
	return controls.mask.contains(Document.point(item))

func closest(p: Vector2) -> Vector2:
	if controls.spine: return controls.spine.project(p)
	var stroke: Array = group.stroke
	var best := Vector2(stroke[0],stroke[1])
	for i in range(2,stroke.size(),2):
		var point := Vector2(stroke[i],stroke[i+1])
		if p.distance_squared_to(point)<p.distance_squared_to(best): best = point
	return best

func vary_symbol(item: Dictionary, role: String, slot: int, shifting := false):
	var center := Document.point(item)
	var anchor := closest(center)
	var old := proposal.obstacles[slot]
	proposal.obstacles[slot] = Vector3(-20000,-20000,0)
	var config: Dictionary = group.settings
	if group.kind=="forest":
		for attempt in ceili(12*config.density)+4:
			var tree := proposal.tree_candidate(anchor,config.diameter/2.0,config.trees,random)
			if tree.is_empty() or not controls.mask.contains(tree[1]): continue
			item.id = tree[0]
			item.x = tree[1].x
			item.y = tree[1].y
			item.size = tree[2]
			proposal.obstacles[slot] = Vector3(item.x,item.y,item.size*0.2)
			return
	else:
		var scale: float = config.peak_size
		# Use the actual peak positions, including manually moved mountains.
		if role!="Peaks" and shifting:
			center += controls.spine.displacement(center)
		if role!="Peaks" and not shifting and not peaks.is_empty():
			anchor = Document.point(peaks[0])
			for peak in peaks:
				var p := Document.point(peak)
				if p.distance_squared_to(center)<anchor.distance_squared_to(center): anchor = p
		for attempt in 22:
			var p: Vector2
			var height: float
			var id: int
			var radius: float
			if role=="Peaks":
				p = anchor + Vector2.from_angle(random.randf()*TAU)*scale*random.randf_range(0.02,0.11)
				height = scale*random.randf_range(0.66,1.13)
				id = 4 if height>scale*0.84 and random.randf()<0.72 else 5
				radius = height*0.18
			else:
				var direction := anchor.direction_to(center).rotated(random.randf_range(-0.55,0.55))
				if role=="Foothills":
					p = anchor + direction*scale*random.randf_range(0.53,0.98)
					height = scale*random.randf_range(0.36,0.62)
					id = 6
					radius = height*0.4
				else:
					p = anchor + direction*scale*random.randf_range(0.85,2.1)
					height = clampf(scale*random.randf_range(0.24,0.45),14,44)
					id = 10 if p.distance_to(anchor)>scale*1.65 else (8 if random.randf()<0.72 else 9)
					radius = height*0.46
			if not controls.mask.contains(p) or not proposal.free_ground(p,radius): continue
			item.x = p.x
			item.y = p.y
			item.id = id
			item.size = height
			proposal.obstacles[slot] = Vector3(p.x,p.y,height*{"Peaks":0.18,"Forests":0.24,"Foothills":0.39}[role])
			return
	proposal.obstacles[slot] = old

func vary_line(item: Dictionary, slot: int):
	var old: Array = proposal.lines[slot]
	if item.points.size()<6: return
	var river: bool = item.layer=="rivers"
	var uid: String = item.object_id
	var original := Document.line({"points":item.points})
	var pin_source := Generation.pinned(group,uid,"source")
	var pin_outlet := Generation.pinned(group,uid,"outlet")
	var drainage: Drainage
	if river:
		# Moving a receiving stream would strand its existing tributaries.
		var others := []
		for other in proposal.data.items:
			if other.object_id==uid: continue
			if other.layer=="symbols" and other.id==14 and Document.near_line(Document.point(other),old[0],other.size*0.3): return
			if other.layer=="rivers":
				var end := Vector2(other.points[-2],other.points[-1])
				if Document.near_line(end,old[0],2.0): return
			others.append(other)
		if not pin_outlet:
			drainage = Drainage.new()
			var items: Array = proposal.data.items
			proposal.data.items = others
			drainage.build(proposal,peaks,passes,proposal.names)
			proposal.data.items = items
	var outward := original[0].direction_to(original[1])
	var shift := controls.spine.displacement(original[0] if river else original[original.size()/2])
	proposal.lines[slot] = [PackedVector2Array(),0.0]
	for attempt in 10:
		var path := original.duplicate()
		if not river:
			# Keep trail connections, moving the crossing toward the new saddle.
			for i in range(1,path.size()-1):
				path[i] += shift*sin(PI*i/(path.size()-1))
		elif not pin_source:
			path[0] += shift
			path[1] += shift
			if not proposal.land.contains(path[0]) or not proposal.land.contains(path[1]): continue
			var offset := outward.orthogonal()*random.randf_range(-4,4)
			if proposal.land.contains(path[0]+offset): path[0] += offset
		if drainage and attempt<5:
			var next := drainage.to_outlet(drainage.follow(path[1],outward,random))
			if next.size()<4: continue
			next.insert(0,path[0])
			path = next
		else:
			# Fixed outlets keep the last approach to the bank. Passes keep
			# both trail connections while taking a new route over the saddle.
			var swing := random.randf_range(-1,1)*(4.0 if river else 10.0)
			for i in range(1,path.size()-(2 if river else 1)):
				var normal := original[i-1].direction_to(original[i+1]).orthogonal()
				var t := float(i)/(path.size()-1)
				path[i] += normal*swing*sin(TAU*t)
		var candidate := Mountains.stroke(path,item.layer,item.size)
		if pin_source:
			candidate.points[0] = item.points[0]
			candidate.points[1] = item.points[1]
		if pin_outlet:
			candidate.points[-2] = item.points[-2]
			candidate.points[-1] = item.points[-1]
		var route := Document.line(candidate)
		if candidate.points==item.points or not controls.mask.covers(route) or not clear_route(route,old[0],river): continue
		item.points = candidate.points
		proposal.lines[slot] = [route,old[1]]
		return
	proposal.lines[slot] = old

func clear_route(route: PackedVector2Array, old: PackedVector2Array, river: bool) -> bool:
	for i in route.size():
		var p := route[i]
		# Existing crossings and the source beneath a summit are intentional.
		if Document.near_line(p,old,1.5) and (proposal.clearance.is_empty() or p==old[0] or p==old[-1]): continue
		if river and i==route.size()-1: continue
		if not proposal.land.contains(p): return false
		if river and p.distance_to(route[0])<group.settings.peak_size*0.42: continue
		if not proposal.free_ground(p,2): return false
	return true
