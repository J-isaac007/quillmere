extends SceneTree

func _init():
	test.call_deferred()

func capture(file: String):
	for i in 4:
		await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://../.build/"+file+".png")==OK)

func pointer(p: Vector2, pressed: bool):
	var e := InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=pressed
	e.position=p
	root.push_input(e)

func drag_range(work, stroke: Array):
	pointer(work.art.to_global(stroke[0]),true)
	for p in stroke.slice(1):
		var motion := InputEventMouseMotion.new()
		motion.position = work.art.to_global(p)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion)
	pointer(work.art.to_global(stroke[-1]),false)

func press(key: Key):
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	root.push_input(e)

func placed_geometry(items: Array) -> Array:
	var result := items.duplicate(true)
	for item in result:
		assert(item.has("object_id"))
		item.erase("object_id")
	return result

func test():
	var editor = load("res://editor.tscn").instantiate()
	editor.draft_path = "res://../.build/editor-draft.quill"
	root.add_child(editor)
	var model = editor.model
	var work = editor.work
	editor.replace(editor.Document.read("res://elden.quill"))
	await capture("editor")
	assert(editor.symbol_grid.get_child_count()==16)
	assert(work.size.x>500)
	press(KEY_TAB)
	assert(editor.restore_panel.visible and not editor.sidebar.visible)
	editor.restore_panel.pressed.emit()
	assert(editor.sidebar.visible and not editor.restore_panel.visible)
	editor.project_menu(0)
	var popup = editor.get_child(-1)
	assert(popup is ConfirmationDialog)
	popup.select_preset(1)
	var first_coast = popup.draft.terrain
	popup.randomize_coast()
	assert(popup.draft.terrain!=first_coast and model.data.name=="The Elden Isles")
	popup.select_preset(0)
	popup.field.text = "Frosthaven"
	popup.confirmed.emit()
	popup.hide()
	await process_frame
	assert(model.data.name=="Frosthaven" and work.tool=="Range")
	await test_range(editor)
	editor.replace(editor.Document.read("res://elden.quill"))
	await process_frame
	var count: int = model.data.items.size()
	editor.rail.Forest.pressed.emit()
	await capture("forest")
	work.rng.seed = 12
	var target: Vector2 = work.art.to_global(Vector2(688,384))
	pointer(target,true)
	pointer(target,false)
	assert(model.data.items.size()>count)
	assert(model.data.generation_groups.size()==1)
	var forest = model.data.generation_groups.values()[0]
	assert(forest.kind=="forest" and forest.members.size()==model.data.items.size()-count)
	var planted = model.data.duplicate(true)
	editor.history(true)
	assert(model.data.items.size()==count)
	editor.history(false)
	assert(model.data==planted)
	editor.choose("Atlas")
	await capture("atlas")
	assert(editor.inspector.get_child(1).get_child(0).get_child_count() > 6)
	editor.show_place(count-1)
	await capture("select")
	assert(editor.work.selected==count-1)
	var output := "res://../.build/map.png"
	assert(await work.export_png(output,2)==OK)
	var img := Image.load_from_file(output)
	assert(img.get_size()==Vector2i(2800,2100))
	var sea := img.get_pixel(80,90)
	var land := img.get_pixel(1400,730)
	print("PNG sea ",sea," and land ",land)
	assert(sea.b>sea.r and land.r>land.b)
	editor.flush_draft()
	assert(editor.Document.read(editor.draft_path).items.size()==model.data.items.size())
	editor.replace(editor.Document.blank("Drawing tools"))
	work.fit()
	work.begin(Vector2(400,400))
	work.update_stroke(Vector2(650,400))
	work.finish()
	assert(model.land.contains(Vector2(550,400)))
	for key in ["Rivers","Paths","Symbols","Eraser","Labels","Pan","Select"]:
		editor.choose(key)
		await process_frame
	editor.choose("Rivers")
	work.begin(Vector2(500,300))
	work.update_stroke(Vector2(500,500))
	work.finish()
	editor.choose("Paths")
	work.begin(Vector2(350,400))
	work.update_stroke(Vector2(600,400))
	work.finish()
	assert(model.data.items.size()==3 and model.data.items[-1].id==14)
	editor.choose("Select")
	work.begin(Vector2(500,400))
	work.update_stroke(Vector2(525,410))
	work.finish()
	assert(model.data.items[-1].x==525)
	editor.flush_draft()
	print("PASS: native editor, toolbar, pointer forest, undo/redo, atlas, PNG pixels, autosave, land, roads and symbol movement")
	quit()

func test_range(editor):
	var work = editor.work
	var model = editor.model
	var island = editor.Document.read("res://elden.quill")
	island.items = []
	island.name = "The Stormspine"
	editor.replace(island)
	press(KEY_M)
	assert(work.tool=="Range")
	work.rng.seed = 66
	await process_frame
	var stroke := [Vector2(352,509),Vector2(434,411),Vector2(562,344),Vector2(661,337),
		Vector2(745,377),Vector2(864,382),Vector2(970,325)]
	drag_range(work,stroke)
	await capture("ridge")
	assert(model.data.items.is_empty())
	assert(not work.art.preview.is_empty())
	var original = work.range_plan.groups.duplicate(true)
	var view: Transform2D = work.art.transform
	press(KEY_C)
	assert(work.art.preview_hidden and editor.range_apply.disabled)
	press(KEY_ENTER)
	assert(model.data.items.is_empty())
	var release := InputEventKey.new()
	release.keycode = KEY_C
	root.push_input(release)
	assert(not work.art.preview_hidden and work.art.transform==view)
	editor.range_compare.pressed.emit()
	assert(work.art.preview_hidden)
	editor.range_compare.pressed.emit()
	assert(not work.art.preview_hidden)
	editor.range_scope.selected = editor.Scope.FORESTS
	editor.range_counts.Forests[0].pressed.emit()
	assert(editor.range_vary.disabled)
	assert(editor.range_counts.Forests[1].text==str(original.Forests.size()))
	editor.range_counts.Forests[0].pressed.emit()
	editor.range_vary.pressed.emit()
	await capture("variation")
	assert(editor.range_apply.get_global_rect().end.y<=root.size.y)
	var variation = work.range_plan.groups.duplicate(true)
	assert(original.Forests!=variation.Forests)
	for key in ["Peaks","Passes","Rivers","Foothills"]:
		assert(original[key]==variation[key])
	editor.range_previous.pressed.emit()
	assert(work.range_plan.groups==original)
	editor.range_previous.pressed.emit()
	assert(work.range_plan.groups==variation and model.data.items.is_empty())
	var chosen = work.art.preview.duplicate(true)
	press(KEY_ENTER)
	assert(placed_geometry(model.data.items)==chosen and work.previous_plan==null)
	var applied = model.data.duplicate(true)
	var recipe = applied.generation_groups.values()[0]
	assert(recipe.variations.size()==1 and recipe.variations[0].scope=="forests")
	assert(model.save("res://../.build/variation.quill"))
	var reopened = editor.Document.read("res://../.build/variation.quill")
	assert(reopened.items.size()==chosen.size())
	for i in chosen.size():
		if chosen[i].layer=="symbols":
			assert(editor.Document.point(reopened.items[i])==editor.Document.point(chosen[i]))
		else:
			assert(editor.Document.line(reopened.items[i])==editor.Document.line(chosen[i]))
	editor.history(true)
	assert(model.data.items.is_empty())
	editor.history(false)
	assert(model.data==applied)
	editor.history(true)
	work.rng.seed = 66
	await process_frame
	drag_range(work,stroke)
	assert(work.range_plan.groups==original)
	editor.range_scope.selected = editor.Scope.KEEP_RIDGE
	editor.range_vary.pressed.emit()
	assert(work.range_plan.groups.Peaks==original.Peaks and work.range_plan.groups.Passes==original.Passes)
	editor.range_previous.pressed.emit()
	editor.range_scope.selected = editor.Scope.ALL
	print("PASS: original comparison, forest-only reroll, two-way swap and retained counts at ",root.size)
	var preview_file := "res://../.build/without-range.png"
	assert(await work.export_png(preview_file,1)==OK)
	for category in work.extras:
		var count: int = work.range_plan.groups[category].size()
		var total: int = work.art.preview.size()
		assert(count>0)
		editor.range_counts[category][0].pressed.emit()
		assert(work.art.preview.size()==total-count)
		editor.range_counts[category][0].pressed.emit()
		assert(work.art.preview.size()==total)
	var first = work.art.preview.duplicate(true)
	editor.range_vary.pressed.emit()
	assert(first != work.art.preview)
	press(KEY_ESCAPE)
	assert(work.art.preview.is_empty() and model.data.items.is_empty() and work.previous_plan==null)
	work.rng.seed = 66
	drag_range(work,stroke)
	assert(work.art.preview==first)
	press(KEY_ENTER)
	assert(placed_geometry(model.data.items)==first and work.art.preview.is_empty())
	var original_range = model.data.duplicate(true)
	var rendered_file := "res://../.build/stormspine.png"
	assert(await work.export_png(rendered_file,1)==OK)
	var blank := Image.load_from_file(preview_file)
	var rendered := Image.load_from_file(rendered_file)
	var different := 0
	for x in range(340,920,5):
		for y in range(305,465,5):
			if blank.get_pixel(x,y) != rendered.get_pixel(x,y):
				different += 1
	assert(different>100)
	assert(blank.get_pixel(110,100)==rendered.get_pixel(110,100))
	editor.history(true)
	assert(model.data.items.is_empty())
	editor.history(false)
	assert(model.data==original_range)
	assert(model.save("res://../.build/stormspine.quill"))
	print("PASS: mouse-drawn ridge, preview toggles, variation, discard, grouped undo and redo")
	for type in ["paths","rivers"]:
		var idx: int = model.data.items.find_custom(func(it): return it.layer==type)
		assert(idx>=0)
		editor.choose("Select",idx)
		var check = editor.inspector.find_children("*","CheckBox",true,false)[0]
		check.button_pressed = true
		assert(work.edit_bends)
		var handles: PackedVector2Array = work.handles_for(model.data.items[idx])
		var destination := handles[-1]+Vector2(13,14)
		drag_range(work,[handles[-1],destination])
		var revised: PackedVector2Array = work.handles_for(model.data.items[idx])
		assert(revised[-1].distance_to(destination)<0.1 and handles[0]==revised[0])
		# The last two nodes may be almost coincident when an outlet hits a bank.
		var midpoint := Vector2.ZERO
		var longest := 0.0
		for i in range(1,revised.size()):
			var span := revised[i-1].distance_to(revised[i])
			if span>longest:
				longest = span
				midpoint = revised[i-1].lerp(revised[i],0.5)
		work.magnify(4,work.size/2)
		assert(work.nearest_bend(midpoint)==-1)
		work.insert_bend(midpoint)
		assert(work.handles_for(model.data.items[idx]).size()==handles.size()+1)
		work.remove_bend(midpoint)
		assert(work.handles_for(model.data.items[idx])==revised)
		for i in 3:
			editor.history(true)
		assert(work.handles_for(model.data.items[idx])==handles)
		work.fit()
	print("PASS: pass and river handles, drag, insertion, deletion and undo")
