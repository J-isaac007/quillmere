extends RefCounted

const Layers = preload("res://layers.gd")
const GLYPHS := {"labels":"type","symbols":"castle","paths":"route","rivers":"waves","land":"mountain-snow"}
var ui
var work
var model
var view: MarginContainer
var compact: VBoxContainer
var quick: ScrollContainer
var quick_list: VBoxContainer
var manager: VBoxContainer
var active := "symbols"
var collapsed := {}
var list: ScrollContainer
var opacity: HSlider
var lock_icons := []
var destination_label: Button
var selected_row: Control
var symbol_depth: Button

func mount(editor, host: VBoxContainer, tools: VBoxContainer):
	ui = editor
	work = ui.work
	model = ui.model
	compact = tools
	for path in ["M11 11V7a5 5 0 0 1 10 0v1","M7 11V8a5 5 0 0 1 10 0v3"]:
		var img := Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="white" stroke-width="1.8" stroke-linecap="round"><rect x="4" y="11" width="16" height="10" rx="2"/><path d="'+path+' M12 15v2"/></svg>')
		lock_icons.append(ImageTexture.create_from_image(img))
	ui.add(compact,HSeparator.new())
	var bar = ui.stack(compact,false,4)
	var title = ui.button(bar,"Layers","layers",open,"Manage layers and folders")
	title.alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.button(bar,"Manage","settings-2",open,"Order, lock or fade layers")
	var fold = ui.button(bar,"","chevron-down",toggle_quick,"Show or hide the quick list")
	quick = ui.scroll(compact,false)
	quick.custom_minimum_size.y = 175
	quick.visible = ui.get_window().size.y>770
	quick.visibility_changed.connect(func(): fold.icon = ui.icon("chevron-down" if quick.visible else "chevron-up"))
	quick_list = ui.stack(quick,true,0)
	quick_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view = MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		view.add_theme_constant_override("margin_"+side,12)
	ui.add(host,view,true)
	manager = ui.stack(view,true,7)
	view.hide()
	destination_label = ui.button(compact,"","paintbrush",open,"Drawing destination")
	destination_label.clip_text = true
	destination_label.hide()

func toggle_quick():
	quick.visible = not quick.visible

func open(key := ""):
	if work.down: return
	ui.end_field()
	if key!="": active = key
	view.show()
	compact.hide()
	refresh(true)

func close():
	view.hide()
	compact.show()

func refresh(reveal := false):
	var stack: Layers = work.art.stack
	if not stack.rows.has(active): active = "symbols"
	if not stack.custom(work.destination): work.destination = ""
	if work.tool=="Symbols" and is_instance_valid(symbol_depth):
		update_depth_button(symbol_depth,work.target("symbols"))
	destination_label.visible = work.destination!="" or stack.solo!=""
	if destination_label.visible:
		destination_label.text = ("Solo   "+stack.rows[stack.solo].title) if stack.solo!="" else ("Draw on   "+stack.rows[work.destination].title)
	ui.clear(quick_list)
	for key in stack.order:
		if stack.depth[key]==0:
			build_row(quick_list,stack,key,false)
	if not view.visible: return
	var old_scroll := list.scroll_vertical if is_instance_valid(list) else 0
	ui.clear(manager)
	var header = ui.stack(manager,false,4)
	ui.label(header,"Layers",18,ui.LIGHT,true)
	ui.button(header,"Done","check",close,"Return to tool settings")
	var create = ui.stack(manager,false,4)
	for pair in [["Layer","plus","layer"],["Folder","folder-open","folder"]]:
		var add_button = ui.button(create,pair[0],pair[1],ask_name.bind(pair[2]))
		add_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_button.add_theme_stylebox_override("normal",ui.box(ui.SURFACE))
		add_button.disabled = stack.order.size()>=Layers.LIMIT
	list = ui.scroll(manager)
	list.custom_minimum_size.y = 100
	var rows = ui.stack(list,true,1)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selected_row = null
	var skip := -1
	for key in stack.order:
		if skip!=-1 and stack.depth[key]>skip: continue
		skip = stack.depth[key] if collapsed.has(key) else -1
		build_row(rows,stack,key,true)
	list.set_deferred("scroll_vertical",old_scroll)
	if reveal and selected_row:
		list.call_deferred("ensure_control_visible",selected_row)
	ui.add(manager,HSeparator.new())
	properties(stack)

func build_row(parent: Control, stack: Layers, key: String, full: bool):
	var info: Dictionary = stack.rows[key]
	var line = ui.stack(parent,false,0)
	if full and stack.depth[key]>0:
		ui.add(line,Control.new()).custom_minimum_size.x = mini(stack.depth[key],4)*12
	if full and info.folder:
		ui.button(line,"","chevron-up" if collapsed.has(key) else "chevron-down",fold_folder.bind(key),"Expand or collapse folder")
	var glyph: String = "folder-open" if info.folder else GLYPHS.get(key,"layers")
	var name_button: Button = ui.button(line,info.title,glyph,select.bind(key) if full else open.bind(key),info.title+"   ·   %d%%" % info.opacity)
	name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_button.clip_text = true
	if full and key==active:
		selected_row = name_button
		ui.set_active(name_button,true)
	if stack.alpha[key]==0: name_button.modulate.a = 0.55
	if info.opacity<100:
		ui.label(line,"  %d%%" % info.opacity,11,ui.MUTED)
	var lock: Button = ui.button(line,"","",change.bind(key,"lock"),"Unlock" if info.locked else "Lock editing")
	lock.icon = lock_icons[int(stack.locked[key])]
	lock.add_theme_color_override("icon_normal_color",ui.GOLD if stack.locked[key] else Color("8b95a5"))
	if stack.locked[key] and not info.locked:
		lock.disabled = true
		lock.tooltip_text = "Locked by a folder"
	var hidden: bool = key in model.data.hidden if key in Layers.BUILTINS else info.hidden
	ui.button(line,"","eye-off" if hidden else "eye",change.bind(key,"visibility"),"Toggle visibility")

func select(key: String):
	active = key
	refresh()

func fold_folder(key: String):
	if collapsed.has(key):
		collapsed.erase(key)
	else:
		collapsed[key] = true
		if work.art.stack.within(active,key): active = key
	refresh()

func ask_name(action: String):
	var current: String = work.art.stack.rows[active].title
	var caption: String = {"layer":"New layer","folder":"New folder","rename":"Rename"}[action]
	ui.ask(caption,current if action=="rename" else caption,func(value): change(active,action,value))

func options(caption: String, choices: Array, current: String, callback: Callable):
	var line = ui.stack(manager,false,7)
	ui.label(line,caption,13,ui.MUTED)
	var pick := OptionButton.new()
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for pair in choices:
		pick.add_item(pair[1])
		if pair[0]==current: pick.selected = pick.item_count-1
	pick.item_selected.connect(func(i): callback.call(choices[i][0]))
	ui.add(line,pick)

func update_depth_button(b: Button, key: String):
	var stack: Layers = work.art.stack
	var enabled := stack.auto_depth(key)
	b.text = "Auto depth sorting   ·   "+("On" if enabled else "Off")
	b.disabled = stack.locked[key]
	b.tooltip_text = "Unlock this layer to change depth sorting" if b.disabled else "Draw lower symbol anchors in front on "+stack.rows[key].title
	ui.set_active(b,enabled)

func properties(stack: Layers):
	var row: Dictionary = stack.rows[active]
	var peers := stack.siblings(active)
	var line = ui.stack(manager,false,0)
	var name_button: Button = ui.button(line,row.title,"pencil",ask_name.bind("rename"),"Rename "+row.title)
	name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_button.clip_text = true
	ui.button(line,"","chevron-up",change.bind(active,"up"),"Move up").disabled = active==peers.front()
	ui.button(line,"","chevron-down",change.bind(active,"down"),"Move down").disabled = active==peers.back()
	var trash = ui.button(line,"","trash-2",change.bind(active,"remove"),"Remove an empty layer or unpack a folder")
	trash.disabled = active in Layers.BUILTINS or stack.locked[active] or stack.occupied(model.data,active)
	var edit := {}
	opacity = ui.slider(manager,"Opacity",row.opacity,0,100,func(value):
		if not edit.has("prior"): edit.prior = model.data.duplicate(true)
		Layers.new(model.data).change(model.data,active,"opacity",value)
		work.refresh()
		if not edit.has("drag"):
			finish_change(edit.prior)
			edit.clear(),"%")
	opacity.drag_started.connect(func(): edit.drag = true)
	opacity.drag_ended.connect(func(_changed):
		if edit.has("prior"): finish_change(edit.prior)
		edit.clear())
	var folders := [["","Top level"]]
	var targets := [["","By tool type"]]
	for key in stack.order:
		if stack.rows[key].folder and not stack.within(key,active):
			folders.append([key,stack.rows[key].title])
		if stack.custom(key): targets.append([key,stack.rows[key].title])
	if active=="symbols" or stack.custom(active):
		var button = ui.button(manager,"","layers",change.bind(active,"auto_depth"))
		update_depth_button(button,active)
	options("Folder",folders,row.parent,func(parent): change(active,"parent",parent))
	options("Draw on",targets,work.destination,set_destination)
	var actions = ui.stack(manager,false,4)
	var solo = ui.button(actions,"End solo" if stack.solo!="" else "Solo","eye",change.bind(stack.solo if stack.solo!="" else active,"solo"),"Isolate a layer or folder. End solo restores visibility.")
	ui.set_active(solo,stack.solo!="")
	var move = ui.button(actions,"Move here" if stack.custom(active) else "Reset by type","move",move_selection,"Move selected objects here or restore their built-in layers")
	move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	move.disabled = work.selection.ids.is_empty() or row.folder or not stack.editable(active) or active=="land"
	if not stack.custom(active) and not move.disabled:
		move.disabled = not work.selection.ids.any(func(idx): return model.data.items[idx].has("paint_layer"))

func set_destination(key: String):
	work.destination = key
	if not work.range_stroke.is_empty(): work.update_preview()
	refresh()

func change(key: String, action: String, value = null):
	if work.down: return
	ui.end_field()
	var prior: Dictionary = model.data.duplicate(true)
	active = Layers.new(model.data).change(model.data,key,action,value)
	if action in ["parent","folder","layer"]:
		collapsed.clear()
	finish_change(prior)

func move_selection():
	if work.down or work.selection.ids.is_empty(): return
	var stack: Layers = work.art.stack
	var prior: Dictionary = model.data.duplicate(true)
	for idx in work.selection.ids:
		var it: Dictionary = model.data.items[idx]
		var target: String = active if stack.custom(active) else it.layer
		if not stack.editable(target) or not stack.editable(Layers.owner(it)):
			ui.hint.text = "   Show and unlock the source and destination layers first."
			return
	for idx in work.selection.ids:
		Layers.assign(model.data.items[idx],active)
	finish_change(prior)
	ui.hint.text = "   %d objects moved" % work.selection.ids.size()

func finish_change(prior: Dictionary):
	if not ui.Document.can_store(model.data):
		model.data = prior
		ui.sync()
		ui.hint.text = "   Layer change exceeds the project limits."
		return
	ui.commit(prior)
	if not work.selection.ids.is_empty():
		work.selection.ids = work.selection.ids.filter(func(idx): return work.art.stack.editable(Layers.owner(model.data.items[idx])))
		work.selection_updated()
	if work.tool=="Range":
		if work.art.stack.alpha.land==0:
			work.discard_range()
		else:
			work.update_preview()
	refresh(true)
