class_name GameData
extends RefCounted
## Read-only access to the JSON data pools. All tuning lives in res://data.

static var balance: Dictionary = _load("balance")
static var traits_doc: Dictionary = _load("traits")
static var humans: Dictionary = _load("humans")
static var customers: Dictionary = _load("customers")

static func _load(n: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % n))
	assert(parsed is Dictionary, "invalid data file: " + n)
	return parsed

static func trait_name(id: String) -> String:
	return traits_doc.traits[id].name

static func trait_kind(id: String) -> String:
	return traits_doc.traits[id].kind

static func traits_of_kind(kind: String) -> Array:
	return traits_doc.traits.keys().filter(func(t: String) -> bool: return trait_kind(t) == kind)

static func conflicts(a: String, b: String) -> bool:
	for pair: Array in traits_doc.conflicts:
		if a in pair and b in pair and a != b:
			return true
	return false

static func human_look(id: String) -> String:
	for a: Dictionary in humans.appearances:
		if a.id == id:
			return a.look
	return ""

static func customer_appearance(id: String) -> Dictionary:
	for a: Dictionary in customers.appearances:
		if a.id == id:
			return a
	return {}

static func step(v: float) -> int:
	var s := int(balance.price_step)
	return int(round(v / s)) * s
