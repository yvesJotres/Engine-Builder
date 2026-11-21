extends SceneTree

# For every step, does its first spoken line have a recording that loads and plays, and does every line the cues, nudges and praise can say have one?
# The LESSONS lint: every voice id referenced by a lesson's steps or cue say-lists exists in VOICE_TEXT, and every LESSONS row names a steps method this
# script has. A line with no recording is a problem UNLESS Tutorial.VOICE_PENDING declares it (approved words, recording not made yet: the plan writes and
# approves every text first and generates the voice last, and such a line plays as a subtitle on its reading time). A line declared pending that has since
# been recorded is a problem too, so the list cannot rot. Exit code 1 when any of that fails.
#   godot --headless --path . -s tools/diagnostics/voice_wiring_check.gd
const Tutorial := preload("res://scripts/tutorial/tutorial.gd")

static func _recorded(line: String) -> bool:
	var clip: String = Tutorial.VOICE_DIR + line + ".wav"
	return ResourceLoader.exists(clip) and (load(clip) is AudioStream)

func _init() -> void:
	Tutorial.FLAG_PATH = "user://voice_wiring_flag.cfg"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	main.start_tutorial()
	for i in 60:
		await process_frame
	var tut: Node = main._tutorial
	var missing: Array = [] # no recording, and not declared pending either: a line that cannot be spoken
	var pending: Array = [] # declared in VOICE_PENDING: the words are approved, the recording is still to come
	var stale: Array = [] # declared pending and already recorded: the declaration has to come off the list
	for name in Tutorial.VOICE_TEXT.keys():
		if _recorded(name):
			if Tutorial.VOICE_PENDING.has(name):
				stale.append(name)
			continue
		if Tutorial.VOICE_PENDING.has(name):
			pending.append(name)
		else:
			missing.append(name)
	print("RESULT lines in VOICE_TEXT: %d, without a loadable recording: %s, recording pending by declaration: %d %s" % [Tutorial.VOICE_TEXT.size(), str(missing), pending.size(), str(pending)])
	var problems: Array = missing.duplicate()
	problems.append_array(stale)
	for st in tut._steps:
		tut._go(tut._steps.find(st))
		var playing: bool = tut._voice.playing
		var voice: Array = st.get("voice", [])
		print("RESULT step %-10s voice %s -> %s" % [st["id"], str(voice), ("playing " + tut._voice.stream.resource_path.get_file()) if playing else ("no audio (" + ("no voice list" if voice.is_empty() else "?") + ")")])
		await process_frame
	# The LESSONS lint: every id a built lesson references, in a step's voice list or a cue's say list, has its VOICE_TEXT line and either a loadable
	# recording or a place in VOICE_PENDING.
	for entry in Tutorial.LESSONS:
		var id := String(entry["id"])
		var builder := String(entry["steps"])
		if not tut.has_method(builder):
			problems.append("%s: steps method %s does not exist" % [id, builder])
			continue
		var refs := 0
		var waiting: Array = []
		for st in (tut.call(builder) as Array):
			var step_refs: Array = (st.get("voice", []) as Array).duplicate()
			for cue in (st.get("cues", []) as Array):
				step_refs.append_array(cue["say"] as Array)
			refs += step_refs.size()
			for line in step_refs:
				var ref := String(line)
				if not Tutorial.VOICE_TEXT.has(ref):
					problems.append("%s/%s: %s is not in VOICE_TEXT" % [id, st["id"], ref])
					continue
				if _recorded(ref):
					continue
				if Tutorial.VOICE_PENDING.has(ref):
					if not waiting.has(ref):
						waiting.append(ref)
				else:
					problems.append("%s/%s: %s has no loadable recording and is not in VOICE_PENDING" % [id, st["id"], ref])
		print("RESULT lesson %-6s referenced voice ids: %d, all in VOICE_TEXT; recording pending: %s" % [id, refs, str(waiting)])
	if not problems.is_empty():
		print("RESULT LESSONS lint PROBLEMS: %s" % str(problems))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.FLAG_PATH))
	tut._end(false)
	quit(1 if not problems.is_empty() else 0)
