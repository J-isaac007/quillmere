extends SceneTree
const Document = preload("res://document.gd")
const Mountains = preload("res://mountain_range.gd")

func _init():
	var doc := Document.new()
	var starter := preload("res://landmasses.gd").new()
	for kind in 3:
		var map := starter.create("Coast",kind,421)
		assert(Document.valid(map))
		assert(map==starter.create("Coast",kind,421))
		if kind != 2:
			assert(map!=starter.create("Coast",kind,423))
			doc.replace(map)
			assert(doc.land.contains(Vector2(655,495) if kind==0 else Vector2(725,699)))
		else:
			assert(map.terrain.is_empty())
	doc.replace(Document.blank("Range test"))
	var mountains := Mountains.new()
	var stroke := [340,530,450,395,580,390,740,480,855,468,960,395,1080,355]
	mountains.generate(doc,stroke,80,123,[])
	assert(mountains.items({}).is_empty())
	doc.data.terrain.append({"erase":false,"size":0,"points":[85,205,620,60,1255,150,1320,725,910,970,175,850],"seed":23})
	doc.land.rebuild(doc.data.terrain)
	var existing := doc.data.duplicate(true)
	var start := Time.get_ticks_msec()
	mountains.generate(doc,stroke,80,123,[])
	print("Range preview ms ", Time.get_ticks_msec()-start)
	assert(existing==doc.data)
	for key in mountains.groups:
		print(key, " ", mountains.groups[key].size())
		assert(mountains.groups[key].size()>0)
	var peaks := mountains.items({"Foothills":false,"Rivers":false,"Forests":false,"Passes":false})
	assert(peaks.size()==mountains.groups.Peaks.size())
	for item in mountains.items({}):
		if item.layer=="symbols":
			assert(doc.land.contains(Document.point(item)))
		if item.layer=="rivers":
			var points := Document.line(item)
			assert(doc.land.contains(points[0]))
			var joined := false
			for river in mountains.groups.Rivers:
				if item != river and Document.near_line(points[-1],Document.line(river),1.0):
					joined = true
			assert(not doc.land.contains(points[-1]) or joined or not Document.PAGE.grow(-1).has_point(points[-1]))
		if item.layer=="paths":
			assert(item.style=="trail")
			for p in Document.line(item):
				assert(doc.land.contains(p))
	var generated := mountains.items({})
	var original := mountains.groups.duplicate(true)
	for scope in [Mountains.Scope.KEEP_RIDGE,Mountains.Scope.FORESTS,Mountains.Scope.FOOTHILLS]:
		var revised := Mountains.new()
		revised.vary_from(mountains,scope,781,[])
		var repeated := Mountains.new()
		repeated.vary_from(mountains,scope,781,[])
		assert(repeated.groups==revised.groups)
		assert(mountains.groups==original and doc.data==existing)
		assert(revised.groups.Peaks==original.Peaks and revised.groups.Passes==original.Passes)
		if scope!=Mountains.Scope.KEEP_RIDGE:
			assert(revised.groups.Rivers==original.Rivers)
		assert((revised.groups.Forests==original.Forests)==(scope==Mountains.Scope.FOOTHILLS))
		assert((revised.groups.Foothills==original.Foothills)==(scope==Mountains.Scope.FORESTS))
		for tree in revised.groups.Forests:
			assert(doc.land.contains(Document.point(tree)))
			for hill in revised.groups.Foothills:
				var clearance: float = tree.size*0.24 + hill.size*0.39
				assert(Document.point(tree).distance_to(Document.point(hill))>=clearance)
	print("PASS: repeatable selective variations, preserved groups, hill and tree clearance")
	mountains.generate(doc,stroke,80,123,[])
	assert(generated==mountains.items({}))
	mountains.generate(doc,stroke,80,124,[])
	assert(generated!=mountains.items({}))
	doc.data.items.append_array(generated)
	assert(Document.valid(doc.data))
	assert(doc.commit(existing))
	assert(doc.save("res://../.build/range.quill"))
	assert(Document.read("res://../.build/range.quill").items.size()==generated.size())
	assert(doc.history(true) and doc.data==existing)
	assert(doc.history(false) and doc.data.items.size()==generated.size())
	print("PASS: empty ocean, terrain groups, drainage, repeatability, undo, redo, save and reopen")
	quit()
