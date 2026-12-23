extends SceneTree

const Document = preload("res://document.gd")
const Stamp = preload("res://stamp.gd")
const OUT := "res://../.build/"
var editor
var work
var model
var panel

func _init():
	run.call_deferred()

func plant(id: int, at: Vector2, size: float):
	work.symbol = id
	work.sizes.Symbols = size
	work.begin(at)
	work.finish()

func anchor(index: int) -> Vector2:
	return Stamp.anchor(model.data.items[index])

func button(text: String):
	for b in editor.inspector.find_children("*","Button",true,false):
		if b.text==text:
			b.pressed.emit()
			return
	assert(false,text)

func snapshot(name: String):
	if DisplayServer.get_name()=="headless":
		await process_frame
		await process_frame
		return
	for i in 5: await RenderingServer.frame_post_draw
	assert(editor.sidebar.get_global_rect().end.x<=root.size.x+1)
	assert(root.get_texture().get_image().save_png(OUT+name+".png")==OK)

func export_hash() -> String:
	var path := OUT+"depth-export.png"
	assert(await work.export_png(path,1)==OK)
	return FileAccess.get_sha256(path)

func run():
	editor = load("res://editor.tscn").instantiate()
	editor.draft_path = OUT+"depth-draft.quill"
	root.add_child(editor)
	work = editor.work
	model = editor.model
	panel = editor.layer_panel
	var map := Document.blank("The High Keep")
	map.terrain = Document.read("res://elden.quill").terrain
	editor.replace(map)
	editor.choose("Symbols")
	await process_frame
	await process_frame
	assert(work.art.stack.auto_depth("symbols"))
	var base := Vector2(645,550)
	var behind := Vector2(665,510)
	plant(0,base,154)
	plant(1,behind,90)
	assert(anchor(0)==base and anchor(1).distance_to(behind)<0.001)
	assert(Document.point(model.data.items[0]).y<Document.point(model.data.items[1]).y)
	assert(work.art.images.symbols==[1,0])
	assert(model.data.items[0].id==0 and model.data.items[1].id==1)
	var hit := Vector2(660,482)
	assert(work.art.hit_stack(hit)==[0,1])
	var unchanged: Dictionary = model.data.duplicate(true)
	var sorted_hash := ""
	if DisplayServer.get_name()!="headless":
		sorted_hash = await export_hash()
	panel.symbol_depth.pressed.emit()
	assert(work.art.images.symbols==[0,1] and work.art.hit(hit)==1)
	if DisplayServer.get_name()!="headless":
		assert(await export_hash()!=sorted_hash)
	editor.history(true)
	assert(model.data==unchanged and work.art.hit(hit)==0)
	editor.history(false)
	assert(work.art.hit(hit)==1)
	panel.symbol_depth.pressed.emit()
	editor.choose("Select",0)
	if DisplayServer.get_name()!="headless":
		assert(await export_hash()==sorted_hash)
	var slider = editor.inspector.find_children("*","HSlider",true,false)[0]
	slider.value = 180
	assert(anchor(0)==base and model.data.items[0].size==180)
	var center := Document.point(model.data.items[0])
	button("Center")
	assert(anchor(0)==center and work.art.hit(hit)==1)
	button("Base")
	assert(anchor(0)==base and work.art.hit(hit)==0)
	editor.selection_action("right")
	assert(anchor(0).distance_to(base)<0.001)
	editor.selection_action("mirror")
	editor.selection_action("larger")
	assert(anchor(0).distance_to(base)<0.001)
	editor.choose("Select")
	work.begin(base-Vector2(10,10),false,false,true)
	work.update_stroke(base+Vector2(10,10))
	work.finish()
	assert(work.selection.ids==[0])
	editor.selection_action("move",Vector2(0,-75))
	assert(work.art.images.symbols==[0,1])
	editor.history(true)
	assert(work.art.images.symbols==[1,0])
	editor.choose("Select",1)
	button("To front")
	assert(work.art.images.symbols==[0,1] and model.data.items[1].stamp_depth=="front")
	assert(model.save(OUT+"depth.quill"))
	var saved := Document.read(OUT+"depth.quill")
	assert(saved.items[0].stamp_anchor=="base" and saved.items[1].stamp_depth=="front")
	editor.replace(saved)
	assert(work.art.stack.auto_depth("symbols") and work.art.images.symbols==[0,1])
	editor.choose("Select",1)
	button("Clear depth override")
	assert(work.art.images.symbols==[1,0])
	editor.select_all_visible()
	editor.selection_action("row")
	assert(abs(anchor(0).y-anchor(1).y)<0.001)
	editor.selection_action("copy")
	editor.selection_action("paste")
	assert(anchor(2).distance_to(anchor(0)+Vector2(24,24))<0.001)
	print("PASS: base placement, hit stack, exports, pivot edits, region selection, movement, manual overrides, undo and persistence")
	var legacy := Document.blank("Old map")
	legacy.erase("layer_stack")
	legacy.items = [Stamp.make(0,base,130,"center"),Stamp.make(2,behind,70,"center")]
	editor.replace(legacy)
	assert(work.art.images.symbols==[0,1] and not work.art.stack.auto_depth("symbols"))
	assert(anchor(0)==base and not model.data.has("layer_stack"))
	panel.change("symbols","auto_depth")
	assert(work.art.images.symbols==[1,0])
	panel.change("symbols","layer","Village")
	var custom: String = panel.active
	panel.set_destination(custom)
	work.brush = true
	work.symbol = 2
	work.sizes.Symbols = 90
	work.begin(Vector2(640,530))
	work.update_stroke(Vector2(640,330))
	work.finish()
	assert(model.last_stroke.size()>3)
	for idx in range(2,model.data.items.size()):
		assert(abs(anchor(idx).y-(530-(idx-2)*90*0.46))<0.001)
	assert(work.art.images[custom][0]==2)
	panel.change(custom,"auto_depth")
	assert(work.art.images[custom][-1]==2 and work.art.hit(hit)==2)
	panel.change(custom,"lock")
	assert(panel.symbol_depth.disabled and work.art.hit(hit)==0)
	panel.change(custom,"auto_depth")
	assert(work.art.stack.auto_depth(custom))
	panel.change(custom,"lock")
	var bad: Dictionary = model.data.duplicate(true)
	bad.layer_stack[0].auto_depth = "yes"
	assert(not Document.valid(bad))
	bad = model.data.duplicate(true)
	bad.items[1].stamp_anchor = "corner"
	assert(not Document.valid(bad))
	bad = model.data.duplicate(true)
	bad.items[0].stamp_depth = 2
	assert(not Document.valid(bad))
	var mixed := [Stamp.make(0,base,100,"base"),{"layer":"paths"},Stamp.make(2,behind,50,"base"),Stamp.make(1,behind,50,"base")]
	var order := [0,1,2,3]
	Stamp.sort_depth(order,mixed)
	assert(order==[2,1,3,0])
	print("PASS: legacy drawing order, repeated variable sizes, custom layers, lock protection, stable ties, mixed slots and validation")
	var sample := Document.read("res://elden.quill")
	editor.replace(sample)
	editor.choose("Symbols")
	panel.change("symbols","auto_depth")
	work.brush = false
	plant(1,Vector2(460,560),106)
	plant(0,Vector2(515,535),144)
	plant(2,Vector2(555,555),87)
	plant(8,Vector2(445,519),72)
	plant(15,Vector2(402,578),70)
	work.symbol = 0
	work.sizes.Symbols = 110
	editor.choose("Symbols")
	work.cursor = Vector2(775,570)
	work.overlay.queue_redraw()
	await snapshot("symbol-anchors")
	assert(editor.symbol_grid.get_parent().size.y>=70)
	var mode = editor.placement_row.find_children("*","OptionButton",true,false)[0]
	mode.item_selected.emit(1)
	plant(2,base,100)
	assert(Document.point(model.data.items[-1])==base)
	mode.item_selected.emit(2)
	plant(8,behind,110)
	assert(anchor(-1).distance_to(behind)<0.001)
	editor.history(true)
	editor.history(true)
	editor.choose("Select",model.data.items.size()-4)
	await snapshot("building-depth")
	editor.flush_draft()
	print("PASS: placement mode controls and selection at ",root.size)
	quit()
