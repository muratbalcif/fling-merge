## Profile: XP/level math, once-only XP, level-up rewards, old-save backfill, name and
## profile cosmetics persistence, locked items, page build + navigation, screen sizes.
extends "res://tests/test_case.gd"

func _menu() -> Control:
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	await wait_frames(3)
	return menu

func test_level_math() -> void:
	check(Progress.xp_for_next(1) == ProgressData.LEVEL_XP_BASE, "level 1 cost")
	check(Progress.xp_for_next(3) == ProgressData.LEVEL_XP_BASE + 2 * ProgressData.LEVEL_XP_STEP, "level 3 cost")
	check(Progress.level_for_xp(0) == 1, "0 xp is level 1")
	var to3 := Progress.xp_for_next(1) + Progress.xp_for_next(2)
	check(Progress.level_for_xp(to3 - 1) == 2 and Progress.level_for_xp(to3) == 3, "level thresholds")
	pr.xp = to3 + 7
	var lp: Dictionary = pr.level_progress()
	check(lp.level == 3 and lp.into == 7 and lp.need == Progress.xp_for_next(3), "progress %s" % lp)
	check(Progress.game_xp(0) == ProgressData.XP.game and Progress.game_xp(10 ** 9) == ProgressData.XP.game_cap, "game xp")

func test_xp_once_per_event_and_level_up_pays_once() -> void:
	pr.xp = 0
	var coins: int = pr.coins
	check(pr.add_xp(50, "test:a") == 0 and pr.xp == 50, "first grant")
	check(pr.add_xp(50, "test:a") == 0 and pr.xp == 50, "same event paid twice")
	var ups := []
	pr.level_up.connect(func(l, _r): ups.append(l))
	check(pr.add_xp(60, "test:b") == 1, "no level up at 110 xp")
	check(ups == [2] and pr.pending_level_ups.has(2), "level_up not emitted/queued")
	check(pr.coins == coins + int(Progress.level_reward(2).coins), "level reward not paid")
	pr.xp = 0
	pr.add_xp(200)  # back to level 2 again: reward id already claimed
	check(pr.coins == coins + int(Progress.level_reward(2).coins), "level reward paid twice")

func test_real_events_grant_xp() -> void:
	pr.xp = 0
	pr.complete_level("L001", 2, 100)
	var want: int = ProgressData.XP.level + 2 * ProgressData.XP.star
	check(pr.xp >= want, "level clear xp %d < %d" % [pr.xp, want])
	var x: int = pr.xp
	pr.complete_level("L001", 2, 100)  # replay, nothing new
	check(pr.xp == x, "replay granted xp")
	pr.record_game(500)
	check(pr.xp == x + Progress.game_xp(500), "game xp")

func test_old_save_backfills_xp_once() -> void:
	pr.complete_level("L001", 3, 100)
	pr.discover("fruit", 1)
	var cfg := ConfigFile.new()
	cfg.load(pr.save_path)
	cfg.erase_section("profile")  # save from before profiles existed
	var keep: Array = cfg.get_value("wallet", "claimed").filter(func(k): return not str(k).begins_with("xp:") and not str(k).begins_with("player_level:"))
	cfg.set_value("wallet", "claimed", keep)
	cfg.save(pr.save_path)
	pr.load_progress()
	var want: int = ProgressData.XP.level + 3 * ProgressData.XP.star + ProgressData.XP.discover
	check(pr.xp >= want, "backfill xp %d < %d" % [pr.xp, want])
	check(pr.levels.has("L001") and pr.discovered.has("fruit_1"), "old progress lost %s %s" % [pr.levels.keys(), pr.discovered.keys()])
	var x: int = pr.xp
	pr.complete_level("L001", 3, 100)
	check(pr.xp == x, "backfilled event paid again")
	pr.load_progress()
	check(pr.xp == x, "xp not persisted after backfill")

func test_missing_or_bad_profile_values() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "xp", "lots")
	cfg.set_value("profile", "name", 42)
	cfg.set_value("cosmetics", "selected", {"avatar": "avatar_fox", "frame": "nope"})
	cfg.save(pr.save_path)
	pr.load_progress()
	check(pr.xp == 0 and pr.player_name == "Player", "bad values not defaulted")
	check(Cosmetics.selected("avatar") == "avatar_default", "locked avatar loaded as selected")
	check(Cosmetics.selected("frame") == "frame_none", "unknown frame loaded")

func test_name_and_cosmetics_persist() -> void:
	check(not pr.set_player_name("   "), "blank name accepted")
	check(pr.set_player_name("  Murat The Merger Extra  ") and pr.player_name.length() <= 16, "name not trimmed")
	check(not pr.select_cosmetic("frame_gold"), "locked frame selectable")
	check(not pr.select_cosmetic("avatar_orange"), "locked avatar selectable")
	pr.discover("fruit", 3)
	check(pr.is_owned("avatar_orange"), "discover unlock missing")
	pr.add_xp(Progress.xp_for_next(1) + Progress.xp_for_next(2))
	check(pr.is_owned("frame_mint"), "level unlock missing")
	check(pr.select_cosmetic("avatar_orange") and pr.select_cosmetic("frame_mint"), "select failed")
	var name: String = pr.player_name
	pr.load_progress()
	check(pr.player_name == name and Cosmetics.selected("avatar") == "avatar_orange" \
			and Cosmetics.selected("frame") == "frame_mint", "profile not kept after reload")

func test_profile_page_builds_and_navigates() -> void:
	var menu = await _menu()
	menu.show_page("profile")
	await wait_frames(2)
	var labels: Array = menu.find_children("*", "Label", true, false).map(func(l): return l.text)  # title lives in the fixed toolbar
	for want in ["PROFILE", "Statistics", "Game Modes", "Collection", "Customize Profile"]:
		check(labels.any(func(t): return want in t), "profile missing " + want)
	check(labels.any(func(t): return t == "Not played yet"), "unplayed mode not marked honestly")
	var buttons: Array = menu._page.find_children("*", "Button", true, false)
	var awards = buttons.filter(func(b): return b.text == "All Awards")[0]
	awards.pressed.emit()
	check(menu.current_page == "achievements", "All Awards did not navigate")
	menu.show_page("profile")
	await tree.process_frame
	menu._page.find_children("*", "Button", true, false).filter(func(b): return b.text == "Open Collection")[0].pressed.emit()
	check(menu.current_page == "collection", "Open Collection did not navigate")
	menu.show_page("profile")
	await tree.process_frame
	var locked = menu._page.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("item", "") == "frame_gold")[0]
	check(locked.disabled, "locked frame button enabled")
	menu.free()

func test_level_up_celebrated_in_menu() -> void:
	pr.pending_level_ups = [2, 3]
	var menu = await _menu()
	check(is_instance_valid(menu._popup), "level-up modal not shown")
	check(pr.pending_level_ups.is_empty(), "level-ups not consumed")
	menu.free()

func test_profile_fits_screens() -> void:
	for sz in [Vector2i(390, 844), Vector2i(320, 568), Vector2i(430, 932)]:
		tree.root.size = sz
		var menu = await _menu()
		menu.show_page("profile")
		await wait_frames(2)
		check(menu._page.get_combined_minimum_size().x <= menu._scroll.size.x + 0.5,
				"profile wider than screen at %s" % sz)
		menu.free()
	tree.root.size = Vector2i(390, 844)
