extends RefCounted

# Object identities and generation membership are independent of list order,
# layer assignment, symbol artwork IDs and the user's Ctrl G edit groups.
const ROLES := ["Peaks","Foothills","Rivers","Forests","Passes"]
const SCOPES := ["whole_range","keep_ridge","foothills","forests"]
static var random_bytes := Crypto.new()

static func new_id() -> String:
	return random_bytes.generate_random_bytes(16).hex_encode()

static func valid_id(value) -> bool:
	return value is String and value.length()==32 and value.is_valid_hex_number(false) and value.to_lower()==value and not value.begins_with("-") and not value.begins_with("+")

static func needs_ids(doc: Dictionary) -> bool:
	for records in [doc.terrain,doc.items]:
		for record in records:
			if not record.has("object_id"):
				return true
	return false

static func identify(doc: Dictionary, legacy_prefix := ""):
	var ordinal := 0
	for records in [doc.terrain,doc.items]:
		for record in records:
			if not record.has("object_id"):
				record.object_id = new_id() if legacy_prefix=="" else legacy_prefix+"%08x" % ordinal
			ordinal += 1

static func role(item: Dictionary) -> String:
	match item.layer:
		"paths": return "Passes"
		"rivers": return "Rivers"
		"symbols":
			match int(item.id):
				4,5: return "Peaks"
				6: return "Foothills"
				8,9,10,11: return "Forests"
	return ""

static func start(doc: Dictionary, first: int, recipe: Dictionary) -> String:
	if first>=doc.items.size():
		return ""
	if not doc.has("generation_groups"):
		doc.generation_groups = {}
	var key := new_id()
	var prefix := "Mountain range" if recipe.kind=="range" else "Forest"
	var used := {}
	for group in doc.generation_groups.values():
		used[group.name] = true
	var n := 1
	while used.has("%s %d" % [prefix,n]):
		n += 1
	recipe.name = "%s %d" % [prefix,n]
	recipe.generator_version = 1
	recipe.members = {}
	recipe.edited = {}
	for i in range(first,doc.items.size()):
		var item: Dictionary = doc.items[i]
		if not item.has("object_id"):
			item.object_id = new_id()
		recipe.members[item.object_id] = role(item)
	doc.generation_groups[key] = recipe
	return key

static func group_of(doc: Dictionary, object_id: String) -> String:
	var groups: Dictionary = doc.get("generation_groups",{})
	for key in groups:
		if groups[key].members.has(object_id):
			return key
	return ""

static func pinned(group: Dictionary, uid: String, part := "feature") -> bool:
	return group.get("pins",{}).get(uid,{}).has(part)

static func set_pin(group: Dictionary, uid: String, part: String, enabled: bool):
	if enabled:
		if not group.has("pins"): group.pins = {}
		if not group.pins.has(uid): group.pins[uid] = {}
		group.pins[uid][part] = true
	elif pinned(group,uid,part):
		group.pins[uid].erase(part)
		if group.pins[uid].is_empty(): group.pins.erase(uid)
		if group.pins.is_empty(): group.erase("pins")

static func remove_member(group: Dictionary, uid: String):
	group.members.erase(uid)
	group.edited.erase(uid)
	group.get("pins",{}).erase(uid)

static func detach(doc: Dictionary, key: String, indices: Array):
	var group: Dictionary = doc.generation_groups[key]
	for idx in indices:
		var object_id: String = doc.items[idx].object_id
		remove_member(group,object_id)
	if group.members.is_empty():
		doc.generation_groups.erase(key)

# Reconcile by identity at an edit boundary. Selection, restacking and manual
# grouping alone don't change the generated geometry or content.
static func reconcile(doc: Dictionary, before: Dictionary):
	if not doc.has("generation_groups"):
		return
	var current := {}
	var prior := {}
	for item in doc.items:
		current[item.object_id] = item
	for item in before.get("items",[]):
		if item.has("object_id"):
			prior[item.object_id] = item
	for key in doc.generation_groups.keys():
		var group: Dictionary = doc.generation_groups[key]
		for uid in group.members.keys():
			if not current.has(uid):
				remove_member(group,uid)
			elif prior.has(uid) and not group.edited.has(uid) and prior[uid]!=current[uid]:
				var previous: Dictionary = prior[uid].duplicate()
				var next: Dictionary = current[uid].duplicate()
				for field in ["edit_group","stamp_depth","stamp_anchor"]:
					previous.erase(field)
					next.erase(field)
				if previous!=next:
					group.edited[uid] = true
		if group.members.is_empty():
			doc.generation_groups.erase(key)

static func number(n, lo: float, hi: float) -> bool:
	return typeof(n) in [TYPE_INT,TYPE_FLOAT] and n>=lo and n<=hi

static func valid_seed(n) -> bool:
	return number(n,0,4294967295) and n==int(n)

const MARGINS := {"symbols":"Symbols","routes":"Roads & rivers","labels":"Labels","shore":"Shoreline"}

static func valid_controls(group: Dictionary) -> bool:
	var margins = group.get("clearance",{})
	if not margins is Dictionary: return false
	for key in margins:
		if not MARGINS.has(key) or not number(margins[key],0,40): return false
	if group.has("spine"):
		var spine = group.spine
		if group.get("kind")!="range" or not spine is Array or spine.size()<4 or spine.size()%2: return false
		for value in spine:
			if not number(value,-9999,9999): return false
	var mask = group.get("mask",[])
	if not mask is Array: return false
	var cost := 0.0
	for brush in mask:
		if not brush is Dictionary or not brush.get("erase") is bool or not number(brush.get("diameter"),24,400):
			return false
		var path = brush.get("points")
		if not path is Array or path.size()<2 or path.size()%2: return false
		var last := Vector2.ZERO
		for i in range(0,path.size(),2):
			if not number(path[i],0,1400) or not number(path[i+1],0,1050): return false
			var p := Vector2(path[i],path[i+1])
			cost += brush.diameter*0.5 + (last.distance_to(p)*2.0 if i>0 else 0.0)
			if cost>3000000: return false
			last = p
	return true

static func valid_recipe(group) -> bool:
	if not group is Dictionary or group.get("generator_version")!=1:
		return false
	if not group.get("name") is String or group.name.strip_edges().is_empty() or group.name.length()>60:
		return false
	if not valid_controls(group): return false
	if not valid_seed(group.get("seed")) or not group.get("settings") is Dictionary:
		return false
	if not group.get("stroke") is Array or group.stroke.size()<2 or group.stroke.size()%2:
		return false
	for n in group.stroke:
		if not number(n,-9999,9999): return false
	var settings: Dictionary = group.settings
	if group.get("kind")=="range":
		if group.stroke.size()<4 or not number(settings.get("peak_size"),38,135) or not settings.get("extras") is Dictionary:
			return false
		for category in ROLES.slice(1):
			if not settings.extras.get(category) is bool: return false
		if not group.get("variations") is Array: return false
		for step in group.variations:
			if not step is Dictionary or step.get("scope") not in SCOPES.slice(1) or not valid_seed(step.get("seed")):
				return false
	elif group.get("kind")=="forest":
		if not number(settings.get("diameter"),42,320) or not number(settings.get("density"),0.2,2.0):
			return false
		if not number(settings.get("trees"),0,2) or int(settings.trees)!=settings.trees:
			return false
	else:
		return false
	return group.get("members") is Dictionary and not group.members.is_empty() and group.get("edited") is Dictionary

static func valid(doc: Dictionary) -> bool:
	var ids := {}
	var surface := true
	for records in [doc.terrain,doc.items]:
		for item in records:
			if not item.has("object_id"): continue
			var uid = item.object_id
			if not valid_id(uid) or ids.has(uid): return false
			ids[uid] = null if surface else item
		surface = false
	var groups = doc.get("generation_groups",{})
	if not groups is Dictionary: return false
	var claimed := {}
	for key in groups:
		var group = groups[key]
		if not valid_id(key) or ids.has(key) or not valid_recipe(group): return false
		for uid in group.members:
			if ids.get(uid)==null or claimed.has(uid): return false
			var category = group.members[uid]
			if category not in ROLES or category!=role(ids[uid]): return false
			if group.kind=="forest" and category!="Forests": return false
			if group.kind=="range" and category!="Peaks" and not group.settings.extras[category]: return false
			claimed[uid] = true
		var pins = group.get("pins",{})
		if not pins is Dictionary: return false
		for uid in pins:
			if not group.members.has(uid) or not pins[uid] is Dictionary or pins[uid].is_empty(): return false
			for part in pins[uid]:
				if part!="feature" and (group.members[uid]!="Rivers" or part not in ["source","outlet"]): return false
				if not pins[uid][part] is bool or not pins[uid][part]: return false
		for uid in group.edited:
			if not group.members.has(uid) or group.edited[uid]!=true: return false
	return true
