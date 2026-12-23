extends SceneTree

const Document = preload("res://document.gd")
const OUT := "res://../.build/"
var editor
var work
var model

func _init():
	run.call_deferred()

func key(code: Key, ctrl := false, shift := false):
	var event := InputEventKey.new()
	event.keycode = code
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	event.pressed = true
	root.push_input(event)

func send(e: InputEventMouse, p: Vector2):
	if DisplayServer.get_name()=="headless":
		e.position = work.art.transform*p
		work._gui_input(e)
	else:
		e.position = work.art.to_global(p)
		root.push_input(e)

func gesture(p: Vector2, end := Vector2.ZERO):
	var press := InputEventMouseButton.new()
	press.pressed = true
	press.button_index = MOUSE_BUTTON_LEFT
	send(press,p)
	if end!=Vector2.ZERO:
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		send(motion,end)
		p = end
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	send(release,p)

func button(prefix: String) -> Button:
	for b in editor.inspector.find_children("*","Button",true,false):
		if b.text.begins_with(prefix): return b
	return null

func capture(name: String):
	if DisplayServer.get_name()=="headless": return
	for i in 4: await RenderingServer.frame_post_draw
	assert(editor.sidebar.get_global_rect().end.x<=root.size.x+1)
	assert(root.get_texture().get_image().save_png(OUT+name+".png")==OK)

func set_eraser(kind: int):
	var option = editor.inspector.find_children("*","OptionButton",true,false)[0]
	option.selected = kind
	option.item_selected.emit(kind)
	assert(work.erase_filter==kind)

func run():
	editor = load("res://editor.tscn").instantiate()
	editor.draft_path = OUT+"correction-draft.quill"
	root.add_child(editor)
	model = editor.model
	work = editor.work
	var sel = work.selection
	editor.replace(Document.blank("Crossroads"))
	await process_frame
	await process_frame
	work.fit()
	editor.choose("Select")
	assert(button("Last stroke").disabled)
	editor.choose("Rivers")
	gesture(Vector2(600,220),Vector2(600,760))
	editor.choose("Paths")
	gesture(Vector2(280,450),Vector2(960,450))
	assert(model.data.items.size()==3)
	var ids: Dictionary = model.last_stroke
	assert(ids.size()==2 and ids.has(model.data.items[2].object_id))
	key(KEY_A,true,true)
	assert(work.tool=="Select" and sel.ids==[1,2])
	editor.select_filter(5)
	button("Last stroke").pressed.emit()
	assert(sel.ids==[1])
	editor.select_filter(0)
	editor.layer_panel.change("symbols","lock")
	editor.select_last_stroke()
	assert(sel.ids==[1])
	editor.layer_panel.change("symbols","lock")
	var cross := Vector2(600,450)
	editor.choose("Select")
	var steps: int = model.undo.size()
	gesture(cross)
	assert(work.selected==2 and work.overlap==[2,1,0])
	gesture(cross)
	assert(work.selected==1)
	key(KEY_N)
	assert(work.selected==0)
	button("Next").pressed.emit()
	assert(work.selected==2)
	key(KEY_N,false,true)
	assert(work.selected==0 and model.undo.size()==steps)
	var bridge: Dictionary = model.data.items[2].duplicate(true)
	var x: float = model.data.items[0].points[0]
	gesture(cross,cross+Vector2(25,0))
	assert(abs(model.data.items[0].points[0]-x-25)<0.01 and model.data.items[2]==bridge)
	assert(model.undo.size()==steps+1)
	editor.history(true)
	assert(model.last_stroke==ids)
	editor.layer_panel.change("rivers","up")
	gesture(cross)
	assert(work.overlap==[2,0,1])
	editor.toggle_layer("symbols")
	editor.layer_panel.change("paths","lock")
	gesture(cross)
	assert(work.selected==0 and work.overlap.is_empty())
	editor.layer_panel.change("paths","lock")
	editor.toggle_layer("symbols")
	editor.select_filter(6)
	gesture(cross)
	assert(work.selected==0 and work.overlap.is_empty())
	print("PASS: stroke with bridge, type filters, overlap order, wrap, shortcuts, lower-object drag and layer protections")
	editor.choose("Symbols")
	work.brush = true
	work.symbol = 8
	work.sizes.Symbols = 48
	gesture(Vector2(300,550),Vector2(630,550))
	var trees: Dictionary = model.last_stroke
	assert(trees.size()>8)
	editor.choose("Select")
	button("Last stroke").pressed.emit()
	assert(sel.ids.size()==trees.size())
	editor.selection_action("back")
	editor.selection_action("duplicate")
	editor.select_last_stroke()
	for i in sel.ids: assert(trees.has(model.data.items[i].object_id))
	editor.choose("Symbols")
	work.brush = false
	work.symbol = 0
	gesture(Vector2(300,550))
	assert(model.last_stroke.size()==1)
	editor.history(true)
	assert(model.last_stroke==trees)
	editor.history(false)
	editor.choose("Eraser")
	set_eraser(2)
	var before: Dictionary = model.data.duplicate(true)
	steps = model.undo.size()
	gesture(Vector2(300,550),Vector2(630,550))
	assert(model.data.items.size()<before.items.size() and model.data.items[-1].id==0)
	assert(model.undo.size()==steps+1)
	editor.history(true)
	assert(model.data==before and work.erase_filter==2)
	editor.layer_panel.change("symbols","lock")
	steps = model.undo.size()
	gesture(Vector2(300,550))
	assert(model.undo.size()==steps)
	editor.layer_panel.change("symbols","lock")
	editor.toggle_layer("symbols")
	gesture(Vector2(300,550))
	assert(model.data.items==before.items)
	editor.toggle_layer("symbols")
	set_eraser(6)
	gesture(cross)
	assert(not model.data.items.any(func(it): return it.layer=="rivers"))
	assert(model.data.items.any(func(it): return it.layer=="paths"))
	editor.history(true)
	print("PASS: repeated stamps, stable recall through reorder, duplication, undo and redo, filtered erasing through artwork and single undo")
	var island := Document.read("res://elden.quill")
	island.items.clear()
	editor.replace(island)
	assert(model.last_stroke.is_empty())
	editor.history(true)
	assert(model.last_stroke.size()==1)
	editor.history(false)
	assert(model.last_stroke.is_empty())
	editor.choose("Forest")
	work.rng.seed = 44
	gesture(Vector2(610,620),Vector2(830,620))
	var forest: Dictionary = model.last_stroke
	assert(forest.size()>2)
	gesture(Vector2(40,40))
	assert(model.last_stroke==forest)
	editor.choose("Range")
	gesture(Vector2(360,500),Vector2(940,335))
	assert(model.last_stroke==forest)
	work.apply_range()
	editor.choose("Select")
	key(KEY_A,true,true)
	assert(sel.ids.size()>3 and sel.ids.size()==model.data.generation_groups.values()[-1].members.size())
	editor.select_filter(2)
	assert(not sel.ids.is_empty())
	var idx: int = sel.ids[0]
	var at := Document.point(model.data.items[idx])
	editor.choose("Eraser")
	set_eraser(2)
	var erased: int = work.art.hit(at,work.sizes.Eraser/2.0,work.erase_matches)
	var uid: String = model.data.items[erased].object_id
	gesture(at)
	assert(Document.Generation.group_of(model.data,uid)=="")
	editor.choose("Select")
	editor.select_last_stroke()
	assert(sel.ids.size()==model.last_stroke.size()-1)
	editor.history(true)
	editor.select_last_stroke()
	assert(sel.ids.size()==model.last_stroke.size())
	assert(Document.valid(model.data))
	await capture("last-stroke")
	editor.choose("Eraser")
	await capture("filtered-eraser")
	editor.choose("Select")
	editor.select_filter(0)
	for item in model.data.items:
		if item.layer=="symbols" and work.pick_targets(Document.point(item)).size()>1:
			gesture(Document.point(item))
			break
	assert(work.overlap.size()>1)
	await capture("overlap")
	editor.choose("Select")
	var grouped := Document.blank("Stack")
	grouped.items = [
		{"layer":"symbols","id":0,"name":"Keep","note":"","size":85,"x":600,"y":450},
		{"layer":"symbols","id":9,"name":"","note":"","size":60,"x":600,"y":450,"edit_group":3},
		{"layer":"symbols","id":10,"name":"","note":"","size":50,"x":600,"y":450,"edit_group":3},
		{"layer":"labels","name":"Place","style":"plain","angle":0,"note":"","size":40,"x":600,"y":450}]
	editor.replace(grouped)
	editor.choose("Select")
	gesture(cross)
	assert(work.overlap==[3,2,0])
	gesture(cross)
	assert(sel.ids==[1,2])
	gesture(cross)
	assert(work.selected==0)
	editor.choose("Eraser")
	set_eraser(4)
	gesture(cross)
	assert(model.data.items.size()==3 and model.data.items[0].name=="Keep")
	editor.flush_draft()
	assert(not Document.read(editor.draft_path).has("last_stroke"))
	print("PASS: forests, empty gestures, applied ranges, membership, group cycling, labels and document boundaries at ",root.size)
	quit()
