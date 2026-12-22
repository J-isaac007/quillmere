extends SceneTree

const Document = preload("res://document.gd")
var editor
var work
var model

func _init():
	test.call_deferred()

func key(code: Key, ctrl := false, shift := false):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	root.push_input(event)

func pointer(p: Vector2, down: bool, shift := false, alt := false, ctrl := false):
	var e := InputEventMouseButton.new()
	e.position = work.art.to_global(p)
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.shift_pressed = shift
	e.alt_pressed = alt
	e.ctrl_pressed = ctrl
	root.push_input(e)

func motion(p: Vector2):
	var e := InputEventMouseMotion.new()
	e.position = work.art.to_global(p)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e)

func gesture(path: Array, shift := false, alt := false, ctrl := false):
	pointer(path[0],true,shift,alt,ctrl)
	for p in path.slice(1):
		motion(p)
	pointer(path[-1],false,shift,alt,ctrl)

func button_named(text: String) -> Button:
	for b in editor.inspector.find_children("*","Button",true,false):
		if b.text==text:
			return b
	return null

func capture(name: String):
	for i in 5:
		await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://../.build/"+name+".png")==OK)

func test():
	editor = load("res://editor.tscn").instantiate()
	editor.draft_path = "res://../.build/selection-test-draft.quill"
	root.add_child(editor)
	work = editor.work
	model = editor.model
	var sel = work.selection
	editor.replace(Document.read("res://elden.quill"))
	key(KEY_V)
	await process_frame
	await process_frame
	gesture([Vector2(476,231),Vector2(815,385)],false,false,true)
	assert(sel.ids.size()>2)
	await capture("multi")
	assert(editor.sidebar.get_global_rect().end.x<=root.size.x+1)
	assert(button_named("Clear").get_global_rect().end.y<=root.size.y)
	assert(await work.export_png("res://../.build/selection-visible.png",1)==OK)
	key(KEY_ESCAPE)
	assert(await work.export_png("res://../.build/selection-cleared.png",1)==OK)
	var visible := Image.load_from_file("res://../.build/selection-visible.png")
	var cleared := Image.load_from_file("res://../.build/selection-cleared.png")
	assert(visible.get_data()==cleared.get_data())
	var doc := Document.blank("Selection")
	doc.items = [
		{"layer":"symbols","id":0,"x":300,"y":300,"size":60,"name":"Keep","note":"Secret"},
		{"layer":"symbols","id":8,"x":500,"y":300,"size":60,"name":"","note":""},
		{"layer":"labels","x":500,"y":500,"size":30,"angle":0,"name":"Town","note":"Note","style":"plain"},
		{"layer":"paths","size":4,"style":"road","points":[170,400,800,400]},
		{"layer":"rivers","size":3,"style":"river","points":[450,100,450,750]}]
	doc.hidden = ["rivers"]
	editor.replace(doc)
	editor.choose("Select")
	await process_frame
	await process_frame
	var history_size: int = model.undo.size()
	var rect := [Vector2(230,240),Vector2(570,450)]
	work.magnify(1.25,work.size/2)
	gesture(rect)
	assert(sel.ids==[0,1,3])
	work.fit()
	gesture([Vector2(500,500)],true)
	assert(sel.ids==[0,1,2,3])
	gesture([Vector2(510,320),Vector2(470,270)],false,true)
	assert(sel.ids==[0,2,3])
	button_named("Lasso").pressed.emit()
	assert(sel.lasso)
	var loop := [Vector2(210,210),Vector2(390,210),Vector2(390,430),Vector2(600,430),Vector2(600,540),Vector2(210,540)]
	gesture(loop)
	assert(sel.ids==[0,2,3])
	gesture([Vector2(300,300),Vector2(560,300),Vector2(560,340),Vector2(300,340)],true)
	assert(sel.ids==[0,1,2,3])
	assert(model.undo.size()==history_size)
	var initial = model.data.duplicate(true)
	pointer(Vector2(300,300),true)
	motion(Vector2(380,350))
	key(KEY_ESCAPE)
	pointer(Vector2(380,350),false)
	assert(model.data==initial and not work.down)
	gesture([Vector2(300,300),Vector2(350,360)])
	assert(model.undo.size()==history_size+1)
	assert(abs(model.data.items[3].points[0]-220)<0.01)
	assert(model.data.items[4]==initial.items[4])
	assert(Document.point(model.data.items[2]).distance_to(Vector2(550,560))<0.01)
	key(KEY_Z,true)
	assert(model.data==initial)
	key(KEY_Y,true)
	key(KEY_Z,true)
	key(KEY_A,true)
	assert(sel.ids==[0,1,2,3])
	key(KEY_RIGHT,false,true)
	assert(model.data.items[0].x==310 and model.data.items[3].points[0]==180)
	key(KEY_LEFT)
	assert(model.data.items[0].x==309)
	key(KEY_G,true)
	assert(model.data.items[0].edit_group==model.data.items[2].edit_group)
	key(KEY_ESCAPE)
	gesture([Vector2(309,300)])
	assert(sel.ids==[0,1,2,3])
	key(KEY_C,true)
	key(KEY_V,true)
	assert(sel.ids==[5,6,7,8] and model.data.items[5].note=="Secret")
	assert(model.data.items[5].edit_group!=model.data.items[0].edit_group)
	key(KEY_G,true,true)
	assert(not model.data.items[6].has("edit_group"))
	key(KEY_DELETE)
	assert(model.data.items.size()==5)
	key(KEY_Z,true)
	assert(model.data.items.size()==9)
	key(KEY_Y,true)
	key(KEY_A,true)
	key(KEY_D,true)
	assert(sel.ids==[5,6,7,8])
	button_named("Rotate +15°").pressed.emit()
	assert(model.data.items[7].angle==15 and model.data.items[5].stamp_angle==15)
	button_named("Mirror").pressed.emit()
	assert(model.data.items[5].stamp_flip and model.data.items[7].angle==-15)
	editor.selection_action("larger")
	assert(is_equal_approx(model.data.items[5].size,66))
	editor.selection_action("smaller")
	assert(is_equal_approx(model.data.items[5].size,60))
	assert(model.save("res://../.build/multi.quill"))
	var reopened := Document.read("res://../.build/multi.quill")
	assert(reopened.items[5].stamp_flip and reopened.items[5].edit_group==reopened.items[8].edit_group)
	assert(reopened.items[5].note=="Secret")
	var group_check := preload("res://selection.gd").new()
	group_check.combine(reopened,[5],group_check.Mode.REPLACE)
	assert(group_check.ids==[5,6,7,8])
	editor.selection_action("row")
	assert(is_equal_approx(model.data.items[5].y,model.data.items[7].y))
	editor.selection_action("column")
	assert(is_equal_approx(model.data.items[5].x,model.data.items[6].x))
	editor.selection_action("back")
	assert(sel.ids==[0,1,2,3] and model.data.items[0].stamp_flip)
	editor.selection_action("front")
	assert(sel.ids==[5,6,7,8])
	editor.select_filter(2)
	key(KEY_A,true)
	assert(sel.ids==[1,6])
	var before = model.data.duplicate(true)
	editor.selection_action("move",Vector2(-1000,0))
	assert(minf(model.data.items[1].x,model.data.items[6].x)==0)
	assert(is_equal_approx(model.data.items[1].x-model.data.items[6].x,before.items[1].x-before.items[6].x))
	editor.toggle_layer("symbols")
	assert(sel.ids.is_empty())
	editor.flush_draft()
	print("PASS: rectangle, concave lasso, add/subtract, hidden layers, group drag, cancel, history, clipboard, transforms, filters and file round trip at ",root.size)
	quit()
