## Phase 5 tests: multi-theme objects, merge engine rules, collection book, theme saves.
extends "res://tests/test_case.gd"

const JAR_X := 270.0

func _pair(level: int, ta: String, tb: String, y := 700.0) -> Array:
	var a = main._spawn(level, Vector2(JAR_X - 20, y), "", ta)
	var b = main._spawn(level, Vector2(JAR_X + 20, y), "", tb)
	return [a, b]

func test_every_theme_object_defined() -> void:
	for t in Themes.ORDER:
		for l in range(1, OrbData.MAX_LEVEL + 1):
			var o := Themes.object(t, l)
			check(o.id == "%s_%d" % [t, l] and o.name != "" and o.level == l, "bad def %s %d" % [t, l])
			check(o.radius == OrbData.get_level(l).radius, "theme changed physics radius %s %d" % [t, l])
			if t != Themes.DEFAULT:
				check(Themes.texture(t, l) != null, "missing sprite %s" % o.id)
		if t != Themes.DEFAULT:
			check(Themes.particle_texture(t) != null, "missing particle for " + t)
			check(Audio._streams.has(Themes.info(t).sound), "missing sound for " + t)

func test_object_progression() -> void:
	check(Themes.next_object("fruit", 1).name == "Grapes", "strawberry should become grapes")
	check(Themes.next_object("sweet", 6).name == "Mega Cake", "cake should become mega cake")
	check(Themes.next_object("animal", 7).is_empty(), "top level has no next object")

func test_same_theme_merge() -> void:
	await new_game()
	main.theme = "fruit"
	var p := _pair(2, "fruit", "fruit")
	await wait_physics(60)
	var left := main.get_node("Orbs").get_children().filter(func(o): return not o.freeze and not o.is_queued_for_deletion())
	check(left.size() == 1 and left[0].level == 3 and left[0].theme == "fruit", "fruit pair did not become one Orange")

func test_different_themes_never_merge() -> void:
	var p := _pair(2, "fruit", "drink")
	check(not Orb.can_merge(p[0], p[1]), "can_merge allowed different themes")
	var r = main._spawn(1, Vector2(JAR_X, 600), "rainbow", "sweet")
	check(not Orb.can_merge(r, p[0]), "rainbow crossed themes")
	await wait_physics(60)
	check(free_orbs().count(2) >= 2, "different-theme objects merged")

func test_collection_discovery_and_persist() -> void:
	var first := Progress.discover("animal", 4)
	var again := Progress.discover("animal", 4)
	check(first and not again, "discovery not reported exactly once")
	pr.load_progress()
	check(Progress.is_discovered("animal", 4), "discovery not saved")
	var prog := Progress.theme_progress("animal")
	check(prog.found == 1 and prog.percent == 14, "bad theme progress %s" % prog)

func test_merge_discovers_next_object() -> void:
	await new_game()
	main.theme = "sweet"
	var a = main._spawn(3, Vector2(JAR_X, 700), "", "sweet")
	var b = main._spawn(3, Vector2(JAR_X, 700), "", "sweet")
	main._merge(a, b)
	check(Progress.is_discovered("sweet", 4), "merging did not discover the Cupcake")

func test_theme_switching() -> void:
	gs.theme_id = "drink"
	await new_game()
	check(main.theme == "drink" and main.slingshot.orb.theme == "drink", "new game ignored the theme")
	check(Progress.is_discovered("drink", main.slingshot.orb.level), "loaded object not discovered")
	gs.save_stats()
	gs.theme_id = Themes.DEFAULT
	gs.load_stats()
	check(gs.theme_id == "drink", "theme not saved")
	gs.theme_id = Themes.DEFAULT
	await new_game()
	check(main.slingshot.orb.theme == Themes.DEFAULT, "classic not restored")

func test_old_saves_default_to_classic() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best", 77)
	cfg.set_value("settings", "theme", "made_up_theme")
	cfg.save(gs.save_path)
	gs.load_stats()
	check(gs.theme_id == Themes.DEFAULT and gs.bests.classic == 77, "bad theme in save not reset")
	var pc := ConfigFile.new()
	pc.set_value("wallet", "coins", 12)
	pc.set_value("collection", "discovered", ["fruit_1", "nope_9", 5])
	pc.save(pr.save_path)
	pr.load_progress()
	check(pr.coins == 12 and pr.discovered.keys() == ["fruit_1"], "collection load not validated")

func test_specials_work_in_themes() -> void:
	gs.theme_id = "animal"
	await new_game()
	var a = main._spawn(2, Vector2(JAR_X, 700), "bonus")
	var b = main._spawn(2, Vector2(JAR_X, 700))
	var before: int = gs.score
	main._merge(a, b)
	check(gs.score - before == OrbData.get_level(3).points + OrbData.SPECIALS.bonus.bonus, "bonus scoring changed by theme")
	gs.theme_id = Themes.DEFAULT

func test_theme_pages_build() -> void:
	main.free()
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	menu.show_page("themes")
	await tree.process_frame
	check(menu._page.get_child_count() > Themes.ORDER.size(), "themes page empty")
	menu.show_page("collection")
	await tree.process_frame
	check(menu._page.get_child_count() > Themes.ORDER.size(), "collection page empty")
	menu.free()
	await new_game()

## A drag on the menu scrolls the page and does not press the button under the finger.
## Events are sent like Godot's touch->mouse emulation does: mouse event first, then the touch.
func _send(touch: InputEvent, mouse: InputEvent) -> void:
	# push_input takes window pixels; the headless window is tiny and stretched.
	var xf := tree.root.get_final_transform()
	for e in [mouse, touch]:
		e.position = xf * e.position
		if "relative" in e:
			e.relative = xf.basis_xform(e.relative)
		tree.root.push_input(e)

func test_menu_drag_scrolls_without_clicking() -> void:
	main.free()
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	menu.show_page("collection")
	await wait_frames(3)
	var clicks := [0]
	for b in menu._page.find_children("*", "BaseButton", true, false):
		b.pressed.connect(func(): clicks[0] += 1)
	var p := Vector2(195, 400)
	var t := InputEventScreenTouch.new()
	t.pressed = true
	t.position = p
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.pressed = true
	m.position = p
	_send(t, m)
	for i in 10:
		p -= Vector2(0, 20)
		var d := InputEventScreenDrag.new()
		d.position = p
		d.relative = Vector2(0, -20)
		var mm := InputEventMouseMotion.new()
		mm.position = p
		mm.relative = d.relative
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		_send(d, mm)
		await tree.process_frame
	var tu := InputEventScreenTouch.new()
	tu.position = p
	var mu := InputEventMouseButton.new()
	mu.button_index = MOUSE_BUTTON_LEFT
	mu.position = p
	_send(tu, mu)
	await wait_frames(3)
	check(menu._scroll.scroll_vertical > 100, "drag did not scroll (%d)" % menu._scroll.scroll_vertical)
	check(clicks[0] == 0, "drag clicked a button")
	# A plain tap still works.
	menu.show_page("home")
	await wait_frames(3)
	var play: Button = menu._page.find_children("*", "Button", true, false).filter(func(b): return b.tooltip_text == "Play")[0]
	var c := play.get_global_rect().get_center()
	var tapped := [false]
	play.pressed.disconnect(play.pressed.get_connections()[0].callable)
	play.pressed.connect(func(): tapped[0] = true)
	var t2 := InputEventScreenTouch.new()
	t2.pressed = true
	t2.position = c
	var m2 := InputEventMouseButton.new()
	m2.button_index = MOUSE_BUTTON_LEFT
	m2.pressed = true
	m2.position = c
	_send(t2, m2)
	var t3 := InputEventScreenTouch.new()
	t3.position = c
	var m3 := InputEventMouseButton.new()
	m3.button_index = MOUSE_BUTTON_LEFT
	m3.position = c
	_send(t3, m3)
	await tree.process_frame
	check(tapped[0], "tap no longer presses buttons")
	menu.free()
	await new_game()
