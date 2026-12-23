extends RefCounted

# The preview and containment tests share a raster. Projects only store brush
# paths, so a small mask does not add an entire bitmap to the undo history.
const SIZE := Vector2i(700,525)
const INK := Color("26dcd780")
var strokes: Array
var image := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGBA8)
var texture: ImageTexture
var diameter := 160
var erasing := false
var drawing := false
var last := Vector2.ZERO

func _init(saved: Array):
	strokes = saved.duplicate(true)
	image.fill(Color.TRANSPARENT)
	for stroke in strokes:
		var points: Array = stroke.points
		last = Vector2(points[0],points[1])
		for i in range(0,points.size(),2):
			paint(Vector2(points[i],points[i+1]),stroke)
	texture = ImageTexture.create_from_image(image)

func clear():
	strokes.clear()
	drawing = false
	image.fill(Color.TRANSPARENT)
	texture.update(image)

func begin(p: Vector2, erase: bool):
	if erase and strokes.is_empty(): return
	strokes.append({"diameter":diameter,"erase":erase,"points":[]})
	last = p
	drawing = true
	trace(p)

func trace(p: Vector2):
	if not drawing: return
	var stroke: Dictionary = strokes[-1]
	if not stroke.points.is_empty() and last.distance_to(p)<2: return
	stroke.points.append_array([p.x,p.y])
	paint(p,stroke)
	texture.update(image)

func paint(p: Vector2, stroke: Dictionary):
	var radius: float = stroke.diameter/4.0
	var ink := Color.TRANSPARENT if stroke.erase else INK
	var steps := maxi(1,ceili(last.distance_to(p)/(radius*0.5)))
	for i in steps:
		var c := last.lerp(p,float(i+1)/steps)*0.5
		for y in range(maxi(0,ceili(c.y-radius-0.5)),mini(SIZE.y,floori(c.y+radius-0.5)+1)):
			var dy := y+0.5-c.y
			var dx := sqrt(maxf(0,radius*radius-dy*dy))
			var left := maxi(0,ceili(c.x-dx-0.5))
			var right := mini(SIZE.x,floori(c.x+dx-0.5)+1)
			if right>left: image.fill_rect(Rect2i(left,y,right-left,1),ink)
	last = p

func contains(p: Vector2) -> bool:
	if strokes.is_empty(): return true
	if p.x<0 or p.y<0 or p.x>1400 or p.y>1050: return false
	return image.get_pixelv(Vector2i(p*0.5).min(SIZE-Vector2i.ONE)).a>0

func covers(path: PackedVector2Array) -> bool:
	if strokes.is_empty(): return true
	if path.is_empty() or not contains(path[0]): return false
	for i in range(1,path.size()):
		var steps := maxi(1,ceili(path[i-1].distance_to(path[i])))
		for j in steps:
			if not contains(path[i-1].lerp(path[i],float(j+1)/steps)): return false
	return true

func draw(canvas: Node2D, cursor: Vector2, pen: float):
	canvas.draw_texture_rect(texture,Rect2(0,0,1400,1050),false)
	if not Rect2(0,0,1400,1050).has_point(cursor): return
	var erase: bool = strokes[-1].erase if drawing else erasing
	canvas.draw_circle(cursor,diameter/2.0,Color("17212b"),false,pen*2.4,true)
	canvas.draw_circle(cursor,diameter/2.0,Color("ff9478") if erase else Color("acfff0"),false,pen,true)
