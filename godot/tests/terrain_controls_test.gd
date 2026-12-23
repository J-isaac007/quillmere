extends SceneTree

const Document = preload("res://document.gd")
const OUT := "res://../.build/"
var editor
var model
var work
var panel
var key: String

func _init():
	run.call_deferred()

func send(event: InputEventMouse, p: Vector2):
	if DisplayServer.get_name()=="headless":
		event.position = work.art.transform*p
		work._gui_input(event)
	else:
		event.position = work.art.to_global(p)
		root.push_input(event)

func click(p: Vector2, down: bool, right := false, twice := false):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.pressed = down
	event.double_click = twice
	send(event,p)

func drag(a: Vector2, b: Vector2, right := false):
	click(a,true,right)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_RIGHT if right else MOUSE_BUTTON_MASK_LEFT
	send(motion,b)
	click(b,false,right)

func button(caption: String):
	for b in panel.view.find_children("*","Button",true,false):
		if b.text==caption:
			b.pressed.emit()
			return
	assert(false,caption)

func capture(name: String):
	if DisplayServer.get_name()=="headless": return
	for i in 4: await RenderingServer.frame_post_draw
	assert(panel.accept.get_global_rect().end.y<=root.size.y+1)
	assert(editor.sidebar.get_global_rect().end.x<=root.size.x+1)
	assert(root.get_texture().get_image().save_png(OUT+name+".png")==OK)

func test_clearance():
	var d := Document.new()
	d.land.image.fill(Color.WHITE)
	var p := Vector2(300,300)
	d.obstacles.append(Vector3(320,300,8))
	d.names.append(Rect2(280,275,10,10))
	d.lines.append([PackedVector2Array([Vector2(200,312),Vector2(400,312)]),3])
	assert(d.free_ground(p,5))
	for field in ["symbols","routes","labels"]:
		d.clearance = {}
		d.clearance[field] = 18
		assert(not d.free_ground(p,5))
	d.clearance = {}
	assert(d.free_ground(Vector2(10,100),5))
	d.clearance = {"shore":12}
	assert(not d.free_ground(Vector2(10,100),5))
	print("PASS: independent extra symbol, route, label and shore clearance")

func run():
	test_clearance()
	editor = load("res://editor.tscn").instantiate()
	editor.draft_path = OUT+"controls-draft.quill"
	root.add_child(editor)
	work = editor.work
	model = editor.model
	panel = editor.regen
	editor.replace(Document.read("res://../examples/Stormspine-linked.quill"))
	key = model.data.generation_groups.keys()[0]
	editor.choose("Select")
	editor.select_terrain(key,"Peaks")
	var pinned: int = work.selection.ids[0]
	editor.choose("Select",pinned)
	editor.pin_terrain(key,"feature",true)
	editor.select_terrain(key,"Forests")
	var handmade: int = work.selection.ids[0]
	editor.choose("Select",handmade)
	editor.selection_action("move",Vector2(4,4))
	editor.select_terrain(key)
	work.rng.seed = 777
	var saved: Dictionary = model.data.duplicate(true)
	var group: Dictionary = saved.generation_groups[key]
	var steps: int = model.undo.size()
	panel.open(key)
	button("Spine")
	await process_frame
	await process_frame
	work.fit()
	var seed_value: int = panel.variation
	var spine = panel.tools.spine
	var start: Vector2 = spine.handles[2]
	var target := start+Vector2(15,86)
	var middle: Vector2 = spine.handles[0].lerp(spine.handles[1],0.5)
	click(middle,true,false,true)
	click(middle,false)
	assert(spine.handles.size()==8)
	click(middle,true,true)
	click(middle,false,true)
	assert(spine.handles.size()==7)
	drag(start,target)
	assert(spine.handles[2].distance_to(target)<1)
	assert(spine.project(start).distance_to(target)<1)
	assert(panel.preview.group.stroke==group.stroke and panel.preview.group.spine!=group.stroke)
	assert(panel.preview.proposal.data.items[pinned]==saved.items[pinned])
	assert(panel.preview.proposal.data.items[handmade]==saved.items[handmade])
	var moved := false
	for i in saved.items.size():
		var item: Dictionary = saved.items[i]
		if group.members[item.object_id]!="Peaks": continue
		var next := Document.point(panel.preview.proposal.data.items[i])
		if next.distance_to(Document.point(item))>30 and next.distance_to(target)<60: moved = true
	assert(moved)
	await capture("ridge-edit")
	button("Reset spine")
	assert(not panel.preview.group.has("spine"))
	drag(start,target)
	assert(panel.preview.group.has("spine"))
	print("PASS: insert, remove, drag and reset a ridge handle, peak relocation and pin protection")
	button("Mask")
	var mask = panel.tools.mask
	var brush = panel.instructions.find_children("*","HSlider",true,false)[0]
	brush.value = 290
	drag(Vector2(420,410),Vector2(742,390))
	assert(mask.contains(start) and mask.contains(target) and not mask.contains(Vector2(950,400)))
	brush.value = 64
	drag(Vector2(700,370),Vector2(700,445),true)
	assert(not mask.contains(Vector2(700,401)))
	assert(not mask.covers(PackedVector2Array([Vector2(630,410),Vector2(760,410)])))
	assert(mask.strokes.size()==2)
	assert(panel.preview.skipped["Outside mask"]>0)
	assert(not panel.preview.changed_indices.is_empty())
	for i in panel.preview.changed_indices:
		assert(panel.preview.in_mask(saved.items[i]))
		assert(panel.preview.in_mask(panel.preview.proposal.data.items[i]))
	var same: Dictionary = panel.preview.proposal.data.duplicate(true)
	panel.refresh()
	assert(panel.preview.proposal.data==same)
	await capture("paint-mask")
	panel.spacing_button.pressed.emit()
	var sliders = panel.spacing.find_children("*","HSlider",true,false)
	for i in sliders.size(): sliders[i].value = 3+i
	assert(panel.tools.margins=={"symbols":3,"routes":4,"labels":5,"shore":6})
	assert(panel.variation==seed_value and model.data==saved)
	assert(panel.preview.proposal.data.items!=same.items)
	button("Pan")
	await capture("spacing")
	button("Mask")
	panel.show_original(true)
	drag(Vector2(630,410),Vector2(720,410))
	assert(mask.strokes.size()==2 and panel.accept.disabled)
	panel.show_original(false)
	editor.flush_draft()
	assert(Document.read(editor.draft_path)==saved)
	var candidate: Dictionary = panel.preview.proposal.data
	panel.apply()
	assert(model.data.items[handmade]==saved.items[handmade] and model.data.items[pinned]==saved.items[pinned])
	assert(model.undo.size()==steps+1 and model.data==candidate)
	assert(model.data.generation_groups[key].edited==group.edited)
	editor.history(true)
	assert(model.data==saved)
	editor.history(false)
	assert(model.data==candidate)
	assert(model.save(OUT+"terrain-controls.quill"))
	var loaded := Document.read(OUT+"terrain-controls.quill")
	assert(loaded==JSON.parse_string(JSON.stringify(candidate,"",false,true)))
	for bad in [{"mask":[{"points":[1],"diameter":50,"erase":false}]},{"spine":[3,4]},{"clearance":{"routes":-2}}]:
		var corrupt := loaded.duplicate(true)
		corrupt.generation_groups[key][bad.keys()[0]] = bad.values()[0]
		assert(not Document.valid(corrupt))
	editor.replace(loaded)
	editor.choose("Select")
	editor.select_terrain(key)
	panel.open(key)
	assert(panel.tools.mask.contains(target) and not panel.tools.mask.contains(Vector2(700,401)))
	assert(panel.tools.spine.handles[2].distance_to(target)<1)
	assert(panel.tools.margins.routes==4)
	button("Mask")
	button("Clear")
	button("Reset spacing")
	assert(not panel.preview.group.has("mask") and not panel.preview.group.has("clearance"))
	panel.close()
	assert(model.data==loaded and not work.reviewing)
	print("PASS: interpolated brush strokes, erased holes, mask bounds, spacing controls, compare, validation, undo and reopen")
	editor.choose("Forest")
	work.begin(Vector2(720,600))
	work.update_stroke(Vector2(970,650))
	work.finish()
	key = model.data.generation_groups.keys()[-1]
	editor.choose("Select")
	editor.select_terrain(key)
	panel.open(key)
	assert(not panel.mode_buttons.has("Spine"))
	button("Mask")
	drag(Vector2(660,610),Vector2(773,610))
	assert(panel.preview.changed.Forests>0 and panel.preview.skipped["Outside mask"]>0)
	for i in panel.preview.changed_indices:
		assert(panel.preview.in_mask(model.data.items[i]) and panel.preview.in_mask(panel.preview.proposal.data.items[i]))
	panel.close()
	editor.flush_draft()
	print("PASS: painted forest brush group at ",root.size)
	quit()
