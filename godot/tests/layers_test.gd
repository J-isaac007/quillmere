extends SceneTree

const Document = preload("res://document.gd")
const Layers = Document.Layers
var editor
var work
var model
var panel

func _init():
	test.call_deferred()

func frames():
	for i in 5:
		await RenderingServer.frame_post_draw

func capture():
	await frames()
	assert(root.get_texture().get_image().save_png("res://../.build/layers.png")==OK)
	assert(editor.sidebar.get_global_rect().end.x<=root.size.x+1)
	assert(panel.manager.get_global_rect().end.y<=root.size.y+1)

func pixel() -> Color:
	var file := "res://../.build/layer-test.png"
	assert(await work.export_png(file,1)==OK)
	return Image.load_from_file(file).get_pixel(600,450)

func pointer(point: Vector2, pressed: bool):
	var e := InputEventMouseButton.new()
	e.position = point
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	root.push_input(e)

func click_named(parent: Control, caption: String):
	await frames()
	for b in parent.find_children("*","Button",true,false):
		if b.text==caption and b.is_visible_in_tree():
			var center: Vector2 = b.get_global_rect().get_center()
			pointer(center,true)
			pointer(center,false)
			await frames()
			return
	assert(false,"Missing "+caption)

func test():
	editor = load("res://editor.tscn").instantiate()
	editor.draft_path = "res://../.build/layers-draft.quill"
	root.add_child(editor)
	work = editor.work
	model = editor.model
	panel = editor.layer_panel
	editor.replace(Document.read("res://elden.quill"))
	editor.choose("Select")
	await click_named(editor.sidebar,"Manage")
	assert(panel.view.visible)
	await click_named(panel.view,"Folder")
	var dialog = editor.get_child(-1)
	assert(dialog is ConfirmationDialog)
	dialog.get_child(0).text = "Landscape"
	dialog.confirmed.emit()
	dialog.hide()
	await frames()
	assert(work.art.stack.rows[panel.active].title=="Landscape")
	var folder: String = panel.active
	panel.change("symbols","parent",folder)
	panel.change("rivers","parent",folder)
	panel.change("paths","parent",folder)
	panel.change("rivers","lock")
	panel.change("symbols","opacity",80)
	panel.change("paths","rename","Roads & trails")
	panel.select("symbols")
	await capture()
	await click_named(panel.view,"Done")
	assert(not panel.view.visible)
	assert(work.art.stack.alpha.symbols==0.8)
	assert(work.art.stack.locked.rivers)
	panel.change(folder,"opacity",50)
	assert(work.art.stack.alpha.symbols==0.4)
	panel.change(folder,"lock")
	editor.select_all_visible()
	for idx in work.selection.ids:
		assert(model.data.items[idx].layer=="labels")
	panel.change(folder,"visibility")
	assert(work.art.stack.alpha.symbols==0.0)
	panel.change("labels","solo")
	assert(work.art.stack.alpha.symbols==0.0 and work.art.stack.alpha.labels==1.0)
	panel.change("labels","solo")
	assert(work.art.stack.alpha.symbols==0.0)
	panel.change(folder,"visibility")
	panel.change(folder,"folder","Peaks")
	var nested: String = panel.active
	panel.change(folder,"parent",nested)
	assert(work.art.stack.rows[folder].parent=="")
	panel.change("symbols","parent",nested)
	assert(work.art.stack.depth.symbols==2 and work.art.stack.locked.symbols)
	assert(model.save("res://../.build/layers.quill"))
	var loaded := Document.read("res://../.build/layers.quill")
	assert(not loaded.is_empty())
	var restored := Layers.new(loaded)
	assert(restored.locked.symbols and restored.alpha.symbols==0.4 and restored.rows.paths.title=="Roads & trails")
	restored.rows[folder].parent = nested
	assert(not Document.valid(loaded))
	print("PASS: nested folders, inheritance, solo restoration, persistence and cycle rejection at ", root.size)
	var doc := Document.blank("Ordering")
	doc.items = [
		{"layer":"paths","size":16,"style":"solid","points":[400,450,800,450]},
		{"layer":"rivers","size":16,"style":"river","points":[600,260,600,720]}]
	editor.replace(doc)
	editor.choose("Select")
	var cross := Vector2(600,450)
	var road := await pixel()
	assert(road.r>road.b and work.art.hit(cross)==0)
	panel.change("rivers","up")
	var river := await pixel()
	assert(river.b>river.r and work.art.hit(cross)==1)
	panel.open("rivers")
	await frames()
	var past: int = model.undo.size()
	var center: Vector2 = panel.opacity.get_global_rect().get_center()
	pointer(center,true)
	pointer(center,false)
	await frames()
	assert(abs(work.art.stack.alpha.rivers-0.5)<0.02)
	assert(model.undo.size()==past+1)
	editor.history(true)
	await frames()
	assert(work.art.stack.alpha.rivers==1)
	var end: Vector2 = panel.opacity.get_global_rect().end
	pointer(Vector2(end.x-9,center.y),true)
	for i in range(1,7):
		var motion := InputEventMouseMotion.new()
		motion.position = Vector2(lerpf(end.x-9,center.x,i/6.0),center.y)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion)
		await process_frame
	pointer(center,false)
	await frames()
	assert(model.undo.size()==past+1)
	assert(work.art.stack.alpha.rivers==0.5)
	var half := await pixel()
	print("Layer pixels ",road," ",river," ",half)
	assert(abs(half.r-(road.r+river.r)/2)<0.035 and abs(half.b-(road.b+river.b)/2)<0.035)
	editor.history(true)
	assert(work.art.stack.alpha.rivers==1)
	editor.history(false)
	assert(work.art.stack.alpha.rivers==0.5)
	panel.change("rivers","lock")
	assert(work.art.hit(cross)==0)
	editor.choose("Rivers")
	work.begin(cross)
	assert(not work.down)
	editor.choose("Eraser")
	work.begin(Vector2(600,600))
	work.finish()
	assert(model.data.items.size()==2)
	editor.choose("Select",0)
	panel.change("paths","layer","Trade routes")
	var custom: String = panel.active
	panel.move_selection()
	assert(model.data.items[0].paint_layer==custom)
	panel.change(custom,"remove")
	assert(work.art.stack.rows.has(custom))
	panel.set_destination(custom)
	editor.choose("Symbols")
	work.begin(Vector2(900,500))
	work.finish()
	assert(model.data.items[-1].paint_layer==custom)
	editor.choose("Select")
	editor.select_all_visible()
	assert(work.selection.ids==[0,2])
	editor.selection_action("copy")
	panel.change(custom,"lock")
	assert(work.selection.ids.is_empty())
	editor.selection_action("paste")
	assert(model.data.items.size()==3)
	editor.choose("Forest")
	work.begin(cross)
	assert(not work.down)
	editor.choose("Range")
	work.begin(cross)
	assert(not work.down)
	panel.change(custom,"lock")
	panel.change(custom,"visibility")
	assert(work.art.hit(cross)==-1)
	panel.change(custom,"visibility")
	panel.change("land","lock")
	editor.choose("Land")
	work.begin(cross)
	assert(not work.down)
	assert(model.save("res://../.build/custom-layers.quill"))
	assert(Document.read("res://../.build/custom-layers.quill").items[0].paint_layer==custom)
	editor.flush_draft()
	print("PASS: stacked picking and PNG order, group compositing, slider undo/redo, custom targets and locked editing")
	quit()
