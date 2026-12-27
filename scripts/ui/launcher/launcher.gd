extends Control
## The main menu and the first screen of the app. It checks the server for an update, asks first when the connection is
## mobile or metered, downloads the update with a progress bar, and ends with a PLAY button.
## The update itself is the Patcher's job (scripts/platform/updates/patcher.gd); this scene only shows it.
## After a download PLAY restarts the exe ("-- --play") so every script loads from the new patch.

const GAME_SCENE := "res://scenes/main_menu.tscn" # PLAY opens the title screen, which starts the game
const PatchInfo := preload("res://scripts/platform/updates/patch_info.gd")
const ServerSettings := preload("res://scripts/platform/user/server_settings.gd")
const SingleInstance := preload("res://scripts/app/single_instance.gd")
const UiTheme := preload("res://scripts/ui/theme/ui_theme.gd")

var _status: Label
var _bar: ProgressBar
var _play: Button
var _ask: ConfirmationDialog
var _size_bytes := 0
var _downloading := false


func _ready() -> void:
	if await SingleInstance.guard(get_tree()):
		return
	Gamepad.boot() # calibrated pad buttons must drive Play/Quit before the game scene loads
	_build()
	Patcher.launcher_no_update.connect(_on_up_to_date)
	# Looked up by name: this launcher can arrive in a patch, and an installed app's Patcher may predate this signal
	if Patcher.has_signal("launcher_offline"):
		Patcher.connect("launcher_offline", _on_offline)
	Patcher.launcher_update_found.connect(_on_update_found)
	Patcher.launcher_finished.connect(_on_finished)
	_status.text = "Checking for updates…"
	Patcher.launcher_check()


func _process(_delta: float) -> void:
	if not _downloading:
		return
	var got: int = Patcher.progress_got
	var total := maxi(Patcher.progress_total, _size_bytes)
	_bar.value = 100.0 * got / total if total > 0 else 0.0
	var speed: float = Patcher.progress_speed
	var left := "" if speed < 1.0 else "  ~" + _duration((total - got) / speed)
	_status.text = "Downloading update\n%s/s    %s of %s%s" % [_megabytes(int(speed)), _megabytes(got), _megabytes(total), left]


# No answer from the server: the next address is tried on the next start, and the player can play now
func _on_offline() -> void:
	ServerSettings.next_url()
	# A patch already on the phone still plays: only the check for a newer one failed
	var installed := PatchInfo.label()
	if installed == "BUILT-IN":
		_show_play("No connection to the update server.\nPlaying the installed version.")
	else:
		_show_play("No connection to the update server.\nUsing %s (latest known)." % installed)


# The channel word a player knows: an unpatched install is "stable", a patched one is "patch N" (F6, F10).
static func _channel_word() -> String:
	var label := PatchInfo.label()
	return "stable" if label == "BUILT-IN" else label.to_lower()


# The server answered and this platform has no newer patch: the player is up to date
func _on_up_to_date() -> void:
	# F11: the success state carries a cue, not just words; F10: the channel word, not the dev flag
	_show_play("✓ Up to date · %s" % _channel_word())


func _on_update_found(size_bytes: int) -> void:
	_size_bytes = size_bytes
	if _connection_metered():
		_ask.dialog_text = "You are currently connected to a mobile or metered network and your data plan will be used for this %s download. Do you want to continue?" % _megabytes(size_bytes)
		_ask.popup_centered()
	else:
		_start_download()


func _start_download() -> void:
	_downloading = true
	_bar.visible = true
	Patcher.launcher_download()


func _on_finished(ok: bool) -> void:
	_downloading = false
	_show_play("✓ Update complete" if ok else "Could not update.\nPlaying the installed version.")


func _show_play(text: String) -> void:
	_status.text = text
	# F11: a state the player should read as good (up to date, complete) is also coloured as good.
	# Nit 8: OK_TEXT, the brighter step of the same green — the line is micro-copy on the artwork page.
	_status.add_theme_color_override("font_color", UiTheme.OK_TEXT if text.begins_with("✓") else UiTheme.TEXT)
	_bar.visible = false
	_play.visible = true
	_play.grab_focus()


func _on_play_pressed() -> void:
	Patcher.launcher_hold = false
	if not Patcher.launcher_updated:
		get_tree().change_scene_to_file(GAME_SCENE)
	# A downloaded update is applied in place: the game loads with the patch and the app stays open. Killing the
	# app and waiting for the OS to start it again is only the fallback, since the new start may never come.
	elif not Patcher._reload_game():
		Patcher.relaunch()


# "<cost> <is mobile data>" from Windows, such as "Unrestricted False"; anything but that is a metered link
static func metered_from(text: String) -> bool:
	var parts := text.strip_edges().split(" ")
	return parts.size() == 2 and (parts[0] != "Unrestricted" or parts[1] == "True")


# Asks the OS whether the connection is metered (mobile data or a capped plan). No answer counts as unmetered.
func _connection_metered() -> bool:
	if OS.get_name() == "Android":
		var context = JavaClassWrapper.wrap("android.app.ActivityThread").currentApplication()
		return context != null and context.getSystemService("connectivity").isActiveNetworkMetered()
	if OS.get_name() != "Windows":
		return false
	var script := "$p=[Windows.Networking.Connectivity.NetworkInformation,Windows.Networking.Connectivity,ContentType=WindowsRuntime]::GetInternetConnectionProfile(); if($p){$p.GetConnectionCost().NetworkCostType.ToString()+' '+$p.IsWwanConnectionProfile}else{'none'}"
	var output := []
	if OS.execute("powershell.exe", ["-NoProfile", "-Command", script], output) != 0 or output.is_empty():
		return false
	return metered_from(str(output[0]))


static func _megabytes(bytes: int) -> String:
	return "%.1f MB" % (float(bytes) / 1048576.0)


static func _duration(seconds: float) -> String:
	if seconds < 90.0:
		return "%d s" % int(seconds)
	if seconds < 5400.0:
		return "%d min" % int(seconds / 60.0)
	return "%.1f hours" % (seconds / 3600.0)


# Layout (docs/ui_design, "Launcher and updates"): one fixed 320 px column of left-aligned rows, centred on the ink plate, so it reads the same
# in a narrow window as on desktop. Width is the only shape a phone window can vary here: the phone is landscape-only (project.godot
# [display] window/handheld/orientation=4) and the sheet rule keys on width alone (PanelTheme.is_compact), so there is no second orientation.
func _build() -> void:
	theme = UiTheme.build()
	var back := ColorRect.new()
	back.color = UiTheme.INK_1
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)

	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(320, 0)
	column.add_theme_constant_override("separation", UiTheme.SP_3) # F12: one rhythm between every pair of rows
	centre.add_child(column)

	var title := Label.new()
	title.text = "ENGINE\nBUILDER"
	title.add_theme_font_override("font", UiTheme.font(UiTheme.Face.NUM, 700))
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_constant_override("line_spacing", -6)
	column.add_child(title)

	var rule := ColorRect.new()
	rule.color = UiTheme.HOT
	rule.custom_minimum_size = Vector2(64, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(rule)

	var version := Label.new()
	version.text = "Engine simulator · v%s · %s" % [str(ProjectSettings.get_setting("application/config/version", "")), _channel_word()]
	version.theme_type_variation = "Mono"
	version.add_theme_font_size_override("font_size", 14)
	version.add_theme_color_override("font_color", UiTheme.MUTED) # F10: the meta line reads at body contrast, and says stable, not built-in
	column.add_child(version)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)

	_bar = ProgressBar.new()
	_bar.visible = false
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 6)
	_bar.max_value = 100.0
	column.add_child(_bar)

	_play = Button.new()
	_play.text = "Play"
	_play.visible = false
	_play.theme_type_variation = "PrimaryButton"
	_play.alignment = HORIZONTAL_ALIGNMENT_LEFT # one alignment grid with the rest of the column (F12)
	_play.add_theme_font_size_override("font_size", 20)
	_play.custom_minimum_size = Vector2(0, UiTheme.TOUCH_MIN + 8)
	_play.pressed.connect(_on_play_pressed)
	column.add_child(_play)

	_ask = ConfirmationDialog.new()
	_ask.theme = UiTheme.build()
	_ask.title = "Download"
	_ask.ok_button_text = "Yes"
	_ask.cancel_button_text = "No"
	_ask.exclusive = true
	_ask.confirmed.connect(_start_download)
	_ask.canceled.connect(_show_play.bind("Update skipped.\nPlaying the installed version."))
	add_child(_ask)
