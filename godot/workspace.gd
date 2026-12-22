extends Control

const Document = preload("res://document.gd")
const Art = preload("res://illustration.gd")
const Mountains = preload("res://mountain_range.gd")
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
var selected := -1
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
var cursor := Vector2(-1000,-1000)
var start: Vector2
var last: Vector2
var pending: Dictionary = {}
var before: Dictionary
var planted := 0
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
	selected = idx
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
	art.queue_redraw()
	overlay.queue_redraw()
	range_updated.emit()

func update_preview():
	art.preview_hidden = false
	art.preview = range_plan.items(extras) if not range_stroke.is_empty() else []
	art.queue_redraw()
	overlay.queue_redraw()
	range_updated.emit()

func discard_range():
	range_stroke.clear()
	previous_plan = null
	update_preview()

func apply_range():
	if down or art.preview.is_empty() or art.preview_hidden:
		return
	var prior := model.data.duplicate(true)
	var total := art.preview.size()
	for item in art.preview:
		model.data.hidden.erase(item.layer)
	model.data.items.append_array(art.preview)
	if not Document.valid(model.data) or JSON.stringify(model.data,"",false,true).to_utf8_buffer().size()>12000000:
		model.data = prior
		changed.emit(prior,"Map capacity reached. Shorten the ridge or turn off suggestions.")
		return
	discard_range()
	changed.emit(prior,"Added %d editable features   •   Ctrl Z undoes the range" % total)

func draw_guides():
	var c := overlay
	var pen := 1.7 / art.scale.x
	if selected >= 0 and selected < model.data.items.size():
		var it: Dictionary = model.data.items[selected]
		if it.layer in ["paths","rivers"]:
			c.draw_polyline(Document.line(it),Color("de8d3c"),pen)
			if edit_bends:
				var handles := handles_for(it)
				c.draw_polyline(handles,Color("382a2080"),pen*0.65)
				for i in handles.size():
					var fill := Color("f2bd6a") if i in [0,handles.size()-1] else Color("fff2d7")
					c.draw_circle(handles[i],pen*2.75,Color("493329"),true,-1,true)
					c.draw_circle(handles[i],pen*1.95,fill,true,-1,true)
		else:
			var rect: Rect2 = Art.stamp_rect(it) if it.layer=="symbols" else art.labels[selected].bounds
			c.draw_rect(rect.grow(5), Color("29383c"), false,pen)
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
		var rect := Art.stamp_rect({"x":cursor.x,"y":cursor.y,"size":sizes[tool],"id":symbol})
		c.draw_texture_rect(art.stamp_textures[symbol],rect,false,Color(1,1,1,0.62))

func _gui_input(e: InputEvent):
	if not e is InputEventMouse:
		return
	cursor = art.transform.affine_inverse() * e.position
	overlay.queue_redraw()
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and e.pressed and not down:
			magnify(1.16 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.16,e.position)
		if edit_bends and not down and e.pressed and not Input.is_key_pressed(KEY_SPACE):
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
			if down and tool=="Range" and Document.PAGE.has_point(cursor):
				update_stroke(cursor)
			finish()
		elif not down:
			if get_viewport().gui_get_focus_owner():
				get_viewport().gui_release_focus()
			if tool=="Pan" or e.button_index==MOUSE_BUTTON_MIDDLE or Input.is_key_pressed(KEY_SPACE):
				panning = true
			elif Document.PAGE.has_point(cursor):
				begin(cursor)
	elif e is InputEventMouseMotion:
		if panning:
			offset += e.relative
			position_map()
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

func begin(p: Vector2):
	if edit_bends:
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
		if "land" in model.data.hidden:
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
	if tool in ["Select","Atlas"]:
		var idx := art.hit(p)
		inspected.emit(idx)
		if idx < 0:
			return
	down = true
	start = p
	last = p
	before = model.data.duplicate(true)
	if tool in ["Land","Paths","Rivers"]:
		model.data.hidden.erase(tool.to_lower())
		pending = {"size":sizes[tool],"points":[p.x,p.y]}
		if tool == "Land":
			pending.merge({"seed":rng.randi(),"erase":lower})
		else:
			pending.merge({"layer":tool.to_lower(),"style":"river" if tool=="Rivers" else path_style})
	elif tool=="Symbols":
		model.data.hidden.erase("symbols")
		model.stamp(symbol,p,sizes.Symbols)
		refresh()
	elif tool=="Forest":
		model.prepare_forest(label_bounds())
		planted = 0
		plant(p)
	elif tool=="Eraser":
		erase_at(p)

func plant(p: Vector2):
	var added := model.plant(p,sizes.Forest/2.0,density,trees,rng)
	if added:
		model.data.hidden.erase("symbols")
		planted += added
		refresh()

func erase_at(p: Vector2):
	var idx := art.hit(p,sizes.Eraser/2.0)
	if idx >= 0:
		model.data.items.remove_at(idx)
		refresh()

func update_stroke(p: Vector2):
	if tool=="Select" and selected >= 0:
		var original: Dictionary = before.items[selected]
		var item: Dictionary = model.data.items[selected]
		var delta := p-start
		if dragged_bend >= 0:
			item.points[dragged_bend] = p.x
			item.points[dragged_bend+1] = p.y
		elif original.layer in ["paths","rivers"]:
			for i in range(0,item.points.size(),2):
				item.points[i] = original.points[i]+delta.x
				item.points[i+1] = original.points[i+1]+delta.y
		else:
			var moved := (Document.point(original)+delta).clamp(Vector2.ZERO,Document.PAGE.size)
			item.x = moved.x
			item.y = moved.y
		refresh()
	elif tool == "Eraser":
		erase_at(p)
	elif tool=="Forest" or (tool=="Symbols" and brush):
		var step: float = sizes.Forest*0.32 if tool=="Forest" else sizes.Symbols*0.46
		while last.distance_to(p) >= step:
			last = last.move_toward(p,step)
			if tool=="Forest":
				plant(last)
			else:
				model.stamp(symbol,last,rng.randf_range(0.72,1.18)*sizes.Symbols)
				refresh()
	elif not pending.is_empty() and last.distance_to(p) >= 2.5:
		pending.points.append_array([p.x,p.y])
		last = p
		overlay.queue_redraw()

func finish():
	if not down:
		return
	down = false
	dragged_bend = -1
	if tool == "Range":
		range_stroke = pending.points
		pending = {}
		regenerate(true)
		overlay.queue_redraw()
		return
	var message := ""
	if not pending.is_empty():
		if tool == "Land":
			model.data.terrain.append(pending)
			model.land.paint(pending)
			model.land.texture.update(model.land.image)
		elif pending.points.size() > 2:
			model.data.items.append(pending)
			if tool=="Paths" and auto_bridge:
				var count := model.add_bridges(pending)
				if count:
					message = "Added %d bridge%s" % [count, "" if count==1 else "s"]
		else:
			model.data.hidden = before.hidden.duplicate()
		pending = {}
	if tool=="Forest":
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

