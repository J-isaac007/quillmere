extends Control

const Document = preload("res://document.gd")
const Workspace = preload("res://workspace.gd")
const Scope = Workspace.Mountains.Scope
const Art = preload("res://illustration.gd")
const UI = preload("res://art/ui.woff2")
const GOLD := Color("ecc583")
const MUTED := Color("bac3d0")
const LIGHT := Color("f3f2ef")
const INSET := Color("141820")
const SURFACE := Color("292f39")
const ACTIVE := Color("42392d")
const TOOLS := {"Select":"mouse-pointer-2","Pan":"hand","Land":"map","Range":"mountain-snow","Rivers":"waves","Paths":"route","Forest":"trees","Symbols":"castle","Labels":"type","Eraser":"eraser"}
const KEYS := [KEY_V,KEY_H,KEY_L,KEY_M,KEY_R,KEY_P,KEY_B,KEY_S,KEY_T,KEY_E]
const Layers = Document.Layers
const Generation = Document.Generation
var terrain_key := ""
var terrain_status: Label
const SAVE := "user://draft.quill"
var model := Document.new()
var work := Workspace.new()
var title: MenuButton
var status: Label
var back: Button
var forward: Button
var zoom_label: Button
var rail := {}
var sidebar: VBoxContainer
var inspector: VBoxContainer
var heading: Label
var regen := preload("res://regeneration_panel.gd").new()
var layer_panel := preload("res://layer_panel.gd").new()
var hint: Label
var dialog: FileDialog
var draft_path := SAVE
var category := 0
var filter := ""
var symbol_grid: GridContainer
var placement_row: HBoxContainer
var active_field: Control
var edit_start := {}
var export_factor := 2
var autosave := Timer.new()
var range_title: Label
var range_counts := {}
var range_apply: Button
var range_vary: Button
var range_cancel: Button
var range_scope: OptionButton
var range_previous: Button
var range_compare: Button
var range_tip: Label
var restore_panel: Button
var comparing_by_key := false

func box(color: Color, radius := 6, pad := 8, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(pad)
	if border.a > 0:
		style.set_border_width_all(1)
		style.border_color = border
	return style

func add(parent: Node, child: Control, expand := false):
	parent.add_child(child)
	if expand:
		child.size_flags_horizontal = SIZE_EXPAND_FILL
		child.size_flags_vertical = SIZE_EXPAND_FILL
	return child

func stack(parent: Node, vertical := true, gap := 8, expand := false) -> BoxContainer:
	var layout: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	layout.add_theme_constant_override("separation",gap)
	add(parent,layout,expand)
	return layout

func label(parent: Node, text: String, px := 14, color := LIGHT, expand := false) -> Label:
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	add(parent,l,expand)
	return l

func icon(key: String) -> Texture2D:
	return load("res://art/icons/"+key+".svg")

func button(parent: Node, text: String, glyph: String, callback: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	if glyph != "":
		b.icon = icon(glyph)
	b.tooltip_text = tip
	b.focus_mode = FOCUS_NONE
	if parent is HBoxContainer:
		b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.pressed.connect(callback)
	add(parent,b)
	return b

func scroll(parent: Node, expand := true) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add(parent,s,expand)
	return s

func clear(parent: Node):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func set_active(b: Button, on: bool):
	b.add_theme_stylebox_override("normal",box(ACTIVE,6,7,Color("987845")) if on else box(Color.TRANSPARENT))
	b.add_theme_color_override("font_color",GOLD if on else LIGHT)
	b.add_theme_color_override("icon_normal_color",GOLD if on else MUTED)

func _ready():
	get_window().min_size = Vector2i(950,670)
	theme = Theme.new()
	theme.default_font = UI
	theme.default_font_size = 14
	for type in ["Button","OptionButton","MenuButton"]:
		theme.set_stylebox("normal",type,box(SURFACE if type=="OptionButton" else Color.TRANSPARENT))
		theme.set_stylebox("pressed",type,box(ACTIVE))
		theme.set_stylebox("hover",type,box(Color("373e49")))
		theme.set_stylebox("disabled",type,box(Color.TRANSPARENT))
		theme.set_constant("icon_max_width",type,19)
		theme.set_constant("h_separation",type,8)
		theme.set_color("font_color",type,LIGHT)
	for type in ["LineEdit","TextEdit"]:
		theme.set_stylebox("normal",type,box(INSET,6,9,Color("383e48")))
		theme.set_stylebox("focus",type,box(Color.TRANSPARENT,6,9,GOLD))
	add_child(autosave)
	autosave.one_shot = true
	autosave.wait_time = 0.4
	autosave.timeout.connect(save_draft)
	var doc := Document.read(draft_path) if FileAccess.file_exists(draft_path) else {}
	var bad_draft := doc.is_empty() and FileAccess.file_exists(draft_path)
	if bad_draft:
		draft_path = "user://recovered.quill"
	if doc.is_empty():
		doc = Document.read("res://elden.quill")
	model.replace(doc if not doc.is_empty() else Document.blank("Untitled"))
	var layout := stack(self,true,0)
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	header(layout)
	var body := stack(layout,false,0,true)
	toolbar(body)
	var center := stack(body,true,0,true)
	var bg := PanelContainer.new()
	bg.add_theme_stylebox_override("panel",box(Color("11151a"),0,0))
	add(center,bg,true)
	bg.add_child(work)
	work.initialize(model)
	work.selection_changed.connect(rebuild_selection)
	work.inspected.connect(func(idx): choose("Select",idx))
	work.changed.connect(commit_drawing)
	work.range_updated.connect(refresh_range)
	work.label_requested.connect(new_label)
	var bottom := stack(center,false,5)
	hint = label(bottom,"",12,MUTED,true)
	hint.clip_text = true
	button(bottom,"","minus",func(): work.magnify(1/1.16,work.size/2),"Zoom out")
	zoom_label = button(bottom,"100%","",work.fit,"Fit map (F)")
	button(bottom,"","plus",func(): work.magnify(1.16,work.size/2),"Zoom in")
	button(bottom,"","scan",work.fit,"Fit map (F)")
	work.zoom_changed.connect(func(n): zoom_label.text = str(n)+"%")
	build_sidebar(body)
	choose("Symbols")
	sync()
	status.text = "Draft unreadable · original kept" if bad_draft else "Local draft"
	get_window().focus_exited.connect(func():
		release_compare()
		if work.reviewing:
			work.panning = false
			work.review_tools.finish()
		work.finish()
		end_field()
		flush_draft())

func header(parent: Node):
	var bar := stack(parent,false,8)
	bar.custom_minimum_size.y = 62
	add(bar,Control.new()).custom_minimum_size.x = 7
	var mark := TextureRect.new()
	mark.texture = preload("res://art/quill.svg")
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add(bar,mark)
	label(bar,"Quillmere",23,GOLD).add_theme_font_override("font",Art.TITLE)
	add(bar,VSeparator.new())
	title = MenuButton.new()
	title.icon = icon("chevron-down")
	title.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	title.clip_text = true
	title.custom_minimum_size.x = 175
	add(bar,title)
	for entry in ["New map…","Open project…","Save project as…","Rename map…","Load example"]:
		title.get_popup().add_item(entry)
	title.get_popup().id_pressed.connect(project_menu)
	add(bar,VSeparator.new())
	back = button(bar,"","undo-2",history.bind(true),"Undo (Ctrl Z)")
	forward = button(bar,"","redo-2",history.bind(false),"Redo (Ctrl Shift Z)")
	status = label(bar,"",12,MUTED,true)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.clip_text = true
	rail["Atlas"] = button(bar,"Atlas","book-open",choose.bind("Atlas"),"Find places and notes (A)")
	add(bar,VSeparator.new())
	button(bar,"Save","save",files.bind("save"),"Save an editable .quill file (Ctrl S)")
	var export_button := button(bar,"Export","download",export_options,"Export a PNG")
	export_button.add_theme_stylebox_override("normal",box(GOLD,6,11))
	export_button.add_theme_color_override("font_color",INSET)
	export_button.add_theme_color_override("icon_normal_color",INSET)
	add(bar,Control.new()).custom_minimum_size.x = 8
	restore_panel = button(bar,"","panel-right-open",toggle_sidebar,"Show inspector (Tab)")
	restore_panel.hide()

func toolbar(parent: Node):
	var column := stack(parent,true,4)
	column.custom_minimum_size.x = 82
	var tools := stack(scroll(column),true,4,true)
	for key in TOOLS:
		var b := button(tools,key,TOOLS[key],choose.bind(key),key+" ("+OS.get_keycode_string(KEYS[TOOLS.keys().find(key)])+")")
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width",22)
		b.add_theme_constant_override("v_separation",5)
		b.add_theme_font_size_override("font_size",12)
		b.custom_minimum_size.y = 55
		b.custom_minimum_size.x = 65
		b.size_flags_horizontal = SIZE_SHRINK_CENTER
		rail[key] = b
	button(column,"","circle-help",help,"Keyboard shortcuts")

func build_sidebar(parent: Node):
	sidebar = stack(parent,true,10)
	sidebar.custom_minimum_size.x = 292
	var compact := stack(sidebar,true,10,true)
	var margin := MarginContainer.new()
	for key in ["margin_left","margin_right","margin_top"]:
		margin.add_theme_constant_override(key,15)
	add(compact,margin,true)
	var section := stack(margin,true,12)
	var row := stack(section,false)
	heading = label(row,"",18,LIGHT,true)
	button(row,"","panel-right-close",toggle_sidebar,"Hide inspector (Tab)")
	inspector = stack(section,true,12,true)
	layer_panel.mount(self,sidebar,compact)
	regen.mount(self,sidebar,compact)

func toggle_sidebar():
	sidebar.visible = not sidebar.visible
	restore_panel.visible = not sidebar.visible

func choose(next: String, idx := -1):
	if work.down:
		return
	regen.close()
	end_field()
	layer_panel.close()
	work.choose(next,idx)
	for key in rail:
		set_active(rail[key],key==next)
	sidebar.show()
	restore_panel.hide()
	heading.text = next
	clear(inspector)
	hint.text = "   Space + drag to pan     •     Scroll to zoom     •     Tab to toggle tools"
	match next:
		"Range": range_panel()
		"Symbols": symbol_panel()
		"Select": selection_panel()
		"Atlas": atlas_panel()
		"Pan": paragraph("Drag to pan, scroll to zoom and press F to fit the whole sheet.")
		_: drawing_panel(next)

func paragraph(text: String, parent := inspector):
	var tip := label(parent,text,13,MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func range_panel():
	heading.text = "Mountain range"
	var settings := stack(scroll(inspector),true,5,true)
	var summary := stack(settings,false,4)
	range_title = label(summary,"",14,GOLD,true)
	range_compare = button(summary,"Original","eye",func(): work.show_original(not work.art.preview_hidden),"Toggle original map, or hold C to compare")
	range_compare.add_theme_font_size_override("font_size",13)
	range_tip = label(settings,"",13,MUTED)
	range_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slider(settings,"Peak size",work.peak_size,38,135,func(n):
		work.peak_size = roundi(n)
		work.regenerate())
	add(settings,HSeparator.new())
	label(settings,"Include with peaks",13,MUTED)
	range_counts.clear()
	for key in work.extras:
		var row := stack(settings,false,6)
		var toggle := button(row,key,"check",toggle_extra.bind(key))
		toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
		toggle.size_flags_horizontal = SIZE_EXPAND_FILL
		toggle.tooltip_text = {
			"Foothills":"Smaller hills on the flanks of the ridge",
			"Rivers":"Streams flowing toward the coast, a river or the map edge",
			"Forests":"Pines and broadleaf groves below the foothills",
			"Passes":"Dotted trails through low gaps between peaks"
		}[key]
		range_counts[key] = [toggle,label(row,"",13,MUTED)]
	add(settings,HSeparator.new())
	var choices := stack(settings,false,6)
	label(choices,"Vary",13,MUTED)
	range_scope = OptionButton.new()
	for option in ["Whole range","Keep peaks & passes","Foothills only","Forests only"]:
		range_scope.add_item(option)
	range_scope.size_flags_horizontal = SIZE_EXPAND_FILL
	range_scope.tooltip_text = "Choose what changes with New variation. Peak size always rebuilds the whole range."
	range_scope.item_selected.connect(func(_i): refresh_range())
	add(choices,range_scope)
	var variants := stack(settings,false,4)
	range_vary = button(variants,"New variation","shuffle",func(): work.vary_range(range_scope.selected))
	range_vary.size_flags_horizontal = SIZE_EXPAND_FILL
	range_previous = button(variants,"Swap","rotate-ccw",work.swap_variation,"Switch between the last two variations")
	for b in [range_vary,range_previous]:
		b.add_theme_stylebox_override("normal",box(SURFACE))
	var actions := stack(inspector,false)
	range_cancel = button(actions,"Discard","",work.discard_range,"Discard preview (Esc)")
	range_apply = button(actions,"Apply range","check",work.apply_range,"Accept all enabled features (Enter)")
	range_apply.size_flags_horizontal = SIZE_EXPAND_FILL
	range_apply.add_theme_stylebox_override("normal",box(GOLD,6,10))
	range_apply.add_theme_color_override("font_color",INSET)
	range_apply.add_theme_color_override("icon_normal_color",INSET)
	refresh_range()

func toggle_extra(key: String):
	work.extras[key] = not work.extras[key]
	work.update_preview()

func refresh_range():
	if work.tool != "Range" or not is_instance_valid(range_title):
		return
	var drawn := not work.range_stroke.is_empty()
	var valid := not work.art.preview.is_empty()
	var original := work.art.preview_hidden
	range_title.text = "Original map" if original else ("Preview  ·  %d peaks" % work.range_plan.groups.Peaks.size() if valid else "Sketch a ridge")
	range_compare.text = "Preview" if original else "Original"
	range_compare.disabled = not valid
	set_active(range_compare,original)
	range_tip.visible = not valid
	range_tip.text = "Drag across open land to sketch a ridge."
	if model.data.terrain.is_empty():
		range_tip.text = "Paint an island with Land (L) first."
	elif drawn:
		range_tip.text = "Try a longer stroke on open land, or reduce peak size."
	for key in range_counts:
		var pair: Array = range_counts[key]
		var on: bool = work.extras[key]
		pair[0].icon = icon("check" if on else "minus")
		pair[0].add_theme_color_override("icon_normal_color",GOLD if on else MUTED)
		pair[0].add_theme_color_override("font_color",LIGHT if on else MUTED)
		var count: int = work.range_plan.groups[key].size()
		pair[1].text = str(count) if drawn else "—"
		pair[1].modulate.a = 1.0 if on else 0.55
		pair[1].tooltip_text = "" if count else {
			"Rivers":"No clear route from a peak to an outlet.",
			"Passes":"Try a longer ridge with space on both sides.",
			"Foothills":"Leave more open land beside the peaks.",
			"Forests":"Allow space beyond the foothills for trees."
		}[key]
		pair[1].mouse_filter = MOUSE_FILTER_PASS
	range_apply.disabled = not valid or original
	range_previous.disabled = work.previous_plan == null
	range_scope.disabled = not valid
	var target: String = {Scope.FOOTHILLS:"Foothills",Scope.FORESTS:"Forests"}.get(range_scope.selected,"")
	var excluded: bool = target!="" and not work.extras[target]
	range_vary.disabled = not valid or excluded
	range_vary.tooltip_text = "Include "+target+" to vary this group" if excluded else "Generate a new preview for the selected terrain"
	range_cancel.disabled = not drawn
	hint.text = "   Hold C to compare   •   Enter to apply   •   Esc to discard" if valid else "   Mountain range   •   Draw over open land"
	if original:
		hint.text = "   Original map   •   Return to Preview to apply the range"
		return
	if excluded:
		hint.text = "   "+range_vary.tooltip_text
	if valid:
		for item in work.art.preview:
			if not work.art.stack.editable(Layers.owner(item)):
				range_apply.disabled = true
				hint.text = "   Show and unlock "+work.art.stack.rows[Layers.owner(item)].title+" to apply this range."
				break

func slider(parent: Node, caption: String, value: float, low: float, high: float, callback: Callable, unit := " px") -> HSlider:
	var row := stack(parent,false)
	label(row,caption,14,LIGHT,true)
	var number := label(row,str(roundi(value))+unit,13,GOLD)
	var s := HSlider.new()
	s.min_value = low
	s.max_value = high
	s.value = value
	s.focus_mode = FOCUS_NONE
	s.custom_minimum_size.y = 24
	s.add_theme_stylebox_override("grabber_area",box(GOLD,2,2))
	s.value_changed.connect(func(n): number.text = str(roundi(n))+unit; callback.call(n))
	add(parent,s)
	return s

func dropdown(parent: Node, choices: Array, current: int, callback: Callable):
	var option := OptionButton.new()
	for entry in choices:
		option.add_item(entry)
	option.selected = current
	option.item_selected.connect(callback)
	add(parent,option)

func check(parent: Node, text: String, value: bool, callback: Callable):
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = value
	c.toggled.connect(callback)
	c.focus_mode = FOCUS_NONE
	add(parent,c)

func drawing_panel(tool: String):
	var settings := stack(scroll(inspector),true,13,true)
	var low := 1
	var high := 20
	var caption := "Width"
	var description := ""
	match tool:
		"Land":
			dropdown(settings,["Raise land","Lower land"],int(work.lower),func(i): work.lower = i==1)
			low = 10
			high = 340
			caption = "Brush diameter"
			description = "Draw islands or carve lakes. Release the brush to ink the shoreline."
		"Forest":
			dropdown(settings,["Mixed woodland","Evergreen forest","Broadleaf forest"],work.trees,func(i): work.trees = i)
			slider(settings,"Density",work.density*50,10,100,func(n): work.density = n/50.0,"%")
			low = 42
			high = 320
			caption = "Brush diameter"
			description = "Sweep across land. Trees vary in size and leave room for roads, rivers, place names and buildings. Select any tree to adjust it."
			hint.text = "   Forest brush   •   One undo removes a whole stroke"
		"Paths":
			var paths := ["road","trail","solid"]
			dropdown(settings,["Dashed road","Dotted trail","Solid line"],paths.find(work.path_style),func(i): work.path_style = paths[i])
			check(settings,"Add bridges at rivers",work.auto_bridge,func(on): work.auto_bridge = on)
			description = "Cross an existing river to add a bridge. Turn this off to draw a ford."
		"Rivers":
			description = "Drag a river from its source to a lake or coast. Roads drawn across it can place bridges."
		"Labels":
			var styles := ["plain","region","italic","sea"]
			dropdown(settings,["Place name","Region","Italic","Sea"],styles.find(work.label_style),func(i): work.label_style = styles[i])
			caption = "Font size"
			low = 10
			high = 100
			description = "Click to name a place. Select the label to rotate it or write atlas notes."
		"Eraser":
			label(settings,"Erase only",13,MUTED)
			dropdown(settings,work.selection.TYPES,work.erase_filter,set_erase_filter)
			set_erase_filter(work.erase_filter)
			low = 8
			high = 180
			caption = "Brush diameter"
			description = "Erase the frontmost matching object under the brush. Locked and hidden objects are skipped. Use Lower land to carve the coast."
	slider(settings,caption,work.sizes[tool],low,high,func(n): work.sizes[tool]=n)
	paragraph(description,settings)

func set_erase_filter(index: int):
	work.erase_filter = index
	hint.text = "   Erasing %s   •   Ctrl Z restores the whole stroke" % work.selection.TYPES[index].to_lower()

func search_input(placeholder: String, text: String, callback: Callable):
	var field := LineEdit.new()
	field.placeholder_text = placeholder
	field.text = text
	field.clear_button_enabled = true
	field.text_changed.connect(callback)
	add(inspector,field)

func symbol_panel():
	search_input("Search symbols…",filter,func(term): filter = term; update_grid())
	dropdown(inspector,["All symbols","Settlements","Terrain","Trees","Maritime"],category,func(i): category=i; update_grid())
	symbol_grid = GridContainer.new()
	symbol_grid.columns = 3
	for key in ["h_separation","v_separation"]:
		symbol_grid.add_theme_constant_override(key,8)
	add(scroll(inspector),symbol_grid,true)
	add(inspector,HSeparator.new())
	placement_row = stack(inspector,false,6)
	update_grid()
	slider(inspector,"Symbol size",work.sizes.Symbols,12,220,func(n): work.sizes.Symbols = n)
	check(inspector,"Repeat while dragging",work.brush,func(on): work.brush = on)
	layer_panel.symbol_depth = button(inspector,"","layers",func(): layer_panel.change(work.target("symbols"),"auto_depth"))
	layer_panel.update_depth_button(layer_panel.symbol_depth,work.target("symbols"))

func update_grid():
	clear(placement_row)
	label(placement_row,"Anchor",14,LIGHT,true)
	var auto := "Base" if work.symbol in Art.Stamp.BUILDINGS else "Center"
	var modes := ["auto","center","base"]
	dropdown(placement_row,["Auto · "+auto,"Center","Base"],modes.find(work.anchor_mode),func(i):
		work.anchor_mode = modes[i]
		work.overlay.queue_redraw())
	hint.text = "   Anchor   •   Auto places buildings by their base and other symbols by their center"
	clear(symbol_grid)
	var categories := [[0,1,2,4,8,10,3,5,7,12,13,15,6,9,11,14],[0,1,2,3,13,14,15],[4,5,6,7],[8,9,10,11],[12,13]]
	for idx in categories[category]:
		var title_text: String = Art.NAMES[idx]
		if filter != "" and filter.to_lower() not in title_text.to_lower():
			continue
		var b := button(symbol_grid,"","",func(): work.symbol = idx; update_grid.call_deferred(),title_text)
		b.custom_minimum_size = Vector2(73,70)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.icon = work.art.stamp_textures[idx]
		b.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width",65)
		b.add_theme_stylebox_override("normal",box(Color("f6dfaa"),6,4,GOLD) if work.symbol == idx else box(Color("d6c5a2"),6,5))
		b.add_theme_stylebox_override("hover",box(Color("f3e8ce"),6,5))
	if not symbol_grid.get_child_count():
		label(symbol_grid,"No matches",13,MUTED)

func atlas_panel():
	var entries := VBoxContainer.new()
	search_input("Search names and notes…","",render_entries.bind(entries))
	add(scroll(inspector),entries,true)
	render_entries("",entries)

func render_entries(term: String, entries: VBoxContainer):
	clear(entries)
	var items: Array = model.data.items
	var indices := range(items.size())
	indices.sort_custom(func(a,b): return items[a].get("name","") < items[b].get("name",""))
	for i in indices:
		var it: Dictionary = items[i]
		if it.get("name","")=="" or (term != "" and term.to_lower() not in (it.name+" "+it.note).to_lower()):
			continue
		var b := button(entries,it.name,"locate-fixed",show_place.bind(i),it.note)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.add_theme_stylebox_override("normal",box(SURFACE))
		if it.note:
			var note := label(entries,it.note.replace("\n"," "),12,MUTED)
			note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not entries.get_child_count():
		paragraph("No places found. Use Select to give a symbol a name.",entries)

func show_place(index: int):
	var previous := model.data.duplicate(true)
	var key := Layers.owner(model.data.items[index])
	if work.art.stack.solo=="":
		model.data.hidden.erase(key)
		if key in Document.LAYERS: model.data.hidden.erase("labels")
	commit(previous)
	if not work.art.stack.editable(key):
		hint.text = "   Show and unlock "+work.art.stack.rows[key].title+" to edit this place."
		return
	work.locate(index)

func begin_field(control: Control):
	end_field()
	active_field = control
	edit_start = model.data.duplicate(true)

func end_field():
	if active_field:
		active_field = null
		commit(edit_start)
		edit_start = {}

func field_changed(item: Dictionary, control: Control, prop: String):
	if control != active_field:
		begin_field(control)
	if prop=="name" and item.layer=="labels" and control.text.strip_edges().is_empty():
		return
	item[prop] = control.text
	autosave.start()
	work.refresh()

func rebuild_selection():
	if layer_panel.view.visible: layer_panel.refresh()
	end_field()
	clear(inspector)
	selection_panel()

func select_all_visible():
	end_field()
	work.selection.all_visible(model.data)
	work.selection_updated()

func select_last_stroke():
	if work.down or work.reviewing: return
	end_field()
	if model.last_stroke.is_empty():
		hint.text = "   Draw objects on this map to use Last stroke."
		return
	work.selection.all_visible(model.data,model.last_stroke)
	work.selection_updated()
	var count := work.selection.ids.size()
	if count==0:
		hint.text = "   No editable matches from the last stroke. Check the type filter and layers."
	else:
		hint.text = "   Last stroke   •   %d of %d selected" % [count,model.last_stroke.size()]

func select_filter(index: int):
	work.selection.filter = index
	work.selection.ids = work.selection.ids.filter(func(i): return work.selection.matches(model.data.items[i]))
	work.selection_updated()

func selection_action(action: String, delta := Vector2.ZERO):
	if work.tool!="Select" or work.down or work.reviewing:
		return
	end_field()
	var sel := work.selection
	if action=="paste":
		if sel.clipboard.is_empty():
			hint.text = "   Copy map objects first."
			return
	elif sel.ids.is_empty():
		return
	var count := sel.ids.size()
	if action=="group" and count<2:
		hint.text = "   Select at least two objects to group them."
		return
	if action=="copy":
		sel.copy(model.data.items)
		rebuild_selection()
		hint.text = "   Copied %d   •   Ctrl V to paste" % count
		return
	var prior := model.data
	var candidate := model.data.duplicate(true)
	var old_ids := sel.ids.duplicate()
	sel.edit(candidate,action,delta)
	if action=="paste":
		for idx in sel.ids:
			var item: Dictionary = candidate.items[idx]
			if work.destination!="" or not work.art.stack.custom(item.get("paint_layer","")):
				Layers.assign(item,work.destination)
			if not work.art.stack.editable(Layers.owner(item)):
				sel.ids = old_ids
				hint.text = "   Choose a visible, unlocked layer for pasting."
				return
	Generation.reconcile(candidate,prior)
	if not Document.can_store(candidate):
		sel.ids = old_ids
		hint.text = "   Edit exceeds project limits. Try a smaller selection."
		return
	if action=="paste":
		sel.paste_count += 1
		sel.filter = 0
	model.data = candidate
	commit(prior)
	# Leave the scroller in place during repeated transforms. Single-object
	# controls capture an item reference and must rebind after a snapshot swap.
	if not work.overlap.is_empty() or sel.ids.size()<2 or action in ["group","ungroup","paste","duplicate","front","back","center","base","auto_depth"]:
		work.selection_updated()
	if action=="delete":
		hint.text = "   Removed %d   •   Ctrl Z to undo" % count

func edit_row(parent: Control, entries: Array):
	var row := stack(parent,false,5)
	for entry in entries:
		var b := button(row,entry[0],"",selection_action.bind(entry[1]),entry[2])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",13)
		b.add_theme_stylebox_override("normal",box(SURFACE,5,7))
		if entry[1]=="paste":
			b.disabled = work.selection.clipboard.is_empty()
		if entry[1]=="ungroup":
			b.disabled = not work.selection.ids.any(func(i): return model.data.items[i].has("edit_group"))

func symbol_edits(panel: Control):
	var current := ""
	var override := false
	for idx in work.selection.ids:
		var item: Dictionary = model.data.items[idx]
		if item.layer!="symbols": continue
		var mode: String = item.get("stamp_anchor","center")
		current = mode if current in ["",mode] else "mixed"
		if item.has("stamp_depth"): override = true
	if current=="": return
	var row := stack(panel,false,5)
	label(row,"Anchor",13,MUTED,true)
	for mode in ["center","base"]:
		var b := button(row,mode.capitalize(),"",selection_action.bind(mode),"Change the pivot without moving the artwork")
		set_active(b,current==mode)
	if override:
		button(panel,"Clear depth override","rotate-ccw",selection_action.bind("auto_depth"),"Use the layer's depth order again")

func batch_panel(panel: Control):
	var counts := {}
	for idx in work.selection.ids:
		var layer: String = model.data.items[idx].layer
		counts[layer] = counts.get(layer,0)+1
	var parts := PackedStringArray()
	for layer in counts:
		parts.append("%s %d" % [layer.capitalize(),counts[layer]])
	paragraph("   ·   ".join(parts),panel)
	if counts.has("symbols"): symbol_edits(panel)
	edit_row(panel,[["Duplicate","duplicate","Ctrl D"],["Copy","copy","Ctrl C"],["Paste","paste","Ctrl V"]])
	edit_row(panel,[["Group","group","Ctrl G"],["Ungroup","ungroup","Ctrl Shift G"]])
	add(panel,HSeparator.new())
	edit_row(panel,[["Smaller","smaller","Scale down by a factor of 1.1"],["Larger","larger","Scale up by a factor of 1.1"],["Mirror","mirror","Flip horizontally, keeping text readable"]])
	edit_row(panel,[["Rotate −15°","left","Turn counterclockwise"],["Rotate +15°","right","Turn clockwise"]])
	edit_row(panel,[["Align row","row","Align anchor heights"],["Align column","column","Align anchor positions horizontally"]])
	edit_row(panel,[["To front","front","Bring to front within each layer"],["To back","back","Send to back within each layer"]])
	var actions := stack(inspector,false,4)
	button(actions,"Clear","x",choose.bind("Select"),"Clear selection (Esc)")
	var remove := button(actions,"Delete %d" % work.selection.ids.size(),"trash-2",remove_selected,"Delete selected objects")
	remove.size_flags_horizontal = SIZE_EXPAND_FILL
	remove.add_theme_color_override("font_color",Color("ffb09c"))
	hint.text = "   Drag to move   •   Arrows nudge   •   Shift + arrows move 10 px"

func select_terrain(key: String, category := ""):
	end_field()
	var group: Dictionary = model.data.generation_groups[key]
	var matches := []
	var total := 0
	for idx in model.data.items.size():
		var item: Dictionary = model.data.items[idx]
		var role: String = group.members.get(item.object_id,"")
		if role=="" or (category!="" and role!=category): continue
		total += 1
		if work.art.stack.editable(Layers.owner(item)):
			matches.append(idx)
	if matches.is_empty():
		hint.text = "   Show and unlock the group's layers to select its objects."
		return
	work.selection.filter = 0
	work.selection.ids = matches
	work.selection_updated()
	if matches.size()<total:
		hint.text = "   Selected %d of %d   •   Hidden or locked objects skipped" % [matches.size(),total]

func detach_terrain(key: String):
	if work.down: return
	end_field()
	var prior := model.data.duplicate(true)
	Generation.detach(model.data,key,work.selection.ids)
	commit(prior)
	rebuild_selection()
	hint.text = "   Detached from terrain group   •   Ctrl Z to restore the link"

func rename_terrain(key: String):
	var group: Dictionary = model.data.generation_groups[key]
	ask("Name terrain group",group.name,func(value):
		var prior := model.data.duplicate(true)
		group.name = value
		commit(prior)
		rebuild_selection())

func terrain_summary():
	if terrain_key=="" or not is_instance_valid(terrain_status): return
	var group: Dictionary = model.data.get("generation_groups",{}).get(terrain_key,{})
	if group.is_empty(): return
	terrain_status.text = "%d of %d   ·   %d edited   ·   %d pinned" % [work.selection.ids.size(),group.members.size(),group.edited.size(),group.get("pins",{}).size()]

func pin_terrain(key: String, part: String, enabled: bool):
	if work.down or work.reviewing: return
	end_field()
	var prior := model.data.duplicate(true)
	var group: Dictionary = model.data.generation_groups[key]
	for idx in work.selection.ids:
		var item: Dictionary = model.data.items[idx]
		if group.members.has(item.object_id) and work.art.stack.editable(Layers.owner(item)):
			Generation.set_pin(group,item.object_id,part,enabled)
	if not Document.can_store(model.data):
		model.data = prior
		rebuild_selection()
		hint.text = "   Cannot change pins. Project size limit reached."
		return
	commit(prior)
	rebuild_selection()
	hint.text = "   Pinned for regeneration   •   You can still edit by hand" if enabled else "   Pin removed   •   Hand edits stay protected"

func terrain_panel(panel: Control):
	terrain_key = ""
	var groups: Dictionary = model.data.get("generation_groups",{})
	if groups.is_empty(): return
	var ids := work.selection.ids
	if ids.is_empty():
		label(panel,"Terrain groups",14,GOLD)
		for key in groups:
			var group: Dictionary = groups[key]
			var row := stack(panel,false,4)
			var b := button(row,group.name,"mountain-snow" if group.kind=="range" else "trees",select_terrain.bind(key),"Select editable objects in "+group.name)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.add_theme_stylebox_override("normal",box(SURFACE))
			label(row,str(group.members.size()),13,MUTED)
		add(panel,HSeparator.new())
		return
	var key := Generation.group_of(model.data,model.data.items[ids[0]].object_id)
	if key=="": return
	var group: Dictionary = groups[key]
	for idx in ids:
		if not group.members.has(model.data.items[idx].object_id): return
	terrain_key = key
	var heading_row := stack(panel,false,4)
	var name_label := label(heading_row,group.name,15,GOLD,true)
	name_label.clip_text = true
	name_label.tooltip_text = group.name
	button(heading_row,"","pencil",rename_terrain.bind(key),"Rename this terrain group")
	terrain_status = label(panel,"",12,MUTED)
	terrain_summary()
	var detail := "Peak size %d px" % group.settings.peak_size if group.kind=="range" else "Brush %d px" % group.settings.diameter
	label(panel,"%s   ·   Seed %d" % [detail,group.seed],12,MUTED)
	var controls := stack(panel,false,5)
	var regenerate := button(controls,"Regenerate…","shuffle",regen.open.bind(key),"Preview a variation of this group or selection")
	regenerate.size_flags_horizontal = SIZE_EXPAND_FILL
	regenerate.add_theme_stylebox_override("normal",box(SURFACE))
	var pinned := true
	for idx in ids:
		if not Generation.pinned(group,model.data.items[idx].object_id):
			pinned = false
			break
	var pin := button(controls,"Unpin" if pinned else "Pin","map-pin",pin_terrain.bind(key,"feature",not pinned),"Protect selected features during regeneration")
	set_active(pin,pinned)
	if ids.size()==1:
		var uid: String = model.data.items[ids[0]].object_id
		if group.edited.has(uid):
			label(panel,"Hand edit preserved",13,GOLD)
		if group.members[uid]=="Rivers":
			var ends := stack(panel,false,4)
			for part in ["source","outlet"]:
				var fixed := Generation.pinned(group,uid,part)
				var toggle := button(ends,("Unpin " if fixed else "Pin ")+part,"",pin_terrain.bind(key,part,not fixed),"Keep this river endpoint in place")
				toggle.size_flags_horizontal = SIZE_EXPAND_FILL
				set_active(toggle,fixed)
	var actions := stack(panel,false,5)
	var all := button(actions,"Select group","layers",select_terrain.bind(key),"Select all visible, unlocked members")
	all.size_flags_horizontal = SIZE_EXPAND_FILL
	all.add_theme_stylebox_override("normal",box(SURFACE))
	button(actions,"Detach","",detach_terrain.bind(key),"Keep the selected artwork and remove its generation links")
	if group.kind=="range":
		var choices := ["Select part of range…"]
		var roles := [""]
		var counts := {}
		for role in group.members.values():
			counts[role] = counts.get(role,0)+1
		for role in Generation.ROLES:
			if counts.has(role):
				choices.append("%s  ·  %d" % [role,counts[role]])
				roles.append(role)
		dropdown(panel,choices,0,func(i):
			if i>0: select_terrain(key,roles[i]))
	add(panel,HSeparator.new())

func selection_panel():
	var sel := work.selection
	heading.text = "%d selected" % sel.ids.size() if sel.ids.size()>1 else "Select"
	hint.text = "   Shift adds   •   Alt subtracts   •   Ctrl + drag starts over objects"
	var shapes := stack(inspector,false,5)
	for shape in ["Rectangle","Lasso"]:
		var b := button(shapes,shape,"scan" if shape=="Rectangle" else "circle-dashed",func():
			sel.lasso = shape=="Lasso"
			rebuild_selection())
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		set_active(b,sel.lasso==(shape=="Lasso"))
	var types := OptionButton.new()
	for entry in sel.TYPES:
		types.add_item(entry)
	types.selected = sel.filter
	types.size_flags_horizontal = SIZE_EXPAND_FILL
	types.item_selected.connect(select_filter)
	types.tooltip_text = "Limit selection to this type"
	add(inspector,types)
	var row := stack(inspector,false,4)
	var all := button(row,"All","",select_all_visible,"Select all editable matches (Ctrl A)")
	var recent := button(row,"Last stroke","",select_last_stroke,"Select matching objects from the last drawing action (Ctrl Shift A)")
	recent.disabled = model.last_stroke.is_empty()
	if recent.disabled: recent.tooltip_text = "Draw objects in this session to select the last stroke"
	for b in [all,recent]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal",box(SURFACE))
	if work.overlap.size()>1:
		var next := button(row,"Next  %d/%d" % [work.overlap_index+1,work.overlap.size()],"",work.cycle_overlap,"Cycle overlapping objects (N). Shift N goes back.")
		next.size_flags_horizontal = SIZE_EXPAND_FILL
		set_active(next,true)
	add(inspector,HSeparator.new())
	var panel := stack(scroll(inspector),true,5 if sel.ids.size()>1 else 8,true)
	terrain_panel(panel)
	if sel.ids.size()>1:
		batch_panel(panel)
		return
	var idx := work.selected
	if idx < 0:
		paragraph("Drag from empty space to select. Hold Ctrl to start over artwork. Shift adds and Alt removes.",panel)
		paragraph("Click again to select underneath. Press N to cycle forward or Shift N to go back.",panel)
		paragraph("Enclose a symbol’s anchor or a label’s center, or cross a road or river. Hidden layers are skipped.",panel)
		if not sel.clipboard.is_empty():
			button(panel,"Paste objects","copy",selection_action.bind("paste"),"Ctrl V")
		check(panel,"Show compass",model.data.compass,func(on):
			var prev := model.data.duplicate(true)
			model.data.compass = on
			commit(prev))
		return
	var item: Dictionary = model.data.items[idx]
	label(panel,Art.NAMES[int(item.id)] if item.layer=="symbols" else item.layer.capitalize(),14,GOLD)
	if item.layer=="symbols": symbol_edits(panel)
	if item.layer in ["symbols","labels"]:
		label(panel,"Place name",13)
		var name_input := LineEdit.new()
		name_input.text = item.name
		name_input.placeholder_text = "Name this place"
		name_input.max_length = 60
		add(panel,name_input)
		label(panel,"Atlas notes",13)
		var notes := TextEdit.new()
		notes.text = item.note
		notes.placeholder_text = "History, rumors, characters…"
		notes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		notes.custom_minimum_size.y = 105
		add(panel,notes)
		name_input.text_changed.connect(func(_t): field_changed(item,name_input,"name"))
		name_input.text_submitted.connect(func(_t): name_input.release_focus())
		notes.text_changed.connect(func():
			if notes.text.length()>4000:
				notes.text=notes.text.left(4000)
				hint.text = "   Notes are limited to 4,000 characters."
			field_changed(item,notes,"note"))
		for control in [name_input,notes]:
			control.focus_entered.connect(begin_field.bind(control))
			control.focus_exited.connect(end_field)
		paragraph("Notes are excluded from PNG exports.",panel)
	var path: bool = item.layer in ["rivers","paths"]
	if path:
		check(panel,"Edit bends",work.edit_bends,func(on):
			work.edit_bends=on
			work.overlay.queue_redraw())
		paragraph("Drag a handle to move it. Double-click the line to add a bend or right-click a handle to remove it. Turn off Edit bends to move the whole line.",panel)
	if item.layer=="labels" or item.layer=="paths":
		var options := ["plain","region","italic","sea"] if item.layer=="labels" else ["road","trail","solid"]
		dropdown(panel,options,options.find(item.style),func(index):
			var prev := model.data.duplicate(true)
			item.style = options[index]
			commit(prev))
	adjust(panel,item,"size","Width" if path else "Size",1 if path else 8,20 if path else (100 if item.layer=="labels" else 300))
	if item.layer=="labels":
		adjust(panel,item,"angle","Rotation",-180,180)
	if item.layer=="symbols":
		edit_row(panel,[["To front","front","Draw in front of other symbols"],["To back","back","Draw behind other symbols"]])
	edit_row(panel,[["Duplicate","duplicate","Ctrl D"],["Copy","copy","Ctrl C"],["Paste","paste","Ctrl V"]])
	if item.has("edit_group"):
		button(panel,"Ungroup","",selection_action.bind("ungroup"))
	button(panel,"Delete","trash-2",remove_selected)

func adjust(panel: Node, item: Dictionary, key: String, caption: String, low: int, high: int):
	var start := {}
	var range_control := slider(panel,caption,item[key],low,high,func(v):
		if not start.has("doc"):
			start.doc = model.data.duplicate(true)
		if key=="size" and item.get("stamp_anchor")=="base":
			var pivot := Art.Stamp.anchor(start.doc.items[work.selected])
			item.size = v
			Art.Stamp.place(item,pivot)
		else:
			item[key] = v
		work.refresh()
		if not start.has("drag"):
			commit(start.doc)
			start.clear(),"°" if key=="angle" else " px")
	range_control.drag_started.connect(func(): start.drag = true)
	range_control.drag_ended.connect(func(_did_change):
		if start.has("doc"):
			commit(start.doc)
		start.clear())

func remove_selected():
	selection_action("delete")

func toggle_layer(key: String):
	layer_panel.change(key,"visibility")

func sync():
	title.text = model.data.name
	get_window().title = model.data.name+" · Quillmere"
	back.disabled = model.undo.is_empty()
	forward.disabled = model.redo.is_empty()
	work.refresh()
	terrain_summary()
	layer_panel.refresh()

func commit_drawing(prior: Dictionary, message := ""):
	# Drawing tools append their marks in one action. Other changes (including
	# erasing, moving, pasting and regenerating) keep the last drawing intact.
	var first: int = prior.items.size()
	commit(prior,message)
	if model.data.items.size()>first:
		model.remember_stroke(first)

func commit(prior: Dictionary, message := "", replacing := false):
	if model.commit(prior,replacing):
		autosave.start()
		status.text = "Saving…"
		sync()
	if message != "":
		hint.text = "   "+message

func save_draft():
	if work.down:
		autosave.start()
		return
	if active_field:
		Generation.reconcile(model.data,edit_start)
	status.text = "Saved locally" if model.save(draft_path) else "Draft failed · use Save"

func flush_draft():
	if not autosave.is_stopped():
		autosave.stop()
		save_draft()

func history(reverse: bool):
	if work.reviewing:
		regen.close()
		return
	end_field()
	if work.tool=="Range" and not work.range_stroke.is_empty():
		work.discard_range()
		return
	if work.down or not model.history(reverse):
		return
	var managing := layer_panel.view.visible
	choose(work.tool)
	sync()
	if managing: layer_panel.open()
	autosave.start()

func replace(doc: Dictionary):
	regen.close()
	end_field()
	var prior := model.data
	model.replace(doc)
	work.destination = ""
	layer_panel.collapsed.clear()
	choose("Symbols" if doc.items.size() else "Land")
	commit(prior,"",true)
	model.last_stroke = {}
	work.fit()

func ask(caption: String, value: String, action: Callable):
	var popup := ConfirmationDialog.new()
	popup.title = caption
	popup.ok_button_text = "Apply"
	var field := LineEdit.new()
	field.text = value
	field.max_length = 60
	field.placeholder_text = caption
	field.custom_minimum_size.x = 360
	popup.add_child(field)
	add_child(popup)
	popup.register_text_enter(field)
	popup.confirmed.connect(func():
		if not field.text.strip_edges().is_empty():
			action.call(field.text.strip_edges()))
	popup.visibility_changed.connect(func():
		if not popup.visible: popup.queue_free())
	popup.popup_centered()
	field.select_all()
	field.grab_focus()

func new_label(p: Vector2):
	ask("Add label","",func(text):
		var prev := model.data.duplicate(true)
		if not work.art.stack.can_paint(work.target("labels")): return
		model.data.items.append({"layer":"labels","size":work.sizes.Labels,"name":text,"x":p.x,"y":p.y,"style":work.label_style,"angle":0,"note":""})
		work.put_new_items(model.data.items.size()-1)
		commit_drawing(prev)
		choose("Select",model.data.items.size()-1))

func project_menu(id: int):
	if id!=2: regen.close()
	end_field()
	match id:
		0:
			var popup := preload("res://new_map.gd").new()
			add_child(popup)
			popup.create_panel(self)
		1: files("open")
		2: files("save")
		3: ask("Rename map",model.data.name,func(text):
			var prev := model.data.duplicate(true)
			model.data.name = text
			commit(prev))
		4: replace(Document.read("res://elden.quill"))

func export_options():
	var popup := ConfirmationDialog.new()
	popup.title = "Export visible layers"
	popup.ok_button_text = "Choose PNG location"
	var options := OptionButton.new()
	options.add_item("2800 × 2100 px")
	options.add_item("1400 × 1050 px")
	options.custom_minimum_size.x = 360
	popup.add_child(options)
	add_child(popup)
	popup.confirmed.connect(func():
		export_factor = 2-options.selected
		files("png"))
	popup.visibility_changed.connect(func():
		if not popup.visible: popup.queue_free())
	popup.popup_centered()

func files(mode: String):
	end_field()
	dialog = FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE if mode=="open" else FileDialog.FILE_MODE_SAVE_FILE
	dialog.title = {"open":"Open Quillmere project","save":"Save Quillmere project","png":"Export map image"}[mode]
	var ext := "png" if mode=="png" else "quill"
	dialog.add_filter("*."+ext,"PNG image" if mode=="png" else "Quillmere project")
	add_child(dialog)
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if mode!="open":
		dialog.current_file = model.data.name.validate_filename()+"."+ext
	dialog.file_selected.connect(on_file.bind(mode))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.7)

func on_file(path: String, mode: String):
	if is_instance_valid(dialog):
		dialog.queue_free()
	if mode=="open":
		var doc := Document.read(path)
		if doc.is_empty():
			hint.text = "   Could not open this file. Choose a valid v1 project under 12 MB."
			return
		replace(doc)
	elif mode=="save":
		if not path.to_lower().ends_with(".quill"):
			path += ".quill"
		if model.save(path):
			hint.text = "   Saved "+path if model.last_backup=="" else "   Saved   •   Previous file backed up to "+model.last_backup
		else:
			hint.text = "   Save failed. Check the project size and folder permissions."
	else:
		if not path.to_lower().ends_with(".png"):
			path += ".png"
		var result := await work.export_png(path,export_factor)
		hint.text = "   Exported "+path if result==OK else "   Export failed. Try a writable folder."

func help():
	var popup := AcceptDialog.new()
	popup.title = "Using Quillmere"
	popup.dialog_text = "Click the map title to start, rename or open a project.\nSave a .quill file to keep a copy. Autosave keeps one local draft.\n\nV   Select and edit         H   Pan         L   Land\nR   Rivers                        P   Paths      B   Forest brush\nS   Symbols                    T   Labels     E   Eraser\nA   Search the atlas       F   Fit map   Tab   Inspector\n\nHold Space and drag to pan. Scroll to zoom.\nCtrl Z to undo a whole stroke. Ctrl Shift Z to redo.\nCtrl S to save. Ctrl O to open."
	popup.dialog_text += "\n\nM   Mountain range     Hold C   Compare     Enter   Apply     Esc   Discard"
	popup.dialog_text += "\n\nSelection     Shift adds     Alt subtracts     Ctrl drag starts over artwork\nCtrl Shift A   Last stroke     N / Shift N   Cycle overlaps\nCtrl A   All visible     Ctrl D   Duplicate     Ctrl C / V   Copy / paste\nCtrl G   Group     Ctrl Shift G   Ungroup     Arrows   Nudge     Esc   Cancel"
	add_child(popup)
	popup.visibility_changed.connect(func():
		if not popup.visible: popup.queue_free())
	popup.popup_centered()

func release_compare():
	regen.release_compare()
	if comparing_by_key:
		comparing_by_key = false
		work.show_original(false)

func _input(e: InputEvent):
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE and work.down and work.tool=="Select":
		work.cancel_selection_drag()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.keycode==KEY_C and not e.pressed:
		release_compare()
	if not e is InputEventKey or not e.pressed or e.echo or work.down:
		return
	if e.ctrl_pressed and e.keycode in [KEY_S,KEY_O]:
		files("save" if e.keycode == KEY_S else "open")
	elif work.reviewing:
		regen.key_pressed(e)
	elif get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		if e.keycode == KEY_ESCAPE:
			get_viewport().gui_release_focus()
		return
	elif e.ctrl_pressed and e.shift_pressed and e.keycode==KEY_A:
		if not work.range_stroke.is_empty():
			hint.text = "   Apply or discard the range before selecting the last stroke."
		else:
			if work.tool!="Select" and not model.last_stroke.is_empty(): choose("Select")
			select_last_stroke()
	elif e.ctrl_pressed:
		if e.keycode in [KEY_Z,KEY_Y]:
			history(e.keycode==KEY_Z and not e.shift_pressed)
		elif work.tool=="Select":
			match e.keycode:
				KEY_A: select_all_visible()
				KEY_D: selection_action("duplicate")
				KEY_C: selection_action("copy")
				KEY_V: selection_action("paste")
				KEY_G: selection_action("ungroup" if e.shift_pressed else "group")
				_: return
		else:
			return
	elif work.tool=="Select" and e.keycode==KEY_N:
		work.cycle_overlap(-1 if e.shift_pressed else 1)
	elif work.tool=="Select" and e.keycode in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
		var direction: Vector2 = {KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT,KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN}[e.keycode]
		selection_action("move",direction*(10 if e.shift_pressed else 1))
	elif work.tool=="Range" and e.keycode==KEY_C and not work.art.preview.is_empty():
		comparing_by_key = not work.art.preview_hidden
		work.show_original(true)
	elif work.tool=="Range" and e.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		work.apply_range()
	elif work.tool=="Range" and e.keycode==KEY_ESCAPE and not work.range_stroke.is_empty():
		work.discard_range()
	elif e.keycode in KEYS:
		choose(TOOLS.keys()[KEYS.find(e.keycode)])
	else:
		match e.keycode:
			KEY_F: work.fit()
			KEY_A: choose("Atlas")
			KEY_TAB: toggle_sidebar()
			KEY_ESCAPE:
				if layer_panel.view.visible: layer_panel.close()
				else: choose("Select")
			KEY_DELETE: remove_selected()
			KEY_SLASH: help()
			_: return
	get_viewport().set_input_as_handled()

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		work.finish()
		end_field()
		flush_draft()
