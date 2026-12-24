## Debug builds only: plays the game by itself, films the screen and moves every clip to the
## phone's gallery, clip after clip. Started from Settings; the back button stops it.
## Desktop: tools/phone_bot.sh clip <number> films one clip with Godot's Movie Maker.
## The export presets exclude res://bot; only tools/phone_bot.sh build packs it.
extends CanvasLayer

const CFG := "user://phone_bot.cfg"
const PLUGIN := "FlingPhoneBot"
const MODES := ["classic", "campaign", "board", "fruit_rain", "time_attack", "conveyor", "target_hunt"]
const THEMES := ["fruit", "animal", "sweet", "drink", "classic"]
const STOP_SECONDS := 20.0          # a stop never waits longer for the last copy
const MIN_FREE_BYTES := 2_000_000_000
const SETTLE_SECONDS := 8.0         # Android shows its status bar and a recording chip for a while
const TEXT := {
	"permission": "Ekran kaydı izni bekleniyor", "starting": "Kayıt başlıyor",
	"stop": "Durdurmak için geri tuşuna bas", "stopping": "Son kayıt galeriye kaydediliyor",
	"no_space": "Telefonda yer kalmadı, kayıt durdu",
}

var _plugin: Object
var _state := ConfigFile.new()
var _status := Label.new()
var _dir := ""
var _clip := ""
var _play: Node
var _message := ""
var _saving := 0
var _ready_to_record := false
var _foreground := true
var _permission_at := 0.0
var _settled_at := 0.0
var _stop_at := 0.0

static func available() -> bool:
	return OS.is_debug_build() and Engine.has_singleton(PLUGIN)

static func enabled() -> bool:
	if not OS.is_debug_build():
		return false
	if _desktop_clip() >= 0:
		return true
	var cfg := ConfigFile.new()
	return available() and cfg.load(CFG) == OK and cfg.get_value("bot", "enabled", false) == true

## Restarts the app, because the bot needs its own save files from the first screen on.
static func switch(on: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CFG)  # keeps the clip number
	cfg.set_value("bot", "enabled", on)
	if cfg.save(CFG) == OK:
		Engine.get_singleton(PLUGIN).call("restart")

static func _desktop_clip() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bot-clip="):
			return a.get_slice("=", 1).to_int()
	return -1

## Every clip number is a different mode, theme, language and level.
static func plan_for(number: int) -> Dictionary:
	var mode: String = MODES[number % MODES.size()]
	@warning_ignore("integer_division")
	var round_no := number / MODES.size()
	var levels := Levels.COUNT if mode == "campaign" else GameModeRegistry.level_count(mode)
	var level := round_no % levels + 1 if levels > 0 else 0
	return {"mode": mode, "theme": THEMES[number % THEMES.size()], "lang": "tr" if (number + round_no) % 2 == 0 else "en",
			"challenge": "" if level == 0 else (Levels.id_for(level) if mode == "campaign" else str(level)),
			"difficulty": Levels.get_by_index(level).difficulty if mode == "campaign" else Difficulty.DEFAULT}

## The bot never writes into the player's own save, never films an ad and plans no reminders.
static func isolate() -> void:
	GameState.save_path = "user://bot_save.cfg"
	GameState.load_stats()
	GameState.intro_done = true
	GameState.onboarding_done = true
	Progress.save_path = "user://bot_progress.cfg"
	Progress.load_progress()
	Monetization.save_path = "user://bot_shop.cfg"
	Monetization.load_state()
	Monetization.use_providers(AdProvider.new(), PurchaseProvider.new())
	NotificationManager.use_provider(NotificationProvider.new())
	Audio.apply_settings()

func _ready() -> void:
	isolate()
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _desktop_clip() >= 0:
		hide()
		_start_play(_desktop_clip())
		_play.finished.connect(func():
			print("[BOT] played %s score=%d merges=%d reason=%s" % [plan_for(_desktop_clip()), GameState.score, GameState.total_merges, GameState.end_reason])
			get_tree().quit())
		return
	DisplayServer.screen_set_keep_on(true)
	get_tree().quit_on_go_back = false
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	_status.set_anchors_preset(Control.PRESET_FULL_RECT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.modulate.a = 0.6
	add_child(_status)
	_state.load(CFG)
	_plugin = Engine.get_singleton(PLUGIN)
	_dir = _plugin.call("clipDir")
	# Deferred: plugin signals can arrive on Android's thread.
	for s in ["recorder_ready", "recorder_lost", "recording_started", "recording_stopped",
			"recording_failed", "gallery_saved", "gallery_failed"]:
		_plugin.connect(s, Callable(self, "_on_" + s), CONNECT_DEFERRED)
	for file in DirAccess.get_files_at(_dir):  # left behind by a crash or a failed copy
		if file.ends_with(".part"):
			DirAccess.remove_absolute(_dir.path_join(file))
		else:
			_save(_dir.path_join(file))
	var timer := Timer.new()
	timer.timeout.connect(_tick)
	add_child(timer)
	timer.start(1.0)
	_tick()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_foreground = false
		NOTIFICATION_APPLICATION_RESUMED:
			_foreground = true
			_settled_at = _now() + SETTLE_SECONDS
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if _plugin and _stop_at == 0.0:
				_stop_at = _now() + STOP_SECONDS
				_plugin.call("stopClip")

func _now() -> float:
	return Time.get_unix_time_from_system()

func _tick() -> void:
	if _stop_at > 0.0:
		_say(TEXT.stopping)
		if _now() >= _stop_at or (_clip == "" and _saving == 0):
			switch(false)
	elif _clip != "" or not _foreground:
		return
	elif not _ready_to_record:
		if _now() >= _permission_at:
			_permission_at = INF
			_plugin.call("requestRecorder")
		_say(TEXT.permission)
	elif DirAccess.open(_dir).get_space_left() < MIN_FREE_BYTES:
		_say(TEXT.no_space)
	elif _now() < _settled_at:
		_say(TEXT.starting)
	else:
		_record()

func _record() -> void:
	var number: int = _state.get_value("bot", "number", 0)
	# Counted before playing, so a clip that crashes the game is not tried for ever.
	_state.set_value("bot", "number", number + 1)
	_state.save(CFG)
	var plan := plan_for(number)
	_clip = _dir.path_join("%05d-%s-%s.mp4.part" % [number, plan.mode, plan.lang])
	_plugin.call("startClip", _clip)

func _start_play(number: int) -> void:
	_play = preload("res://bot/bot_play.gd").new()
	add_child(_play)
	_play.start(plan_for(number))

func _on_recorder_ready() -> void:
	_ready_to_record = true
	_settled_at = _now() + SETTLE_SECONDS

func _on_recorder_lost(reason: String) -> void:
	_ready_to_record = false
	_permission_at = _now() + 30.0
	_message = reason
	_close_clip()

func _on_recording_started() -> void:
	hide()
	_start_play(int(_state.get_value("bot", "number")) - 1)
	_play.finished.connect(func(): _plugin.call("stopClip"))

func _on_recording_stopped(path: String) -> void:
	var done := path.trim_suffix(".part")
	if DirAccess.rename_absolute(path, done) == OK:
		print("[BOT] recorded %s score=%d" % [done.get_file(), GameState.score])
		_save(done)
	_close_clip()

## Also when the game left the screen: the Android side deletes whatever else was filmed.
func _on_recording_failed(reason: String) -> void:
	print("[BOT] clip dropped: ", reason)
	_message = reason
	_settled_at = _now() + SETTLE_SECONDS
	_close_clip()

func _save(path: String) -> void:
	_saving += 1
	_plugin.call("saveToGallery", path)

func _on_gallery_saved() -> void:
	_saving -= 1
	print("[BOT] saved to the gallery")

func _on_gallery_failed(reason: String) -> void:
	_saving -= 1
	print("[BOT] ", reason)
	_message = reason

func _close_clip() -> void:
	_clip = ""
	if is_instance_valid(_play):
		_play.queue_free()
	show()
	get_tree().paused = false
	get_tree().unload_current_scene()

func _say(text: String) -> void:
	_status.text = "\n\n".join([text, TEXT.stop, _message])
