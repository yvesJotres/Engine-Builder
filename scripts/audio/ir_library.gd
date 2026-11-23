extends RefCounted

# The exhaust impulse responses the Sound tab's picker offers: "Automatic" (the sim builds one from the pipe layout) and every WAV under
# res://assets/ir, subfolders included. The picker shows readable labels; the spec holds the path ("" is Automatic).
# A subfolder's label carries its folder first ("atg smooth 10" for atg/smooth_10.wav), so labels stay unique and no top-level label changes.
# A subfolder file whose bare name is already offered from the top level is skipped: the top level is the curated set, and the same recording
# under two labels only makes the picker longer.

const DIR := "res://assets/ir"
const AUTO := "Automatic (from the pipes)"
const SKIP_DIRS := ["sfx"] # one-shot effects (throttle_slam), not impulse responses: offering them as an exhaust body would be a lie

static var _files: Array[String] = []


static func _scan() -> void:
	if not _files.is_empty():
		return
	var seen := {} # every path relative to DIR that is already offered
	var top := {} # the bare names offered from DIR itself, so a subfolder copy of one is skipped
	_collect(DIR, "", seen, top)
	_files.sort()


# Depth-first over dir. prefix is "" at the top level and "sub/" below it, so _files holds paths relative to DIR and
# path_of joins them straight back on. Files are taken before subfolders, which is what fills top in time to skip with.
static func _collect(dir: String, prefix: String, seen: Dictionary, top: Dictionary) -> void:
	for entry in DirAccess.get_files_at(dir):
		var name := entry.trim_suffix(".import").trim_suffix(".remap") # an exported build lists the sidecar, not the WAV
		if not name.ends_with(".wav"):
			continue
		var rel := prefix + name
		if seen.has(rel):
			continue
		if prefix != "" and top.has(name):
			continue
		seen[rel] = true
		if prefix == "":
			top[name] = true
		_files.append(rel)
	for sub in DirAccess.get_directories_at(dir):
		if SKIP_DIRS.has(sub):
			continue
		_collect(dir + "/" + sub, prefix + sub + "/", seen, top)


static func _label(file: String) -> String:
	return file.get_basename().replace("/", " ").replace("_", " ")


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
	var wanted := path.replace("\\", "/")
	if wanted.begins_with(DIR + "/"):
		wanted = wanted.trim_prefix(DIR + "/")
	for file in _files:
		if file == wanted:
			return _label(file)
	return AUTO
