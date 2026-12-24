## Home screen redesign: live data, bottom nav (visibility, active item, badges),
## collection "new" marker with old-save migration, no duplicate signals, no overflow.
extends "res://tests/test_case.gd"

func _menu() -> Control:
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	await wait_frames(3)
	return menu

func _texts(menu) -> String:
	var out := []
	for b in menu.find_children("*", "Control", true, false):  # buttons and drawn widgets (best pill)
		if b.tooltip_text != "":
			out.append(b.tooltip_text)
	for l in menu.find_children("*", "Label", true, false):
		out.append(l.text)
	return " | ".join(out)

func test_home_shows_live_progress() -> void:
	pr.unlocked = 3
	pr.levels[Levels.id_for(1)] = {"stars": 3, "score": 10}
	pr.levels[Levels.id_for(2)] = {"stars": 2, "score": 10}
	var menu = await _menu()
	var t := _texts(menu)
	check("Classic · " in t, "PLAY line missing: " + t)
	for want in ["Play", "Profile", "Free rewards", "Remove Ads", "Adventure", "Game Modes", "Themes"]:
		check(want in t, "home missing " + want)
	menu.free()

func test_play_starts_goal_free_classic() -> void:
	var menu = await _menu()
	var play: Button = menu._page.find_children("*", "Button", true, false).filter(func(b): return b.tooltip_text == "Play")[0]
	var cb: Callable = play.pressed.get_connections()[0].callable
	check(cb.get_method() == "_start" and cb.get_bound_arguments() == ["classic", ""],
			"PLAY is not bound to free Classic: %s %s" % [cb.get_method(), cb.get_bound_arguments()])
	menu.free()

func test_nav_visibility_and_routes() -> void:
	var menu = await _menu()
	check(menu._nav.visible, "nav hidden on home")
	for it in menu.NAV:
		menu.show_page(it[2])
		await tree.process_frame
		check(menu._nav.visible, "nav hidden on " + it[2])
	menu.show_page("campaign")
	await tree.process_frame
	check(not menu._nav.visible, "nav shown on campaign page")
	menu.show_page("missions")
	await tree.process_frame
	var items: Array = menu._nav.find_children("*", "Button", true, false)
	check(items.size() == 5, "nav item count %d" % items.size())
	items[0].pressed.emit()  # tapping the active item goes home
	check(menu.current_page == "home", "active nav item did not return home")
	menu.free()

func test_badges_from_real_data() -> void:
	pr.refresh_daily()
	check(pr.open_missions() == pr.missions().size(), "fresh day should have all missions open")
	pr.discovered = {}
	pr.collection_seen = 0
	pr.discover("fruit", 1)
	check(pr.new_discoveries() == 1, "new discovery not counted")
	var menu = await _menu()
	menu.show_page("collection")
	check(pr.new_discoveries() == 0, "opening collection did not clear the dot")
	menu.free()

func test_old_save_has_no_false_collection_dot() -> void:
	pr.discovered = {}
	pr.discover("fruit", 1)
	pr.discover("fruit", 2)
	var cfg := ConfigFile.new()
	cfg.load(pr.save_path)
	cfg.erase_section_key("collection", "seen")  # save written before the marker existed
	cfg.save(pr.save_path)
	pr.load_progress()
	check(pr.discovered.size() == 2, "discoveries lost")
	check(pr.new_discoveries() == 0, "old save shows a false new dot")

func test_no_duplicate_signals_after_rebuilds() -> void:
	var before: int = pr.coins_changed.get_connections().size()
	var menu = await _menu()
	for i in 5:
		menu.show_page("home")
		await tree.process_frame
	menu.free()
	await tree.process_frame
	check(pr.coins_changed.get_connections().size() == before, "coin pill connections leak")

func test_fits_small_and_reference_screens() -> void:
	for sz in [Vector2i(390, 844), Vector2i(320, 568)]:
		tree.root.size = sz
		var menu = await _menu()
		var w: float = menu._page.get_combined_minimum_size().x
		var avail: float = menu._scroll.size.x
		check(w <= avail + 0.5, "home wider than screen at %s (%d > %d)" % [sz, w, avail])
		check(menu._nav.get_combined_minimum_size().x <= menu._safe.size.x + 0.5, "nav overflows at %s" % sz)
		menu.free()
	tree.root.size = Vector2i(390, 844)

func test_toolbar_promos_fit_and_hide_when_owned() -> void:
	var menu = await _menu()
	await wait_frames(3)
	check(menu._page.get_combined_minimum_size().y <= menu._scroll.size.y + 0.5,
			"home does not fit: %s > %s" % [menu._page.get_combined_minimum_size().y, menu._scroll.size.y])
	var ads: Button = menu.find_children("*", "Button", true, false).filter(func(b): return b.tooltip_text == "Remove Ads")[0]
	var mon = tree.root.get_node("Monetization")
	var bar: Control = ads.get_parent().get_parent()
	check(bar.get_meta("toolbar", false), "Remove Ads is not in the toolbar")
	check(bar.get_combined_minimum_size().x + 110 <= bar.size.x, "toolbar leaves no room for the level")
	var waiting: int = mon.free_rewards_waiting()
	check(waiting > 0, "fresh day has no free reward badge")
	mon.claim_daily_bonus(false)
	check(mon.free_rewards_waiting() == waiting - 1, "badge did not drop after the daily bonus")
	mon.add_entitlement("remove_ads")
	check(not ads.visible, "Remove Ads still offered after a restore")
	menu.show_page("home")
	await wait_frames(2)
	check(not "Remove Ads" in _texts(menu), "Remove Ads offered to an owner")
	mon.revoke_entitlement("remove_ads")
	menu.free()

## Every home control, pressed for real, opens its existing destination.
func test_all_home_buttons_open_their_pages() -> void:
	var menu = await _menu()
	for want in [["Profile", "profile"], ["Remove Ads", "remove_ads"], ["Free rewards", "free_rewards"], ["Merge Coins", "free_rewards"],
			["Adventure", "campaign"], ["Game Modes", "modes"], ["Themes", "themes"], ["Missions", "missions"], ["Awards", "achievements"],
			["Collection", "collection"], ["Style", "cosmetics"], ["Settings", "settings"]]:
		menu.show_page("home", false)
		await wait_frames(2)
		var b: Button = menu.find_children("*", "Button", true, false).filter(func(x): return x.tooltip_text == want[0] and x.is_visible_in_tree() and not x.is_queued_for_deletion())[0]
		check(b.size.x >= 48 and b.size.y >= 48, "%s touch target too small: %s" % [want[0], b.size])
		b.pressed.emit()
		check(menu.current_page == want[1], "%s opened %s" % [want[0], menu.current_page])
	menu.free()

## The hero, PLAY, best pill and cards never overlap and stay between the fixed bars.
func test_home_sections_do_not_overlap() -> void:
	for sz in [Vector2i(360, 640), Vector2i(390, 844), Vector2i(412, 1000), Vector2i(768, 1024)]:
		tree.root.size = sz
		var menu = await _menu()
		await wait_frames(3)
		var y := -1.0
		for c in menu._page.get_children():
			check(c.position.y >= y - 0.5, "home sections overlap at %s: %s" % [sz, c])
			y = c.position.y + c.size.y
		check(y <= menu._scroll.size.y + 0.5, "home needs scrolling at %s (%d > %d)" % [sz, y, menu._scroll.size.y])
		menu.free()
	tree.root.size = Vector2i(390, 844)

func test_xp_bar_animates_from_last_value() -> void:
	var rm: bool = gs.reduced_motion
	gs.reduced_motion = false
	HomeStyle._xp_shown = -1.0
	pr.xp = 0
	var menu = await _menu()
	check(is_equal_approx(HomeStyle._xp_shown, pr.level_progress().level), "first show should not animate")
	pr.xp = 10
	menu.show_page("home", false)
	check(HomeStyle._xp_shown < 1.01, "bar jumped instead of animating")
	await tree.create_timer(0.9).timeout
	var lp: Dictionary = pr.level_progress()
	check(absf(HomeStyle._xp_shown - (lp.level + float(lp.into) / lp.need)) < 0.01, "bar did not reach the real value")
	pr.add_xp(200)  # level-up while home stays open
	await tree.create_timer(0.9).timeout
	lp = pr.level_progress()
	check(absf(HomeStyle._xp_shown - (lp.level + float(lp.into) / lp.need)) < 0.01, "bar is stale after XP on the open page")
	menu.free()
	check(pr.xp_changed.get_connections().is_empty(), "XP bar connection leaks")
	gs.reduced_motion = rm
