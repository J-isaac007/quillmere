extends Node2D

const Document = preload("res://document.gd")
const SHEET = preload("res://art/symbols.png")
const FELL = preload("res://art/map.woff2")
const ITALIC = preload("res://art/italic.woff2")
const TITLE = preload("res://art/title.woff2")
const NAMES = ["Castle","Village","Tower","Ruins","Mountain range","Peak","Hills","Cave","Pine grove","Pine","Woodland","Old oak","Ship","Lighthouse","Bridge","Windmill"]
const Stamp = preload("res://stamp.gd")
const Layers = Document.Layers
var stack: Layers
var planes := {}
var images := {}
var lettering := {}
var groups := {}
var ground := Sprite2D.new()
var compass_plane := Node2D.new()
var model: Document
var preview: Array = []
var preview_hidden := false
var material_paper := ShaderMaterial.new()
var labels := {}
var stamp_textures: Array[AtlasTexture] = []
static var grain: ImageTexture

func init(document: Document):
	model = document
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for cell in Stamp.CELLS:
		var atlas := AtlasTexture.new()
		atlas.atlas = SHEET
		atlas.region = cell
		atlas.filter_clip = true
		stamp_textures.append(atlas)
	# The paper is constant. Share it with temporary export viewports.
	if grain == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.031
		noise.fractal_octaves = 6
		noise.seed = 93281
		grain = ImageTexture.create_from_image(noise.get_seamless_image(512,512))
	material_paper.shader = preload("res://paper.gdshader")
	material_paper.set_shader_parameter("grain",grain)
	material_paper.set_shader_parameter("coast_mask",model.land.texture)
	var sea := Sprite2D.new()
	sea.texture = model.land.texture
	sea.centered = false
	sea.scale = Vector2.ONE / Document.Land.SCALE
	sea.material = material_paper.duplicate()
	sea.material.set_shader_parameter("show_land",false)
	add_child(sea)
	material_paper.set_shader_parameter("overlay_land",true)
	ground.name = "PaintedCoast"
	ground.texture = model.land.texture
	ground.centered = false
	ground.scale = Vector2.ONE / Document.Land.SCALE
	ground.material = material_paper
	add_child(compass_plane)
	compass_plane.draw.connect(compass)
	refresh()

static func stamp_rect(it: Dictionary) -> Rect2:
	var dims := Stamp.dimensions(it)
	return Rect2(Document.point(it)-dims/2,dims)

static func stamp_bounds(it: Dictionary) -> Rect2:
	var rect := stamp_rect(it)
	var angle := deg_to_rad(it.get("stamp_angle",0))
	return Transform2D(angle,Document.point(it))*Rect2(-rect.size/2,rect.size)

func refresh():
	refresh_stack()
	labels.clear()
	for idx in model.data.items.size():
		var it: Dictionary = model.data.items[idx]
		var key := Layers.owner(it)
		if it.layer!="labels":
			images[key].append(idx)
		if it.get("name","") == "":
			continue
		var text_layer: String = it.get("paint_layer","labels")
		if stack.alpha[key]>0:
			lettering[text_layer].append(idx)
		var place: bool = it.layer == "symbols"
		var region: bool = it.get("style") == "region" or (place and it.id == 0)
		var water: bool = it.get("style") == "sea"
		var font: Font = TITLE if region else (ITALIC if it.get("style") in ["sea","italic"] else FELL)
		var px: int = (32 if region else 23) if place else int(it.size)
		var text: String = it.name.to_upper() if region else it.name
		var pos := Document.point(it)
		if place:
			pos.y += stamp_bounds(it).size.y/2 + px*0.62
		var dims := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
		var angle := deg_to_rad(it.get("angle",0))
		var rect := Rect2(-dims/2,dims)
		labels[idx] = {"center":pos,"rot":angle,"font":font,"px":px,"text":text,"water":water,
			"rect":rect,"bounds":Transform2D(angle,pos)*rect,"base":rect.position + Vector2(0,font.get_ascent(px))}
	for key in images:
		if stack.auto_depth(key): Stamp.sort_depth(images[key],model.data.items)
	redraw_layers()
	compass_plane.visible = model.data.compass
	compass_plane.queue_redraw()

func redraw_layers():
	for plane in planes.values():
		plane.queue_redraw()

func refresh_stack():
	stack = Layers.new(model.data)
	var order := stack.leaves.duplicate()
	order.reverse()
	for key in planes.keys():
		if not stack.rows.has(key):
			groups[key].queue_free()
			groups[key].visible = false
			groups.erase(key)
			planes.erase(key)
			images.erase(key)
			lettering.erase(key)
	for key in order:
		images[key] = []
		lettering[key] = []
		var opacity: float = stack.alpha[key]
		if key=="land":
			if not ground.get_parent(): add_child(ground)
			ground.visible = opacity>0
			material_paper.set_shader_parameter("land_opacity",opacity)
			move_child(ground,-1)
			continue
		# Composite a translucent layer as a unit so overlapping strokes
		# have the same opacity as the rest of the layer.
		var translucent := opacity>0 and opacity<1
		if not planes.has(key) or (groups[key] is CanvasGroup)!=translucent:
			if planes.has(key):
				groups[key].visible = false
				groups[key].queue_free()
			var parent: Node2D = CanvasGroup.new() if translucent else Node2D.new()
			var plane := Node2D.new()
			add_child(parent)
			parent.add_child(plane)
			plane.draw.connect(draw_plane.bind(plane,key))
			planes[key] = plane
			groups[key] = parent
		var group: Node2D = groups[key]
		group.visible = opacity>0
		group.self_modulate.a = opacity
		move_child(group,-1)
	move_child(compass_plane,-1)

func hit(p: Vector2, padding := 5.0, accept := Callable()) -> int:
	var hits := hit_stack(p,padding,accept,true)
	return -1 if hits.is_empty() else hits[0]

# Follow paint order from front to back. A named stamp can be hit on both
# its lettering and its artwork, but represents a single selection target.
func hit_stack(p: Vector2, padding := 5.0, accept := Callable(), first_only := false) -> Array:
	var hits := {}
	var items: Array = model.data.items
	for key in stack.leaves:
		if not stack.editable(key):
			continue
		var texts: Array = lettering[key]
		for j in range(texts.size()-1,-1,-1):
			var idx: int = texts[j]
			if not stack.editable(Layers.owner(items[idx])) or (accept.is_valid() and not accept.call(items[idx])):
				continue
			var l: Dictionary = labels[idx]
			if l.rect.grow(padding).has_point((p-l.center).rotated(-l.rot)):
				hits[idx] = true
				if first_only: return [idx]
		var marks: Array = images[key]
		for j in range(marks.size()-1,-1,-1):
			var idx: int = marks[j]
			var it: Dictionary = items[idx]
			if accept.is_valid() and not accept.call(it):
				continue
			if it.layer == "symbols":
				var local := (p-Document.point(it)).rotated(-deg_to_rad(it.get("stamp_angle",0)))
				if stamp_rect(it).grow(padding).has_point(local+Document.point(it)):
					hits[idx] = true
			elif Document.near_line(p,Document.line(it),padding+float(it.size)/2):
				hits[idx] = true
			if first_only and not hits.is_empty(): return [idx]
	return hits.keys()

func draw_plane(canvas: Node2D, key: String):
	var indices: Array = images[key]
	var items: Array = model.data.items
	if not preview_hidden and not preview.is_empty():
		# Use the same indices and tie breaker as the eventual Apply.
		indices = indices.duplicate()
		for i in preview.size():
			if Layers.owner(preview[i])==key: indices.append(items.size()+i)
		if indices.size()!=images[key].size():
			items = items+preview
			if stack.auto_depth(key): Stamp.sort_depth(indices,items)
	for idx in indices:
		draw_mark(canvas,items[idx])
	for idx in lettering[key]:
		var l: Dictionary = labels[idx]
		canvas.draw_set_transform(l.center,l.rot)
		canvas.draw_string_outline(l.font,l.base,l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.px,maxi(4,l.px/5),Color("b6d1cd") if l.water else Color("f6e4b9"))
		canvas.draw_string(l.font,l.base,l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.px,Color("203f50") if l.water else Color("39291f"))
	canvas.draw_set_transform(Vector2.ZERO)

func draw_mark(canvas: Node2D, it: Dictionary):
	if it.layer == "symbols":
		var rect := stamp_rect(it)
		if it.has("stamp_angle") or it.has("stamp_flip"):
			canvas.draw_set_transform(Document.point(it),deg_to_rad(it.get("stamp_angle",0)),Vector2(-1 if it.get("stamp_flip",false) else 1,1))
			canvas.draw_texture_rect(stamp_textures[int(it.id)],Rect2(-rect.size/2,rect.size),false)
			canvas.draw_set_transform(Vector2.ZERO)
		else:
			canvas.draw_texture_rect(stamp_textures[int(it.id)],rect,false)
	else:
		draw_route(canvas,it)

func draw_route(canvas: Node2D, it: Dictionary):
	var points := Document.line(it)
	if points.size() < 2:
		return
	var river: bool = it.layer == "rivers"
	var width := float(it.size)
	canvas.draw_polyline(points,Color("527472") if river else Color("fff1bd88"),width+1.8,true)
	if river or it.get("style") == "solid":
		canvas.draw_polyline(points,Color("81bac1") if river else Color("974422"),width,true)
		return
	var dotted: bool = it.get("style") == "trail"
	var interval := width * (2.4 if dotted else 4.6)
	var next := 0.0
	for i in range(1,points.size()):
		var origin := points[i-1]
		var dir := origin.direction_to(points[i])
		var length := origin.distance_to(points[i])
		while next < length:
			var p := origin + dir * next
			if dotted:
				canvas.draw_circle(p,width/2,Color("623b21"),true,-1,true)
			else:
				canvas.draw_line(p,p+dir*width*2.5,Color("974422"),width,true)
			next += interval
		next -= length

func compass():
	var canvas := compass_plane
	var ink := Color("273e40")
	var cream := Color("f8e7bc")
	var center := Vector2(1197,871)
	for r in [51,48,43,28]:
		canvas.draw_circle(center,r,ink,false,1.3,true)
	for i in 64:
		var v := Vector2.UP.rotated(i*TAU/64)
		canvas.draw_line(center+v*48,center+v*(41 if i%4==0 else 44),ink,1,true)
	for i in [1,3,5,7,0,2,4,6]:
		var v := Vector2.UP.rotated(i*PI/4)
		var tip := center+v*(55 if i%2 else 76)
		for signum in [-1,1]:
			var side: Vector2 = center+(v+v.orthogonal()*signum)*(7 if i%2 else 11)
			canvas.draw_colored_polygon(PackedVector2Array([center,tip,side]),ink if signum==1 else cream)
			canvas.draw_polyline(PackedVector2Array([tip,side,center]),ink,1.2,true)
		if i%2==0:
			var letter: String = ["N","E","S","W"][i/2]
			canvas.draw_string(TITLE,center+v*90+Vector2(-13,6),letter,HORIZONTAL_ALIGNMENT_CENTER,26,18,ink)
	canvas.draw_circle(center,8,ink)
	canvas.draw_circle(center,6,cream)
	canvas.draw_circle(center,4,ink)


