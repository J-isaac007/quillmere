extends RefCounted

# Starter maps use the same seeded outline records as hand-authored islands.
const Document = preload("res://document.gd")
const PRESETS := ["Island","Archipelago","Blank ocean"]
var rng := RandomNumberGenerator.new()

func create(title: String, kind: int, variation: int) -> Dictionary:
	var doc := Document.blank(title)
	rng.seed = variation
	var coast: Array = doc.terrain
	match kind:
		0:
			island(coast,Vector2(655,495),Vector2(500,365),rng.randf_range(-0.21,0.21))
			for i in 11:
				var a := TAU*i/11.0 + rng.randf_range(-0.23,0.23)
				var p := Vector2(655,498) + Vector2.from_angle(a)*Vector2(548,395)
				if p.distance_to(Vector2(1197,871))>180:
					var r := rng.randf_range(19,73)
					island(coast,p,Vector2(r,r*0.66),a+PI/2)
		1:
			var mirror := rng.randf()<0.5
			var centers := [Vector2(354,322),Vector2(933,280),Vector2(725,699),Vector2(224,786),Vector2(1170,564)]
			var radii := [Vector2(258,210),Vector2(286,169),Vector2(275,191),Vector2(87,119),Vector2(98,86)]
			for i in centers.size():
				var p: Vector2 = centers[i] + Vector2(rng.randf_range(-33,33),rng.randf_range(-35,35))
				if mirror and i < 2:
					p.x = 1360-p.x
				island(coast,p,radii[i],rng.randf_range(-0.37,0.37))
			for i in 27:
				var p := Vector2(rng.randf_range(83,1300),rng.randf_range(65,970))
				if p.distance_to(Vector2(1197,871)) > 153:
					var r := rng.randf_range(9,47)
					island(coast,p,Vector2(r,r*0.75),rng.randf()*PI)
	return doc

func island(coast: Array, center: Vector2, radius: Vector2, tilt: float):
	var points := []
	var phase := rng.randf()*TAU
	var phase2 := rng.randf()*TAU
	var count := clampi(ceili(radius.x/9.0),12,52)
	for i in count:
		var angle := TAU * i / count
		var amplitude := 1.0 + 0.15*sin(3*angle + phase) + 0.10*cos(5*angle + phase2) + rng.randf_range(-0.105,0.105)
		var p := center + (radius * Vector2.from_angle(angle) * amplitude).rotated(tilt)
		p = p.clamp(Vector2(55,55),Vector2(1345,995))
		var delta := p-Vector2(1197,871)
		if delta.length()<132:
			p = Vector2(1197,871) + delta.normalized()*132
		points.append_array([p.x,p.y])
	coast.append({"points":points,"erase":false,"size":0,"seed":rng.randi()})
