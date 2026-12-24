## Adventure map: every world and level is there, node states and numbers come from Progress,
## locked levels cannot start, the camera finds the current level and comes back to where the
## player was, controls stay fixed and nothing overlaps on several screen sizes.
extends "res://tests/test_case.gd"

func _progress(cleared: int) -> void:
	pr.levels = {}
	for n in range(1, cleared + 1):
		pr.levels[Levels.id_for(n)] = {"stars": 1 + n % 3, "score": 100}
	pr.unlocked = mini(cleared + 1, Levels.COUNT)

func _open(cleared: int, world := -1) -> Control:
	_progress(cleared)
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	pr.pending_level_ups.clear()
	menu._close_popup()
	menu._campaign_world = world
	menu.show_page("campaign", false)
	await wait_frames(5)
	return menu

func _map(menu) -> MapWorld:
	return menu._page.find_children("*", "MapWorld", true, false)[0]

func _named(root: Node, text: String) -> Array:
	return root.find_children("*", "Button", true, false).filter(func(b): return b.accessibility_name == text)

func _at_bottom(menu) -> bool:
	return menu._scroll.scroll_vertical >= _map(menu).size.y - menu._scroll.size.y - 1

func test_first_level_is_at_the_bottom() -> void:
	var menu = await _open(5)
	var b := _map(menu)._buttons
	for i in range(1, b.size()):
		check(b[i].position.y < b[i - 1].position.y, "level %d is not above level %d" % [i + 1, i])
	menu.free()

func test_every_world_lists_its_levels() -> void:
	for w in Levels.WORLDS.size():
		var menu = await _open(25, w)
		var m := _map(menu)
		check(m._buttons.size() == Levels.PER_WORLD, "world %d has %d nodes" % [w, m._buttons.size()])
		for i in m._buttons.size():
			var n := w * Levels.PER_WORLD + i + 1
			check(m._buttons[i].disabled == not pr.is_unlocked(n), "level %d lock state wrong" % n)
		check(menu._sub.find_children("*", "Button", true, false).size() == Levels.WORLDS.size() + 1, "world cards missing")
		var prog: Dictionary = pr.world_progress(w)
		var want := "%d / %d levels, ★ %d / %d" % [prog.done, Levels.PER_WORLD, prog.stars, Levels.PER_WORLD * 3]
		check(menu._sub.find_children("*", "Control", true, false).any(func(c): return c.tooltip_text.ends_with(want)), "panel does not show " + want)
		menu.free()

func test_play_button_follows_progress() -> void:
	for cleared in [0, 19, 20, 46]:
		var menu = await _open(cleared)
		var n: int = cleared + 1
		check(menu._campaign_world == cleared / Levels.PER_WORLD, "opened world %d after %d levels" % [menu._campaign_world, cleared])
		check(_named(menu._dock, "Play Level %d" % n).size() == 1, "no play button for level %d" % n)
		check(_map(menu).current_button.tooltip_text == "Level %d" % n, "wrong level highlighted")
		menu.free()
	var menu = await _open(Levels.COUNT)
	check(menu._dock.find_children("*", "Button", true, false).is_empty(), "play button with nothing left to beat")
	check(_map(menu).current_button == null, "a finished level is marked as next")
	menu.free()

func test_locked_world_names_its_condition_and_cannot_start() -> void:
	var menu = await _open(5, 2)
	check(menu._dock.find_children("*", "Button", true, false).is_empty(), "locked world offers play")
	check(menu._dock.find_children("*", "Label", true, false).any(func(l): return "40" in l.text), "unlock level not named")
	check(_map(menu)._buttons.all(func(b): return b.disabled), "locked world has an open level")
	menu.free()

func test_open_level_shows_its_popup() -> void:
	var menu = await _open(5)
	_map(menu)._buttons[2].pressed.emit()
	check(is_instance_valid(menu._popup), "no level popup")
	menu._show_map_info()
	check(is_instance_valid(menu._popup), "no info popup")
	menu.free()

func test_camera_shows_current_level_in_every_world() -> void:
	for cleared in [0, 7, 19, 33, 50, 71, 99]:
		var menu = await _open(cleared)
		var b := _map(menu).current_button
		var y := b.get_global_rect().get_center().y
		var view: Rect2 = menu._scroll.get_global_rect()
		check(y > view.position.y + 40 and y < menu._dock.get_global_rect().position.y - 20, "level %d hidden at y %d" % [cleared + 1, y])
		menu.free()

func test_switching_worlds() -> void:
	var menu = await _open(30)
	menu._pick_world(0)
	await wait_frames(5)
	check(_map(menu).world == 0 and _at_bottom(menu), "finished world should open at its start")
	menu._pick_world(1)
	await wait_frames(5)
	check(_map(menu).world == 1 and not _at_bottom(menu), "current world not centered again")
	check(menu._sub.get_child_count() == 2 and menu._dock.get_child_count() == 1, "old controls left behind")
	menu.free()

func test_returning_from_a_level() -> void:
	var script = load("res://scripts/menu.gd")
	_progress(30)
	script._map_return = {"world": 0, "y": 640, "unlocked": 31}  # replayed an old level
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	menu._close_popup()
	menu.show_page("campaign", false)
	await wait_frames(5)
	check(menu._campaign_world == 0 and menu._scroll.scroll_vertical == 640, "did not return to the played level")
	menu.free()
	gs.reduced_motion = false
	script._map_return = {"world": 1, "y": 600, "unlocked": 30}  # just won level 30
	menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	menu._close_popup()
	menu.show_page("campaign", false)
	await wait_frames(4)
	check(absi(menu._scroll.scroll_vertical - 600) < 60, "camera jumped to %d" % menu._scroll.scroll_vertical)
	await tree.create_timer(1.1).timeout
	var m := _map(menu)
	var target: float = m.current_button.position.y + MapWorld.NODE / 2 - menu._scroll.size.y * 0.5
	check(absf(menu._scroll.scroll_vertical - target) < 3, "camera did not reach the new level")
	check(script._map_return.is_empty(), "old position kept")
	menu.free()

func test_road_and_nodes_fit_every_screen() -> void:
	for lang in ["tr", "en"]:
		L.apply(lang)
		for sz in [Vector2i(320, 568), Vector2i(390, 844), Vector2i(412, 1000), Vector2i(768, 1024)]:
			tree.root.size = sz
			for w in 2:  # normal and mirrored layout
				var menu = await _open(Levels.COUNT - 1, w)
				var m := _map(menu)
				var full := Rect2(Vector2.ZERO, m.size)
				check(is_equal_approx(m.size.x, menu.size.x), "map does not reach the edges at %s" % sz)
				for i in m._buttons.size():
					var r := Rect2(m._buttons[i].position, m._buttons[i].size)
					check(full.encloses(r), "node %d outside at %s" % [i, sz])
					check(i == 0 or not r.intersects(Rect2(m._buttons[i - 1].position, m._buttons[i - 1].size)), "nodes overlap at %s" % sz)
				var road := Array(m._path).filter(func(p): return p.y < m._centers[0].y and p.y > m._centers[-1].y)
				check(road.all(func(p): return p.x > 24 and p.x < m.size.x - 24), "road leaves the screen at %s" % sz)
				check(m._centers.all(func(c): return road.any(func(p): return p.distance_to(c) < 20) or c in [m._centers[0], m._centers[-1]]), "road misses a node")
				var top: float = menu._top.global_position.y
				menu._scroll.scroll_vertical = 100000
				await wait_frames(2)
				check(menu._top.global_position.y == top, "title moved")
				check(m._buttons[0].get_global_rect().end.y + 14 <= menu._dock.get_global_rect().position.y, "first level under the play button at %s" % sz)
				check(menu._top.get_global_rect().end.y <= menu._sub.global_position.y and menu._sub.get_global_rect().end.y <= menu._scroll.global_position.y + 0.5, "controls overlap at %s" % sz)
				check(menu._sub.get_combined_minimum_size().x <= menu._sub.size.x + 0.5 and menu._sub.get_global_rect().end.x <= menu.size.x, "controls too wide at %s" % sz)
				menu.free()
	tree.root.size = Vector2i(390, 844)
	L.apply("en")

func test_other_pages_keep_their_layout() -> void:
	var menu = await _open(3)
	menu.show_page("missions", false)
	await wait_frames(3)
	check(menu._scroll.offset_left == 0 and menu._scroll.offset_bottom == 0, "map margins stayed")
	check(not menu._sub.visible and not menu._dock.visible and not menu._map_bg.visible and menu._nav.visible, "map controls stayed")
	check((menu._scroll.get_parent() as Control).clip_contents, "clipping stayed off")
	menu.free()
