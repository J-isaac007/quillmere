extends RefCounted

const Mask = preload("res://terrain_mask.gd")
const Spine = preload("res://ridge_spine.gd")
const PAGE := Rect2(0,0,1400,1050)
signal changed
var mode := "Pan"
var mask: Mask
var spine: Spine
var margins: Dictionary
var comparing := false
var highlight := false

func _init(group: Dictionary):
	if group.kind=="range": spine = Spine.new(group)
	mask = Mask.new(group.get("mask",[]))
	margins = group.get("clearance",{}).duplicate()

func store(group: Dictionary):
	if spine and spine.edited: group.spine = spine.flat()
	if mask.strokes.is_empty(): group.erase("mask")
	else: group.mask = mask.strokes.duplicate(true)
	if margins.is_empty(): group.erase("clearance")
	else: group.clearance = margins.duplicate()

func dragging() -> bool:
	return mask.drawing or (spine and spine.dragged>=0)

func finish():
	if mask.drawing:
		mask.drawing = false
		changed.emit()
	elif spine and spine.finish():
		changed.emit()

func pointer(event: InputEventMouse, p: Vector2, scale: float):
	if comparing or mode=="Pan": return
	var pos := p.clamp(Vector2.ZERO,PAGE.end)
	if event is InputEventMouseMotion:
		if mask.drawing: mask.trace(pos)
		elif spine and spine.dragged>=0: spine.handles[spine.dragged] = pos
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		if not event.pressed:
			finish()
			return
		if dragging() or not PAGE.has_point(p): return
		var right: bool = event.button_index==MOUSE_BUTTON_RIGHT
		if mode=="Mask":
			mask.begin(pos,right or mask.erasing)
		elif mode=="Spine" and spine.begin(pos,11.0/scale,event.double_click,right):
			changed.emit()

func draw(canvas: Node2D, cursor: Vector2, pen: float):
	if comparing: return
	if mode=="Mask": mask.draw(canvas,cursor,pen)
	elif mode=="Spine": spine.draw(canvas,pen)
