## Autoload "NotificationManager": local (on-device) reminders only. No server, no push.
## Reminders are planned when the app goes to the background and all cancelled when it comes
## back, so nothing ever fires while the game is open. Planning rules (plan() is pure):
## at most one reminder per 24 h, never in quiet hours (21:00-09:00 local), one per kind.
extends Node

signal changed  # settings or permission state changed (Settings page refresh)

const SETTINGS_PATH := "user://notification_settings.cfg"
const LOG_PATH := "user://notification_log.txt"
const SCHEMA_VERSION := 1
const DAY := 86400
const HOUR := 3600
const QUIET_START := 21  # local hour, inclusive
const QUIET_END := 9     # local hour, exclusive
const MIN_HOUR := 9      # selectable reminder time range (outside quiet hours)
const MAX_HOUR := 20

## kind -> [id, title key, body key, menu page opened by a tap]
const KINDS := {
	"comeback_24": [101, "🍓 Fruits Are Waiting!", "Come back to Fling Merge for new merges!", "home"],
	"comeback_72": [102, "🎮 Time to Merge Again!", "Continue your colorful adventure where you left off!", "home"],
	"daily_mission": [103, "🏆 Your Daily Missions Are Waiting!", "Complete your daily missions and earn rewards!", "missions"],
	"collection": [104, "🌈 Grow Your Collection!", "Discover new objects and complete your collection!", "collection"],
}

var settings_path := SETTINGS_PATH
var log_path := LOG_PATH
var provider: NotificationProvider
var now_override := 0  # tests: fixed unix time

# Saved preferences and state
var notifications_enabled := true
var daily_mission_enabled := true
var comeback_enabled := true
var collection_enabled := true
var preferred_hour := 19
var preferred_minute := 0
var last_app_open := 0
var last_notification := 0      # fire time of the last reminder that was due
var scheduled := {}             # kind -> fire time (unix)
var prompt_shown := false       # our explanation screen was shown once
var permission_denied := false  # OS said no: don't ask again, offer system settings
var collection_notified := -1   # discovered count when the last collection reminder was planned

var pending_route := ""         # menu page to open after a notification tap
var _launch_checked := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	var p: NotificationProvider = PluginNotificationProvider.new() if PluginNotificationProvider.native_present() \
			else NotificationProvider.new()
	use_provider(p)
	on_app_opened()

func use_provider(p: NotificationProvider) -> void:
	if provider:
		provider.queue_free()
	provider = p
	add_child(p)
	p.permission_result.connect(_on_permission_result)
	p.opened.connect(_on_opened)

func now() -> int:
	return now_override if now_override > 0 else int(Time.get_unix_time_from_system())

# --- Lifecycle ---------------------------------------------------------------------------

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			on_app_backgrounded()
		NOTIFICATION_APPLICATION_RESUMED:
			on_app_opened()

## Launch or return to the app: count reminders that came due as sent, cancel the rest.
func on_app_opened() -> void:
	var t := now()
	for kind in scheduled:
		if int(scheduled[kind]) <= t:  # came due while away: treat it as sent
			last_notification = maxi(last_notification, int(scheduled[kind]))
			if kind == "collection":
				collection_notified = Progress.discovered.size()
	cancel_all()
	last_app_open = t
	if provider.is_available() and not _launch_checked:
		_launch_checked = true
		_on_opened(provider.launch_notification_id())  # cold start from a notification tap
	save_settings()

## Going to the background (or closing): plan the next reminders.
func on_app_backgrounded() -> void:
	last_app_open = now()
	reschedule()

func cancel_all() -> void:
	for kind in KINDS:
		provider.cancel(KINDS[kind][0])
	if not scheduled.is_empty():
		_log("cancel %s" % ", ".join(scheduled.keys()))
	scheduled.clear()

## Replaces whatever is pending with a fresh plan (never doubles a reminder).
func reschedule() -> void:
	cancel_all()
	if can_notify():
		var t := now()
		for e in plan(t, _plan_state()):
			var k: Array = KINDS[e.kind]
			if provider.schedule(k[0], L.t(k[1]), L.t(k[2]), e.at - t):
				scheduled[e.kind] = e.at
				_log("schedule %s at %s" % [e.kind, Time.get_datetime_string_from_unix_time(e.at + _bias())])
	save_settings()

func can_notify() -> bool:
	return notifications_enabled and provider.is_available() and provider.has_permission()

# --- Planning (pure) ---------------------------------------------------------------------

func _plan_state() -> Dictionary:
	Progress.refresh_daily()
	var open_collection := false
	for th in Themes.ORDER:
		var p: Dictionary = Progress.theme_progress(th)
		open_collection = open_collection or p.found < p.total
	return {
		"bias": _bias(), "hour": preferred_hour, "minute": preferred_minute,
		"last_notification": last_notification,
		"daily": daily_mission_enabled, "missions_left_today": Progress.open_missions(),
		"comeback": comeback_enabled,
		"collection": collection_enabled and open_collection and Progress.discovered.size() != collection_notified,
	}

## Returns [{kind, at}] sorted by time. s: see _plan_state(); bias = local offset in seconds.
static func plan(t: int, s: Dictionary) -> Array:
	var bias: int = s.bias
	var want := []
	if s.daily:
		var at := _local_time_on(t, bias, 0, s.hour, s.minute)
		if at <= t or s.missions_left_today <= 0:
			at = _local_time_on(t, bias, 1, s.hour, s.minute)  # tomorrow brings a new set
		want.append({"kind": "daily_mission", "at": at})
	if s.comeback:
		want.append({"kind": "comeback_24", "at": out_of_quiet(t + DAY, bias)})
		want.append({"kind": "comeback_72", "at": out_of_quiet(t + 3 * DAY, bias)})
	if s.collection:
		want.append({"kind": "collection", "at": out_of_quiet(t + 2 * DAY, bias)})
	want.sort_custom(func(a, b): return a.at < b.at)
	var out := []
	var last: int = s.last_notification
	for e in want:
		if last > 0 and e.at - last < DAY:
			continue  # max one per day, 24 h apart
		out.append(e)
		last = e.at
	return out

## Moves a time inside quiet hours to the next 09:00 local.
static func out_of_quiet(at: int, bias: int) -> int:
	var h := local_hour(at, bias)
	if h >= QUIET_START:
		return _local_time_on(at, bias, 1, QUIET_END, 0)
	if h < QUIET_END:
		return _local_time_on(at, bias, 0, QUIET_END, 0)
	return at

static func is_quiet(at: int, bias: int) -> bool:
	var h := local_hour(at, bias)
	return h >= QUIET_START or h < QUIET_END

static func local_hour(at: int, bias: int) -> int:
	return posmod(at + bias, DAY) / HOUR

## Unix time of hh:mm local on the day of t (+ day_offset days).
static func _local_time_on(t: int, bias: int, day_offset: int, hh: int, mm: int) -> int:
	var local_midnight := (t + bias) - posmod(t + bias, DAY)
	return local_midnight + day_offset * DAY + hh * HOUR + mm * 60 - bias

func _bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

# --- Permission --------------------------------------------------------------------------

## Our explanation screen comes once, after the first game, never on first launch.
func should_show_prompt() -> bool:
	return not prompt_shown and notifications_enabled and provider.is_available() \
			and not provider.has_permission() and not permission_denied and GameState.games_played >= 1

func mark_prompt_shown() -> void:
	prompt_shown = true
	save_settings()

## "Enable Notifications": the real OS dialog (only if it can still be shown).
func request_permission() -> void:
	if provider.has_permission():
		_on_permission_result(true)
	elif permission_denied:
		provider.open_settings()  # iOS asks only once; the user decides in Settings
	else:
		provider.request_permission()

func has_permission() -> bool:
	return provider.has_permission()

func _on_permission_result(granted: bool) -> void:
	permission_denied = not granted
	_log("permission %s" % ("granted" if granted else "denied"))
	save_settings()
	changed.emit()

# --- Taps --------------------------------------------------------------------------------

func _on_opened(id: int) -> void:
	for kind in KINDS:
		if KINDS[kind][0] == id:
			route_to(KINDS[kind][3])

## Opens the page now if the menu is showing; otherwise the menu opens it next time.
## A running game is never interrupted.
func route_to(page: String) -> void:
	pending_route = page
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene and scene.has_method("show_page"):
		scene.show_page(take_route())

func take_route() -> String:
	var r := pending_route
	pending_route = ""
	return r

# --- Settings ----------------------------------------------------------------------------

func set_enabled(on: bool) -> void:
	notifications_enabled = on
	if not on:
		cancel_all()
	save_settings()
	changed.emit()

func set_kind_enabled(kind: String, on: bool) -> void:
	match kind:
		"daily_mission": daily_mission_enabled = on
		"comeback": comeback_enabled = on
		"collection": collection_enabled = on
	save_settings()
	changed.emit()

func set_time(hour: int, minute: int) -> void:
	preferred_hour = clampi(hour, MIN_HOUR, MAX_HOUR)
	preferred_minute = 30 if minute >= 30 else 0
	save_settings()
	changed.emit()

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return  # missing or corrupt: safe defaults
	notifications_enabled = _b(cfg, "notifications_enabled", true)
	daily_mission_enabled = _b(cfg, "daily_mission_enabled", true)
	comeback_enabled = _b(cfg, "comeback_enabled", true)
	collection_enabled = _b(cfg, "collection_enabled", true)
	preferred_hour = clampi(_i(cfg, "preferred_hour", 19), MIN_HOUR, MAX_HOUR)
	preferred_minute = 30 if _i(cfg, "preferred_minute", 0) >= 30 else 0
	last_app_open = _i(cfg, "last_app_open_timestamp", 0)
	last_notification = _i(cfg, "last_notification_timestamp", 0)
	prompt_shown = _b(cfg, "prompt_shown", false)
	permission_denied = _b(cfg, "permission_denied", false)
	collection_notified = _i(cfg, "collection_notified", -1)
	var ids: Variant = cfg.get_value("notifications", "scheduled_notification_ids", {})
	scheduled.clear()
	if ids is Dictionary:
		for k in ids:
			if KINDS.has(k) and typeof(ids[k]) == TYPE_INT:
				scheduled[k] = ids[k]

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "notification_schema_version", SCHEMA_VERSION)
	var v := {
		"notifications_enabled": notifications_enabled, "daily_mission_enabled": daily_mission_enabled,
		"comeback_enabled": comeback_enabled, "collection_enabled": collection_enabled,
		"preferred_hour": preferred_hour, "preferred_minute": preferred_minute,
		"last_app_open_timestamp": last_app_open, "last_notification_timestamp": last_notification,
		"scheduled_notification_ids": scheduled, "prompt_shown": prompt_shown,
		"permission_denied": permission_denied, "collection_notified": collection_notified,
	}
	for k in v:
		cfg.set_value("notifications", k, v[k])
	if cfg.save(settings_path) != OK:
		push_warning("could not save notification settings")

static func _b(cfg: ConfigFile, key: String, d: bool) -> bool:
	var v: Variant = cfg.get_value("notifications", key, d)
	return v if typeof(v) == TYPE_BOOL else d

static func _i(cfg: ConfigFile, key: String, d: int) -> int:
	var v: Variant = cfg.get_value("notifications", key, d)
	return v if typeof(v) == TYPE_INT else d

## Plan/cancel history on the device only (kept short).
func _log(line: String) -> void:
	var text := ""
	if FileAccess.file_exists(log_path):
		text = FileAccess.get_file_as_string(log_path)
		if text.length() > 8000:
			text = text.substr(text.length() - 6000)
	var f := FileAccess.open(log_path, FileAccess.WRITE)
	if f:
		f.store_string(text + "%s %s\n" % [Time.get_datetime_string_from_system(), line])
