class_name SaveService
extends RefCounted
## Checkpoint file. Writes to a temp file first so a failed save keeps the last good one.

const VERSION := 1
var path := "user://save.json"

func exists() -> bool:
	return not read().is_empty()

func write(state: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var text := JSON.stringify({"version": VERSION, "state": state}, "\t", true, true)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	var err := f.get_error()
	f.close()
	if err != OK or FileAccess.get_file_as_string(tmp) != text:
		return false
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK

## Returns {} when there is no usable save. Falls back to the backup if the main file is damaged.
func read() -> Dictionary:
	for p: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(p)) != OK or not json.data is Dictionary:
			continue
		var doc: Dictionary = json.data
		if int(doc.get("version", 0)) == VERSION and doc.get("state") is Dictionary and doc.state.has_all(["shop", "humans", "today", "transactions", "finished"]):
			return _ints(doc.state)
	return {}

## JSON only knows floats; restore whole numbers to int.
static func _ints(v: Variant) -> Variant:
	if v is Dictionary:
		for k: Variant in v:
			v[k] = _ints(v[k])
	elif v is Array:
		for i in v.size():
			v[i] = _ints(v[i])
	elif v is float and v == floorf(v):
		return int(v)
	return v
