## One global difficulty: chosen on Game Modes, shown on home, saved, used by the modes that
## follow it, and never overwritten by Adventure levels, which bring their own.
extends "res://tests/test_case.gd"

func _open(page: String) -> Control:
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	pr.pending_level_ups.clear()
	menu._close_popup()
	menu.show_page(page, false)
	await wait_frames(4)
	return menu

func _button(root: Node, start: String) -> Button:
	var found := root.find_children("*", "Button", true, false).filter(func(b): return b.accessibility_name.begins_with(start))
	return found[0] if found.size() == 1 else null

func _pick(menu, name: String) -> void:
	var b := _button(menu._page, name + ",")
	b.button_pressed = true
	b.pressed.emit()

func test_selector_is_first_and_only_one() -> void:
	var menu = await _open("modes")
	check(menu._page.get_child(0).name == "DifficultyPicker", "selector is not right below the toolbar")
	for id in Difficulty.PROFILES:
		var b := _button(menu._page, Difficulty.PROFILES[id].name + ",")
		check(b != null, "option %s missing or doubled" % id)
		check(b.button_pressed == (id == gs.chosen_difficulty), "wrong option selected")
	check(menu._nav.visible, "nav hidden on Game Modes")
	menu.free()

func test_choice_reaches_home_and_survives_restart() -> void:
	var menu = await _open("modes")
	for pick in [["Hard", "hard"], ["Easy", "easy"], ["Normal", "normal"], ["Hard", "hard"]]:
		_pick(menu, pick[0])
		check(gs.chosen_difficulty == pick[1], "%s not chosen" % pick[0])
	menu.show_page("home", false)
	await wait_frames(3)
	var pill := _button(menu._page, "Difficulty: Hard")
	check(pill != null, "home does not show Hard")
	pill.pressed.emit()
	await wait_frames(3)
	check(menu.current_page == "modes" and menu._scroll.scroll_vertical == 0, "pill does not open the selector")
	check(_button(menu._page, "Hard,").button_pressed, "selector lost the choice")
	menu.free()
	gs.load_stats()  # restart
	check(gs.chosen_difficulty == "hard", "choice not saved")

func test_adventure_keeps_its_own_difficulty() -> void:
	gs.choose_difficulty("hard")
	gs.start("campaign", Levels.id_for(1), Levels.get_by_index(1).difficulty)
	check(gs.difficulty == "easy", "level 1 lost its own difficulty")
	check(gs.chosen_difficulty == "hard", "Adventure overwrote the choice")
	gs.save_stats()
	gs.load_stats()
	check(gs.chosen_difficulty == "hard", "saved choice overwritten by a run")

func test_old_and_broken_saves() -> void:
	gs.choose_difficulty("easy")
	var cfg := ConfigFile.new()
	for bad in [null, "extreme", 3]:
		cfg.load(gs.save_path)
		cfg.set_value("settings", "difficulty", bad)  # null removes the key, like an older save
		cfg.save(gs.save_path)
		gs.load_stats()
		check(gs.chosen_difficulty == "normal", "%s read as %s" % [bad, gs.chosen_difficulty])
	gs.choose_difficulty("extreme")
	check(gs.chosen_difficulty == "normal", "unknown difficulty accepted")

func test_rules_are_unchanged() -> void:
	for want in [["easy", 0.8], ["normal", 1.0], ["hard", 1.25]]:
		gs.start("classic", "", want[0])
		gs.reset()
		check(gs.score_mult == want[1] and gs.add_merge(100) == int(100 * want[1]), "score rule changed for " + want[0])
	gs.start("classic")
	gs.reset()

func test_highlight_slides_to_choice() -> void:
	gs.reduced_motion = false
	var menu = await _open("modes")
	var area: Control = menu._page.get_child(0).get_child(0).get_child(1)
	var mark: Control = area.get_child(0)
	check(mark.position.is_equal_approx(_button(menu._page, "Normal,").position), "highlight starts elsewhere")
	_pick(menu, "Hard")
	check(mark.position.x < _button(menu._page, "Hard,").position.x, "highlight jumped")
	await tree.create_timer(0.4).timeout
	check(mark.position.is_equal_approx(_button(menu._page, "Hard,").position), "highlight did not arrive")
	menu.free()

func test_layout_on_all_sizes() -> void:
	for lang in ["tr", "en"]:
		L.apply(lang)
		for sz in [Vector2i(320, 568), Vector2i(390, 844), Vector2i(412, 1000), Vector2i(768, 1024)]:
			tree.root.size = sz
			for games in [0, 40]:  # locked and open modes
				gs.games_played = games
				var menu = await _open("modes")
				check(menu._page.get_combined_minimum_size().x <= menu._scroll.size.x + 0.5, "modes too wide at %s %s" % [sz, lang])
				check(menu._top.get_combined_minimum_size().x <= menu._safe.size.x - 32 + 0.5, "header too wide at %s %s" % [sz, lang])
				var w := []
				for b in menu._page.get_child(0).get_child(0).get_child(1).get_child(1).get_children():
					w.append(b.size.x)
				check(w.max() - w.min() <= 1.0, "options differ in width: %s" % [w])
				var y: float = menu._top.global_position.y
				menu._scroll.scroll_vertical = 100000
				await wait_frames(2)
				check(menu._top.global_position.y == y, "toolbar moved")
				menu.show_page("home", false)
				await wait_frames(3)
				check(menu._page.get_combined_minimum_size().y <= menu._scroll.size.y + 0.5, "home does not fit at %s %s" % [sz, lang])
				menu.free()
	tree.root.size = Vector2i(390, 844)
	L.apply("en")
