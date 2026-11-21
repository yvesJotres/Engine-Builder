extends SceneTree

# Runs tests under tests/unit and tests/integration, each in its own Godot process, because each test ends by calling
# quit(): a crash, an infinite loop or a leaked singleton in one test cannot smear into the next. That isolation is why
# the sweep is slow, so this runner:
#   - runs TEST_JOBS tests at a time (default 3, never more than the machine has cores minus one)
#   - gives every test a wall-clock deadline, TEST_TIMEOUT_S (default 240). Past it the process tree is killed and the
#     test is reported TIMEOUT. That is what an infinite loop inside _init looks like, and it used to look like nothing:
#     exhaust_options_test sat for 18 minutes and the sweep printed no line at all.
#   - passes --quit-after 3000, which bounds the other hang: an assert that fires before the test reaches its own
#     quit() aborts the function but leaves the scene tree running for ever.
#   - writes each test's output through --log-file into a directory that belongs to THIS run alone
#     (user://test_logs/<run id>, or TEST_LOG_DIR/<run id>). Startup cleanup only ever touches the current run's own
#     directory, so a second sweep cannot delete or rotate the first one's logs. That race used to eat the evidence: a
#     red reported NO LOG because a concurrent sweep cleared the shared dir mid-run.
#   - prints the reason with the verdict: the FAIL_MARKER lines from that log plus the engine's "at: file:line"
#     continuation, so a red carries its why in the sweep output itself and not only in a file another run may claim.
#     When the log yields nothing the runner says so instead of printing a bare FAIL.
#   - the verdict is read from that log: a failure always prints one of FAIL_MARKERS, which is what lets the child be
#     started detached (needed so the deadline can kill it) even though a detached process reports no exit code.
#   - gives every child its own user:// (a per-test APPDATA). Tests that boot main.tscn read and write
#     user://last_engine.cfg; with TEST_JOBS > 1 a sibling used to overwrite the fixture mid-run and
#     last_engine_restore_test saw the wrong bike. Godot 4.7 has no user-data-dir flag, but on Windows the user dir
#     derives from APPDATA, and OS.create_process inherits the parent's environment at spawn.
#
# Run them all:   godot --headless --path . -s res://tests/test_runner.gd
# Only some:      TEST_FILTER=controls/ godot ... (matches anywhere in the path: "engine/", "two_stroke", "panel")
# Tuning:         TEST_JOBS=1 for a serial run, TEST_TIMEOUT_S=600 for a slow machine
# Logs:           TEST_LOG_DIR=<dir> overrides user://test_logs; each run makes its own <run id> subdir under it
# One test alone: godot --headless --path . -s res://tests/unit/controls/panel_defaults_test.gd

const FOLDERS := ["res://tests/unit", "res://tests/integration", "res://tests/visual/ui"]
const QUIT_AFTER := "3000" # scene-tree iterations before an aborted test is forced out
const LOG_DIR := "user://test_logs"
const DEFAULT_TIMEOUT_S := 600.0
const DEFAULT_JOBS := 3
const REASON_MAX_LINES := 4 # how much of a failing log is echoed into the sweep output
const REASON_MAX_CHARS := 160 # per echoed line, so one long SCRIPT ERROR cannot bury the rest of the run
# What a failing child leaves in its log. Every test in the repo prints one of these on its way out (checked: all 90
# files that call quit(1) also print FAIL, PASS or RESULT), so the log is enough to classify a run started detached,
# which OS.create_process needs in order to know the pid and therefore be able to kill a hung test.
# A messageless assert(cond) is covered too: Godot 4.7.2 prints it as "SCRIPT ERROR: Assertion failed." (measured,
# card t_0f429efb) but does not print the condition itself, so for that case the echoed reason is the engine's
# "at: <file>:<line>" rather than the assertion text.
const FAIL_MARKERS := ["SCRIPT ERROR", "Assertion failed", "Result: FAIL", "RESULT: FAIL", " FAIL", "\nFAIL ", # "\nFAIL ": the check() helpers print "FAIL <what>" at the start of a line
	"Program crashed", "handle_crash", "signal 11", "Cannot open file"]

var _exe := ""
var _project := ""
var _log_dir := "" # this run's own directory, <base>/<run id>; nobody else writes here or clears it
var _iso_root := "" # per-run root for the children's isolated user:// dirs
var _appdata_orig := ""
var _jobs := DEFAULT_JOBS
var _timeout_ms := int(DEFAULT_TIMEOUT_S * 1000.0)
var _failed: Array[String] = []
var _count := 0


func _init() -> void:
	_exe = OS.get_executable_path()
	# A quoted argument ending in a backslash breaks the child's command line, so the project path loses its trailing
	# separator before it is ever quoted.
	_project = ProjectSettings.globalize_path("res://").rstrip("/\\")
	_log_dir = "%s/%s" % [ProjectSettings.globalize_path(_log_base()).rstrip("/\\"), _run_id()]
	if OS.get_name() != "Windows":
		_fail_no_platform()
		return
	var jobs_env := OS.get_environment("TEST_JOBS")
	_jobs = maxi(1, int(jobs_env)) if jobs_env != "" else DEFAULT_JOBS
	_jobs = clampi(_jobs, 1, maxi(1, OS.get_processor_count() - 1))
	var timeout_env := OS.get_environment("TEST_TIMEOUT_S")
	if timeout_env != "":
		_timeout_ms = int(maxf(30.0, timeout_env.to_float()) * 1000.0)
	_prepare_logs()
	print("logs:   %s" % _log_dir) # printed before any test runs: this is where this sweep's evidence lives
	# Per-test user:// isolation. Each child gets APPDATA pointed at its own scratch dir, so user://last_engine.cfg
	# (and any other user:// fixture) cannot be shared or overwritten across concurrent tests. The root is unique to
	# this runner process and removed at the end. APPDATA is the Windows lever: Godot derives user:// from it.
	_appdata_orig = OS.get_environment("APPDATA")
	_iso_root = "%s/eb_test_iso_%d" % [OS.get_temp_dir().rstrip("/\\"), OS.get_process_id()]
	DirAccess.make_dir_recursive_absolute(_iso_root)
	var filter := OS.get_environment("TEST_FILTER").strip_edges()
	var tests: Array[String] = []
	for folder in FOLDERS:
		for path in _scripts(folder):
			if filter == "" or path.contains(filter):
				tests.append(path)
	if tests.is_empty():
		print("RESULT: no test matches TEST_FILTER=%s" % filter)
		_remove_tree(_iso_root)
		quit(2)
		return
	_count = tests.size()
	print("sweep: %d test(s), %d at a time, %d s deadline each" % [_count, _jobs, _timeout_ms / 1000])
	_run_all(tests)
	_remove_tree(_iso_root) # the children's user:// dirs are scratch; best effort, OS temp takes them if this fails
	var scope := " (%s)" % filter if filter != "" else ""
	print("RESULT: %d of %d failed%s" % [_failed.size(), _count, scope])
	if _failed.is_empty():
		print("logs: %s" % _log_dir)
	else:
		for path in _failed:
			print("failed log: %s" % _log_for(path))
	quit(1 if not _failed.is_empty() else 0)


# The scheduler: keep up to _jobs children running, reap the finished ones, kill the ones past their deadline, and
# sleep briefly between checks rather than busy-waiting on any single test.
func _run_all(tests: Array[String]) -> void:
	var pending := tests.duplicate()
	var running: Array = []
	while not pending.is_empty() or not running.is_empty():
		while running.size() < _jobs and not pending.is_empty():
			running.append(_start(pending.pop_front()))
		var still: Array = []
		for job in running:
			if not OS.is_process_running(int(job["pid"])):
				_report(job, _classify(job))
			elif Time.get_ticks_msec() - int(job["started"]) > _timeout_ms:
				_kill_tree(int(job["pid"]))
				_report(job, "TIMEOUT")
			else:
				still.append(job)
		running = still
		OS.delay_msec(40)


# Starts one test detached, with its output going to its own log file. No shell is involved: cmd.exe mangles a quoted
# batch path followed by more arguments ("C:\Users\Yves" is not recognized), so the child is the Godot binary itself.
func _start(path: String) -> Dictionary:
	var log := _log_for(path)
	# Printed before the child is spawned: if one hangs, the log names it immediately instead of going quiet until the
	# deadline. Lines interleave across the workers, so each one carries its own test name.
	print("run       %s" % path.trim_prefix("res://tests/"))
	# Point this child's user:// at its own scratch dir before spawning; OS.create_process inherits the environment
	# at spawn. Restore APPDATA right after so the next spawn and the runner's own log dir are unaffected.
	var iso := "%s/%s" % [_iso_root, path.trim_prefix("res://tests/").replace("/", "_").replace(".gd", "")]
	DirAccess.make_dir_recursive_absolute(iso)
	OS.set_environment("APPDATA", iso)
	var pid := OS.create_process(_exe, ["--headless", "--path", _project, "--quit-after", QUIT_AFTER,
		"--log-file", log, "-s", path])
	OS.set_environment("APPDATA", _appdata_orig)
	return {"path": path, "log": log, "pid": pid, "started": Time.get_ticks_msec()}


func _classify(job: Dictionary) -> String:
	var log := str(job["log"])
	if not FileAccess.file_exists(log):
		return "NO LOG"
	var text := FileAccess.get_file_as_string(log)
	if text.strip_edges() == "":
		# The file exists but the child wrote nothing into it, so nothing can be read out of it either. That is
		# a red with no evidence, not an ok: calling an unreadable log ok is how a failure stayed silent.
		return "NO EVIDENCE"
	for marker in FAIL_MARKERS:
		if marker in text:
			return "FAIL"
	return "ok"


func _report(job: Dictionary, verdict: String) -> void:
	var path := str(job["path"])
	var seconds := (Time.get_ticks_msec() - int(job["started"])) / 1000.0
	print("%-7s %6.1fs  %s" % [verdict if verdict != "ok" else "ok", seconds, path.trim_prefix("res://tests/")])
	if verdict == "ok":
		return
	_failed.append(path)
	var log := str(job["log"])
	var reasons := _reason_lines(log)
	if reasons.is_empty():
		# Stated out loud instead of left as a bare FAIL: nothing this runner recognises is in the log, which
		# is a fact about the log, not a claim that the test failed quietly.
		print("        reason: none captured in %s" % log)
	for row in reasons:
		print("        %s" % row)
	if _messageless_assert(reasons):
		# Said out loud because the reader would otherwise assume the test asserted nothing: Godot prints a
		# messageless assert(cond) without the condition, so the assertion text is not in the log to be captured.
		print("        note: bare assert, no condition text in the log; the line above is the whole reason it prints")


func _messageless_assert(reasons: Array[String]) -> bool:
	for row in reasons:
		if "Assertion failed." in row:
			return true
	return false


# taskkill /T takes the whole tree: the pid we hold is cmd.exe, and killing only it would leave Godot running.
func _kill_tree(pid: int) -> void:
	var out: Array = []
	OS.execute("taskkill.exe", ["/F", "/T", "/PID", str(pid)], out, true)


func _log_for(path: String) -> String:
	var leaf := path.trim_prefix("res://tests/").replace("/", "_").replace(".gd", "")
	return "%s/%s.log" % [_log_dir, leaf]


# The failing lines of a test's own log: every line that hits a FAIL_MARKER, each followed by the engine's "at:"
# continuation that names the file and line. Capped, so one crashing test cannot fill the console.
func _reason_lines(log: String) -> Array[String]:
	var found: Array[String] = []
	if not FileAccess.file_exists(log):
		return found
	var rows := FileAccess.get_file_as_string(log).split("\n", false)
	var i := 0
	while i < rows.size() and found.size() < REASON_MAX_LINES:
		var row := str(rows[i]).rstrip("\r")
		# A line starting "FAIL " is the line-anchored form of the "\nFAIL " marker; in whole text they match alike.
		var hit := row.begins_with("FAIL ")
		if not hit:
			for marker in FAIL_MARKERS:
				if marker in row:
					hit = true
					break
		if hit:
			found.append(_clip(row))
			if i + 1 < rows.size() and str(rows[i + 1]).lstrip(" 	").begins_with("at:"):
				i += 1
				found.append(_clip(str(rows[i]).rstrip("\r")))
		i += 1
	return found


func _clip(row: String) -> String:
	return row if row.length() <= REASON_MAX_CHARS else row.substr(0, REASON_MAX_CHARS) + " ..."


# Where this run's logs go, before its run-id subdirectory is added. TEST_LOG_DIR may be a user:// path or an
# absolute one: globalize_path rewrites the first and leaves the second alone.
func _log_base() -> String:
	var override := OS.get_environment("TEST_LOG_DIR").strip_edges()
	return override if override != "" else LOG_DIR


# Sortable, and unique to this process: two sweeps started in the same second still get different directories.
func _run_id() -> String:
	var now := Time.get_datetime_dict_from_system()
	return "%04d%02d%02d-%02d%02d%02d-p%d" % [now["year"], now["month"], now["day"], now["hour"],
		now["minute"], now["second"], OS.get_process_id()]


# This run's own log directory, created empty. Files outside it are another sweep's evidence and are never touched;
# stale run directories are retired by whoever is done reading them, not by a sweep that arrives after them.
func _prepare_logs() -> void:
	DirAccess.make_dir_recursive_absolute(_log_dir)
	for file in DirAccess.get_files_at(_log_dir):
		DirAccess.remove_absolute("%s/%s" % [_log_dir, file])


# Recursive delete for the per-test user:// scratch dirs. DirAccess has no remove_recursive in 4.7, so walk it.
func _remove_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var name := d.get_next()
	while name != "":
		var full := "%s/%s" % [path, name]
		if d.current_is_dir():
			_remove_tree(full)
		else:
			DirAccess.remove_absolute(full)
		name = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


func _fail_no_platform() -> void:
	print("RESULT: this runner needs Windows: it starts each test through a .bat wrapper to capture the exit code.")
	quit(2)


# Every .gd file under dir, including subfolders, in a stable order.
func _scripts(dir: String) -> Array[String]:
	var found: Array[String] = []
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_scripts(dir + "/" + sub))
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			found.append(dir + "/" + file)
	found.sort()
	return found
