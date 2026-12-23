extends SceneTree

const Document = preload("res://document.gd")
const Generation = Document.Generation
const Mountains = preload("res://mountain_range.gd")
const OUT := "res://../.build/"
var editor
var model
var work

func _init():
	run.call_deferred()

func verify_ids(doc: Dictionary):
	var seen := {}
	for item in doc.terrain+doc.items:
		assert(Generation.valid_id(item.object_id))
		assert(not seen.has(item.object_id))
		seen[item.object_id] = true

func legacy():
	var path := OUT+"upgrade.quill"
	var old := FileAccess.get_file_as_string("res://elden.quill")
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(old)
	file.close()
	var doc := Document.read(path)
	assert(not doc.is_empty() and doc==Document.read(path))
	assert(FileAccess.get_file_as_string(path)==old)
	verify_ids(doc)
	var d := Document.new()
	d.replace(doc)
	assert(d.save(path))
	var backup := d.last_backup
	assert(backup!="" and FileAccess.get_file_as_string(backup)==old)
	assert(d.save(path) and d.last_backup=="")
	assert(Document.read(path)==doc and not doc.has("generation_groups"))
	var bad := doc.duplicate(true)
	bad.items[0].object_id = bad.terrain[0].object_id
	assert(not Document.valid(bad))
	d.replace(bad)
	assert(not d.save(path) and Document.read(path)==doc)
	print("PASS: stable legacy IDs, verified backup, duplicate rejection and original file safety")

func capture():
	if DisplayServer.get_name()=="headless": return
	for i in 5: await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(OUT+"terrain-groups.png")==OK)
	assert(editor.sidebar.get_global_rect().end.x<=root.size.x+1)

func replay_range(record: Dictionary, source: Dictionary):
	var d := Document.new()
	var ground := source.duplicate(true)
	ground.items.clear()
	ground.erase("generation_groups")
	d.replace(ground)
	var plan := Mountains.new()
	plan.generate(d,record.stroke,record.settings.peak_size,record.seed,[])
	for step in record.variations:
		var next := Mountains.new()
		next.vary_from(plan,Generation.SCOPES.find(step.scope),step.seed,[])
		plan = next
	var expected: Array = source.items.duplicate(true)
	for item in expected: item.erase("object_id")
	assert(plan.items(record.settings.extras)==expected)

func replay_forest(record: Dictionary, source: Dictionary):
	var d := Document.new()
	var ground := source.duplicate(true)
	ground.items = ground.items.filter(func(it): return not record.members.has(it.object_id))
	ground.erase("generation_groups")
	d.replace(ground)
	var first: int = d.data.items.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = record.seed
	d.prepare_forest([])
	var config: Dictionary = record.settings
	for i in range(0,record.stroke.size(),2):
		var point := Vector2(record.stroke[i],record.stroke[i+1])
		d.plant(point,config.diameter/2.0,config.density,config.trees,rng)
	var generated: Array = d.data.items.slice(first)
	var expected: Array = source.items.slice(first).duplicate(true)
	for item in generated+expected: item.erase("object_id")
	assert(generated==expected)

func run():
	legacy()
	editor = load("res://editor.tscn").instantiate()
	editor.draft_path = OUT+"generation-draft.quill"
	root.add_child(editor)
	model = editor.model
	work = editor.work
	var island := Document.read("res://elden.quill")
	island.items.clear()
	editor.replace(island)
	editor.choose("Range")
	work.rng.seed = 66
	work.begin(Vector2(352,509))
	for p in [Vector2(434,411),Vector2(562,344),Vector2(661,337),Vector2(745,377),Vector2(864,382),Vector2(970,325)]:
		work.update_stroke(p)
	work.finish()
	work.vary_range(editor.Scope.FORESTS)
	work.vary_range(editor.Scope.FOOTHILLS)
	var stroke = work.range_stroke.duplicate()
	var seed_value = work.range_plan.ridge_seed
	var steps = work.range_plan.variations.duplicate(true)
	assert(steps.size()==2)
	editor.toggle_extra("Rivers")
	assert(not model.data.has("generation_groups"))
	work.apply_range()
	assert(model.data.generation_groups.size()==1)
	var key = model.data.generation_groups.keys()[0]
	var group = model.data.generation_groups[key]
	assert(group.stroke==stroke and group.seed==seed_value and group.variations==steps)
	assert(not group.settings.extras.Rivers and not group.members.values().has("Rivers"))
	assert(group.members.size()==model.data.items.size() and group.edited.is_empty())
	verify_ids(model.data)
	var applied = model.data.duplicate(true)
	editor.history(true)
	assert(model.data.items.is_empty() and not model.data.has("generation_groups"))
	editor.history(false)
	assert(model.data==applied)
	editor.choose("Select")
	editor.select_terrain(key,"Forests")
	var count: int = work.selection.ids.size()
	assert(count>3 and count<group.members.size())
	var idx: int = work.selection.ids[0]
	var uid: String = model.data.items[idx].object_id
	editor.choose("Select",idx)
	editor.selection_action("move",Vector2(5,8))
	editor.selection_action("front")
	assert(model.data.items[-1].object_id==uid)
	assert(model.data.generation_groups[key].edited.keys()==[uid])
	editor.selection_action("copy")
	editor.selection_action("paste")
	assert(model.data.items[-1].object_id!=uid)
	assert(Generation.group_of(model.data,model.data.items[-1].object_id)=="")
	editor.selection_action("duplicate")
	assert(model.data.generation_groups[key].members==group.members)
	verify_ids(model.data)
	editor.select_terrain(key,"Forests")
	editor.selection_action("group")
	assert(model.data.generation_groups[key].edited.size()==1)
	editor.detach_terrain(key)
	assert(model.data.generation_groups[key].members.size()==group.members.size()-count)
	assert(model.data.generation_groups[key].edited.is_empty())
	editor.history(true)
	assert(model.data.generation_groups[key].edited.has(uid))
	editor.select_terrain(key)
	editor.selection_action("delete")
	assert(model.data.generation_groups.is_empty() and model.data.items.size()==2)
	editor.history(true)
	assert(model.data.generation_groups[key].members.has(uid))
	editor.select_terrain(key,"Passes")
	editor.layer_panel.change("paths","lock")
	editor.select_terrain(key)
	assert(work.selection.ids.size()==group.members.size()-group.members.values().count("Passes"))
	editor.layer_panel.change("paths","lock")
	var corrupted = model.data.duplicate(true)
	corrupted.generation_groups[key].members[Generation.new_id()] = "Peaks"
	assert(not Document.valid(corrupted))
	corrupted = model.data.duplicate(true)
	corrupted.generation_groups[Generation.new_id()] = group.duplicate(true)
	assert(not Document.valid(corrupted))
	corrupted = model.data.duplicate(true)
	corrupted.generation_groups[key].variations[0].seed = -1
	assert(not Document.valid(corrupted))
	print("PASS: selective ridge recipe, member IDs, edit tracking, detached copies, delete/undo, layer locks and invalid references")
	editor.choose("Forest")
	work.rng.seed = 44
	work.begin(Vector2(720,600))
	work.update_stroke(Vector2(900,650))
	work.finish()
	assert(model.data.generation_groups.size()==2)
	var forest = model.data.generation_groups.values()[-1]
	assert(forest.kind=="forest" and forest.stroke.size()>2 and forest.members.size()>0)
	assert(model.save(OUT+"generation.quill"))
	var loaded := Document.read(OUT+"generation.quill")
	assert(not loaded.is_empty())
	verify_ids(loaded)
	assert(loaded.generation_groups[key].edited.has(uid))
	assert(loaded.generation_groups[key].members==group.members)
	assert(loaded.generation_groups[key].variations[0].seed==steps[0].seed)
	assert(loaded.generation_groups.values()[-1].members==forest.members)
	replay_range(loaded.generation_groups[key],applied)
	replay_forest(loaded.generation_groups.values()[-1],model.data)
	print("PASS: saved parameters reproduce the original ridge and forest geometry")
	var expected_groups: Dictionary = loaded.generation_groups.duplicate(true)
	editor.replace(loaded)
	assert(model.data.generation_groups==expected_groups)
	editor.choose("Select")
	editor.select_terrain(key,"Peaks")
	assert(work.selection.ids.size()==group.members.values().count("Peaks"))
	await capture()
	editor.select_terrain(key)
	editor.detach_terrain(key)
	assert(not model.data.generation_groups.has(key) and model.data.items.size()==loaded.items.size())
	editor.history(true)
	editor.choose("Eraser")
	var before_count: int = model.data.items.size()
	var erased: int = work.art.hit(Document.point(model.data.items[-1]),work.sizes.Eraser/2.0)
	var removed_id: String = model.data.items[erased].object_id
	work.begin(Document.point(model.data.items[-1]))
	work.finish()
	assert(model.data.items.size()==before_count-1 and Generation.group_of(model.data,removed_id)=="")
	assert(Document.valid(model.data))
	editor.history(true)
	assert(model.data.items[erased].object_id==removed_id)
	editor.flush_draft()
	assert(Document.read(editor.draft_path).generation_groups==expected_groups)
	print("PASS: forest recipe, group selection after reopen, full detach, erasing and restored identities at ",root.size)
	quit()
