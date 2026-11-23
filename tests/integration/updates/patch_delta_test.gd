extends SceneTree

# Proves the OTA delta path end to end IN ONE RUNNING PROCESS: no reinstall, no restart, no server.
#
# What it asserts, in five groups:
#   1 build      - PCKPacker makes a base patch (2 files + a .tres) and a delta patch that rewrites ONE of
#                  them and leaves the other out entirely. The delta is smaller than the base: that is the
#                  whole point of a delta.
#   2 offer      - Patcher.choose_offer() on the exact JSON shape server/publish_update.py writes: it picks
#                  the delta on a matching base, refuses it on a mismatched base, refuses a draft delta,
#                  refuses to re-download one it already has, and falls back to the full base otherwise.
#   3 signature  - Patcher.signature_ok() accepts a real server/signing/private.pem signature (made by the
#                  server's own patch_common.sign) over the built delta, and refuses a tampered copy, an
#                  empty signature and another file's signature. This is also the check that the private key
#                  on this PC still matches PUBLIC_KEY baked into patcher.gd.
#   4 apply      - the production mount path (Patcher._mount_patches -> _mount_delta) overlays base then
#                  delta: the changed file reads the DELTA bytes, the untouched file still reads the BASE
#                  bytes, through FileAccess AND through ResourceLoader. A delta with the wrong sha256 or a
#                  bad signature is refused and deleted, and the base copy stays live.
#   5 same app   - the process id at the end equals the one at the start: the game was never reinstalled
#                  or restarted to get the new content.
#
# Writes only under user:// (test fixtures) and user://patch/ (the Patcher's own folder, group 4 only).
# Group 4 skips loudly when this user:// already holds an installed patch, so the test can never eat a
# real one; run it through tests/test_runner.gd (which gives every test its own user://) to exercise it.
# Group 3 and 4 need a Python with the `cryptography` package to make the signature (the client cannot
# sign: Godot's CryptoKey exposes verify but not sign). Override the interpreter with EB_PYTHON or PYTHON.
#
# Run alone:
#   "D:\Program Files (x86)\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:\Projects\Engine Builder" -s res://tests/integration/updates/patch_delta_test.gd
# Or through the gate:
#   run_test.bat integration/updates

const PATCHER = preload("res://scripts/platform/updates/patcher.gd")
const DIR := "user://patch_delta_test/"
const BASE_PCK := "user://patch_delta_test/base.pck"
const DELTA_PCK := "user://patch_delta_test/delta.pck"
const CHANGED := "ota_probe/changed.txt"
const STEADY := "ota_probe/steady.txt"
const NOTE := "ota_probe/note.tres"
const BASE_TEXT := "FROM-BASE"
const DELTA_TEXT := "FROM-DELTA"
const STEADY_TEXT := "SHARED-BASE-COPY"
const BASE_VERSION := 5
const DELTA_VERSION := 6
const SIGN_WAIT_MS := 20000
# The one-liner that runs the server's own signer: patch_common.sign(path) -> base64 RSA PKCS#1 v1.5 SHA-256.
# Written to a .part file and renamed, so the poller never reads a half-written signature.
const SIGN_CODE := "import sys,os;sys.path.insert(0,sys.argv[1]);import patch_common;" + \
	"s=patch_common.sign(sys.argv[2]);f=open(sys.argv[3]+'.part','w');f.write(s);f.close();" + \
	"os.path.exists(sys.argv[3]) and os.remove(sys.argv[3]);os.replace(sys.argv[3]+'.part',sys.argv[3])"

var _fails := 0
var _checks := 0
var _skips: Array[String] = []
var _pid := 0


func _init() -> void:
	_pid = OS.get_process_id()
	var engine := _engine_version()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))

	# ---- 1: build the two patches
	var base_files := {CHANGED: BASE_TEXT, STEADY: STEADY_TEXT, NOTE: _tres(BASE_TEXT)}
	var delta_files := {CHANGED: DELTA_TEXT, NOTE: _tres(DELTA_TEXT)}
	var base_bytes := _build(BASE_PCK, base_files)
	var delta_bytes := _build(DELTA_PCK, delta_files)
	var base_sha := _sha(base_bytes)
	var delta_sha := _sha(delta_bytes)
	check(base_bytes.size() > 0 and delta_bytes.size() > 0, "both patches were written")
	check(delta_bytes.size() < base_bytes.size(),
		"the delta (%d B) is smaller than the base (%d B)" % [delta_bytes.size(), base_bytes.size()])
	check(base_sha != delta_sha, "the two patches are different files")
	note("built base %d B sha %s / delta %d B sha %s" % [base_bytes.size(), base_sha.substr(0, 16), delta_bytes.size(), delta_sha.substr(0, 16)])

	# ---- 2: what the app would be told to download
	var info := {
		"version": BASE_VERSION, "sha256": base_sha, "size": base_bytes.size(), "engine": engine,
		"final": true, "signature": "unused-here",
		"delta": {"version": DELTA_VERSION, "base_version": BASE_VERSION, "sha256": delta_sha,
			"size": delta_bytes.size(), "final": true, "signature": "unused-here"},
		"draft": {"version": 7, "final": false},
	}
	var on_base := {"version": BASE_VERSION, "delta": {}}
	var offer := PATCHER.choose_offer(info, on_base, engine)
	check(str(offer.get("kind", "")) == "delta" and int(offer.get("version", 0)) == DELTA_VERSION,
		"a final delta made for the installed base is offered as a delta")
	# The same info after a JSON round trip: the server sends numbers, JSON hands back floats.
	var parsed = JSON.parse_string(JSON.stringify(info))
	var offer2 := PATCHER.choose_offer(parsed, on_base, engine)
	check(str(offer2.get("kind", "")) == "delta", "the offer survives the JSON round trip from the server")
	var stale := PATCHER.choose_offer(info, {"version": BASE_VERSION - 1, "delta": {}}, engine)
	check(str(stale.get("kind", "")) != "delta", "a delta built for another base is not offered as a delta")
	check(int(stale.get("version", 0)) == BASE_VERSION and str(stale.get("kind", "")) == "full",
		"that app is offered the full base instead")
	var current := PATCHER.choose_offer(info, {"version": BASE_VERSION, "delta": {"version": DELTA_VERSION}}, engine)
	check(current.is_empty(), "an already installed delta is not offered again")
	var newer := PATCHER.choose_offer(info, {"version": BASE_VERSION, "delta": {"version": DELTA_VERSION + 1}}, engine)
	check(newer.is_empty(), "a newer delta already on disk is not offered either")
	var drafted = JSON.parse_string(JSON.stringify(info))
	drafted["delta"]["final"] = false
	check(PATCHER.choose_offer(drafted, on_base, engine).is_empty(), "a draft delta is not offered")
	var other_engine := PATCHER.choose_offer(info, on_base, "0.0.0")
	check(other_engine.is_empty(), "a patch for another Godot version is not offered")
	check(PATCHER.choose_offer({}, on_base, engine).is_empty(), "no info from the server means no offer")

	# ---- 3 and 4 need a real signature, which only the server's key can make
	var python := _find_python()
	if python == "":
		_skips.append("signature: no Python found (set EB_PYTHON or PYTHON to an interpreter with `cryptography`)")
		_skips.append("apply: needs the signed delta from the signature group")
		note("SKIP signature + apply: " + _skips[-2])
	else:
		var sigs = await _sign(python, [BASE_PCK, DELTA_PCK])
		if sigs.is_empty():
			_skips.append("signature: patch_common.sign returned nothing for " + python)
			_skips.append("apply: needs the signed delta from the signature group")
			note("SKIP signature + apply: " + _skips[-2])
		else:
			var base_sig := str(sigs.get(BASE_PCK, ""))
			var delta_sig := str(sigs.get(DELTA_PCK, ""))
			check(delta_sig != "" and base_sig != "" and base_sig != delta_sig, "the server signed both patches")
			check(PATCHER.signature_ok(DELTA_PCK, delta_sig), "signature_ok accepts the signed delta")
			check(not PATCHER.signature_ok(_tampered_copy(), delta_sig), "signature_ok refuses one changed byte")
			check(not PATCHER.signature_ok(DELTA_PCK, ""), "signature_ok refuses a missing signature")
			check(not PATCHER.signature_ok(DELTA_PCK, base_sig), "signature_ok refuses another file's signature")
			_apply(base_bytes, delta_bytes, base_sig, delta_sig, delta_sha, engine)

	# ---- 5: none of this restarted or reinstalled anything
	var running = load("res://scripts/presets/presets.gd")
	check(running != null, "the game's own scripts still load after both patches were mounted")
	check(OS.get_process_id() == _pid, "still the same process (pid %d): no reinstall, no restart" % _pid)

	print("checks=%d skips=%d" % [_checks, _skips.size()])
	print("RESULT: " + ("FAIL" if _fails > 0 else "PASS") + (" (%d skipped)" % _skips.size() if _skips.size() > 0 else ""))
	quit(1 if _fails > 0 else 0)


# The production mount path, with the two patches staged where the Patcher looks for them.
func _apply(base_bytes: PackedByteArray, delta_bytes: PackedByteArray, base_sig: String,
		delta_sig: String, delta_sha: String, engine: String) -> void:
	if FileAccess.file_exists(PATCHER.PATCH_FILE) or FileAccess.file_exists(PATCHER.DELTA_FILE) \
			or FileAccess.file_exists(PATCHER.STATE_FILE):
		_skips.append("apply: this user:// already holds an installed patch; run under tests/test_runner.gd")
		note("SKIP apply: " + _skips[-1])
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATCHER.PATCH_DIR))
	_stage(PATCHER.PATCH_FILE, base_bytes)
	var patcher = PATCHER.new()
	patcher._installed = {"version": BASE_VERSION, "sha256": _sha(base_bytes), "engine": engine, "signature": base_sig}
	var installed_delta := {"version": DELTA_VERSION, "base_version": BASE_VERSION, "sha256": delta_sha, "signature": delta_sig}

	# a) the file on disk is not the one the server described
	_stage(PATCHER.DELTA_FILE, _tampered_bytes(delta_bytes))
	patcher._installed["delta"] = installed_delta.duplicate()
	check(patcher._mount_patches(), "base patch mounted by _mount_patches")
	check(str(FileAccess.get_file_as_string("res://" + CHANGED)) == BASE_TEXT, "the base copy is live before the delta")
	check(not patcher._installed.has("delta"), "_mount_patches drops a delta whose sha256 does not match")
	check(not FileAccess.file_exists(PATCHER.DELTA_FILE), "that delta file was deleted from disk")
	check(FileAccess.get_file_as_string("res://" + CHANGED) == BASE_TEXT, "the base content survived it")

	# b) right bytes, wrong signature
	_stage(PATCHER.DELTA_FILE, delta_bytes)
	patcher._installed["delta"] = installed_delta.duplicate()
	patcher._installed["delta"]["signature"] = base_sig
	patcher._mount_delta()
	check(not patcher._installed.has("delta"), "_mount_delta drops a delta that fails its signature")
	check(not FileAccess.file_exists(PATCHER.DELTA_FILE), "that delta file was deleted too")
	check(str(FileAccess.get_file_as_string("res://" + CHANGED)) == BASE_TEXT, "still running the base patch")

	# c) the real signed delta on the real base
	_stage(PATCHER.DELTA_FILE, delta_bytes)
	patcher._installed["delta"] = installed_delta.duplicate()
	check(patcher._mount_patches(), "base + signed delta mounted by _mount_patches")
	check(patcher._installed.has("delta"), "the delta stayed installed on top of the base")
	check(FileAccess.get_file_as_string("res://" + CHANGED) == DELTA_TEXT,
		"the changed file now reads the DELTA content, without a reinstall")
	check(FileAccess.get_file_as_string("res://" + STEADY) == STEADY_TEXT,
		"the file the delta never carried still reads the BASE content")
	var note = ResourceLoader.load("res://" + NOTE, "", ResourceLoader.CACHE_MODE_IGNORE)
	check(note != null and str(note.resource_name) == DELTA_TEXT, "a patched .tres loads as the DELTA version")
	patcher.free()
	# Leave no patch behind: the next run of this test must find an empty user://patch, and so must the game.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATCHER.PATCH_FILE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATCHER.DELTA_FILE))


func check(ok: bool, message: String) -> void:
	_checks += 1
	if ok:
		print("ok " + message)
	else:
		_fails += 1
		print("FAIL " + message)


func note(text: String) -> void:
	print("   " + text)


func _tres(text: String) -> String:
	return '[gd_resource type="Resource" load_steps=1 format=3]\n\n[resource]\nresource_name = "%s"\n' % text


func _engine_version() -> String:
	var v := Engine.get_version_info()
	return "%d.%d.%d" % [v["major"], v["minor"], v["patch"]]


func _build(pck_path: String, entries: Dictionary) -> PackedByteArray:
	var packer := PCKPacker.new()
	# add_file wants a file inside the project; the fixtures live in user://, so the bytes go in directly.
	if packer.pck_start(pck_path) != OK:
		_fails += 1
		print("FAIL pck_start refused " + pck_path)
		return PackedByteArray()
	for path in entries:
		if packer.add_file_from_buffer(path, (entries[path] as String).to_utf8_buffer()) != OK:
			_fails += 1
			print("FAIL add_file_from_buffer refused " + path)
			return PackedByteArray()
	if packer.flush() != OK:
		_fails += 1
		print("FAIL flush refused " + pck_path)
		return PackedByteArray()
	return FileAccess.get_file_as_bytes(pck_path)


func _sha(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish().hex_encode()


func _tampered_bytes(bytes: PackedByteArray) -> PackedByteArray:
	var copy := bytes.duplicate()
	var at: int = copy.size() >> 1
	copy[at] = copy[at] ^ 0xFF
	return copy


func _tampered_copy() -> String:
	var path := DIR + "tampered.pck"
	_stage(path, _tampered_bytes(FileAccess.get_file_as_bytes(DELTA_PCK)))
	return path


func _stage(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _find_python() -> String:
	# The same order server/run_patch_server.cmd uses, plus an explicit override for other machines.
	var candidates: Array[String] = []
	for key in ["EB_PYTHON", "PYTHON"]:
		var v := OS.get_environment(key)
		if v != "":
			candidates.append(v)
	var local := OS.get_environment("LOCALAPPDATA")
	if local != "":
		candidates.append(local.replace("\\", "/") + "/Programs/Python/Python312/python.exe")
	for entry in OS.get_environment("PATH").split(";"):
		if entry != "":
			candidates.append(entry.replace("\\", "/") + "/python.exe")
	for candidate in candidates:
		if FileAccess.file_exists(candidate):
			return candidate
	return ""


# Asks the server's own signing helper for each patch, and waits for the files it writes.
func _sign(python: String, packs: Array) -> Dictionary:
	var server_dir := ProjectSettings.globalize_path("res://server")
	var outs: Dictionary = {}
	for pack in packs:
		var sig_path := String(pack) + ".sig"
		DirAccess.remove_absolute(ProjectSettings.globalize_path(sig_path))
		var pid := OS.create_process(python, ["-c", SIGN_CODE, server_dir,
			ProjectSettings.globalize_path(String(pack)).replace("\\", "/"),
			ProjectSettings.globalize_path(sig_path).replace("\\", "/")])
		if pid <= 0:
			note("could not start %s (error %d)" % [python, pid])
			return {}
		outs[pack] = sig_path
	var out := {}
	var deadline := Time.get_ticks_msec() + SIGN_WAIT_MS
	while out.size() < packs.size() and Time.get_ticks_msec() < deadline:
		for pack in outs:
			if out.has(pack):
				continue
			if FileAccess.file_exists(outs[pack]):
				out[pack] = FileAccess.get_file_as_string(outs[pack]).strip_edges()
		if out.size() < packs.size():
			await process_frame
	return out
