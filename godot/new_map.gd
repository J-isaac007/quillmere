extends ConfirmationDialog

const Landmasses = preload("res://landmasses.gd")
const Land = preload("res://land.gd")
var generator := Landmasses.new()
var coast := Land.new()
var field := LineEdit.new()
var seed_input := LineEdit.new()
var reroll: Button
var preview := TextureRect.new()
var kind := 0
var draft: Dictionary

func create_panel(editor):
	title = "New map"
	ok_button_text = "Create map"
	var column = editor.stack(self,true,9)
	field.text = "Untitled map"
	field.placeholder_text = "Map name"
	field.max_length = 60
	column.add_child(field)
	editor.dropdown(column,Landmasses.PRESETS,kind,select_preset)
	preview.custom_minimum_size = Vector2(424,318)
	preview.texture = coast.texture
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.material = editor.work.art.material_paper.duplicate()
	preview.material.set_shader_parameter("show_land",true)
	preview.material.set_shader_parameter("overlay_land",false)
	preview.material.set_shader_parameter("coast_mask",coast.texture)
	column.add_child(preview)
	var row = editor.stack(column,false)
	editor.label(row,"Seed",13)
	seed_input.max_length = 9
	seed_input.text = str(randi_range(1,999999999))
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_input.text_changed.connect(func(_s): regenerate())
	row.add_child(seed_input)
	reroll = editor.button(row,"New variation","shuffle",randomize_coast)
	editor.paragraph("Creating a map replaces the local draft. Save a project copy first to keep it.",column)
	confirmed.connect(func():
		draft.name = field.text.strip_edges() if field.text.strip_edges() else "Untitled map"
		editor.replace(draft)
		if kind != 2:
			editor.choose("Range"))
	visibility_changed.connect(func():
		if not visible: queue_free())
	select_preset(0)
	popup_centered()
	field.select_all()
	field.grab_focus()

func randomize_coast():
	seed_input.text = str(randi_range(1,999999999))
	regenerate()

func select_preset(index: int):
	kind = index
	seed_input.editable = kind != 2
	reroll.disabled = kind==2
	regenerate()

func regenerate():
	var valid := kind==2 or (seed_input.text.is_valid_int() and seed_input.text.to_int()>=0)
	get_ok_button().disabled = not valid
	seed_input.add_theme_color_override("font_color",Color.WHITE if valid else Color("ffafa1"))
	if valid:
		draft = generator.create(field.text,kind,seed_input.text.to_int())
		coast.rebuild(draft.terrain)
