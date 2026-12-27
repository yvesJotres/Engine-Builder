extends CanvasLayer

# The first-run tutorial, in five sections: introduction, starting the engine, the throttle, changing the engine, riding. Written for the
# keyboard and mouse: each card names the key to press. On a phone (_touch) the cards, hints, notes, spoken subtitles and cue chips name the
# on-screen pads and levers instead, and the three mouse-only "Looking around" steps leave the intro (the camera has no touch input yet).
# A live cue (throttle bar, clutch bar, brake) shows what the player's keys are doing.
# Every step is finished by what the engine does, not by a Next button (except the two reading cards). The bike starts with the engine off.
# It reads the running game (main's sim, spec and panel), loads the blank engine, writes one flag file and, during the ride step, sets
# main.launch_assist. Skippable at any time and replayable from the pause menu. Steps are a data table: text, the control to light up,
# a stuck hint, and a predicate on the game's state.

signal finished(completed: bool)

static var FLAG_PATH := "user://tutorial_done.cfg" # a test points it at a throwaway file
static var VOICE_ENABLED := true # the video recording turns it off and lays the voice on afterwards (tools/diagnostics/mix_voiceover.py)

const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")
const PRESET := "new_engine" # a plain single-cylinder starting engine (assets/engines/new_engine.json): the blank canvas
const VOICE_DIR := "res://assets/tutorial/vo_draft/" # optional spoken lines, one file per name in a step's "voice" list (line_1.wav, bigger.wav ...); absent in a build, so the tutorial is then silent
# What each spoken line says (the whole script of the narrator, lessons, cues, praise and nudges): shown as subtitles while it plays, and on its own, for the time it takes to read, where there is no recording yet.
const VOICE_TEXT := {
	"line_1_1": "Welcome to Engine Builder.",
	"line_1_2": "Let's wake the engine.",
	"hold_starter": "Hold the starter until it fires, and settles at idle.", # replaces line_2, checked with Whisper tiny
	"closing_line_1": "Change a part.",
	"closing_line_2": "Listen.",
	"closing_line_3": "Make it sound like the real bike.",
	"more_lesson": "If you wish to hear more about me, I mean the mechanics, just open the menu and look at lesson. Until next time.", # Yves's outro (whisper-large-v3-turbo), said after the closing lines now that the pause menu has a Lessons list
	"orbit_info_1": "Let us look at the machine.",
	"rotate_view": "Hold the left mouse button on the screen and drag a full turn around it.", # replaces orbit_info_2
	"orbit_half_1": "Halfway round.",
	"orbit_half_2": "Keep going.",
	"zoom_info_1": "The wheel brings you closer, or takes you further away.",
	"zoom_info_2": "Zoom in, until the engine fills the screen.",
	"very_well": "Very well.",
	"zoom_out": "Now zoom out until the whole bike fits the screen.", # Yves's take, checked with Whisper tiny
	"pan_info_1": "The right button slides the view.",
	"pan_info_2": "Hold it, and drag the rear wheel to the middle of the screen.",
	"ignition_info_1": "First, the ignition.",
	"ignition_info_2": "Click the red button, and it turns green.",
	"throttle_info_1": "The throttle feeds the engine: the more you open it, the faster it spins.",
	"hold_throttle": "Hold the throttle. Take it out to the red zone.", # replaces throttle_info_2
	"throttle_limit_1": "That is the limiter.",
	"throttle_limit_2": "Now let go.",
	"climb_fall": "Listen to it climb, and fall.", # a piece cut from the recorded line_3 (tools/diagnostics/cut_clips.py)
	"cylinder_1": "Every cylinder has a small explosion inside it. It is fantastic. Is it not?", # replaces cylinders_info_1
	"add_cylinder": "Add one more cylinder, pull the throttle, and hear the difference.", # replaces cylinders_info_2
	"rev_again": "Now, add one more cylinder and rev her again.", # replaces cyl_more_1
	"engine_keeps_running": "The engine keeps running seamlessly. No reload.", # replaces keeps_running + no_reload cue pair
	"keeps_running": "The engine keeps running.", # baseline clip, no longer wired into a step (superseded by engine_keeps_running)
	"no_reload": "No reload.", # baseline clip, no longer wired into a step (superseded by engine_keeps_running)
	"hear_difference": "Hear the difference.",
	"bigger_1": "Now make her bigger.",
	"increase_cc": "A wider bore or a longer stroke gives the engine more power.", # replaces bigger_2
	"bigger_3": "Raise them, and watch the size grow.",
	"save_1": "Give your engine a name, and save it.",
	"save_2": "A build is yours to keep, and to load back whenever you like.",
	"ride_1": "Now, let us ride.",
	"shift_down": "The clutch connects the engine to the wheel, hold shift for clutch and press Q for going to first gear.", # replaces ride_2
	"neutral": "Now press Q once more to put the bike into neutral.", # replaces ride_3
	"pull_info": "To move off, open the throttle, and let the clutch out slowly.", # pieces of the recorded climb_info (tools/diagnostics/compose_lines.py)
	"climb_up_1": "When the engine runs out of breath, pull the clutch in, shift up, and let it out again.",
	"climb_up_2": "Climb to third gear.",
	"climb_second_1": "Second gear.",
	"climb_second_2": "When she screams again, shift up once more.",
	"stop_info_1": "Now, stopping.",
	"stop_info_2": "Let go of the throttle, and brake.",
	"stop_info_3": "As you slow down, pull the clutch in, so she does not stall.",
	"stop_slow_1": "Slowing nicely.",
	"stop_slow_2": "Pull the clutch in.",
	"praise_1": "Well played.",
	"praise_2": "A fine move.",
	"praise_3": "Very good.",
	"praise_4": "Just so.",
	"idle_1": "Are you there?",
	"idle_2": "Hello?",
	"idle_3": "Of course, I will wait.",
	"nudge_orbit_1": "Hold the left button on the bike, and drag.",
	"nudge_orbit_2": "Drag across the bike, not the panel.",
	"nudge_zoom_1": "Roll the wheel over the bike.",
	"nudge_zoom_2": "Come in close, until the engine fills the screen.",
	"nudge_zoom_out_1": "Now roll the wheel the other way, to back out.",
	"nudge_zoom_out_2": "Keep going, until the whole bike fits.",
	"nudge_pan_1": "Hold the right button, and drag the rear wheel towards the middle.",
	"nudge_pan_2": "Pull the wheel to the centre of the screen.",
	"nudge_ignition_1": "The red button is the ignition. Click it.",
	"nudge_ignition_2": "Or press K.",
	"nudge_start_1": "Hold the start button, and keep holding, until it fires.",
	"nudge_start_2": "Or hold J. Do not let go until the engine runs on its own.",
	"nudge_throttle_1": "Hold W, and keep it held.",
	"nudge_throttle_2": "Take it up to the red zone, then let go.",
	"nudge_cylinders_1": "Click plus, then hold W to rev her.",
	"nudge_cylinders_2": "Try one more count, and rev her again.",
	"nudge_bigger_1": "Make her bigger.",
	"nudge_bigger_2": "Raise them, and watch the size grow.",
	"nudge_save_1": "Give your engine a name, and save it.",
	"nudge_save_2": "A build is yours to keep.",
	"nudge_first_1": "Pull it in, and shift down once.",
	"nudge_first_2": "Neutral sits one click below first.",
	"nudge_pull_1": "To move off, open the throttle.",
	"nudge_pull_2": "Open the throttle, and let the clutch out slowly.",
	"nudge_climb_1": "Pull the clutch in, shift up, and let it out again.",
	"nudge_climb_2": "Climb to third gear.",
	"nudge_stop_1": "Let go of the throttle, and brake.",
	"nudge_stop_2": "Pull the clutch in, so she does not stall.",
	# The firing-interval lesson (docs/tutorial_lessons_plan.md lesson 1): its words come first, its recordings last.
	"firing_welcome": "Two cylinders, one crank. The gap between their bangs is the firing interval. Let us hear what that gap does to the sound.",
	"firing_twin": "The Crank pin row needs two cylinders standing in a line. Make this engine a twin.",
	"firing_idle": "Start the engine, and let it settle at idle.",
	"firing_task": "Now the lesson. Pick 180 degrees on Crank pin, and open the throttle. Then the same with 270, and with 360.",
	"firing_one": "One angle heard. Two more.",
	"firing_two": "Two of three. One angle left to hear.",
	"firing_back": "Now take it back to the angle this bike came with, and listen to it once more.",
	"firing_back_odd": "This engine came on a custom crank pin. Set it to 360 for one last listen.",
	"firing_why_1": "At 360 the bangs fall even: one every turn of the crank, and the same gap all the way round.",
	"firing_why_2": "At 180 and at 270 they take turns, so the bangs land close together and then far apart. The same engine, a different beat.",
	"nudge_twin_1": "Cylinders to 2, and Layout to inline.",
	"nudge_twin_2": "The plus beside Cylinders, and the Layout list a few rows below it.",
	"nudge_idle_1": "Turn the ignition on with K, then hold J.",
	"nudge_idle_2": "Keep J held until she runs on her own.",
	"nudge_three_1": "Pick an angle on the Crank pin row, then hold W.",
	"nudge_three_2": "180, 270 and 360, with a rev at each one.",
	"nudge_back_1": "The Crank pin row: back to the angle it came with.",
	"nudge_back_2": "Pick that angle, rev her once, and let go.",
}
# The lines whose words are approved and whose recording has not been made yet (the plan's order: text first, voice last).
# They play as subtitles on their reading time, exactly as a build without the draft voice folder does. tools/diagnostics/voice_wiring_check.gd
# lets exactly these through the recording lint, fails a line with neither a recording nor a place here, and fails one that has
# been recorded and is still declared: so each of these comes off the list the day Yves records it.
const VOICE_PENDING := [
]
# Touch variants of the lines whose recording names a key or a mouse button (t_4cb693e2): on the phone these words are read as subtitles and
# the desktop recording is NOT played (it would say "press K" to someone holding a phone). Deliberately outside VOICE_TEXT so the recorded
# script, its .wav files and voice_wiring_check stay untouched; same line ids, consulted in _play_next_voice.
const TOUCH_VOICE_TEXT := {
	"shift_down": "The clutch connects the engine to the rear wheel. Hold the CLUTCH lever and tap SHIFT - once to go to first gear.",
	"neutral": "Now tap SHIFT - once more to put the bike into neutral.",
	"nudge_ignition_2": "The IGNITION button sits at the top of the panel.",
	"nudge_start_2": "Hold the STARTER pad. Do not let go until the engine runs on its own.",
	"nudge_throttle_1": "Hold the THROTTLE lever, and keep it held.",
	"nudge_cylinders_1": "Tap plus, then hold the THROTTLE lever to rev her.",
	"nudge_idle_1": "Tap the IGNITION button, then hold the STARTER pad.",
	"nudge_idle_2": "Keep the STARTER pad held until she runs on her own.",
	"nudge_three_1": "Pick an angle on the Crank pin row, then hold the THROTTLE lever.",
}
# The cue's chip labels on the phone: the pads and levers that are actually on screen (scripts/controls/touch_controls.gd).
const TOUCH_CHIP_LABELS := {"throttle": "lever", "clutch": "lever", "gear": "SHIFT ±", "brake": "pad"}
# The cue's chip labels with a gamepad connected: the trigger and button that actually do each job.
const PAD_CHIP_LABELS := {"throttle": "RT", "clutch": "LT", "gear": "LB/RB", "brake": "A"}
const NUDGE_AFTER_S := 12.0 # a player who does nothing for this long (and is not being spoken to) gets a nudge, and a second one after as long again
# The crank-pin angles the firing lesson asks for (docs/tutorial_lessons_plan.md lesson 1). They are the Crank pin row's own three
# choices; an engine found on a custom angle is not one of them, and that lesson ends on 360 instead.
const FIRING_PINS := [180, 270, 360]

# The lessons the pause menu offers and the intro closing points to: one row per lesson that is actually built.
# id keys its done flag (the intro's is the tutorial's own flag file), title and minutes are what the menu lists,
# and steps names the method on this script that builds its step list. engine is what the lesson starts with:
# "blank" (the default) puts the blank engine on screen first, backing up an engine the player edited; "keep" runs on
# the bike that is already there, for a lesson whose point is what that engine sounds like.
# A lesson joins the table when its steps get built (docs/tutorial_lessons_plan.md), not before: the menu never lists a
# lesson it cannot start.
const LESSONS := [
	{"id": "intro", "title": "First run: build and ride", "minutes": 5, "steps": "_make_steps", "engine": "blank"},
	{"id": "firing", "title": "Firing interval", "minutes": 3, "steps": "_make_firing_steps", "engine": "keep"},
]

static func lesson(id: String) -> Dictionary:
	for entry in LESSONS:
		if String((entry as Dictionary)["id"]) == id:
			return entry
	return {}

# The menu's done tick. The intro is the tutorial itself, so it keeps the existing done flag; a later lesson gets its
# own key in the same file.
static func lesson_done(id: String) -> bool:
	if id == "intro":
		return is_done()
	var cfg := ConfigFile.new()
	return cfg.load(FLAG_PATH) == OK and bool(cfg.get_value("lessons", id, false))

static func mark_lesson_done(id: String) -> void:
	if id == "intro":
		mark_done()
		return
	var cfg := ConfigFile.new()
	cfg.load(FLAG_PATH)
	cfg.set_value("lessons", id, true)
	cfg.save(FLAG_PATH)
const IDLE_LINES := 3 # idle_1 .. idle_3: said as the third nudge of a step, in turn by step
const PRAISE_LINES := 4# praise_1 .. praise_4: said when a task is done, in turn
const HOLD_S := 1.0 # a state must hold this long before a step counts it, so a passing rpm or a half-made change does not advance it
const HINT_AFTER_S := 20.0 # a step that has not moved by then shows its second line
const CARD_W := 460.0
const CARD_GAP := 28.0 # between the card and what it points at
const BIGGER := 1.25 # the engine must grow by this factor, by any route: bore, stroke or both
const TURN_RAD := TAU * 0.75 # going round the bike: 270 degrees of turning, added up
const REV_LIMIT := 0.94 # a rev "at the limiter": this fraction of the redline
const PLAY_REV := 0.35 # a rev for hearing a cylinder count: this fraction of the redline
const PLAY_COUNTS := 3 # different cylinder counts to hear
const PULL_KMH := 20.0 # the first pull away, in first gear
const CLIMB_GEAR := 3
const CLIMB_KMH := 60.0
const STOP_FROM_KMH := 15.0 # the stop step counts once the bike has been this fast (low, so a player who skipped the climb can still stop)

var _main: Node
var _lesson_id := "intro" # which row of LESSONS this run came from: it picks the steps and the done flag
var _touch := false
var _step := -1
var _steps: Array = []
var _hold := 0.0
var _scratch := {}
var _card: PanelContainer
var _card_tween: Tween
var _card_placed := false # the first step puts the card straight at its place; later ones glide there
var _progress: ProgressBar
var _pointer: Control # draws the arrow from the card to the control it talks about
var _count: Label
var _text: Label
var _finish: Button
var _compare: Button # on the closing card: ends the tutorial and loads the real bike to compare with the build
var _frame: Panel
var _target: Control = null
var _target_key := ""
var _cue: PanelContainer # the live throttle / clutch / brake cue, shown on the steps that name it
var _cue_cols := {}
var _cue_bars := {}
var _cue_chips := {}
var _cue_gear: Label # the gear the bike is in, in the Gear column
var _cue_on: StyleBoxFlat
var _cue_off: StyleBoxFlat
var _voice: AudioStreamPlayer
var _voice_queue: Array = []
var _skip_all: Button
var _age := 0.0 # seconds on this step
var _goal: Label # the live progress of a step's mini task
var _idle_s := 0.0 # seconds the player has done nothing on this step
var _nudges := 0
var _last_goal := ""
var _praise_at := 0
var _sub_panel: PanelContainer # the subtitles: the words of the line being spoken
var _sub_label: Label
var _sub_audio := false # the line playing has a recording (it ends the line); otherwise a reading time does
var _sub_left := 0.0 # seconds of reading time left, for a line with no recording
var _sub_reserve := 0.0 # the height at the bottom of the screen the subtitle takes
var _sub_linger := 0.0 # seconds the last subtitle stays after its line ends
var _voice_done := true # every line of the step's voice has been spoken
var _skip_step: Button # appears with the hint: moves on without finishing the task
var _note: Label # a step's second line: the stuck hint, or a message such as "it stalled"
var _lost_s := 0.0 # seconds the outlined panel control has been out of sight


static func is_done() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(FLAG_PATH) == OK and bool(cfg.get_value("tutorial", "done", false))


# True once the tutorial has been started, finished or not: the game offers it by itself only the first time. Closing the game halfway through,
# or an engine started from the title screen, must not bring it back at every start; the Tutorial buttons are for that.
static func is_offered() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(FLAG_PATH) == OK and (bool(cfg.get_value("tutorial", "offered", false)) or bool(cfg.get_value("tutorial", "done", false)))


static func mark_offered() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FLAG_PATH)
	cfg.set_value("tutorial", "offered", true)
	cfg.save(FLAG_PATH)


static func mark_done() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FLAG_PATH)
	cfg.set_value("tutorial", "done", true)
	cfg.set_value("tutorial", "offered", true)
	cfg.save(FLAG_PATH)


# main: the running game scene, lesson_id: the row of LESSONS to run.
# A "blank" lesson loads the blank engine; an engine the player has edited on screen is saved as a build first.
# A "keep" lesson (its LESSONS row) works on the engine that is already on screen and replaces nothing.
func start(main: Node, lesson_id := "intro") -> void:
	_main = main
	var entry := lesson(String(lesson_id))
	_lesson_id = String(lesson_id) if not entry.is_empty() else "intro"
	entry = lesson(_lesson_id)
	if _lesson_id == "intro":
		mark_offered() # only the intro spends the game's one automatic offer: taking a lesson from the menu must not use it up
	_touch = DisplayServer.is_touchscreen_available() and OS.has_feature("android")
	layer = 1 # below the pause menu (layer 2), so pausing is never covered by a card
	_voice = AudioStreamPlayer.new()
	_voice.finished.connect(_play_next_voice)
	add_child(_voice)
	_build_ui()
	var panel = _main._panel
	var keeps_engine := String(entry.get("engine", "blank")) == "keep"
	if not keeps_engine:
		for i in 180: # the preset library lands a frame or two after startup, and the last-engine restore comes with it
			if panel._preset_ids.find(PRESET) >= 0:
				break
			await get_tree().process_frame
	for i in 3:
		await get_tree().process_frame
	_steps = call(String(entry["steps"])) # after the waits: its cards read the engine that is on screen by then
	if keeps_engine: # nothing is replaced, so nothing has to be saved first, and the ignition stays as the player left it
		_go(0)
		return
	if not _keep_edited_engine(panel):
		_main._hud.flash("TUTORIAL NOT STARTED: YOUR ENGINE COULD NOT BE SAVED FIRST")
		_end(false, false)
		return
	var index: int = panel._preset_ids.find(PRESET)
	var on_blank: bool = panel._preset_button.selected == index and panel._snapshot().controls == panel._baseline # the start-up already put it there: no second build
	if index >= 0 and not on_blank:
		PanelPresets.select_preset(panel, index)
		_main.flush_rebuild()
	panel._kill_button.button_pressed = true # the ignition starts switched off: the player turns it on
	_go(0)


# The blank engine replaces the engine on screen. A preset the player only chose can be picked again from the list, but one they have
# edited would be lost, so it is saved as a build first. False when that save failed: then nothing is replaced.
func _keep_edited_engine(panel) -> bool:
	if not panel.has_unsaved_edits():
		return true
	PanelBuilds.write_build(panel, "Before tutorial " + Time.get_datetime_string_from_system().replace("T", " ").replace(":", "-"))
	return String(panel._build_status.text).begins_with("Saved:")


# Any key, mouse button, screen touch or pad button counts as the player doing something. On a reading card (Next /
# Finish) a pad has no pointer to click the button with, so A advances here (and X tries the Ninja 300 on the closing
# card). The card's own text names the pad controls; the buttons stay mouse-only, as they were.
func _input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventScreenTouch and event.pressed) or (event is InputEventJoypadButton and event.pressed):
		_idle_s = 0.0
	if not (event is InputEventJoypadButton and event.pressed):
		return
	if _main == null or bool(_main._paused) or _step < 0 or _step >= _steps.size():
		return
	if _finish != null and _finish.visible and event.button_index == Gamepad.UI_ACCEPT_BUTTON:
		_on_finish()
		get_viewport().set_input_as_handled()
	elif _compare != null and _compare.visible and event.button_index == Gamepad.QUICKSHIFTER_BUTTON:
		_on_compare()
		get_viewport().set_input_as_handled()


func step_index() -> int:
	return _step


# The current step's name, so a test (or a log) does not depend on the order of the list.
func step_id() -> String:
	return String((_steps[_step] as Dictionary).get("id", "")) if _step >= 0 and _step < _steps.size() else ""


# Each step: id, section (its group), text (a mini task, naming the key or mouse action), goal (a Callable giving the task's live progress, shown
# under the text), hint (a second line after HINT_AFTER_S), target (a panel control key, "builds", or "cue_throttle" / "cue_clutch" / "cue_gear" /
# "cue_brake" for the live cue), cue (which of throttle, clutch, gear, brake the cue shows), page (panel page to open), enter (optional), assist (the
# ride's launch assist) and one of: done (true once), hold (a state that must stay true for HOLD_S), next (a reading card with a Next button) or
# finish (the last card). voice lists the spoken lines in order: the recorded ones (line_N) first, then the new ones that explain the lesson.
func _make_steps() -> Array:
	var spec = _main.spec
	var sim = _main._sim
	var orbit = _main._orbit
	var idling := func() -> bool: return sim.running and absf(sim.rpm - spec.idle_target_rpm) < 0.3 * spec.idle_target_rpm
	var size_cc := func() -> float: return Units.displacement_cc(spec.bore_mm, spec.stroke_mm, spec.cylinders)
	var kmh := func() -> float: return sim.speed * 3.6
	var tick := func(done: bool) -> String: return "done" if done else "to do"
	var gear_name := func() -> String: return "N" if sim.gear.gear == 0 else str(sim.gear.gear)
	# Each step: id, section, text (the card; text_touch/hint_touch are the phone's words for the same task, picked by _step_text/_step_hint when _touch), goal, hint, target, ...
	var steps: Array = [
		{"id": "welcome", "section": "Starting the engine", "voice": ["line_1_1", "line_1_2"], "auto": true, "text": ""}, # the narrator alone, with subtitles; the next step comes when he is done
		{"id": "ignition", "section": "Starting the engine", "target": "ignition", "voice": ["ignition_info_1", "ignition_info_2"],
			"text": "The ignition is off. Click the IGNITION button at the top of the panel (or press K).",
			"text_touch": "The ignition is off. Tap the IGNITION button at the top of the panel until it reads RUN.",
			"text_pad": "The ignition is off. Press Back (the kill switch) to turn it on, or open Start > Engine setup, move up to IGNITION at the top of the panel and press A.",
			"hint": "The red IGNITION: OFF button turns green: RUN.",
			"hint_pad": "The red IGNITION: OFF button turns green: RUN. Engine setup is under Start > Engine setup.",
			"hold": func() -> bool: return bool(_main._ignition)},
		{"id": "start", "section": "Starting the engine", "voice": ["hold_starter"], "target": "starter", "praise": true,
			"text": "Now click and hold HOLD TO START (or hold J) until the engine fires and idles.",
			"text_touch": "Now tap and hold HOLD TO START until the engine fires and idles.",
			"text_pad": "Now hold Y (the starter) until the engine fires and idles.",
			"hint": "Keep the button held until the engine runs.",
			"hint_pad": "Keep Y held until the engine runs on its own.", "hold": idling},
		{"id": "throttle", "section": "The throttle", "voice": ["throttle_info_1", "hold_throttle"],
			"cues": [{"when": func() -> bool: return bool(_scratch.get("limit", false)), "say": ["throttle_limit_1", "throttle_limit_2", "climb_fall"]}], "cue": ["throttle"], "target": "cue_throttle",
			"text": "Task: hold W until the rpm reaches the rev limiter (the red zone), then let go.",
			"text_touch": "Task: hold the THROTTLE lever up to the rev limiter (the red zone), then let go.",
			"text_pad": "Task: hold RT (the throttle) open until the rpm reaches the rev limiter (the red zone), then let go.",
			"hint": "Keep W held: the engine needs a few seconds to wind up.",
			"hint_touch": "Keep the THROTTLE lever held: the engine needs a few seconds to wind up.",
			"hint_pad": "Keep RT held: the engine needs a few seconds to wind up.",
			"goal": func() -> String: return "RPM %d of %d" % [roundi(sim.rpm), roundi(REV_LIMIT * spec.redline_rpm)],
			"done": func() -> bool:
				if roundi(sim.rpm) >= roundi(REV_LIMIT * spec.redline_rpm):
					_scratch["limit"] = true
				return bool(_scratch.get("limit", false)) and sim.rpm < 0.5 * spec.redline_rpm},
		{"id": "orbit", "section": "Looking around", "voice": ["orbit_info_1", "rotate_view"],
			"cues": [{"when": func() -> bool: return float(_scratch["turned"]) >= 0.5 * TURN_RAD, "say": ["orbit_half_1", "orbit_half_2"]}],
			"text": "Task: go all the way round the bike. Drag with the left mouse button on the bike.",
			"text_pad": "Task: go all the way round the bike. Push the left stick sideways to orbit the camera around it.",
			"hint": "Point at the bike, hold the left button and move the mouse sideways.",
			"hint_pad": "Push the left stick left or right and hold it: the view swings round the bike.",
			"enter": func() -> void:
				_scratch["last"] = orbit.yaw
				_scratch["turned"] = 0.0,
			"goal": func() -> String: return "Turned %d of %d degrees" % [roundi(rad_to_deg(float(_scratch["turned"]))), roundi(rad_to_deg(TURN_RAD))],
			"done": func() -> bool:
				_scratch["turned"] = float(_scratch["turned"]) + absf(angle_difference(float(_scratch["last"]), orbit.yaw))
				_scratch["last"] = orbit.yaw
				return roundi(rad_to_deg(float(_scratch["turned"]))) >= roundi(rad_to_deg(TURN_RAD))},
		{"id": "zoom", "section": "Looking around", "voice": ["zoom_info_1", "zoom_info_2"],
			"cues": [{"when": func() -> bool: return bool(_scratch.get("in", false)), "say": ["very_well", "zoom_out"]}],
			"nudge_id": func() -> String: return "zoom_out" if bool(_scratch.get("in", false)) else "zoom",
			"text": "Task: scroll the mouse wheel over the bike: zoom in on the engine, then out until the whole bike fits.",
			"text_pad": "Task: push the right stick up to zoom in on the engine, then down until the whole bike fits.",
			"hint": "Scroll up to come closer, down to go back.",
			"hint_pad": "Right stick up to come closer, down to go back.",
			"enter": func() -> void:
				_scratch["box"] = _bike_box()
				_scratch["d0"] = orbit.distance,
			"goal": func() -> String: return "Zoom in on the engine: %s.   Whole bike in view again: %s" % [tick.call(bool(_scratch.get("in", false))), tick.call(false)],
			"done": func() -> bool:
				if orbit.distance <= 0.6 * float(_scratch["d0"]):
					_scratch["in"] = true
				return bool(_scratch.get("in", false)) and _bike_framed(_scratch["box"])},
		{"id": "pan", "section": "Looking around", "voice": ["pan_info_1", "pan_info_2"],
			"text": "Task: drag with the right mouse button until the rear wheel is in the middle of the screen.",
			"text_pad": "Task: push the right stick sideways until the rear wheel is in the middle of the screen.",
			"hint": "Point at the bike, hold the right button and drag the wheel towards the centre.",
			"hint_pad": "Right stick left or right slides the view; move the rear wheel towards the centre.",
			"goal": func() -> String: return "Rear wheel is %d%% of the screen away from the centre" % roundi(100.0 * _wheel_off_centre()),
			"done": func() -> bool: return _wheel_off_centre() < 0.07},
		{"id": "cylinders", "section": "Changing the engine", "voice": ["cylinder_1", "add_cylinder"], "praise": true, "needs_engine": true,
			"cues": [{"when": func() -> bool: return (_scratch["heard"] as Array).size() >= 1, "say": ["rev_again"]},
				{"when": func() -> bool: return spec.cylinders != int(_scratch["n0"]), "say": ["engine_keeps_running"]},
				{"when": func() -> bool: return (_scratch["heard"] as Array).size() >= 2, "say": ["hear_difference"]}], "target": "cyl", "page": "Engine",
			"text": "Task: hear three cylinder counts. Click + or - on Cylinders, and hold W above %d rpm for each." % roundi(PLAY_REV * spec.redline_rpm),
			"text_touch": "Task: hear three cylinder counts. Tap + or - on Cylinders, and hold the THROTTLE lever above %d rpm for each." % roundi(PLAY_REV * spec.redline_rpm),
			"text_pad": "Task: hear three cylinder counts. Open Start > Engine setup, on the Engine page press d-pad up on Cylinders to change the count, then leave setup, resume and hold RT above %d rpm for each." % roundi(PLAY_REV * spec.redline_rpm),
			"hint": "Change the count, then hold W until the rpm passes the mark: the engine keeps running while it rebuilds.",
			"hint_touch": "Change the count, then hold the THROTTLE lever until the rpm passes the mark: the engine keeps running while it rebuilds.",
			"hint_pad": "In Engine setup (Start > Engine setup), focus Cylinders and press d-pad up to change the count (left/right walks between fields). Then close setup, resume and hold RT until the rpm passes the mark: the engine keeps running while it rebuilds.",
			"enter": func() -> void:
				_scratch["heard"] = []
				_scratch["n0"] = spec.cylinders,
			"goal": func() -> String:
				var heard: Array = _scratch["heard"]
				heard.sort()
				return "Counts heard: %s (need %d, now %d cylinder%s)" % [", ".join(heard.map(func(c) -> String: return str(c))) if not heard.is_empty() else "none yet", PLAY_COUNTS, spec.cylinders, "" if spec.cylinders == 1 else "s"],
			"done": func() -> bool:
				var heard: Array = _scratch["heard"]
				if sim.running and sim.rpm >= PLAY_REV * spec.redline_rpm and sim.cylinders.size() == spec.cylinders and not heard.has(spec.cylinders):
					heard.append(spec.cylinders)
				return heard.size() >= PLAY_COUNTS},
		{"id": "bigger", "section": "Changing the engine", "voice": ["bigger_1", "increase_cc", "bigger_3"], "needs_engine": true, "target": "bore", "page": "Engine",
			"text": "Task: make the engine at least 25% bigger. Raise Bore or Stroke.",
			"text_pad": "Task: make the engine at least 25% bigger. Open Start > Engine setup, Engine page, and either raise Cylinders by one with d-pad up, or focus Bore or Stroke (d-pad right/left walks the fields) and hold d-pad up to raise it; then press Start to go back and A on Resume.",
			"hint": "Pick Bore or Stroke on the Engine page and raise it.",
			"hint_pad": "In Engine setup (Start > Engine setup), hold d-pad up on Bore or Stroke to raise it (d-pad left/right walks the fields), or raise Cylinders by one. Close setup and resume.",
			"enter": func() -> void: _scratch["cc"] = size_cc.call(),
			"goal": func() -> String: return "Displacement %d cc, need %d cc" % [roundi(size_cc.call()), roundi(BIGGER * float(_scratch["cc"]))],
			"hold": func() -> bool: return roundi(size_cc.call()) >= roundi(BIGGER * float(_scratch["cc"])) and sim.running}, # compared as shown on the card: 745 of 745 counts
		{"id": "first", "section": "Riding", "voice": ["ride_1", "shift_down"], "needs_engine": true, "cue": ["clutch", "gear"], "target": "cue_gear",
			"text": "Task: hold Shift (the clutch) and press Q once to find first gear.",
			"text_touch": "Task: hold the CLUTCH lever and tap SHIFT - once to find first gear.",
			"text_pad": "Task: hold LT (the clutch) and press LB (downshift) once to find first gear.",
			"hint": "Neutral sits one click below first, so one press of Q from neutral gives first. Keep Shift held.",
			"hint_touch": "Neutral sits one click below first, so one tap of SHIFT - from neutral gives first. Keep the CLUTCH lever held.",
			"hint_pad": "Neutral sits one click below first, so one press of LB from neutral gives first. Keep LT held.",
			"goal": func() -> String: return "Gear: %s" % gear_name.call(),
			"hold": func() -> bool: return sim.gear.gear == 1 and sim.running},
		{"id": "pull", "section": "Riding", "voice": ["pull_info"], "praise": true, "nudge_s": 20.0,
			"cue": ["throttle", "clutch", "gear"], "target": "cue_throttle", "assist": true,
			"nudge_id": func() -> String: return "pull",
			"text": "Task: hold W, then release Shift to let the clutch out (the game keeps her from stalling). Reach %d km/h." % roundi(PULL_KMH),
			"text_touch": "Task: hold the THROTTLE lever, then release the CLUTCH lever to let the clutch out (the game keeps her from stalling). Reach %d km/h." % roundi(PULL_KMH),
			"text_pad": "Task: hold RT (the throttle), then release LT to let the clutch out (the game keeps her from stalling). Reach %d km/h." % roundi(PULL_KMH),
			"hint": "Keep W held while you release Shift. On touch, ease the clutch lever out slowly.",
			"hint_touch": "Keep the THROTTLE lever held while you ease the CLUTCH lever out slowly.",
			"hint_pad": "Keep RT held while you ease LT out slowly; the game keeps her from stalling.",
			"goal": func() -> String: return "%d km/h (need %d km/h)" % [roundi(kmh.call()), roundi(PULL_KMH)],
			"done": func() -> bool:
				if not sim.running:
					_scratch["note"] = _stall_restart_note()
				else:
					_scratch.erase("note")
				return sim.running and roundi(kmh.call()) >= roundi(PULL_KMH)},
		{"id": "climb", "section": "Riding", "voice": ["climb_up_1", "climb_up_2"], "praise": true, "nudge_s": 20.0,
			"cues": [{"when": func() -> bool: return sim.gear.gear >= 2, "say": ["climb_second_1", "climb_second_2"]}], "cue": ["throttle", "clutch", "gear"], "target": "cue_gear", "assist": true,
			"text": "Task: shift up to third gear and reach 60 km/h. Near the red zone: clutch in (Shift), tap E, clutch out.",
			"text_touch": "Task: shift up to third gear and reach 60 km/h. Near the red zone: pull the CLUTCH lever in, tap SHIFT +, let it out.",
			"text_pad": "Task: shift up to third gear and reach 60 km/h. Near the red zone: pull LT in, tap RB (upshift), let LT out.",
			"hint": "Keep W held, shift when the rpm is high: clutch in, tap E, clutch out.",
			"hint_touch": "Keep the THROTTLE lever held, shift when the rpm is high: clutch in, tap SHIFT +, clutch out.",
			"hint_pad": "Keep RT held, shift when the rpm is high: LT in, tap RB, LT out.",
			"goal": func() -> String: return "Gear %s, %d km/h (need gear %d and %d km/h)" % [gear_name.call(), roundi(kmh.call()), CLIMB_GEAR, roundi(CLIMB_KMH)],
			"done": func() -> bool:
				if not sim.running:
					_scratch["note"] = _stall_restart_note()
				else:
					_scratch.erase("note")
				return sim.running and sim.gear.gear >= CLIMB_GEAR and roundi(kmh.call()) >= roundi(CLIMB_KMH)},
		{"id": "stop", "section": "Riding", "voice": ["stop_info_1", "stop_info_2", "stop_info_3"], "praise": true, "nudge_s": 20.0,
			"cues": [{"when": func() -> bool: return bool(_scratch.get("fast", false)) and kmh.call() < 12.0 and kmh.call() > 3.0, "say": ["stop_slow_1", "stop_slow_2"]}], "cue": ["throttle", "clutch", "gear", "brake"], "target": "cue_brake",
			"text": "Task: stop. Let go of W and brake with Space. Pull the clutch in (Shift) before the bike stops, and keep it in.",
			"text_touch": "Task: stop. Let go of the THROTTLE lever and press the BRAKE pad. Pull the CLUTCH lever in before the bike stops, and keep it in.",
			"text_pad": "Task: stop. Let go of RT and press A (the brake). Pull LT in before the bike stops, and keep it in.",
			"hint": "Brake, clutch in before the bike stops, and hold it in until it has stopped.",
			"hint_pad": "Brake with A, pull LT in before the bike stops, and hold it in until it has stopped.",
			"goal": func() -> String: return "%d km/h, clutch %s (need a stop, clutch in, engine running)" % [roundi(kmh.call()), "in" if sim.clutch_pull > 0.5 else "out"],
			"done": func() -> bool:
				if kmh.call() >= STOP_FROM_KMH:
					_scratch["fast"] = true
				if not sim.running:
					_scratch["note"] = _stall_stop_note()
				else:
					_scratch.erase("note")
				return bool(_scratch.get("fast", false)) and sim.running and kmh.call() < 2.0 and sim.clutch_pull > 0.5},
		# The tail of the ride: back into neutral, which is where Yves's clip belongs. The line says "press Q once more", and the gearbox only
		# obeys that from the gear one click above neutral, so the clip is spoken when that is the true state, not when the card opens. Measured
		# on the blank engine through main._update_shift_request (clutch held in, standstill): the street drum is N - 1 - 2 - 3, so Q from 3rd
		# gives 2nd, Q from 2nd gives 1st, and Q from 1st clicks into the neutral detent below it. There is nothing above neutral and nothing
		# below it: from 1st the way to N is down, never up. The climb ends in third and the walk down passes second and first, so the cue waits
		# for the gear to read 1 — from 2 or 3 the clip would be a lie — with the bike stopped and the clutch in, and the step only completes on
		# gear 0.
		{"id": "neutral", "section": "Riding", "needs_engine": true, "praise": true, "nudge_s": 20.0,
			"cues": [{"when": func() -> bool: return sim.clutch_pull > 0.5 and sim.speed < 0.5 and sim.gear.gear == 1, "say": ["neutral"]}],
			"cue": ["clutch", "gear"], "target": "cue_gear", "nudge_id": func() -> String: return "first",
			"text": "Task: keep Shift held and bring the gear to N. From third that is three presses: Q to second, Q to first, and Q once more clicks into the neutral detent below first.",
			"text_touch": "Task: keep the CLUTCH lever held and bring the gear to N. From third that is three taps: SHIFT - to second, SHIFT - to first, and SHIFT - once more clicks into the neutral detent below first.",
			"text_pad": "Task: keep LT held and bring the gear to N. From third that is three presses: LB to second, LB to first, and LB once more clicks into the neutral detent below first.",
			"hint": "Neutral sits one click below first: keep Shift held and press Q until the gear in the cue reads N. From first, Q finds it; nothing is below N.",
			"hint_touch": "Neutral sits one click below first: keep the CLUTCH lever held and tap SHIFT - until the gear in the cue reads N. From first, SHIFT - finds it; nothing is below N.",
			"hint_pad": "Neutral sits one click below first: keep LT held and press LB until the gear in the cue reads N. From first, LB finds it; nothing is below N.",
			"goal": func() -> String: return "Gear %s, %d km/h (need N at a stop)" % [gear_name.call(), roundi(kmh.call())],
			"hold": func() -> bool: return sim.running and sim.gear.gear == 0 and kmh.call() < 2.0},
		{"id": "save", "section": "Keep it", "voice": ["save_1", "save_2"], "target": "builds",
			"text": "You built it and rode it. Click Builds, type a name, then click Save.",
			"text_pad": "You built it and rode it. Open Start > Engine setup, press A on Builds, focus the Build name box and type a name on the on-screen keyboard, then press A on Save.",
			"hint": "Open Builds, type a name in the box, then click Save. If it asks to replace an older build, answer Yes.",
			"hint_pad": "Builds is in Engine setup (Start > Engine setup). Open Builds, name the build with the on-screen keyboard (A on the keys, then Done), then press A on Save. If it asks to replace an older build, confirm the replace.",
			"enter": func() -> void: _main._panel._build_status.text = "",
			"done": func() -> bool: return String(_main._panel._build_status.text).begins_with("Saved:")},
		{"id": "closing", "section": "Keep it", "voice": ["closing_line_1", "closing_line_2", "closing_line_3", "more_lesson"], "finish": true,
			"text": "Your goal: an engine that sounds like the real bike. Pick a real bike such as the Kawasaki Ninja 300 from the engine list, ride it, and compare it with your build. Saved builds are under Builds. And when you want more: open the menu (Esc) and pick a lesson from the Lessons list.",
			"text_touch": "Your goal: an engine that sounds like the real bike. Pick a real bike such as the Kawasaki Ninja 300 from the engine list, ride it, and compare it with your build. Saved builds are under Builds. And when you want more: open the menu with the PAUSE pad and pick a lesson from the Lessons list.",
			"text_pad": "Your goal: an engine that sounds like the real bike. Pick a real bike such as the Kawasaki Ninja 300 from the engine list, ride it, and compare it with your build. Saved builds are under Builds. Engine setup is under Start > Engine setup, and when you want more lessons, open the menu with Start and pick one from the Lessons list. Press A to finish, or X to try the Ninja 300 against your build."},
	]
	if _touch:
		# The phone camera has no touch input yet (scripts/controls/orbit_camera.gd is mouse-only), so the three "Looking around" steps cannot
		# be finished there, and teaching them would repeat the old keyboard defect. The phone intro is 14 steps; desktop keeps all 17.
		var look_ids := ["orbit", "zoom", "pan"]
		steps = steps.filter(func(s: Dictionary) -> bool: return not look_ids.has(String(s["id"])))
	return steps


# The firing-interval lesson (docs/tutorial_lessons_plan.md lesson 1): three crank-pin angles, heard and not measured. No dyno,
# no figures from another bike. It runs on the engine the player already has (its LESSONS row says "keep"), so the first cards
# make that engine a two-cylinder inline twin and get it idling, and the last one gives back the angle the bike came with.
# The rev mark comes from this bike's own redline, as every number the cards quote does.
func _make_firing_steps() -> Array:
	var spec = _main.spec
	var sim = _main._sim
	var pin0 := roundi(spec.twin_pin_deg) # where this bike's crank pin stood when the lesson opened
	var found := FIRING_PINS.has(pin0)
	var home := pin0 if found else 360 # an engine found on a custom angle cannot be picked again from the row, so it ends on the even one
	var pin := func() -> int: return roundi(spec.twin_pin_deg) # the spec and not the dropdown: it only moves once the rebuild has landed
	var is_twin := func() -> bool: return int(spec.cylinders) == 2 and String(spec.layout) == "inline"
	var idling := func() -> bool: return sim.running and absf(sim.rpm - spec.idle_target_rpm) < 0.3 * spec.idle_target_rpm
	var hear := float(roundi(PLAY_REV * spec.redline_rpm)) # a rev high enough to count an angle as heard
	var back_text := "Task: put the Crank pin back to %d degrees, the angle this bike came with, then rev her once more and let go." % home if found \
		else "Task: this bike came on a custom crank pin of %d degrees, which the row cannot pick again. Set the Crank pin to 360, rev her once more and let go." % pin0
	var back_text_pad := "Task: open Start > Engine setup, press A on Crank pin and put it back to %d degrees, the angle this bike came with, then leave setup, resume, rev her once more with RT and let go." % home if found \
		else "Task: this bike came on a custom crank pin of %d degrees, which the row cannot pick again. Open Start > Engine setup and set the Crank pin to 360 with A on the list, then leave setup, resume, rev her once more with RT and let go." % pin0
	return [
		{"id": "welcome", "section": "Two cylinders", "voice": ["firing_welcome"], "auto": true, "text": ""}, # the narrator alone, with subtitles; the next card comes when he is done
		{"id": "twin", "section": "Two cylinders", "voice": ["firing_twin"], "target": "cyl", "page": "Engine",
			"text": "Task: a firing interval needs two cylinders sharing one crank. Set Cylinders to 2 and Layout to inline: the Crank pin row only appears on a twin like that.",
			"text_pad": "Task: a firing interval needs two cylinders sharing one crank. Open Start > Engine setup, Engine page: focus Cylinders and press d-pad up to set it to 2, then press A on Layout and pick inline. The Crank pin row only appears on a twin like that.",
			"hint": "Plus and minus beside Cylinders, and Layout a few rows below. On a V engine, put Layout back to inline.",
			"hint_pad": "Cylinders and Layout are on the Engine page in Engine setup (Start > Engine setup). Cylinders steps with d-pad up/down; Layout opens with A. On a V engine, put Layout back to inline.",
			"hold": func() -> bool: return bool(is_twin.call())},
		{"id": "idle", "section": "Two cylinders", "voice": ["firing_idle"], "praise": true, "target": "starter",
			"text": "Task: have her idling. The ignition is K; then click and hold HOLD TO START (or hold J) until the engine runs on its own.",
			"text_touch": "Task: have her idling. Tap the IGNITION button on the panel, then tap and hold HOLD TO START until the engine runs on its own.",
			"text_pad": "Task: have her idling. If the ignition is off, press Back (the kill switch) to turn it on; then hold Y (the starter) until the engine runs on its own.",
			"hint": "Keep it held until the engine runs by itself, then let go and wait for the idle to settle.",
			"hint_pad": "Keep Y held until the engine runs by itself, then let go and wait for the idle to settle.",
			"hold": idling},
		{"id": "three", "section": "Hear the interval", "voice": ["firing_task"], "praise": true, "needs_engine": true,
			"target": "twin", "page": "Engine",
			"cues": [{"when": func() -> bool: return (_scratch["heard"] as Array).size() >= 1, "say": ["firing_one"]},
				{"when": func() -> bool: return (_scratch["heard"] as Array).size() >= 2, "say": ["firing_two"]}],
			"text": "Task: hear three crank-pin angles. Pick 180 on Crank pin and hold W above %d rpm, then do the same with 270 and with 360." % roundi(hear),
			"text_touch": "Task: hear three crank-pin angles. Pick 180 on Crank pin and hold the THROTTLE lever above %d rpm, then do the same with 270 and with 360." % roundi(hear),
			"text_pad": "Task: hear three crank-pin angles. Open Start > Engine setup, Engine page, press A on Crank pin and pick 180, then leave setup, resume and hold RT above %d rpm; then do the same with 270 and with 360." % roundi(hear),
			"hint": "Change the angle, then hold W until the rpm passes the mark and let go: the engine keeps running while it rebuilds.",
			"hint_touch": "Change the angle, then hold the THROTTLE lever until the rpm passes the mark and let go: the engine keeps running while it rebuilds.",
			"hint_pad": "Change the angle on the Crank pin list in Engine setup (Start > Engine setup), then hold RT until the rpm passes the mark and let go: the engine keeps running while it rebuilds.",
			"enter": func() -> void: _scratch["heard"] = [],
			"goal": func() -> String:
				var heard: Array = _scratch["heard"]
				heard.sort()
				return "Angles heard: %s (need 180, 270 and 360, now %d degrees)" % [", ".join(heard.map(func(a) -> String: return str(a))) if not heard.is_empty() else "none yet", pin.call()],
			"done": func() -> bool:
				var heard: Array = _scratch["heard"]
				if sim.running and sim.rpm >= hear and FIRING_PINS.has(pin.call()) and not heard.has(pin.call()):
					heard.append(pin.call())
				return heard.size() >= FIRING_PINS.size()},
		{"id": "back", "section": "Hear the interval", "voice": ["firing_back"] if found else ["firing_back_odd"], "praise": true, "needs_engine": true,
			"target": "twin", "page": "Engine",
			"text": back_text,
			"text_pad": back_text_pad,
			"hint": "Pick the angle on the Crank pin row, hold W until the rpm passes the mark, then let go and leave it there.",
			"hint_touch": "Pick the angle on the Crank pin row, hold the THROTTLE lever until the rpm passes the mark, then let go and leave it there.",
			"hint_pad": "Pick the angle on the Crank pin list in Engine setup (Start > Engine setup), hold RT until the rpm passes the mark, then let go and leave it there.",
			"enter": func() -> void: _scratch["settled"] = sim.rpm < hear, # the rev that finished the last card is not this card's listen
			"goal": func() -> String: return "Crank pin %d degrees (need %d), then a rev past %d rpm and let go" % [pin.call(), home, roundi(hear)],
			"done": func() -> bool:
				if not bool(_scratch["settled"]):
					if sim.rpm < hear:
						_scratch["settled"] = true
					return false
				if pin.call() == home and sim.running and sim.rpm >= hear:
					_scratch["again"] = true
				return bool(_scratch.get("again", false)) and pin.call() == home and sim.rpm < hear},
		{"id": "why", "section": "Why it sounds different", "voice": ["firing_why_1", "firing_why_2"], "next": true,
			"text": "A four-stroke cylinder fires once every two turns of the crank, so a twin has two bangs to place in those 720 degrees, and the Crank pin row is what places them. At 360 they fall one per revolution, evenly, with both pistons rising together. At 180 they come 180 degrees apart and then a gap of 540. At 270 it is 270 and then 450, and that uneven beat is the one the modern parallel twin is known for. Every setting made the same number of explosions: only their spacing changed, and the ear hears spacing as rhythm. This lesson changed your engine: put the angle back yourself, or pick a real bike from the engine list and hear the crank it came with."},
	]


# The bike's meshes joined into one box in world space: what "the whole bike is in view" is measured against.
func _bike_box() -> AABB:
	var box := AABB()
	var first := true
	for node in [_main._model, _main._drivetrain, _main._tank, _main._exhaust]:
		for found in node.find_children("*", "MeshInstance3D", true, false):
			var mesh := found as MeshInstance3D
			if mesh.mesh == null or not mesh.is_visible_in_tree():
				continue
			var part: AABB = mesh.global_transform * mesh.get_aabb()
			box = part if first else box.merge(part)
			first = false
	return box


# True when the whole box is on screen and fills at least 45% of the screen's width or height: the bike fitted in the view, not lost far away.
func _bike_framed(box: AABB) -> bool:
	var camera: Camera3D = _main._orbit.camera
	var size := get_viewport().get_visible_rect().size
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for i in 8:
		var corner := box.get_endpoint(i)
		if camera.is_position_behind(corner):
			return false
		var at := camera.unproject_position(corner)
		low = low.min(at)
		high = high.max(at)
	var inside := low.x >= size.x * 0.01 and low.y >= size.y * 0.01 and high.x <= size.x * 0.99 and high.y <= size.y * 0.99
	return inside and maxf((high.x - low.x) / size.x, (high.y - low.y) / size.y) >= 0.45


# How far the rear wheel is from the middle of the screen, as a fraction of the screen (the larger of the two directions).
func _wheel_off_centre() -> float:
	var camera: Camera3D = _main._orbit.camera
	var world: Vector3 = _main._drivetrain.to_global(_main._drivetrain.rear_axle)
	if camera.is_position_behind(world):
		return 1.0
	var size := get_viewport().get_visible_rect().size
	var off := camera.unproject_position(world) - size / 2.0
	return maxf(absf(off.x) / size.x, absf(off.y) / size.y)


func _on_skip_all() -> void:
	_end(false)


func _on_skip_step() -> void:
	if _step >= 0 and _step < _steps.size():
		_go(_step + 1)


# The end comparison: the saved build was ridden a moment ago, so hand over the real bike's engine to hear against it.
func _on_compare() -> void:
	_end(true)
	var panel: Node = _main._panel
	var index: int = panel._preset_ids.find(ProjectSettings.get_setting("presets/tutorial_comparison", ""))
	if index >= 0:
		PanelPresets.select_preset(panel, index)


func _on_finish() -> void:
	if _step >= 0 and _step < _steps.size() and (_steps[_step] as Dictionary).has("next"):
		_go(_step + 1)
	else:
		_end(true)


func _process(delta: float) -> void:
	if _voice != null and _main != null: # the voice stops with the game: paused, or the Sound option off
		_voice.stream_paused = bool(_main._paused) or not bool(_main._sound_on)
	if _step < 0 or _step >= _steps.size() or _main == null or bool(_main._paused):
		return
	_update_cue()
	_move_card(delta)
	_tick_subtitle(delta)
	var s: Dictionary = _steps[_step]
	if s.has("auto"):
		if _voice_done:
			_go(_step + 1)
		return
	if s.has("finish") or s.has("next"):
		_place_frame()
		return
	_age += delta
	_note.text = String(_scratch["note"]) if _scratch.has("note") else (_step_hint(s) if _age >= HINT_AFTER_S and s.has("hint") else "")
	if s.has("needs_engine") and not bool(_main._sim.running):
		_note.text = _stopped_note()
	_note.visible = _note.text != ""
	_skip_step.visible = _age >= HINT_AFTER_S
	if s.has("goal"):
		_goal.text = "GOAL   " + String((s["goal"] as Callable).call())
	_keep_target_in_view(s, delta)
	_nudge_if_idle(s, delta)
	_say_cues(s)
	var ok := false
	if s.has("hold"):
		_hold = _hold + delta if (s["hold"] as Callable).call() else 0.0
		ok = _hold >= float(s.get("hold_s", HOLD_S))
	else:
		ok = (s["done"] as Callable).call()
	if ok:
		_go(_step + 1, bool(s.get("praise", false)))
	_place_frame()


func _go(i: int, praise := false) -> void:
	_step = i
	_idle_s = 0.0
	_nudges = 0
	_last_goal = ""
	_hold = 0.0
	_age = 0.0
	_scratch = {}
	_main.launch_assist = false
	_lost_s = 0.0
	if _step >= _steps.size():
		_end(true)
		return
	var s: Dictionary = _steps[_step]
	if s.has("enter"):
		(s["enter"] as Callable).call()
	var sections: Array = []
	for st in _steps:
		if not sections.has(st["section"]):
			sections.append(st["section"])
	_count.text = "Section %d of %d: %s" % [sections.find(s["section"]) + 1, sections.size(), s["section"]]
	_progress.max_value = _steps.size()
	_progress.value = _step + 1
	var cue: Array = s.get("cue", [])
	_cue.visible = not cue.is_empty()
	for key in _cue_cols:
		(_cue_cols[key] as Control).visible = cue.has(key)
	_main.launch_assist = bool(s.get("assist", false))
	_card.visible = not s.has("auto")
	_text.text = _step_text(s)
	_finish.visible = s.has("finish") or s.has("next")
	_finish.text = ("Next" if s.has("next") else "Finish") + (" (A)" if Gamepad.has_pad() and not _touch else "")
	_compare.visible = s.has("finish")
	_note.visible = false
	_skip_step.visible = false
	_goal.visible = s.has("goal")
	_target_key = String(s.get("target", ""))
	_target = _find_target(_target_key)
	_open_page(s)
	_scroll_to_target()
	_place_frame()
	_pop_card()
	_voice_queue = (s.get("voice", []) as Array).duplicate()
	if praise: # the task just done is answered before the next lesson is explained
		_praise_at = _praise_at % PRAISE_LINES + 1
		_voice_queue.push_front("praise_%d" % _praise_at)
	_play_next_voice()


# Opens the panel on the page the step works on.
func _open_page(s: Dictionary) -> void:
	var panel = _main._panel
	if (String(s.get("page", "")) != "" or _on_panel()) and not panel.visible:
		_main._set_setup_open(true)
	var page := String(s.get("page", ""))
	if page != "":
		panel._select_category(PanelSchema.CATEGORIES.find(page))


func _on_panel() -> bool:
	return _target != null and not _target_key.begins_with("cue_")


func _scroll_to_target() -> void:
	if _on_panel() and _target.is_visible_in_tree() and _main._panel._scroll.is_ancestor_of(_target):
		_main._panel._scroll.ensure_control_visible(_target)


# A panel control the player has closed or scrolled away would be outlined in empty space: after a moment the panel opens on the step's page again and the control is scrolled back.
func _keep_target_in_view(s: Dictionary, delta: float) -> void:
	if not _on_panel():
		return
	var panel = _main._panel
	var seen: bool = _target.is_visible_in_tree() and panel.screen_rect().encloses(_target.get_global_rect())
	_lost_s = 0.0 if seen else _lost_s + delta
	if _lost_s >= 1.5:
		_lost_s = 0.0
		_open_page(s)
		_scroll_to_target()


# Where the card wants to be: beside the control it talks about (to the right of the settings panel for a panel control, above the cue for
# a key), clear of it, or bottom centre when the step points at nothing. Always on screen and clear of the panel.
func _card_goal() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	var size := _card.size
	var panel_right: float = (_main._panel.screen_rect().end.x + CARD_GAP) if _main._panel.visible else 16.0
	var goal := Vector2(vp.x / 2.0 - size.x / 2.0, vp.y - size.y - 16.0 - _sub_reserve)
	if _target != null and is_instance_valid(_target) and _target.is_visible_in_tree():
		var t := _target.get_global_rect()
		goal.y = t.get_center().y - size.y / 2.0
		if _on_panel():
			goal.x = maxf(t.end.x + CARD_GAP, panel_right)
		else: # a key's cue sits at the bottom: the card hovers above it
			var cue := _cue.get_global_rect()
			goal.x = cue.get_center().x - size.x / 2.0
			goal.y = cue.position.y - CARD_GAP - size.y
	goal.x = clampf(goal.x, panel_right, maxf(vp.x - size.x - 16.0, panel_right))
	goal.y = clampf(goal.y, 16.0, maxf(vp.y - size.y - 16.0 - _sub_reserve, 16.0))
	return goal


# The card glides to its place and bobs a little, so it reads as alive and the eye follows it to the control.
# The subtitles sit where subtitles always do: bottom centre, between the settings panel and the dash. The cue and the card stand on top of them, so
# the space they take is reserved (_sub_reserve).
func _place_subtitle() -> void:
	var vp := get_viewport().get_visible_rect().size
	var left: float = _main._panel.screen_rect().end.x + 24.0 if _main._panel.visible else 24.0
	var right := maxf(vp.x - 540.0, left + 360.0) # the dash fills the bottom right
	var width := minf(760.0, right - left)
	_sub_label.custom_minimum_size.x = width - 24.0
	_sub_panel.size = _sub_panel.get_combined_minimum_size()
	_sub_panel.position = Vector2(left + (right - left - _sub_panel.size.x) / 2.0, vp.y - 16.0 - _sub_panel.size.y)
	_sub_reserve = _sub_panel.size.y + 12.0 if _sub_panel.visible else 0.0
	_cue.offset_bottom = -16.0 - _sub_reserve


func _move_card(delta: float) -> void:
	_place_subtitle()
	_card.size = _card.get_combined_minimum_size() # shrink back to the text when a shorter step follows a longer one
	var goal := _card_goal()
	var bob := 3.0 * sin(Time.get_ticks_msec() / 350.0)
	if _card_placed:
		_card.position = _card.position.lerp(goal + Vector2(0.0, bob), 1.0 - exp(-9.0 * delta))
	else:
		_card.position = goal
		_card_placed = true
	_pointer.queue_redraw()


# A card that pops in whenever the step changes.
func _pop_card() -> void:
	if _card_tween != null:
		_card_tween.kill()
	_card.pivot_offset = _card.size / 2.0
	_card.modulate.a = 0.0
	_card.scale = Vector2(0.92, 0.92)
	_card_tween = create_tween().set_parallel()
	_card_tween.tween_property(_card, "modulate:a", 1.0, 0.2)
	_card_tween.tween_property(_card, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# The nearest point of a rectangle to a point.
func _nearest(r: Rect2, p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))


# An arrow from the card to the control, its head nudging towards it.
func _draw_pointer() -> void:
	if _target == null or not is_instance_valid(_target) or not _target.is_visible_in_tree():
		return
	var t := _target.get_global_rect()
	var c := Rect2(_card.position, _card.size)
	if c.intersects(t.grow(6.0)):
		return
	# a panel control is pointed at from the panel's edge, on its row, so the arrow never crosses the other buttons; the pulsing outline marks the control itself
	var to := Vector2(_main._panel.screen_rect().end.x + 2.0, t.get_center().y) if _on_panel() else _nearest(t.grow(4.0), c.get_center())
	var from := _nearest(c, to)
	var dir := to - from
	if dir.length() < 24.0:
		return
	var n := dir.normalized()
	var side := Vector2(-n.y, n.x)
	var tip := to - n * (4.0 + 5.0 * (0.5 + 0.5 * sin(Time.get_ticks_msec() / 150.0)))
	var colour := Color(UiTheme.HOT_HI, 0.95)
	_pointer.draw_line(from, tip - n * 10.0, colour, 3.0, true)
	_pointer.draw_colored_polygon(PackedVector2Array([tip, tip - n * 16.0 + side * 9.0, tip - n * 16.0 - side * 9.0]), colour)


# The card copy: touch uses text_touch/hint_touch, a connected gamepad uses text_pad/hint_pad, and the keyboard/mouse
# strings are untouched for a desktop session with no pad. Reading cards (next) get the pad's A hint for free.
func _step_text(s: Dictionary) -> String:
	if _touch:
		return String(s.get("text_touch", s["text"]))
	if Gamepad.has_pad():
		if s.has("text_pad"):
			return String(s["text_pad"])
		if s.has("next"):
			return String(s["text"]) + " Press A when you are ready for the next card."
	return String(s["text"])


func _step_hint(s: Dictionary) -> String:
	if _touch:
		return String(s.get("hint_touch", s["hint"]))
	if Gamepad.has_pad() and s.has("hint_pad"):
		return String(s["hint_pad"])
	return String(s["hint"])


# The notes shown when the engine dies mid-task, and the reminder that a step needs it running: the phone cannot hold J, K or Shift, so these
# name the pads; a connected gamepad gets the trigger/button names. The desktop strings are the ones the cards have always shown.
func _stall_restart_note() -> String:
	if _touch:
		return "It stalled. Pull the CLUTCH lever in, hold the STARTER pad to restart, then hold the THROTTLE lever and ease the clutch out."
	if Gamepad.has_pad():
		return "It stalled. Pull LT (clutch) in, hold Y to restart, then hold RT and ease LT out."
	return "It stalled. Pull the clutch in (Shift), hold J to restart, then hold W and ease the clutch out."


func _stall_stop_note() -> String:
	if _touch:
		return "It stalled: pull the clutch lever in before the bike stops. Hold the STARTER pad to start again and carry on."
	if Gamepad.has_pad():
		return "It stalled: pull LT in before the bike stops. Hold Y to start again and carry on."
	return "It stalled: pull the clutch in before the bike stops. Hold J to start again and carry on."


func _stopped_note() -> String:
	if _touch:
		return "The engine has stopped. Tap the IGNITION button until it reads RUN, then hold the STARTER pad to start it."
	if Gamepad.has_pad():
		return "The engine has stopped. Press Back (the kill switch) to turn the ignition on, then hold Y to start it."
	return "The engine has stopped. Turn the ignition on (K), then hold J to start it."


# Speaks the step's lines one after another, and shows each as a subtitle. A line with no recording (a build without the draft voice, or one not made
# yet) is still shown, for the time it takes to read, so the lesson explains itself in silence too.
func _play_next_voice() -> void:
	_voice.stop()
	while not _voice_queue.is_empty():
		var line := String(_voice_queue.pop_front())
		# On the phone a recording whose words name keys would tell the player to hold a keyboard: read the touch variant as a subtitle instead
		# (no audio, the existing no-recording reading-time path). Desktop, and every line without a touch variant, is unchanged.
		var touch_copy := _touch and TOUCH_VOICE_TEXT.has(line)
		var text := String(TOUCH_VOICE_TEXT[line]) if touch_copy else String(VOICE_TEXT.get(line, ""))
		var path := "%s%s.wav" % [VOICE_DIR, line]
		var recorded := VOICE_ENABLED and ResourceLoader.exists(path) and not touch_copy
		if text == "" and not recorded:
			continue
		_sub_label.text = text
		_sub_panel.visible = text != ""
		_voice_done = false
		_sub_audio = recorded
		if recorded:
			_voice.stream = load(path)
			_voice.play()
		else:
			_sub_left = maxf(1.8, 0.4 * float(text.split(" ").size()) + 0.8)
		return
	_voice_done = true
	_sub_linger = 0.9


# A player who has done nothing for a while, and is not being spoken to, gets a short spoken hint for the step: a gentle one, then a plainer one.
func _nudge_if_idle(s: Dictionary, delta: float) -> void:
	if s.has("goal"):
		var now := String((s["goal"] as Callable).call())
		if now != _last_goal:
			_last_goal = now
			_idle_s = 0.0 # the goal is moving: the player is at work
	if not _voice_done:
		_idle_s = 0.0
		return
	if _touch_at_work() or Input.is_anything_pressed(): # a held key (the throttle, the clutch) or a held pad is the player at work
		_idle_s = 0.0
		return
	_idle_s += delta
	if _idle_s >= float(s.get("nudge_s", NUDGE_AFTER_S)) and _nudges < 3 and s.has("id"):
		_nudges += 1
		_idle_s = 0.0
		var nudge_id := String((s["nudge_id"] as Callable).call()) if s.has("nudge_id") else String(s["id"])
		_voice_queue = ["nudge_%s_%d" % [nudge_id, _nudges]] if _nudges < 3 else ["idle_%d" % (_step % IDLE_LINES + 1)] # the third is a tease, not an instruction
		_play_next_voice()


# A finger on a pad or lever is work that the phone's Input.is_anything_pressed() does not see: main keeps the pad states.
func _touch_at_work() -> bool:
	return _touch and (float(_main._touch_throttle) > 0.0 or float(_main._touch_clutch) > 0.0 or bool(_main._touch_brake) or bool(_main._touch_starter))


# A part of the task done: the narrator reacts at once, in place of whatever he was saying (it is out of date now), once for each cue.
func _say_cues(s: Dictionary) -> void:
	var cues: Array = s.get("cues", [])
	for i in cues.size():
		var fired: Array = _scratch["cues_fired"] if _scratch.has("cues_fired") else []
		if not fired.has(i) and bool((cues[i]["when"] as Callable).call()):
			fired.append(i)
			_scratch["cues_fired"] = fired
			_voice_queue = (cues[i]["say"] as Array).duplicate()
			_play_next_voice()


# The reading time of a line without a recording runs on the game's clock (so pausing stops it); a recording ends itself.
func _tick_subtitle(delta: float) -> void:
	if not _voice_done and not _sub_audio:
		_sub_left -= delta
		if _sub_left <= 0.0:
			_play_next_voice()
	elif _voice_done and _sub_panel.visible:
		_sub_linger -= delta
		if _sub_linger <= 0.0:
			_sub_panel.visible = false


func _find_target(key: String) -> Control:
	if key == "":
		return null
	if key.begins_with("cue_"):
		return _cue_cols.get(key.substr(4)) as Control
	if key == "ignition":
		return _main._panel._kill_button
	if key == "starter":
		return _main._panel._starter_button
	if key == "builds": # the Builds button until its drawer is open, then the Save button inside it
		var save: Button = _main._panel._save_button
		return save if save.is_visible_in_tree() else _find_button(_main._panel, "Builds")
	return _main._panel._controls.get(key) as Control


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


# The cue shows what the controls are doing: each bar is the lever's real value (throttle opening, clutch pull, brake) and
# the key/trigger chip lights while it is held. Throttle reads main's value (W, RT or the touch lever), clutch and brake
# read the sim/main state, and gear lights for Q or the pad's LB/RB shift, so the pad drives the same live cue.
func _update_cue() -> void:
	if not _cue.visible:
		return
	var sim = _main._sim
	var pad := Gamepad.device()
	_cue_bars["throttle"].value = _main._throttle
	_cue_bars["clutch"].value = sim.clutch_pull
	_cue_bars["brake"].value = clampf(float(sim.brake), 0.0, 1.0)
	_cue_gear.text = "N" if sim.gear.gear == 0 else str(sim.gear.gear)
	var typing: bool = _main._typing_in_field() # W, Shift and Space typed into the build-name box are not riding
	var held := {"throttle": _main._throttle > 0.01,
		"clutch": (not typing and Input.is_physical_key_pressed(KEY_SHIFT)) or sim.clutch_pull > 0.5,
		"brake": (not typing and Input.is_physical_key_pressed(KEY_SPACE)) or bool(_main._brake_held),
		"gear": (not typing and Input.is_physical_key_pressed(KEY_Q)) or Gamepad.shift_force(pad) != 0}
	for key in _cue_chips:
		(_cue_chips[key] as Label).add_theme_stylebox_override("normal", _cue_on if held[key] else _cue_off)


# The outline pulses: it swells outwards and brightens, then settles back, so the eye is drawn to the control to use.
func _place_frame() -> void:
	if _target_key == "builds":
		_target = _find_target(_target_key)
	if _target == null or not is_instance_valid(_target) or not _target.is_visible_in_tree() \
			or (_on_panel() and not _main._panel.screen_rect().encloses(_target.get_global_rect())):
		_frame.visible = false
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	var r := _target.get_global_rect().grow(3.0 + 9.0 * pulse)
	_frame.visible = true
	_frame.global_position = r.position
	_frame.size = r.size
	_frame.modulate.a = 1.0 - 0.45 * pulse


func _end(completed: bool, mark := true) -> void:
	_voice.stop()
	_main.launch_assist = false
	_main._panel._kill_button.button_pressed = false # whatever step the player left on, the ignition is on again
	if mark:
		mark_lesson_done(_lesson_id)
	finished.emit(completed)
	queue_free()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE # only the card takes clicks: main needs the rest of the screen for focus and the 3D view
	add_child(root)
	_frame = Panel.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := StyleBoxFlat.new()
	border.bg_color = Color(0, 0, 0, 0)
	border.border_color = UiTheme.HOT_HI
	border.set_border_width_all(4)
	border.set_corner_radius_all(6)
	_frame.add_theme_stylebox_override("panel", border)
	_frame.visible = false
	root.add_child(_frame)
	_pointer = Control.new()
	_pointer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.draw.connect(_draw_pointer)
	root.add_child(_pointer)
	_build_cue(root)
	_sub_panel = PanelContainer.new()
	_sub_panel.visible = false
	_sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub_plate := StyleBoxFlat.new()
	sub_plate.bg_color = Color(UiTheme.INK_0, 0.82)
	sub_plate.set_corner_radius_all(8)
	sub_plate.set_content_margin_all(12)
	_sub_panel.add_theme_stylebox_override("panel", sub_plate)
	root.add_child(_sub_panel)
	_sub_label = Label.new()
	_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_label.add_theme_font_size_override("font_size", 20)
	_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sub_panel.add_child(_sub_label)
	_card = PanelContainer.new()
	# Positioned in code: it moves beside whatever the step talks about (_card_goal).
	_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_card.custom_minimum_size = Vector2(CARD_W, 0)
	var plate := StyleBoxFlat.new()
	plate.bg_color = UiTheme.PLATE_BG
	plate.border_color = UiTheme.HOT
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(8)
	plate.set_content_margin_all(14)
	_card.add_theme_stylebox_override("panel", plate)
	root.add_child(_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.GAP)
	_card.add_child(box)
	_count = Label.new()
	_count.add_theme_color_override("font_color", UiTheme.HOT_HI)
	box.add_child(_count)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(0, 6)
	box.add_child(_progress)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(CARD_W - 28.0, 0)
	_text.add_theme_font_size_override("font_size", 18)
	box.add_child(_text)
	_goal = Label.new()
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.custom_minimum_size = Vector2(CARD_W - 28.0, 0)
	_goal.add_theme_color_override("font_color", UiTheme.OK)
	_goal.visible = false
	box.add_child(_goal)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(CARD_W - 28.0, 0)
	_note.add_theme_color_override("font_color", UiTheme.HOT_HI)
	_note.visible = false
	box.add_child(_note)
	var row := HBoxContainer.new()
	box.add_child(row)
	var skip := Button.new()
	skip.text = "Skip tutorial"
	skip.focus_mode = Control.FOCUS_NONE # a focused button would eat W and S
	skip.pressed.connect(_on_skip_all)
	_skip_all = skip
	row.add_child(skip)
	_skip_step = Button.new()
	_skip_step.text = "Skip this step"
	_skip_step.focus_mode = Control.FOCUS_NONE
	_skip_step.visible = false
	_skip_step.pressed.connect(_on_skip_step)
	row.add_child(_skip_step)
	_finish = Button.new()
	_finish.text = "Finish"
	_finish.focus_mode = Control.FOCUS_NONE
	_finish.visible = false
	_finish.pressed.connect(_on_finish)
	row.add_child(_finish)
	_compare = Button.new()
	_compare.text = "Try the Ninja 300"
	_compare.focus_mode = Control.FOCUS_NONE
	_compare.visible = false
	_compare.pressed.connect(_on_compare)
	row.add_child(_compare)


# The control cue at the bottom of the screen: the key's name, a vertical bar for the lever, and the control's label. Only the columns a step names show.
func _build_cue(root: Control) -> void:
	_cue_on = StyleBoxFlat.new()
	_cue_on.bg_color = UiTheme.HOT
	_cue_on.set_corner_radius_all(4)
	_cue_on.set_content_margin_all(4)
	_cue_off = StyleBoxFlat.new()
	_cue_off.bg_color = Color(0.25, 0.25, 0.28)
	_cue_off.set_corner_radius_all(4)
	_cue_off.set_content_margin_all(4)
	_cue = PanelContainer.new()
	_cue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM) # the free floor between the panel and the dash
	_cue.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cue.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cue.offset_bottom = -16
	var plate := StyleBoxFlat.new()
	plate.bg_color = UiTheme.PLATE_BG
	plate.border_color = UiTheme.HOT
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(8)
	plate.set_content_margin_all(10)
	_cue.add_theme_stylebox_override("panel", plate)
	_cue.visible = false
	root.add_child(_cue)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.GAP * 2)
	_cue.add_child(row)
	for entry in [["throttle", "Throttle", "W"], ["clutch", "Clutch", "Shift"], ["gear", "Gear", "Q: down"], ["brake", "Brake", "Space"]]: # entry[2] is the desktop key chip; the phone swaps it for TOUCH_CHIP_LABELS
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", UiTheme.GAP)
		col.visible = false
		row.add_child(col)
		var title := Label.new()
		title.text = entry[1]
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(title)
		if entry[0] == "gear": # the gear number instead of a bar
			_cue_gear = Label.new()
			_cue_gear.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_cue_gear.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_cue_gear.add_theme_font_size_override("font_size", 40)
			_cue_gear.custom_minimum_size = Vector2(34, 140)
			col.add_child(_cue_gear)
		else:
			var bar := ProgressBar.new()
			bar.fill_mode = ProgressBar.FILL_BOTTOM_TO_TOP
			bar.show_percentage = false
			bar.min_value = 0.0
			bar.max_value = 1.0
			bar.step = 0.0
			bar.custom_minimum_size = Vector2(34, 140)
			col.add_child(bar)
			_cue_bars[entry[0]] = bar
		var chip := Label.new()
		if _touch:
			chip.text = String(TOUCH_CHIP_LABELS.get(entry[0], entry[2]))
		elif Gamepad.has_pad():
			chip.text = String(PAD_CHIP_LABELS.get(entry[0], entry[2]))
		else:
			chip.text = String(entry[2])
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_theme_stylebox_override("normal", _cue_off)
		col.add_child(chip)
		_cue_cols[entry[0]] = col
		_cue_chips[entry[0]] = chip
