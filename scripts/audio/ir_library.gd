extends RefCounted

# The exhaust impulse responses the Sound tab's picker offers: "Automatic" (the sim builds one from the pipe layout) and every WAV in res://assets/ir.
# The picker shows readable labels; the spec holds the path ("" is Automatic).

const DIR := "res://assets/ir"
const AUTO := "Automatic (from the pipes)"

static var _files: Array[String] = []


static func _scan() -> void:
	if not _files.is_empty():
		return
	var seen := {}
	for entry in DirAccess.get_files_at(DIR):
		var name := entry.trim_suffix(".import") # an exported build lists the remap file, not the WAV
		if name.ends_with(".wav") and not seen.has(name):
			seen[name] = true
			_files.append(name)
	_files.sort()


static func _label(file: String) -> String:
	return file.get_basename().replace("_", " ")


static func items() -> Array:
	_scan()
	var out: Array = [AUTO]
	for file in _files:
		out.append(_label(file))
	return out


static func path_of(label: String) -> String:
	_scan()
	for file in _files:
		if _label(file) == label:
			return DIR + "/" + file
	return ""


static func label_of(path: String) -> String:
	_scan()
	var wanted := path.get_file()
	for file in _files:
		if file == wanted:
			return _label(file)
	return AUTO
