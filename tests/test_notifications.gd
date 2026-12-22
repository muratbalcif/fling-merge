## Local notifications, editor/mock side (MockNotificationProvider). Real Android/iOS
## behaviour (OS dialog, delivery, taps from the system tray) is checked on devices by hand.
extends "res://tests/test_case.gd"

const TEST_SETTINGS := "user://test_notification_settings.cfg"
const TEST_LOG := "user://test_notification_log.txt"
const UTC := {"bias": 0, "hour": 19, "minute": 0, "last_notification": 0, "daily": false,
		"missions_left_today": 3, "comeback": false, "collection": false}

var nm
var mock: MockNotificationProvider

## 2026-12-22 12:00 UTC
const NOON := 1797940800

func _setup(granted := true) -> void:
	nm = NotificationManager
	DirAccess.remove_absolute(TEST_SETTINGS)
	nm.settings_path = TEST_SETTINGS
	nm.log_path = TEST_LOG
	nm.notifications_enabled = true
	nm.daily_mission_enabled = true
	nm.comeback_enabled = true
	nm.collection_enabled = true
	nm.preferred_hour = 19
	nm.preferred_minute = 0
	nm.last_notification = 0
	nm.scheduled.clear()
	nm.permission_denied = false
	nm.prompt_shown = true  # no explanation popup over test menus
	nm.pending_route = ""
	mock = MockNotificationProvider.new()
	mock.granted = granted
	nm.use_provider(mock)
	nm.now_override = NOON

func _s(over: Dictionary) -> Dictionary:
	var s := UTC.duplicate()
	s.merge(over, true)
	return s

func test_permission_granted() -> void:
	_setup(false)
	mock.answer = true
	nm.request_permission()
	await wait_frames(2)
	check(nm.has_permission() and not nm.permission_denied and mock.requests == 1, "grant not recorded")

func test_permission_denied_not_asked_again() -> void:
	_setup(false)
	mock.answer = false
	nm.request_permission()
	await wait_frames(2)
	check(nm.permission_denied, "denial not recorded")
	nm.request_permission()  # second tap: system settings, not another dialog
	check(mock.requests == 1 and mock.settings_opened == 1, "asked again after a denial")
	nm.reschedule()
	check(mock.scheduled.is_empty(), "scheduled without permission")

func test_comeback_24h_and_72h() -> void:
	var p: Array = NotificationManager.plan(NOON, _s({"comeback": true}))
	check(p.size() == 2 and p[0].kind == "comeback_24" and p[0].at == NOON + 86400, "24h reminder wrong: %s" % [p])
	check(p[1].kind == "comeback_72" and p[1].at == NOON + 3 * 86400, "72h reminder wrong")

func test_daily_mission_reminder() -> void:
	var p: Array = NotificationManager.plan(NOON, _s({"daily": true}))
	check(p.size() == 1 and p[0].at == NOON + 7 * 3600, "daily not at 19:00 today")
	p = NotificationManager.plan(NOON, _s({"daily": true, "missions_left_today": 0}))
	check(p[0].at == NOON + 31 * 3600, "missions done: should move to tomorrow 19:00")
	p = NotificationManager.plan(NOON + 8 * 3600, _s({"daily": true}))  # it's 20:00
	check(p[0].at == NOON + 31 * 3600, "past today's time: should be tomorrow")

func test_once_per_day() -> void:
	var p: Array = NotificationManager.plan(NOON, _s({"daily": true, "comeback": true, "collection": true}))
	for i in range(1, p.size()):
		check(p[i].at - p[i - 1].at >= 86400, "two reminders within 24h: %s" % [p])
	var kinds := p.map(func(e): return e.kind)
	for k in kinds:
		check(kinds.count(k) == 1, "duplicate kind " + k)
	p = NotificationManager.plan(NOON, _s({"comeback": true, "last_notification": NOON - 3600}))
	check(p.size() == 2 and p[0].at - (NOON - 3600) >= 86400, "spacing from the last sent reminder ignored")

func test_quiet_hours() -> void:
	var late := NOON + 10 * 3600  # 22:00
	check(NotificationManager.is_quiet(late, 0) and NotificationManager.is_quiet(NOON - 5 * 3600, 0), "quiet hours wrong")
	var moved := NotificationManager.out_of_quiet(late, 0)
	check(moved == NOON + 21 * 3600, "22:00 should move to 09:00 next day")
	check(NotificationManager.out_of_quiet(NOON - 6 * 3600, 0) == NOON - 3 * 3600, "06:00 should move to 09:00")
	var p: Array = NotificationManager.plan(late, _s({"comeback": true}))
	for e in p:
		check(not NotificationManager.is_quiet(e.at, 0), "scheduled in quiet hours")
	# a +3h time zone: local 22:00 is 19:00 UTC
	check(NotificationManager.is_quiet(NOON + 7 * 3600, 3 * 3600), "time zone not applied")

func test_no_duplicates_and_cancel() -> void:
	_setup()
	nm.on_app_backgrounded()
	var first := mock.scheduled.size()
	nm.on_app_backgrounded()
	check(first > 0 and mock.scheduled.size() == first, "rescheduling doubled reminders")
	nm.cancel_all()
	check(mock.scheduled.is_empty() and nm.scheduled.is_empty(), "cancel left reminders")

func test_reopen_cancels_comebacks_and_keeps_state() -> void:
	_setup()
	nm.on_app_backgrounded()
	var saved: Dictionary = nm.scheduled.duplicate()
	nm.load_settings()  # a restart reads the plan back
	check(nm.scheduled == saved, "plan not persisted")
	nm.now_override = NOON + 2 * 86400  # back after 2 days: the 24h one came due
	nm.on_app_opened()
	check(mock.scheduled.is_empty() and nm.scheduled.is_empty(), "returning did not cancel")
	check(nm.last_notification == saved.get("comeback_24", 0) or nm.last_notification > 0, "sent reminder not counted")

func test_tap_routes_to_page() -> void:
	_setup()
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	tree.current_scene = menu
	await wait_frames(2)
	mock.opened.emit(103)
	await wait_frames(1)
	check(menu.current_page == "missions", "daily tap did not open Missions (%s)" % menu.current_page)
	mock.opened.emit(104)
	check(menu.current_page == "collection", "collection tap did not open Collection")
	menu.queue_free()
	tree.current_scene = null
	await wait_frames(1)
	nm.route_to("missions")  # no menu showing: kept for the next menu
	check(nm.take_route() == "missions", "route lost while not in menu")

func test_disable_cancels_everything() -> void:
	_setup()
	nm.on_app_backgrounded()
	nm.set_enabled(false)
	check(mock.scheduled.is_empty(), "disabling left reminders")
	nm.on_app_backgrounded()
	check(mock.scheduled.is_empty(), "scheduled while disabled")
	nm.load_settings()
	check(not nm.notifications_enabled, "disabled setting not saved")
	nm.set_enabled(true)

func test_corrupt_settings_file() -> void:
	_setup()
	var f := FileAccess.open(TEST_SETTINGS, FileAccess.WRITE)
	f.store_string("[notifications\npreferred_hour=\"x\" ???")
	f.close()
	nm.preferred_hour = 19
	nm.load_settings()
	check(nm.preferred_hour == 19 and nm.notifications_enabled, "corrupt file broke defaults")
	f = FileAccess.open(TEST_SETTINGS, FileAccess.WRITE)
	f.store_string("[notifications]\npreferred_hour=\"evening\"\nnotifications_enabled=5\nscheduled_notification_ids=[1]\n")
	f.close()
	nm.load_settings()
	check(nm.preferred_hour == 19 and nm.notifications_enabled and nm.scheduled.is_empty(), "bad values not defaulted")

func test_texts_follow_language() -> void:
	_setup()
	L.apply("tr")
	nm.on_app_backgrounded()
	var any_tr := false
	for id in mock.scheduled:
		any_tr = any_tr or mock.scheduled[id].title.begins_with("🍓 Meyveler") or mock.scheduled[id].title.begins_with("🏆 Günlük")
	L.apply("en")
	check(any_tr, "notification not in Turkish")
	nm.cancel_all()
	nm.use_provider(NotificationProvider.new())  # leave the NoOp provider for later suites
	nm.now_override = 0
