extends RefCounted

# The stack is front first. Items keep their v1 drawing type even when assigned
# to a custom paint layer. Old maps need no migration or added fields on open.
const BUILTINS := ["labels","symbols","paths","rivers","land"]
const LIMIT := 96
var rows: Dictionary = {}
var order: Array = []
var leaves: Array = []
var alpha := {}
var locked := {}
var depth := {}
var solo := ""

static func entry(key: String, title: String, folder := false) -> Dictionary:
	return {"key":key,"title":title,"folder":folder,"parent":"","locked":false,"opacity":100,"hidden":false}

static func defaults(new_map := false) -> Array:
	var result := []
	for key in BUILTINS:
		var row := entry(key,key.capitalize())
		if new_map and key=="symbols": row.auto_depth = true
		result.append(row)
	return result

static func valid(doc: Dictionary) -> bool:
	var entries = doc.get("layer_stack",[])
	if not entries is Array or entries.size()>LIMIT:
		return false
	var table := {}
	for row in entries:
		if not row is Dictionary:
			return false
		for field in ["key","title","parent"]:
			if not row.get(field) is String or row[field].length()>60:
				return false
		if row.key.is_empty() or row.title.strip_edges().is_empty() or table.has(row.key):
			return false
		for field in ["locked","folder","hidden"]:
			if not row.get(field) is bool:
				return false
		if not typeof(row.get("opacity")) in [TYPE_INT,TYPE_FLOAT] or not (row.opacity>=0 and row.opacity<=100):
			return false
		if row.has("auto_depth") and (not row.auto_depth is bool or row.folder or (row.key in BUILTINS and row.key!="symbols")):
			return false
		if row.key in BUILTINS and row.folder:
			return false
		table[row.key] = row
	if doc.has("layer_stack") and not table.has_all(BUILTINS):
		return false
	for key in table:
		var parent: String = table[key].parent
		var seen := {}
		while parent!="":
			if seen.has(parent) or not table.has(parent) or not table[parent].folder:
				return false
			seen[parent] = true
			parent = table[parent].parent
	if doc.has("layer_solo") and not table.has(doc.layer_solo):
		return false
	for it in doc.items:
		if it is Dictionary and it.has("paint_layer"):
			var key = it.paint_layer
			if not key is String or not table.has(key) or table[key].folder or key in BUILTINS:
				return false
	return true

static func owner(item: Dictionary) -> String:
	return item.get("paint_layer",item.layer)

static func assign(item: Dictionary, key: String):
	if key=="" or key in BUILTINS:
		item.erase("paint_layer")
	else:
		item.paint_layer = key

func _init(doc: Dictionary):
	var entries: Array = doc.layer_stack if doc.has("layer_stack") else defaults()
	for row in entries:
		rows[row.key] = row
	solo = doc.get("layer_solo","")
	_visit("",doc.hidden,0,1.0,false)

func _visit(parent: String, hidden: Array, level: int, opacity: float, protected: bool):
	for key in rows:
		var row: Dictionary = rows[key]
		if row.parent!=parent:
			continue
		order.append(key)
		depth[key] = level
		locked[key] = protected or row.locked
		var shown: bool = key not in hidden if key in BUILTINS else not row.hidden
		if solo!="":
			shown = within(solo,key) or (within(key,solo) and shown)
		alpha[key] = opacity*row.opacity/100.0 if shown else 0.0
		if row.folder:
			_visit(key,hidden,level+1,alpha[key],locked[key])
		else:
			leaves.append(key)

func within(key: String, ancestor: String) -> bool:
	while key!="":
		if key==ancestor:
			return true
		key = rows[key].parent
	return false

func auto_depth(key: String) -> bool:
	return rows[key].get("auto_depth",false)

func editable(key: String) -> bool:
	return alpha.get(key,0)>0 and not locked[key]

func can_paint(key: String) -> bool:
	if key not in rows or rows[key].folder or locked[key]:
		return false
	# Legacy drawing tools can reveal a hidden built-in layer, but never
	# override a folder, solo isolation or a zero opacity setting.
	var row: Dictionary = rows[key]
	return editable(key) or (key in BUILTINS and solo=="" and row.opacity>0 and alpha.get(row.parent,1)>0)

func custom(key: String) -> bool:
	return key in rows and key not in BUILTINS and not rows[key].folder

func siblings(key: String) -> Array:
	return order.filter(func(k): return rows[k].parent==rows[key].parent)

func occupied(doc: Dictionary, key: String) -> bool:
	return doc.items.any(func(it): return owner(it)==key)

func change(doc: Dictionary, key: String, action: String, value = null) -> String:
	var entries: Array = rows.values()
	var row: Dictionary = rows[key]
	match action:
		"layer","folder":
			if entries.size()>=LIMIT or value.strip_edges().is_empty():
				return key
			var n := 1
			while rows.has("paint_%d" % n):
				n += 1
			key = "paint_%d" % n
			var fresh := entry(key,value.strip_edges().left(60),action=="folder")
			fresh.parent = row.key if row.folder else row.parent
			entries.push_front(fresh)
		"visibility":
			if key in BUILTINS:
				if key in doc.hidden: doc.hidden.erase(key)
				else: doc.hidden.append(key)
				return key
			row.hidden = not row.hidden
		"lock": row.locked = not row.locked
		"auto_depth":
			if locked[key] or (key!="symbols" and not custom(key)): return key
			row.auto_depth = not auto_depth(key)
		"opacity": row.opacity = clampi(roundi(value),0,100)
		"rename":
			if value.strip_edges().is_empty(): return key
			row.title = value.strip_edges().left(60)
		"parent":
			if value!="" and (not rows.has(value) or not rows[value].folder or within(value,key)):
				return key
			row.parent = value
		"up","down":
			var peers := siblings(key)
			var dest := peers.find(key)+(-1 if action=="up" else 1)
			if dest<0 or dest>=peers.size(): return key
			var index := entries.find(rows[peers[dest]])
			entries.erase(row)
			entries.insert(index,row)
		"solo":
			if solo==key: doc.erase("layer_solo")
			else: doc.layer_solo = key
		"remove":
			if key in BUILTINS or locked[key] or occupied(doc,key): return key
			for child in entries:
				if child.parent==key:
					child.parent = row.parent
			if solo==key: doc.erase("layer_solo")
			entries.erase(row)
			key = row.parent if row.parent!="" else "symbols"
	doc.layer_stack = entries
	return key
