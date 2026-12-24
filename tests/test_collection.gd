## Collection album: every category and object, real progress, locked tiles keep their secret,
## selection, saved discoveries, remembered scroll, fixed bars and layout on several sizes.
extends "res://tests/test_case.gd"

func _open(finds := []) -> Control:
	pr.discovered = {}
	for f in finds:
		pr.discover(f[0], f[1])
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	pr.pending_level_ups.clear()
	menu.show_page("collection", false)
	await wait_frames(4)
	return menu

func _tiles(menu) -> Array:
	return menu._page.find_children("*", "Button", true, false).filter(func(b): return ", Lv " in b.accessibility_name)

func _tips(menu) -> Array:
	return menu._page.find_children("*", "Control", true, false).map(func(c): return c.tooltip_text)

func test_every_category_and_object_is_listed() -> void:
	var menu = await _open()
	check(_tiles(menu).size() == Themes.all_ids().size(), "tiles %d, objects %d" % [_tiles(menu).size(), Themes.all_ids().size()])
	var order := CollectionPage.order()
	check(order.size() == Themes.ORDER.size() and Themes.ORDER.all(func(t): return t in order), "a category is missing")
	for id in Themes.ORDER:
		check(CollectionPage.LOOK.has(id), id + " has no look of its own")
	menu.free()

func test_progress_is_real() -> void:
	var finds := [["fruit", 1], ["fruit", 2], ["fruit", 3], ["fruit", 4]]
	for l in range(1, OrbData.MAX_LEVEL + 1):
		finds.append(["drink", l])
	var menu = await _open(finds)
	var tips := _tips(menu)
	for want in ["11 / 35 discovered", "Fruit Merge 57%", "Drink Merge 100%", "Classic 0%"]:
		check(want in tips, "missing '%s'" % want)
	check(_tiles(menu).filter(func(b): return not b.disabled).size() == 11, "wrong number of open tiles")
	menu.free()
	pr.load_progress()  # a restart reads the same discoveries back
	check(pr.theme_progress("fruit").found == 4 and pr.theme_progress("drink").found == 7, "discoveries not saved")

func test_locked_tiles_keep_the_secret_and_ignore_taps() -> void:
	var menu = await _open([["fruit", 1]])
	var open: Array = _tiles(menu).filter(func(b): return not b.disabled)
	check(open.size() == 1 and open[0].accessibility_name == "Strawberry, Lv 1", "open tile wrong")
	for b in _tiles(menu):
		if b.disabled:
			check(b.accessibility_name.begins_with("Locked, "), "locked tile gives away " + b.accessibility_name)
			check(not b.toggle_mode, "locked tile can be selected")
	open[0].button_pressed = true
	check(menu.current_page == "collection" and pr.discovered.size() == 1, "selecting changed the collection")
	menu.free()

func test_scroll_position_is_remembered() -> void:
	var menu = await _open()
	menu._scroll.scroll_vertical = 500
	menu.show_page("settings", false)
	await wait_frames(3)
	check(menu._scroll.scroll_vertical == 0, "other page starts scrolled")
	menu.show_page("collection", false)
	await wait_frames(4)
	check(menu._scroll.scroll_vertical == 500, "collection reopened at %d" % menu._scroll.scroll_vertical)
	menu.free()

func test_new_finds_animate_the_bar() -> void:
	gs.reduced_motion = false
	CollectionPage._shown = -1.0
	var menu = await _open([["fruit", 1]])
	check(is_equal_approx(CollectionPage._shown, 1.0 / 35), "first show should not animate")
	pr.discover("fruit", 2)
	menu.show_page("collection", false)
	check(CollectionPage._shown < 1.5 / 35, "bar jumped")
	await tree.create_timer(1.0).timeout
	check(absf(CollectionPage._shown - 2.0 / 35) < 0.001, "bar did not reach the real value")
	menu.free()

func test_layout_and_fixed_bars() -> void:
	for lang in ["tr", "en"]:
		L.apply(lang)
		for sz in [Vector2i(320, 568), Vector2i(390, 844), Vector2i(412, 1000), Vector2i(768, 1024)]:
			tree.root.size = sz
			var menu = await _open([["drink", 7]])
			check(menu._page.get_combined_minimum_size().x <= menu._scroll.size.x + 0.5, "wider than the screen at %s" % sz)
			var top: float = menu._top.global_position.y
			var nav: float = menu._nav.global_position.y
			menu._scroll.scroll_vertical = 100000
			await wait_frames(3)
			check(menu._scroll.scroll_vertical > 0, "does not scroll at %s" % sz)
			check(menu._top.global_position.y == top and menu._nav.global_position.y == nav, "a fixed bar moved")
			var last: Control = menu._page.get_child(menu._page.get_child_count() - 1)
			check(last.get_global_rect().end.y <= nav + 0.5, "last card hidden behind the nav at %s" % sz)
			for b in menu._page.find_children("*", "DrawButton", true, false):
				check(b.size.x >= 48 and b.size.y >= 48, "tile too small at %s: %s" % [sz, b.size])
			menu.free()
	tree.root.size = Vector2i(390, 844)
	L.apply("en")
