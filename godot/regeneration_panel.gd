extends RefCounted

const Regeneration = preload("res://regeneration.gd")
const Document = Regeneration.Document
const Generation = Document.Generation
var ui
var work
var view: MarginContainer
var compact: VBoxContainer
var detail: VBoxContainer
var scope: OptionButton
var scopes := []
var reroll: Button
var highlight: CheckBox
var compare: Button
var accept: Button
var key := ""
var preview: Regeneration
var original := false
var holding := false
var prior_hint := ""
var tools: Regeneration.Controls
var variation: int
var mode_buttons := {}
var instructions: VBoxContainer
var spacing: VBoxContainer
var scope_label: Label
var spacing_button: Button

func mount(editor, host: VBoxContainer, tool_panel: VBoxContainer):
	ui = editor
	work = ui.work
	compact = tool_panel
	view = MarginContainer.new()
	for side in ["top","bottom","left","right"]:
		view.add_theme_constant_override("margin_"+side,15)
	ui.add(host,view,true)
	view.hide()

func open(group_key: String):
	if work.down or preview: return
	ui.end_field()
	key = group_key
	prior_hint = ui.hint.text
	var group: Dictionary = ui.model.data.generation_groups[key]
	tools = Regeneration.Controls.new(group)
	tools.changed.connect(refresh)
	work.review_tools = tools
	ui.clear(view)
	var shell = ui.stack(view,true,9)
	ui.label(shell,"Regenerate terrain",18)
	var title = ui.label(shell,group.name,15,ui.GOLD)
	title.clip_text = true
	title.tooltip_text = group.name
	ui.add(shell,HSeparator.new())
	var panel = ui.stack(ui.scroll(shell),true,7,true)
	scope_label = ui.label(panel,"Change",13,ui.MUTED)
	scope = OptionButton.new()
	scopes = ["all"]
	scope.add_item("Whole range" if group.kind=="range" else "Whole forest")
	var n: int = work.selection.ids.size()
	if n<group.members.size():
		scopes.append("selection")
		scope.add_item("Selection only  ·  %d" % n)
		if n>1: scope.selected = 1
	if group.kind=="range":
		for role in Generation.ROLES:
			var count: int = group.members.values().count(role)
			if count==0: continue
			scopes.append(role)
			scope.add_item("%s only  ·  %d" % [role,count])
	scope.item_selected.connect(func(_i): refresh())
	ui.add(panel,scope)
	reroll = ui.button(panel,"New variation","shuffle",generate)
	reroll.add_theme_stylebox_override("normal",ui.box(ui.SURFACE))
	ui.add(panel,HSeparator.new())
	var modes = ui.stack(panel,false,3)
	mode_buttons.clear()
	for mode in ["Pan","Spine","Mask"]:
		if mode=="Spine" and not tools.spine: continue
		var b = ui.button(modes,mode,"",set_mode.bind(mode))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mode_buttons[mode] = b
	instructions = ui.stack(panel,true,5)
	spacing_button = ui.button(panel,"Obstacle spacing","settings-2",toggle_spacing)
	spacing_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	spacing = ui.stack(panel,true,4)
	spacing.hide()
	build_spacing()
	detail = ui.stack(panel,true,7)
	ui.add(shell,HSeparator.new())
	highlight = CheckBox.new()
	highlight.text = "Highlight changes"
	highlight.toggled.connect(func(on):
		tools.highlight = on
		work.overlay.queue_redraw())
	ui.add(shell,highlight)
	compare = ui.button(shell,"Show original","eye",func(): show_original(not original),"Hold C to compare")
	var actions = ui.stack(shell,false,6)
	ui.button(actions,"Discard","",close,"Discard variation (Esc)")
	accept = ui.button(actions,"Apply changes","check",apply,"Apply as one edit (Enter)")
	accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accept.add_theme_stylebox_override("normal",ui.box(ui.GOLD,6,10))
	accept.add_theme_color_override("font_color",ui.INSET)
	accept.add_theme_color_override("icon_normal_color",ui.INSET)
	work.reviewing = true
	view.show()
	compact.hide()
	generate()
	set_mode("Pan")

func set_mode(mode: String):
	if tools.dragging(): return
	tools.mode = mode
	for name in mode_buttons: ui.set_active(mode_buttons[name],name==mode)
	ui.clear(instructions)
	if mode=="Spine":
		ui.paragraph("Drag a handle to bend the ridge. Double-click the line to add a handle. Right-click one to remove it.",instructions)
		ui.button(instructions,"Reset spine","rotate-ccw",func():
			tools.spine = Regeneration.Controls.Spine.new(ui.model.data.generation_groups[key])
			refresh())
	elif mode=="Mask":
		ui.paragraph("Paint where terrain may change. Hold the right button to erase. Clear removes the mask.",instructions)
		ui.slider(instructions,"Brush size",tools.mask.diameter,24,400,func(n): tools.mask.diameter = roundi(n))
		var bar = ui.stack(instructions,false,4)
		for action in ["Paint","Erase"]:
			var b = ui.button(bar,action,"",func():
				tools.mask.erasing = action=="Erase"
				set_mode("Mask"))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ui.set_active(b,tools.mask.erasing==(action=="Erase"))
		ui.button(bar,"Clear","",func():
			tools.mask.clear()
			tools.mask.erasing = false
			set_mode("Mask")
			refresh())
	show_original(false)

func toggle_spacing():
	spacing.visible = not spacing.visible
	ui.set_active(spacing_button,spacing.visible)

func build_spacing():
	ui.clear(spacing)
	ui.paragraph("Extra space around obstacles for new placements. Existing marks can stay closer.",spacing)
	for key_name in Generation.MARGINS:
		var drag := {}
		var slider = ui.slider(spacing,Generation.MARGINS[key_name],tools.margins.get(key_name,0),0,40,func(n):
			if n>0: tools.margins[key_name] = roundi(n)
			else: tools.margins.erase(key_name)
			if drag.is_empty(): refresh())
		slider.drag_started.connect(func(): drag.active = true)
		slider.drag_ended.connect(func(moved):
			drag.clear()
			if moved: refresh())
	ui.button(spacing,"Reset spacing","rotate-ccw",func():
		tools.margins.clear()
		build_spacing()
		refresh())

func generate():
	variation = work.rng.randi()
	refresh()

func refresh():
	scope_label.text = "Change" if tools.mask.strokes.is_empty() else "Change within painted mask"
	spacing_button.text = "Obstacle spacing" if tools.margins.is_empty() else "Obstacle spacing  ·  Custom"
	preview = Regeneration.new()
	preview.build(ui.model,work.art.stack,work.label_bounds(),key,scopes[scope.selected],work.selection.ids,variation,tools)
	ui.clear(detail)
	work.review_indices = preview.changed_indices
	var count := preview.changed_indices.size()
	highlight.disabled = not count
	ui.add(detail,HSeparator.new())
	ui.label(detail,"%d changed" % count,15,ui.GOLD)
	counts(preview.changed)
	if not preview.skipped.is_empty():
		ui.label(detail,"Kept in place",14)
		counts(preview.skipped)
	if preview.endpoints:
		ui.label(detail,"Pinned river ends   ·   %d" % preview.endpoints,13,ui.MUTED)
	reroll.disabled = preview.targets.is_empty()
	if reroll.disabled and preview.skipped.has("Outside mask"):
		ui.paragraph("No eligible features here. Paint a wider area or clear the mask.",detail)
	elif reroll.disabled:
		ui.paragraph("Everything in this scope is protected. Choose a different scope to vary more terrain.",detail)
	elif not count:
		ui.paragraph("No clear alternative here. Try a new variation or a wider selection.",detail)
	accept.text = "Apply changes" if count else "Save settings"
	compare.disabled = not count
	holding = false
	show_original(false)

func counts(values: Dictionary):
	for caption in values:
		var row = ui.stack(detail,false,6)
		ui.label(row,caption,13,ui.MUTED,true)
		ui.label(row,str(values[caption]),13)

func show_original(on: bool):
	original = on
	tools.comparing = on
	work.art.model = ui.model if on else preview.proposal
	work.refresh()
	ui.set_active(compare,on)
	compare.text = "Show variation" if on else "Show original"
	accept.disabled = on or (preview.changed.is_empty() and not preview.settings_changed)
	ui.hint.text = "   Original map   •   Release C or show variation to apply" if on else "   Preview   •   Drag to pan   •   Hold C to compare   •   Esc to discard"

	if not on and tools.mode!="Pan":
		ui.hint.text = "   "+tools.mode+"   •   Space + drag to pan   •   Hold C to compare   •   Esc to discard"

func key_pressed(event: InputEventKey):
	if event.keycode!=KEY_ESCAPE and tools.dragging(): return
	if event.ctrl_pressed:
		if event.keycode in [KEY_Z,KEY_Y]: close()
		return
	match event.keycode:
		KEY_C:
			if not original and not compare.disabled:
				holding = true
				show_original(true)
		KEY_ESCAPE: close()
		KEY_ENTER,KEY_KP_ENTER: apply()
		KEY_F: work.fit()

func release_compare():
	if holding:
		holding = false
		show_original(false)

func close():
	if not preview: return
	holding = false
	preview = null
	view.hide()
	compact.show()
	work.panning = false
	work.reviewing = false
	work.review_tools = null
	tools = null
	work.review_indices = []
	work.overlay.show()
	work.art.model = ui.model
	work.refresh()
	ui.hint.text = prior_hint

func apply():
	if not preview or accept.disabled or tools.dragging(): return
	var settings_only := preview.changed.is_empty()
	var data := preview.proposal.data
	if not Document.can_store(data):
		ui.hint.text = "   Cannot apply this variation. Try a smaller scope."
		return
	close()
	var prior: Dictionary = ui.model.data
	ui.model.data = data
	ui.commit(prior,"",true)
	work.selection_updated()
	ui.hint.text = "   %s   •   Ctrl Z restores the previous version" % ("Saved terrain settings" if settings_only else "Regenerated terrain")
