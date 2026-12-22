extends SceneTree
const Document = preload("res://document.gd")
const Art = preload("res://illustration.gd")
func _init():
	run.call_deferred()

func run():
	var d = Document.new()
	var world = Document.read("res://elden.quill")
	assert(not world.is_empty())
	d.replace(world)
	assert(d.land.contains(Vector2(680,460)))
	assert(not d.land.contains(Vector2(30,30)))
	var art = Art.new()
	root.add_child(art)
	art.init(d)
	assert(art.hit(Vector2(685,461)) >= 0)
	var name = "res://../.build/roundtrip.quill"
	assert(d.save(name))
	assert(Document.read(name) == world)
	art.free()
	d.replace(Document.blank("Test"))
	d.data.terrain.append({"size":0,"seed":9,"points":[100,100,800,100,800,800,100,800],"erase":false})
	d.land.rebuild(d.data.terrain)
	d.data.items.append({"layer":"rivers","points":[300,200,300,600],"size":4,"style":"river"})
	d.data.items.append({"layer":"rivers","points":[500,200,500,600],"size":4,"style":"river"})
	var road = {"layer":"paths","points":[200,400,620,400],"size":3,"style":"road"}
	var before = d.data.duplicate(true)
	d.data.items.append(road)
	assert(d.add_bridges(road) == 2)
	assert(d.add_bridges(road) == 0)
	assert(d.commit(before))
	assert(d.history(true) and d.data.items.size() == 2)
	assert(d.history(false) and d.data.items.size() == 5)
	var rng = RandomNumberGenerator.new()
	rng.seed = 86
	d.prepare_forest([])
	assert(d.plant(Vector2(20,20),15,2,0,rng) == 0)
	var count = d.plant(Vector2(415,405),175,2,0,rng)
	assert(count > 10)
	for it in d.data.items.slice(5):
		assert(d.land.contains(Document.point(it)))
		assert(not Document.near_line(Document.point(it),Document.line(road),10))
		for river in d.data.items.slice(0,2):
			assert(not Document.near_line(Document.point(it),Document.line(river),10))
	print("PASS: legacy sample, land mask, hit testing, file round trip, grouped undo/redo, 2 bridges and ",count," trees")
	quit()

