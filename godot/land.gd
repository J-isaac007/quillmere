extends RefCounted

# Match the unsigned linear congruential generator used in v1 project files.
const SCALE := 2
var image := Image.create(2800, 2100, false, Image.FORMAT_R8)
var texture := ImageTexture.create_from_image(image)
var state: int

func roll() -> float:
	state = (state * 1664525 + 1013904223) & 0xffffffff
	return state / 4294967296.0

func contains(p: Vector2) -> bool:
	var pixel := Vector2i(p * SCALE)
	return Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel) and image.get_pixelv(pixel).r > 0.5

func rebuild(strokes: Array):
	image.fill(Color.BLACK)
	for stroke in strokes:
		paint(stroke)
	texture.update(image)

func paint(stroke: Dictionary):
	state = int(stroke.seed)
	var points: Array = stroke.points
	var brush := float(stroke.size) / 2.0
	var ink := Color.BLACK if stroke.erase else Color.WHITE
	var prev := Vector2(points[-2], points[-1])
	if brush == 0:
		var polygon := PackedVector2Array()
		for i in range(0, points.size(), 2):
			var p := Vector2(points[i], points[i+1])
			subdivide(prev, p, polygon)
			prev = p
		fill_polygon(polygon, ink)
	else:
		prev = Vector2(points[0], points[1])
		dab(prev, brush, ink)
		for i in range(2, points.size(), 2):
			var p := Vector2(points[i], points[i+1])
			var count := ceili(prev.distance_to(p) / (brush * 0.45))
			for j in count:
				dab(prev.lerp(p, float(j + 1) / count), brush, ink)
			prev = p

func subdivide(a: Vector2, b: Vector2, out: PackedVector2Array):
	var delta := b - a
	if delta.length_squared() < 5:
		out.append(b * SCALE)
		return
	var strength := (roll() - 0.5) * (0.52 if delta.length_squared() > 900 else 0.82)
	var mid := (a+b) * 0.5 + Vector2(delta.y, -delta.x) * strength
	subdivide(a, mid, out)
	subdivide(mid, b, out)

func dab(p: Vector2, r: float, ink: Color):
	var phase := roll() * 6.28
	var poly := PackedVector2Array()
	for i in 31:
		var angle := i * PI / 15
		var d := r * (1 + sin(angle * 5 + phase) * 0.083 + roll() * 0.14)
		poly.append((p + Vector2.from_angle(angle) * d) * SCALE)
	fill_polygon(poly, ink)

# Collect crossings per scanline, avoiding one GDScript call per pixel.
func fill_polygon(poly: PackedVector2Array, ink: Color):
	var rows := {}
	var a := poly[-1]
	for b in poly:
		var first := maxi(0, ceili(minf(a.y,b.y) - 0.5))
		var end := mini(image.get_height(), ceili(maxf(a.y,b.y) - 0.5))
		for y in range(first, end):
			var x := a.x + (y + 0.5 - a.y) * (b.x-a.x) / (b.y-a.y)
			if not rows.has(y):
				rows[y] = []
			rows[y].append(clampi(roundi(x), 0, image.get_width()))
		a = b
	for y in rows:
		var xs: Array = rows[y]
		xs.sort()
		for i in range(1, xs.size(), 2):
			if xs[i] > xs[i-1]:
				image.fill_rect(Rect2i(xs[i-1], y, xs[i] - xs[i-1], 1), ink)
