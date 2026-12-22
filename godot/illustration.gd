extends Node2D

const Document = preload("res://document.gd")
const SHEET = preload("res://art/symbols.png")
const FELL = preload("res://art/map.woff2")
const ITALIC = preload("res://art/italic.woff2")
const TITLE = preload("res://art/title.woff2")
const NAMES = ["Castle","Village","Tower","Ruins","Mountain range","Peak","Hills","Cave","Pine grove","Pine","Woodland","Old oak","Ship","Lighthouse","Bridge","Windmill"]
const CELLS = [
	Rect2(0,0,310,326),Rect2(313,88,312,249),Rect2(690,0,212,333),Rect2(947,72,307,263),
	Rect2(0,349,311,239),Rect2(313,344,312,257),Rect2(626,400,318,172),Rect2(945,380,309,217),
	Rect2(0,630,312,278),Rect2(360,621,219,299),Rect2(622,634,315,274),Rect2(939,627,315,289),
	Rect2(4,942,307,312),Rect2(318,923,301,331),Rect2(624,1050,322,182),Rect2(955,925,299,329)
]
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
	for cell in CELLS:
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
	var ground := Sprite2D.new()
	ground.name = "PaintedCoast"
	ground.texture = model.land.texture
	ground.centered = false
	ground.scale = Vector2.ONE / Document.Land.SCALE
	ground.show_behind_parent = true
	ground.material = material_paper
	add_child(ground)
	refresh()

static func stamp_rect(it: Dictionary) -> Rect2:
	var dims: Vector2 = CELLS[int(it.id)].size
	dims *= float(it.size) / maxf(dims.x,dims.y)
	return Rect2(Document.point(it)-dims/2,dims)

static func stamp_bounds(it: Dictionary) -> Rect2:
	var rect := stamp_rect(it)
	var angle := deg_to_rad(it.get("stamp_angle",0))
	return Transform2D(angle,Document.point(it))*Rect2(-rect.size/2,rect.size)

func refresh():
	material_paper.set_shader_parameter("show_land",not "land" in model.data.hidden)
	labels.clear()
	for idx in model.data.items.size():
		var it: Dictionary = model.data.items[idx]
		if it.get("name","") == "":
			continue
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
	queue_redraw()

func hit(p: Vector2, padding := 5.0, accept := Callable()) -> int:
	var items: Array = model.data.items
	var hidden: Array = model.data.hidden
	if not "labels" in hidden:
		for idx in range(items.size()-1,-1,-1):
			if labels.has(idx) and not items[idx].layer in hidden and (not accept.is_valid() or accept.call(items[idx])):
				var l: Dictionary = labels[idx]
				if l.rect.grow(padding).has_point((p-l.center).rotated(-l.rot)):
					return idx
	for layer in ["symbols","paths","rivers"]:
		if layer in hidden:
			continue
		for idx in range(items.size()-1,-1,-1):
			var it: Dictionary = items[idx]
			if it.layer != layer or (accept.is_valid() and not accept.call(it)):
				continue
			if layer == "symbols":
				var local := (p-Document.point(it)).rotated(-deg_to_rad(it.get("stamp_angle",0)))
				if stamp_rect(it).grow(padding).has_point(local+Document.point(it)):
					return idx
			elif Document.near_line(p,Document.line(it),padding+float(it.size)/2):
				return idx
	return -1

func _draw():
	if not model:
		return
	var hidden: Array = model.data.hidden
	for layer in ["rivers","paths","symbols"]:
		if layer not in hidden:
			draw_group(model.data.items,layer)
		if not preview_hidden:
			draw_group(preview,layer)
	if not "labels" in hidden:
		for idx in labels:
			if model.data.items[idx].layer in hidden:
				continue
			var l: Dictionary = labels[idx]
			draw_set_transform(l.center,l.rot)
			draw_string_outline(l.font,l.base,l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.px,maxi(4,l.px/5),Color("b6d1cd") if l.water else Color("f6e4b9"))
			draw_string(l.font,l.base,l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.px,Color("203f50") if l.water else Color("39291f"))
		draw_set_transform(Vector2.ZERO)
	if model.data.compass:
		compass()

func draw_group(items: Array, layer: String):
	for it in items:
		if it.layer != layer:
			continue
		if layer == "symbols":
			var rect := stamp_rect(it)
			if it.has("stamp_angle") or it.has("stamp_flip"):
				draw_set_transform(Document.point(it),deg_to_rad(it.get("stamp_angle",0)),Vector2(-1 if it.get("stamp_flip",false) else 1,1))
				draw_texture_rect(stamp_textures[int(it.id)],Rect2(-rect.size/2,rect.size),false)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_texture_rect(stamp_textures[int(it.id)],rect,false)
		else:
			draw_route(it)

func draw_route(it: Dictionary):
	var points := Document.line(it)
	if points.size() < 2:
		return
	var river: bool = it.layer == "rivers"
	var width := float(it.size)
	draw_polyline(points,Color("527472") if river else Color("fff1bd88"),width+1.8,true)
	if river or it.get("style") == "solid":
		draw_polyline(points,Color("81bac1") if river else Color("974422"),width,true)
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
				draw_circle(p,width/2,Color("623b21"),true,-1,true)
			else:
				draw_line(p,p+dir*width*2.5,Color("974422"),width,true)
			next += interval
		next -= length

func compass():
	var ink := Color("273e40")
	var cream := Color("f8e7bc")
	var center := Vector2(1197,871)
	for r in [51,48,43,28]:
		draw_circle(center,r,ink,false,1.3,true)
	for i in 64:
		var v := Vector2.UP.rotated(i*TAU/64)
		draw_line(center+v*48,center+v*(41 if i%4==0 else 44),ink,1,true)
	for i in [1,3,5,7,0,2,4,6]:
		var v := Vector2.UP.rotated(i*PI/4)
		var tip := center+v*(55 if i%2 else 76)
		for signum in [-1,1]:
			var side: Vector2 = center+(v+v.orthogonal()*signum)*(7 if i%2 else 11)
			draw_colored_polygon(PackedVector2Array([center,tip,side]),ink if signum==1 else cream)
			draw_polyline(PackedVector2Array([tip,side,center]),ink,1.2,true)
		if i%2==0:
			var letter: String = ["N","E","S","W"][i/2]
			draw_string(TITLE,center+v*90+Vector2(-13,6),letter,HORIZONTAL_ALIGNMENT_CENTER,26,18,ink)
	draw_circle(center,8,ink)
	draw_circle(center,6,cream)
	draw_circle(center,4,ink)


