extends Control

const Document = preload("res://document.gd")
const Art = preload("res://illustration.gd")
const Stamp = Art.Stamp
const Mountains = preload("res://mountain_range.gd")
const Selection = preload("res://selection.gd")
const Layers = Document.Layers
var destination := ""
signal selection_changed
signal range_updated
signal changed(before: Dictionary, message: String)
signal inspected(index: int)
signal label_requested(pos: Vector2)
signal zoom_changed(percent: int)

var model: Document
var art := Art.new()
var overlay := Node2D.new()
var zoom := 1.0
var offset := Vector2.ZERO
var tool := "Symbols"
var sizes := {"Symbols":90,"Land":80,"Rivers":5,"Paths":3,"Labels":28,"Eraser":35,"Forest":150}
var symbol := 0
var anchor_mode := "auto"
var selection := Selection.new()
var erase_filter := 0
var overlap := []
var overlap_index := 0
var overlap_point := Vector2.ZERO
var cycle_on_release := false
var selected: int:
	get: return selection.ids[0] if selection.ids.size()==1 else -1
var edit_bends := false
var dragged_bend := -1
var lower := false
var brush := false
var auto_bridge := true
var path_style := "road"
var label_style := "plain"
var density := 1.1
var trees := 0
var rng := RandomNumberGenerator.new()
var down := false
var panning := false
var reviewing := false
const TerrainControls = preload("res://terrain_controls.gd")
var review_tools: TerrainControls
var review_indices := []
var cursor := Vector2(-1000,-1000)
var start: Vector2
var last: Vector2
var pending: Dictionary = {}
var before: Dictionary
var planted := 0
var brush_rng := RandomNumberGenerator.new()
var forest_dabs := []
var range_plan := Mountains.new()
var range_stroke: Array = []
var previous_plan: Mountains
var peak_size := 78
var extras := {"Foothills":true,"Rivers":true,"Forests":true,"Passes":true}

func initialize(doc: Document):
	model = doc
	clip_contents = true
	mouse_default_cursor_shape = CURSOR_CROSS
	add_child(art)
	art.init(model)
	add_child(overlay)
	overlay.draw.connect(draw_guides)
	resized.connect(position_map)
	mouse_exited.connect(func(): cursor = Vector2(-1000,-1000); overlay.queue_redraw())
	position_map()

func position_map():
	var s := minf(size.x/1400,size.y/1050)*zoom
	if s <= 0:
		return
	var limit := (Document.PAGE.size*s+size)*0.5 - Vector2(50,50)
	offset = offset.clamp(-limit,limit)
	art.scale = Vector2.ONE*s
	art.position = (size - Document.PAGE.size*s)/2 + offset
	overlay.transform = art.transform
	zoom_changed.emit(roundi(zoom*100))

func magnify(factor: float, anchor: Vector2):
	var previous := zoom
	zoom = clampf(zoom*factor,0.4,6)
	var d := anchor - size*0.5
	offset = d-(d-offset)*zoom/previous
	position_map()

func fit():
	zoom = 1
	offset = Vector2.ZERO
	position_map()

func locate(idx: int):
	zoom = 1.75
	position_map()
	offset = (Document.PAGE.get_center()-Document.point(model.data.items[idx]))*art.scale.x
	position_map()
	inspected.emit(idx)

func choose(next: String, idx := -1):
	if tool == "Range" and next != "Range":
		discard_range()
	tool = next
	if idx>=0 and not art.stack.editable(Layers.owner(model.data.items[idx])):
		idx = -1
	clear_overlap()
	selection.reset(idx)
	if next!="Select" or idx>=0:
		selection.filter = 0
	edit_bends = false
	dragged_bend = -1
	mouse_default_cursor_shape = CURSOR_ARROW if next in ["Select","Atlas"] else (CURSOR_DRAG if next=="Pan" else CURSOR_CROSS)
	overlay.queue_redraw()

func refresh():
	art.refresh()
	overlay.queue_redraw()

func label_bounds() -> Array[Rect2]:
	var bounds: Array[Rect2] = []
	for label in art.labels.values():
		bounds.append(label.bounds)
	return bounds

func regenerate(new_stroke := false):
	if range_stroke.is_empty():
		return
	previous_plan = null
	var seed_value := rng.randi() if new_stroke else range_plan.ridge_seed
	range_plan.generate(model,range_stroke,peak_size,seed_value,label_bounds())
	update_preview()

func vary_range(scope: Mountains.Scope):
	if range_stroke.is_empty() or down:
		return
	var proposal := Mountains.new()
	if scope == Mountains.Scope.ALL:
		proposal.generate(model,range_stroke,peak_size,rng.randi(),label_bounds())
	else:
		if range_plan.groups.Peaks.is_empty():
			return
		proposal.vary_from(range_plan,scope,rng.randi(),label_bounds())
	if proposal.groups == range_plan.groups:
		changed.emit(model.data,"No change this time. Try another variation or a longer ridge.")
		return
	previous_plan = range_plan
	range_plan = proposal
	update_preview()

func swap_variation():
	if previous_plan == null or down:
		return
	var other := previous_plan
	previous_plan = range_plan
	range_plan = other
	update_preview()

func show_original(on: bool):
	if art.preview.is_empty() or art.preview_hidden == on:
		return
	art.preview_hidden = on
	art.redraw_layers()
	overlay.queue_redraw()
	range_updated.emit()

func update_preview():
	art.preview_hidden = false
	art.preview = range_plan.items(extras) if not range_stroke.is_empty() else []
	for item in art.preview:
		Layers.assign(item,destination)
	art.redraw_layers()
	overlay.queue_redraw()
	range_updated.emit()

func discard_range():
	range_stroke.clear()
	previous_plan = null
	update_preview()

func apply_range():
	if down or art.preview.is_empty() or art.preview_hidden:
		return
	for item in art.preview:
		if not art.stack.editable(Layers.owner(item)):
			changed.emit(model.data,"Show and unlock the destination layers before applying.")
			return
	var prior := model.data.duplicate(true)
	var total := art.preview.size()
	var first: int = model.data.items.size()
	model.data.items.append_array(art.preview.duplicate(true))
	Document.Generation.start(model.data,first,{
		"kind":"range","seed":range_plan.ridge_seed,"stroke":range_stroke.duplicate(),
		"variations":range_plan.variations.duplicate(true),
		"settings":{"peak_size":peak_size,"extras":extras.duplicate()}
	})
	if not Document.can_store(model.data):
		model.data = prior
		changed.emit(prior,"Map capacity reached. Shorten the ridge or turn off suggestions.")
		return
	discard_range()
	changed.emit(prior,"Added %d editable features   •   Ctrl Z undoes the range" % total)

func draw_selection(c: Node2D, pen: float):
	var indices := review_indices if reviewing else selection.ids
	var batch := indices.size()>1
	var frame := Rect2()
	var first := true
	for idx in indices:
		var it: Dictionary = art.model.data.items[idx]
		var bounds: Rect2
		if it.has("points"):
			var path := Document.line(it)
			bounds = Selection.bounds(path)
			if path.size()>=2:
				c.draw_polyline(path,Color("432f24"),pen*2,true)
				c.draw_polyline(path,Color("ffcf73"),pen,true)
			if edit_bends and not reviewing:
				var handles := handles_for(it)
				if handles.size()>=2:
					c.draw_polyline(handles,Color("382a2080"),pen*0.65)
				for i in handles.size():
					var fill := Color("f2bd6a") if i in [0,handles.size()-1] else Color("fff2d7")
					c.draw_circle(handles[i],pen*2.75,Color("493329"),true,-1,true)
					c.draw_circle(handles[i],pen*1.95,fill,true,-1,true)
		else:
			bounds = Art.stamp_bounds(it) if it.layer=="symbols" else art.labels[idx].bounds
			if batch:
				var anchor := Stamp.anchor(it) if it.layer=="symbols" else bounds.get_center()
				c.draw_circle(anchor,pen*2.5,Color("29303b"),true,-1,true)
				c.draw_circle(anchor,pen*1.65,Color("ffdc91"),true,-1,true)
			else:
				c.draw_rect(bounds.grow(pen*1.8),Color("23303c"),false,pen*1.8)
				c.draw_rect(bounds.grow(pen*1.8),Color("ffda93"),false,pen*0.8)
				if it.layer=="symbols" and not reviewing:
					draw_anchor(c,Stamp.anchor(it),pen)
		frame = bounds if first else frame.merge(bounds)
		first = false
	if batch and not reviewing:
		frame = frame.grow(5*pen)
		var corners := [frame.position,Vector2(frame.end.x,frame.position.y),frame.end,Vector2(frame.position.x,frame.end.y)]
		c.draw_rect(frame,Color("253446"),false,pen)
		for i in 4:
			c.draw_dashed_line(corners[i-1],corners[i],Color("fff2d7"),pen,4*pen)
	if selection.outline.size()>1:
		var polygon := selection.polygon()
		polygon.append(polygon[0])
		var ink := Color("ffc278") if selection.mode!=Selection.Mode.SUBTRACT else Color("ff8178")
		if not selection.lasso:
			c.draw_rect(Rect2(selection.outline[0],selection.outline[1]-selection.outline[0]).abs(),Color(ink,0.16))
		c.draw_polyline(polygon,Color("202734"),pen*2.6,true)
		c.draw_polyline(polygon,ink,pen*1.2,true)

func draw_anchor(canvas: Node2D, point: Vector2, pen: float):
	canvas.draw_circle(point,pen*3.4,Color("202734"),true,-1,true)
	canvas.draw_circle(point,pen*2.6,Color("ffda93"),false,pen,true)
	canvas.draw_circle(point,pen*0.85,Color("fff2d7"),true,-1,true)

func draw_guides():
	var c := overlay
	var pen := 1.7 / art.scale.x
	if reviewing:
		review_tools.draw(c,cursor,pen)
		if review_tools.highlight: draw_selection(c,pen)
		return
	if tool=="Select":
		draw_selection(c,pen)
	if not pending.is_empty():
		var pts := Document.line(pending)
		var col := Color("80b6c5") if tool=="Rivers" or (tool=="Land" and lower) else (Color("e8d3ad") if tool=="Land" else Color("974422"))
		if tool == "Range" and pts.size()>1:
			c.draw_polyline(pts,Color("f4deb0"),pen*3,true)
			c.draw_polyline(pts,Color("533d29"),pen,true)
		elif pts.size() > 1:
			c.draw_polyline(pts,col,pending.size,true)
		if tool == "Land":
			for p in pts:
				c.draw_circle(p,pending.size/2.0,col)
	if panning or art.preview_hidden or not Document.PAGE.has_point(cursor):
		return
	if tool in ["Forest","Land","Eraser","Range"]:
		var radius := peak_size/2.0 if tool=="Range" else float(sizes[tool])/2
		c.draw_circle(cursor,radius,Color("f8f4d6aa"),false,pen*2,true)
		c.draw_circle(cursor,radius,Color("27373c"),false,pen,true)
	elif tool=="Symbols" and not down:
		var rect := Art.stamp_rect(Stamp.make(symbol,cursor,sizes[tool],anchor_mode))
		c.draw_texture_rect(art.stamp_textures[symbol],rect,false,Color(1,1,1,0.62))
		draw_anchor(c,cursor,pen)

func _gui_input(e: InputEvent):
	if not e is InputEventMouse:
		return
	cursor = art.transform.affine_inverse() * e.position
	overlay.queue_redraw()
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and e.pressed and not down:
			magnify(1.16 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.16,e.position)
		if reviewing:
			if e.button_index==MOUSE_BUTTON_MIDDLE or (e.button_index==MOUSE_BUTTON_LEFT and (panning or review_tools.comparing or review_tools.mode=="Pan" or (e.pressed and Input.is_key_pressed(KEY_SPACE)))):
				panning = e.pressed
			else:
				review_tools.pointer(e,cursor,art.scale.x)
			return
		if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed and down and tool=="Select":
			cancel_selection_drag()
			return
		if edit_bends and not down and e.pressed and not (e.shift_pressed or e.alt_pressed or e.ctrl_pressed or Input.is_key_pressed(KEY_SPACE)):
			if e.button_index==MOUSE_BUTTON_RIGHT:
				remove_bend(cursor)
				return
			if e.button_index==MOUSE_BUTTON_LEFT and e.double_click:
				insert_bend(cursor)
				return
		if e.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
			return
		if not e.pressed:
			panning = false
			if down and tool=="Select" and not selection.outline.is_empty():
				update_stroke(cursor.clamp(Vector2.ZERO,Document.PAGE.end))
			if down and tool=="Range" and Document.PAGE.has_point(cursor):
				update_stroke(cursor)
			finish()
		elif not down:
			if get_viewport().gui_get_focus_owner():
				get_viewport().gui_release_focus()
			if tool=="Pan" or e.button_index==MOUSE_BUTTON_MIDDLE or Input.is_key_pressed(KEY_SPACE):
				panning = true
			elif Document.PAGE.has_point(cursor):
				begin(cursor,e.shift_pressed,e.alt_pressed,e.ctrl_pressed)
	elif e is InputEventMouseMotion:
		if panning:
			offset += e.relative
			position_map()
		elif reviewing:
			review_tools.pointer(e,cursor,art.scale.x)
		elif down and tool=="Select":
			update_stroke(cursor.clamp(Vector2.ZERO,Document.PAGE.end))
		elif down and Document.PAGE.has_point(cursor):
			update_stroke(cursor)

func handles_for(item: Dictionary) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(0,item.points.size(),2):
		result.append(Vector2(item.points[i],item.points[i+1]))
	return result

func nearest_bend(p: Vector2) -> int:
	var nodes := handles_for(model.data.items[selected])
	var best := -1
	var distance := 8.0/art.scale.x
	for i in nodes.size():
		var gap := p.distance_to(nodes[i])
		if gap < distance:
			best = 2*i
			distance = gap
	return best

func remove_bend(p: Vector2):
	var idx := nearest_bend(p)
	var points: Array = model.data.items[selected].points
	if idx<0 or points.size()<=4:
		return
	var prior := model.data.duplicate(true)
	points.remove_at(idx)
	points.remove_at(idx)
	changed.emit(prior,"Removed bend")

func insert_bend(p: Vector2):
	if nearest_bend(p)>=0 or not Document.PAGE.has_point(p):
		return
	var item: Dictionary = model.data.items[selected]
	var nodes := handles_for(item)
	var best := -1
	var distance := INF
	for i in range(1,nodes.size()):
		var gap := p.distance_to(Geometry2D.get_closest_point_to_segment(p,nodes[i-1],nodes[i]))
		if gap < distance:
			best = 2*i
			distance = gap
	if best<0 or (distance>10.0/art.scale.x and not Document.near_line(p,Document.line(item),10.0/art.scale.x)):
		return
	var prior := model.data.duplicate(true)
	item.points.insert(best,p.x)
	item.points.insert(best+1,p.y)
	changed.emit(prior,"Added bend")

func clear_overlap():
	overlap = []
	overlap_index = 0
	cycle_on_release = false

func pick_targets(p: Vector2) -> Array:
	var targets := []
	var groups := {}
	for idx in art.hit_stack(p,5.0,selection.matches):
		var item: Dictionary = model.data.items[idx]
		if item.has("edit_group"):
			if groups.has(item.edit_group): continue
			groups[item.edit_group] = true
		targets.append(idx)
	return targets

func cycle_overlap(step := 1):
	if tool!="Select" or down or reviewing or overlap.size()<2: return
	# A field edit can change a label's hit box while the inspector is open.
	var hits := pick_targets(overlap_point)
	if hits!=overlap:
		selection_updated()
		return
	overlap_index = (overlap_index+step+overlap.size())%overlap.size()
	selection.combine(model.data,[overlap[overlap_index]],Selection.Mode.REPLACE)
	selection_updated(true)

func selection_updated(keep_overlap := false):
	if not keep_overlap: clear_overlap()
	edit_bends = false
	dragged_bend = -1
	overlay.queue_redraw()
	selection_changed.emit()

func cancel_selection_drag():
	if not down or tool!="Select":
		return
	down = false
	if selection.outline.is_empty():
		model.data = before
		before = {}
		refresh()
	selection.outline.clear()
	selection_updated()

func target(kind: String) -> String:
	return destination if destination!="" and kind!="land" else kind

func put_new_items(first: int):
	for i in range(first,model.data.items.size()):
		var item: Dictionary = model.data.items[i]
		if not item.has("object_id"): item.object_id = Document.Generation.new_id()
		Layers.assign(item,destination)
		if art.stack.solo=="":
			model.data.hidden.erase(Layers.owner(item))

func begin(p: Vector2, additive := false, subtract := false, force_area := false):
	if reviewing: return
	if tool in ["Land","Symbols","Forest","Labels","Paths","Rivers","Range"]:
		var kind := "symbols" if tool in ["Range","Forest"] else tool.to_lower()
		var key := target(kind)
		if not art.stack.can_paint(key) or (tool=="Range" and not art.stack.editable(key)):
			changed.emit(model.data,"Show and unlock "+art.stack.rows[key].title+" before drawing.")
			return
	if edit_bends and not (additive or subtract or force_area):
		dragged_bend = nearest_bend(p)
		if dragged_bend >= 0:
			before = model.data.duplicate(true)
			down = true
			start = p
			return
		if Document.near_line(p,Document.line(model.data.items[selected]),10.0/art.scale.x):
			return
	if tool == "Range":
		if art.preview_hidden:
			show_original(false)
			return
		if art.stack.alpha.land==0:
			changed.emit(model.data,"Show Land before drawing a mountain range.")
			return
		discard_range()
		down = true
		last = p
		pending = {"points":[p.x,p.y]}
		return
	if tool == "Labels":
		label_requested.emit(p)
		return
	if tool=="Atlas":
		var idx := art.hit(p)
		inspected.emit(idx)
		if idx < 0:
			return
	elif tool=="Select":
		var hits := pick_targets(p)
		if hits.is_empty() or additive or subtract or force_area:
			clear_overlap()
			selection.click_hit = -1 if hits.is_empty() else hits[0]
			selection.mode = Selection.Mode.SUBTRACT if subtract else (Selection.Mode.ADD if additive else Selection.Mode.REPLACE)
			selection.outline = PackedVector2Array([p])
			down = true
			return
		# Wait until release to cycle. Dragging should move the object
		# already chosen underneath the top one, even when they coincide.
		cycle_on_release = hits.size()>1 and hits==overlap and p.distance_to(overlap_point)*art.scale.x<=4.0
		if not cycle_on_release:
			var had_overlap := not overlap.is_empty()
			clear_overlap()
			if hits.size()>1:
				overlap = hits
				overlap_point = p
			if hits[0] not in selection.ids:
				selection.combine(model.data,[hits[0]],Selection.Mode.REPLACE)
				selection_updated(true)
			elif had_overlap or not overlap.is_empty():
				selection_updated(true)
	down = true
	start = p
	last = p
	before = model.data.duplicate(true)
	if tool in ["Land","Paths","Rivers"]:
		if art.stack.solo=="":
			model.data.hidden.erase(target(tool.to_lower()))
		pending = {"size":sizes[tool],"points":[p.x,p.y]}
		if tool == "Land":
			pending.merge({"seed":rng.randi(),"erase":lower})
		else:
			pending.merge({"layer":tool.to_lower(),"style":"river" if tool=="Rivers" else path_style})
	elif tool=="Symbols":
		place_symbol(p,sizes.Symbols)
	elif tool=="Forest":
		model.prepare_forest(label_bounds())
		brush_rng.seed = rng.randi()
		forest_dabs.clear()
		planted = 0
		plant(p)
	elif tool=="Eraser":
		erase_at(p)

func place_symbol(p: Vector2, size_px: float):
	model.data.items.append(Stamp.make(symbol,p,size_px,anchor_mode))
	put_new_items(model.data.items.size()-1)
	refresh()

func plant(p: Vector2):
	forest_dabs.append_array([p.x,p.y])
	var added := model.plant(p,sizes.Forest/2.0,density,trees,brush_rng)
	if added:
		put_new_items(model.data.items.size()-added)
		planted += added
		refresh()

func erase_matches(item: Dictionary) -> bool:
	return Selection.matches_type(item,erase_filter)

func erase_at(p: Vector2):
	var idx := art.hit(p,sizes.Eraser/2.0,erase_matches)
	if idx >= 0:
		model.data.items.remove_at(idx)
		refresh()

func update_stroke(p: Vector2):
	if tool=="Select":
		if not selection.outline.is_empty():
			selection.trace(p,2.0/art.scale.x)
			overlay.queue_redraw()
			return
		if dragged_bend >= 0:
			var item: Dictionary = model.data.items[selected]
			item.points[dragged_bend] = p.x
			item.points[dragged_bend+1] = p.y
		else:
			if not overlap.is_empty() and (p-start).length()*art.scale.x<3.0: return
			if not overlap.is_empty(): selection_updated()
			selection.move(model.data.items,before.items,p-start)
		refresh()
	elif tool == "Eraser":
		var steps := maxi(1,ceili(last.distance_to(p)/(sizes.Eraser*0.5)))
		for i in steps:
			erase_at(last.lerp(p,float(i+1)/steps))
		last = p
	elif tool=="Forest" or (tool=="Symbols" and brush):
		var step: float = sizes.Forest*0.32 if tool=="Forest" else sizes.Symbols*0.46
		while last.distance_to(p) >= step:
			last = last.move_toward(p,step)
			if tool=="Forest":
				plant(last)
			else:
				place_symbol(last,rng.randf_range(0.72,1.18)*sizes.Symbols)
	elif not pending.is_empty() and last.distance_to(p) >= 2.5:
		pending.points.append_array([p.x,p.y])
		last = p
		overlay.queue_redraw()

func finish():
	if not down:
		return
	down = false
	dragged_bend = -1
	if tool=="Select" and cycle_on_release:
		cycle_on_release = false
		before = {}
		cycle_overlap()
		return
	if tool=="Select" and not selection.outline.is_empty():
		selection.resolve(model.data,3.0/art.scale.x)
		selection_updated()
		return
	if tool == "Range":
		range_stroke = pending.points
		pending = {}
		regenerate(true)
		overlay.queue_redraw()
		return
	var message := ""
	if not pending.is_empty():
		if tool == "Land":
			pending.object_id = Document.Generation.new_id()
			model.data.terrain.append(pending)
			model.land.paint(pending)
			model.land.texture.update(model.land.image)
		elif pending.points.size() > 2:
			var first: int = model.data.items.size()
			model.data.items.append(pending)
			if tool=="Paths" and auto_bridge and art.stack.can_paint(target("symbols")):
				var count := model.add_bridges(pending)
				if count:
					message = "Added %d bridge%s" % [count, "" if count==1 else "s"]
			if destination!="" or art.stack.solo!="":
				model.data.hidden = before.hidden.duplicate()
			put_new_items(first)
		else:
			model.data.hidden = before.hidden.duplicate()
		pending = {}
	if tool=="Forest":
		if planted:
			Document.Generation.start(model.data,before.items.size(),{
				"kind":"forest","seed":brush_rng.seed,"stroke":forest_dabs.duplicate(),
				"settings":{"diameter":sizes.Forest,"density":density,"trees":trees}
			})
			if not Document.can_store(model.data):
				model.data = before
				refresh()
				changed.emit(before,"Map capacity reached. Try a shorter forest stroke.")
				before = {}
				return
		message = "Planted %d trees" % planted if planted else "Try open land away from roads and labels"
	refresh()
	changed.emit(before,message)
	before = {}

func export_png(path: String, factor: int) -> Error:
	var target := SubViewport.new()
	target.size = Vector2i(1400,1050)*factor
	target.disable_3d = true
	target.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(target)
	var clean := Art.new()
	target.add_child(clean)
	clean.scale = Vector2.ONE * factor
	clean.init(model)
	await RenderingServer.frame_post_draw
	var image := target.get_texture().get_image()
	target.queue_free()
	return image.save_png(path) if image else ERR_CANT_CREATE

