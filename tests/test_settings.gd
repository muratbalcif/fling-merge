## Settings page: every control changes the real setting and survives a restart, notification
## rows and permission states, language, restore feedback, replay buttons, fixed bars, layout.
extends "res://tests/test_case.gd"

const TMP := "user://test_settings_notifications.cfg"
var nm
var mock: MockNotificationProvider

func _open(granted := true) -> Control:
	nm = NotificationManager
	DirAccess.remove_absolute(TMP)
	nm.settings_path = TMP
	nm.log_path = "user://test_notification_log.txt"
	nm.notifications_enabled = true
	nm.daily_mission_enabled = true
	nm.comeback_enabled = true
	nm.collection_enabled = true
	nm.preferred_hour = 19
	nm.preferred_minute = 0
	nm.last_notification = 0
	nm.scheduled.clear()
	nm.permission_denied = false
	nm.prompt_shown = true
	mock = MockNotificationProvider.new()
	mock.granted = granted
	nm.use_provider(mock)
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	menu.show_page("settings", false)
	await wait_frames(3)
	return menu

func _btn(menu, text: String) -> Button:
	for b in menu._page.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	return null

func test_switches_change_and_persist() -> void:
	var menu = await _open()
	for c in [["Sound", "muted", true], ["Vibration", "haptics", false], ["Reduced motion", "reduced_motion", true]]:
		var b := _btn(menu, c[0])
		check(b is CheckButton and b.button_pressed == (gs.get(c[1]) != (c[1] == "muted")), c[0] + " does not show the real state")
		var was: bool = gs.get(c[1])
		b.button_pressed = not b.button_pressed
		check(gs.get(c[1]) == not was, c[0] + " did not change the setting")
		gs.load_stats()
		check(gs.get(c[1]) == not was, c[0] + " not saved")
	check(AudioServer.is_bus_mute(0), "Sound off does not mute")
	_btn(menu, "Sound").button_pressed = true
	check(not AudioServer.is_bus_mute(0), "Sound on does not unmute")
	gs.haptics = true
	gs.reduced_motion = false
	gs.save_stats()
	menu.free()

func test_volume_is_live_and_saved_on_release() -> void:
	var menu = await _open()
	var s: HSlider = menu._page.find_children("*", "HSlider", true, false)[0]
	check(is_equal_approx(s.value, gs.volume), "slider does not show the real volume")
	var saved: float = gs.volume
	s.drag_started.emit()
	s.value = 0.3
	check(absf(db_to_linear(AudioServer.get_bus_volume_db(0)) - 0.3) < 0.01, "volume not live while dragging")
	s.drag_ended.emit(true)
	gs.volume = saved
	gs.load_stats()
	check(is_equal_approx(gs.volume, 0.3), "volume not saved on release")
	Audio.set_volume(saved)
	menu.free()

## A wobbly drag on the slider must move the slider, not scroll the page.
func test_slider_drag_does_not_scroll() -> void:
	var menu = await _open()
	var s: HSlider = menu._page.find_children("*", "HSlider", true, false)[0]
	for at in [[s.get_global_rect().get_center(), 0], [menu._page.get_child(1).get_global_rect().position + Vector2(30, 12), 1]]:
		var down := InputEventScreenTouch.new()
		down.position = at[0]
		down.pressed = true
		menu._input(down)
		var drag := InputEventScreenDrag.new()
		drag.position = at[0] - Vector2(0, 40)
		drag.relative = Vector2(5, -40)
		menu._input(drag)
		check((menu._scroll.scroll_vertical > 0) == (at[1] == 1), "drag case %d scrolled to %d" % [at[1], menu._scroll.scroll_vertical])
		var up := InputEventScreenTouch.new()
		up.position = at[0]
		menu._input(up)
	menu.free()

func test_language_switch() -> void:
	var before: String = gs.language
	var menu = await _open()
	for c in [["Türkçe", "tr"], ["English", "en"], ["Auto", ""]]:
		_btn(menu, c[0]).pressed.emit()
		await wait_frames(3)
		check(gs.language == c[1] and TranslationServer.get_locale() == L.resolve(c[1]), "%s: locale is %s" % [c[0], TranslationServer.get_locale()])
		check(_btn(menu, c[0]).button_pressed, c[0] + " not highlighted")
		gs.load_stats()
		check(gs.language == c[1], c[0] + " not saved")
	gs.language = before
	gs.save_stats()
	L.apply("en")
	menu.free()

func test_notification_rows() -> void:
	var menu = await _open()
	nm.reschedule()
	check(mock.scheduled.size() > 1, "nothing planned with everything on")
	for c in [["Daily Mission Reminders", "daily_mission_enabled", 103], ["Comeback Reminders", "comeback_enabled", 101], ["Collection Reminders", "collection_enabled", 104]]:
		_btn(menu, c[0]).button_pressed = false
		nm.reschedule()  # what going to the background does
		check(not nm.get(c[1]) and not mock.scheduled.has(c[2]), c[0] + " still scheduled")
	check(mock.scheduled.is_empty(), "reminders left with every kind off")
	_btn(menu, "Daily Mission Reminders").button_pressed = true
	_btn(menu, "+").pressed.emit()
	check(nm.preferred_hour == 19 and nm.preferred_minute == 30, "+ did not add half an hour")
	check(menu._page.find_child("TimeValue", true, false).text == "19:30", "time label stale")
	nm.reschedule()
	nm.reschedule()
	check(mock.scheduled.size() == 1, "duplicate reminders: %d" % mock.scheduled.size())
	for i in 2:
		_btn(menu, "+").pressed.emit()
	check(nm.preferred_hour == 20 and nm.preferred_minute == 30 and _btn(menu, "+").disabled, "latest time not capped")
	_btn(menu, "Enable Notifications").button_pressed = false
	check(mock.scheduled.is_empty() and _btn(menu, "Comeback Reminders") == null, "turning off keeps reminders or rows")
	nm.preferred_hour = 9
	nm.load_settings()
	check(not nm.notifications_enabled and nm.preferred_hour == 20 and not nm.comeback_enabled, "notification settings not saved")
	menu.free()

func test_permission_states() -> void:
	var menu = await _open(false)
	check(mock.requests == 0, "opening Settings asked for permission")
	mock.answer = false
	_btn(menu, "Allow").pressed.emit()
	await wait_frames(3)
	check(mock.requests == 1 and nm.permission_denied, "Allow did not ask")
	menu.show_page("settings", false)
	await wait_frames(2)
	_btn(menu, "Open phone settings").pressed.emit()
	check(mock.requests == 1 and mock.settings_opened == 1, "denied state does not open the phone settings")
	mock.granted = true  # allowed in the phone settings, then back to the game
	menu.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait_frames(3)
	check(_btn(menu, "Open phone settings") == null, "permission hint stays after granting")
	menu.free()

func test_restore_and_remove_ads() -> void:
	var menu = await _open()
	var mon = tree.root.get_node("Monetization")
	await wait_frames(20)
	check(_btn(menu, "Remove Ads") != null, "no way to Remove Ads")
	_btn(menu, "Restore Purchases").pressed.emit()
	await tree.create_timer(1.0).timeout
	var labels: Array = menu._page.find_children("*", "Label", true, false).map(func(l): return l.text)
	check("Nothing to restore." in labels, "no restore feedback: %s" % [menu._store_msg])
	mon.add_entitlement("remove_ads")
	await wait_frames(3)
	labels = menu._page.find_children("*", "Label", true, false).map(func(l): return l.text)
	check("Owned ✓" in labels and _btn(menu, "Remove Ads") == null, "ownership not shown")
	mon.revoke_entitlement("remove_ads")
	await wait_frames(3)
	_btn(menu, "Review privacy choices").pressed.emit()
	await wait_frames(3)
	check(menu.current_page == "settings", "privacy review left the page")
	_btn(menu, "Remove Ads").pressed.emit()
	check(menu.current_page == "remove_ads", "Remove Ads row does not open the purchase page")
	menu.free()

func test_bars_fixed_touch_targets_and_width() -> void:
	for lang in ["tr", "en"]:
		L.apply(lang)
		for sz in [Vector2i(320, 568), Vector2i(390, 844), Vector2i(412, 1000), Vector2i(768, 1024)]:
			tree.root.size = sz
			var menu = await _open()
			check(menu._page.get_combined_minimum_size().x <= menu._scroll.size.x + 0.5, "settings wider than the screen at %s %s" % [sz, lang])
			var top: float = menu._top.global_position.y
			var nav: float = menu._nav.global_position.y
			menu._scroll.scroll_vertical = 100000
			await wait_frames(3)
			check(menu._scroll.scroll_vertical > 0 or menu._page.size.y <= menu._scroll.size.y + 0.5, "page does not scroll at %s" % sz)
			check(menu._top.global_position.y == top and menu._nav.global_position.y == nav, "a fixed bar moved")
			var last: Control = menu._page.get_child(menu._page.get_child_count() - 1)
			check(last.get_global_rect().end.y <= nav + 0.5, "last row hidden behind the nav at %s" % sz)
			for b in menu._page.find_children("*", "Button", true, false):
				if b.is_visible_in_tree():
					check(b.size.x >= 48 and b.size.y >= 48, "%s too small: %s" % [b.text, b.size])
					check(b.text != "" or b.accessibility_name != "", "button without a name")
			menu.free()
	tree.root.size = Vector2i(390, 844)
	L.apply("en")
