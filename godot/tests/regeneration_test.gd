extends SceneTree

const Document = preload("res://document.gd")
const Generation = Document.Generation
const OUT := "res://../.build/"
var editor
var model
var work
var panel
var key: String

func _init():
	run.call_deferred()

func press(code: Key, down := true):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	editor._input(event)

func select(indices: Array):
	editor.choose("Select")
	work.selection.ids = indices
	work.selection_updated()

func set_scope(scope: String):
	panel.scope.selected = panel.scopes.find(scope)
	assert(panel.scope.selected>=0)
	panel.scope.item_selected.emit(panel.scope.selected)

func capture():
	if DisplayServer.get_name()=="headless": return
	for i in 5: await RenderingServer.frame_post_draw
	assert(editor.sidebar.get_global_rect().end.x<=root.size.x+1)
	assert(panel.accept.get_global_rect().end.y<=root.size.y+1)
	assert(root.get_texture().get_image().save_png(OUT+"regeneration.png")==OK)

func check_group():
	editor.replace(Document.read("res://../examples/Stormspine-linked.quill"))
	key = model.data.generation_groups.keys()[0]
	editor.choose("Select")
	work.rng.seed = 721
	editor.select_terrain(key,"Passes")
	var pass_idx: int = work.selection.ids[0]
	var pass_id: String = model.data.items[pass_idx].object_id
	select([pass_idx])
	editor.pin_terrain(key,"feature",true)
	editor.history(true)
	assert(not Generation.pinned(model.data.generation_groups[key],pass_id))
	editor.history(false)
	assert(Generation.pinned(model.data.generation_groups[key],pass_id))
	editor.select_terrain(key,"Rivers")
	var rivers: Array = work.selection.ids.duplicate()
	select([rivers[0]])
	editor.pin_terrain(key,"outlet",true)
	select([rivers[1]])
	editor.pin_terrain(key,"source",true)
	editor.select_terrain(key,"Forests")
	var trees: Array = work.selection.ids.duplicate()
	select(trees.slice(0,3))
	editor.selection_action("move",Vector2(4,5))
	select([trees[3]])
	editor.pin_terrain(key,"feature",true)
	editor.select_terrain(key,"Peaks")
	var peak: int = work.selection.ids[0]
	select([peak])
	editor.pin_terrain(key,"feature",true)
	var before: Dictionary = model.data.duplicate(true)
	var steps: int = model.undo.size()
	assert(before.generation_groups[key].edited.size()==3)
	editor.select_terrain(key)
	if DisplayServer.get_name()!="headless":
		assert(await work.export_png(OUT+"before-preview.png",1)==OK)
	panel.open(key)
	assert(work.reviewing and work.art.model!=model)
	var candidate: Dictionary = panel.preview.proposal.data
	print("Whole range: ",panel.preview.changed," kept ",panel.preview.skipped)
	for role in Generation.ROLES: assert(panel.preview.changed.has(role))
	for idx in [peak,pass_idx]+trees.slice(0,4):
		assert(candidate.items[idx]==before.items[idx])
	assert(candidate.items[rivers[0]].points.slice(-2)==before.items[rivers[0]].points.slice(-2))
	assert(candidate.items[rivers[1]].points.slice(0,2)==before.items[rivers[1]].points.slice(0,2))
	assert(candidate.items[rivers[0]]!=before.items[rivers[0]])
	for i in before.items.size():
		assert(before.items[i].object_id==candidate.items[i].object_id)
	panel.highlight.button_pressed = true
	assert(work.overlay.visible and not work.review_indices.is_empty())
	for i in candidate.items.size():
		assert((i in work.review_indices)==(candidate.items[i]!=before.items[i]))
	if DisplayServer.get_name()!="headless":
		assert(await work.export_png(OUT+"in-preview.png",1)==OK)
		assert(FileAccess.get_sha256(OUT+"before-preview.png")==FileAccess.get_sha256(OUT+"in-preview.png"))
	press(KEY_C)
	assert(panel.accept.disabled and work.art.model==model)
	press(KEY_ENTER)
	assert(work.reviewing)
	press(KEY_C,false)
	assert(not panel.accept.disabled and work.art.model.data==candidate)
	press(KEY_DELETE)
	press(KEY_RIGHT)
	work.begin(Vector2(520,380))
	assert(not work.down and model.data==before)
	editor.flush_draft()
	assert(Document.read(editor.draft_path)==before)
	press(KEY_ESCAPE)
	assert(not work.reviewing and model.undo.size()==steps and model.data==before and work.art.model==model)
	print("PASS: all five roles, protected features, endpoints, compare, clean draft and discard")
	panel.open(key)
	set_scope("Forests")
	panel.reroll.pressed.emit()
	assert(panel.preview.changed.keys()==["Forests"] and panel.preview.changed.Forests>20)
	candidate = panel.preview.proposal.data
	for i in before.items.size():
		if i not in trees.slice(4): assert(candidate.items[i]==before.items[i])
	await capture()
	assert(model.data==before)
	press(KEY_ENTER)
	assert(not work.reviewing and model.data==candidate and model.undo.size()==steps+1)
	assert(model.data.generation_groups==before.generation_groups)
	editor.history(true)
	assert(model.data==before)
	editor.history(false)
	assert(model.data==candidate)
	assert(model.save(OUT+"regenerated.quill"))
	var saved := Document.read(OUT+"regenerated.quill")
	# JSON numbers reopen as floats, including the numeric artwork index.
	assert(saved==JSON.parse_string(JSON.stringify(candidate,"",false,true)))
	for i in [peak,pass_idx]+rivers+trees.slice(0,4):
		assert(saved.items[i]==before.items[i])
	assert(saved.generation_groups==before.generation_groups)
	editor.replace(saved)
	var corrupt := saved.duplicate(true)
	corrupt.generation_groups[key].pins[pass_id].source = true
	assert(not Document.valid(corrupt))
	corrupt = saved.duplicate(true)
	corrupt.generation_groups[key].pins[Generation.new_id()] = {"feature":true}
	assert(not Document.valid(corrupt))
	select([pass_idx])
	editor.detach_terrain(key)
	assert(not model.data.generation_groups[key].pins.has(pass_id))
	editor.history(true)
	select([pass_idx])
	editor.selection_action("delete")
	assert(not model.data.generation_groups[key].pins.has(pass_id))
	editor.history(true)
	select(trees.slice(0,4))
	panel.open(key)
	assert(panel.accept.disabled and panel.reroll.disabled)
	panel.close()
	select(trees.slice(0,12))
	panel.open(key)
	assert(panel.preview.changed.Forests>0)
	for i in before.items.size():
		if i not in trees.slice(4,12): assert(panel.preview.proposal.data.items[i]==model.data.items[i])
	editor.choose("Select")
	assert(not work.reviewing)
	editor.layer_panel.change("symbols","lock")
	editor.select_terrain(key)
	panel.open(key)
	set_scope("Forests")
	assert(panel.accept.disabled and panel.preview.skipped["Locked or hidden"]>0)
	panel.close()
	editor.layer_panel.change("symbols","lock")
	editor.toggle_layer("rivers")
	editor.choose("Select")
	editor.select_terrain(key)
	panel.open(key)
	set_scope("Rivers")
	assert(panel.accept.disabled and panel.preview.skipped["Locked or hidden"]==rivers.size())
	panel.close()
	editor.toggle_layer("rivers")
	editor.select_terrain(key)
	panel.open(key)
	panel.apply()
	assert(model.data.items[rivers[0]].points.slice(-2)==before.items[rivers[0]].points.slice(-2))
	assert(model.data.items[rivers[1]].points.slice(0,2)==before.items[rivers[1]].points.slice(0,2))
	assert(model.data.generation_groups[key].edited.size()==3)
	print("PASS: forest scope, single undo and redo, reopen, invalid pin rejection, detach, delete, selection and locks")

func brush():
	var map := Document.read("res://elden.quill")
	map.items.clear()
	map.terrain = [{"size":0,"seed":55,"erase":false,"points":[410,410,1050,410,1050,492,410,492]}]
	editor.replace(map)
	editor.choose("Forest")
	work.trees = 1
	work.sizes.Forest = 108
	work.density = 2.0
	work.begin(Vector2(460,450))
	work.update_stroke(Vector2(925,450))
	work.finish()
	assert(model.data.items.size()>10)
	key = model.data.generation_groups.keys()[0]
	select([0])
	editor.pin_terrain(key,"feature",true)
	select([1])
	editor.selection_action("move",Vector2(2,0))
	editor.select_terrain(key)
	var prior: Dictionary = model.data.duplicate(true)
	panel.open(key)
	assert(panel.preview.changed.Forests>0)
	panel.apply()
	assert(model.data.items.slice(0,2)==prior.items.slice(0,2))
	assert(model.data.items.size()==prior.items.size())
	for tree in model.data.items:
		assert(tree.id in [8,9] and model.land.contains(Document.point(tree)))
	assert(model.data.generation_groups[key].edited.size()==1)
	editor.pin_terrain(key,"feature",true)
	var steps: int = model.undo.size()
	panel.open(key)
	panel.apply()
	assert(work.reviewing and panel.accept.disabled and model.undo.size()==steps)
	panel.close()
	editor.pin_terrain(key,"feature",false)
	panel.open(key)
	assert(panel.preview.changed.Forests>0 and panel.preview.skipped["Hand edited"]==1)
	panel.close()
	print("PASS: dense brush on narrow land, species, all pinned, unpin and sticky manual edits")

func run():
	editor = load("res://editor.tscn").instantiate()
	editor.draft_path = OUT+"regeneration-draft.quill"
	root.add_child(editor)
	model = editor.model
	work = editor.work
	panel = editor.regen
	await check_group()
	brush()
	editor.flush_draft()
	print("Regeneration checks finished at ",root.size)
	quit()
