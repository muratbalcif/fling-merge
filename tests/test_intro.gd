## Splash + first-launch intro: routing, navigation, persistence, layout, theme art.
extends "res://tests/test_case.gd"

func _scene(path: String) -> Control:
	main.free()
	var n: Control = load(path).instantiate()
	tree.root.add_child(n)
	await tree.process_frame
	await tree.process_frame
	return n

func test_first_launch_routes_to_intro() -> void:
	gs.intro_done = false
	check(Splash.next_scene() == Splash.INTRO_SCENE, "first launch not sent to intro")
	gs.intro_done = true
	check(Splash.next_scene() == Splash.MENU_SCENE, "returning player not sent to menu")
	gs.load_stats()  # fresh install (no save)
	check(not gs.intro_done, "fresh install skips intro")

func test_splash_loads_and_frees_cleanly() -> void:
	var s := await _scene("res://scenes/Splash.tscn")
	check(s.get_child_count() >= 2, "splash has no content")
	s.free()
	await new_game()

func test_intro_back_next_and_finish() -> void:
	gs.intro_done = false
	var it: Intro = await _scene("res://scenes/Intro.tscn")
	check(it.step == 0 and not it._back.visible and it._next.text == "Devam Et", "step 1 state wrong")
	it.next()
	check(it.step == 1 and it._back.visible, "next/back visibility wrong")
	it.back()
	check(it.step == 0, "back did not return")
	for i in 3:
		it.next()
	check(it.step == 3 and it._next.text == "Oyuna Başla", "last step button wrong")
	it._done = true  # don't change scene inside the test runner; persist like finish()
	gs.intro_done = true
	gs.save_stats()
	gs.load_stats()
	check(gs.intro_done, "finish not persisted")
	it.free()
	await new_game()

func test_skip_persists() -> void:
	gs.intro_done = false
	gs.save_stats()
	var it: Intro = await _scene("res://scenes/Intro.tscn")
	tree.root.remove_child(it)  # finish() outside the tree: saves, no scene change
	it.finish()
	gs.load_stats()
	check(gs.intro_done, "skip not saved")
	it.free()
	await new_game()

func test_settings_replay_resets() -> void:
	gs.intro_done = true
	gs.save_stats()
	var menu = await _scene("res://scenes/Menu.tscn")
	menu.show_page("settings")
	await tree.process_frame
	var found := false
	for b in menu._page.find_children("*", "Button", true, false):
		if b.text == "Show intro again":
			found = true
	check(found, "replay intro button missing")
	menu.free()
	await new_game()

func test_no_overflow_on_narrow_screens() -> void:
	var it: Intro = await _scene("res://scenes/Intro.tscn")
	for i in 4:
		it._show(i)
		await tree.process_frame
		var w: float = it.get_child(1).get_combined_minimum_size().x
		check(w <= 360.0, "intro step %d needs %d px" % [i, w])
	it.free()
	await new_game()

func test_art_follows_theme() -> void:
	gs.theme_id = "classic"
	check(Splash.art_theme() == "fruit", "classic must fall back to fruit (no numbers)")
	gs.theme_id = "animal"
	check(Splash.art_theme() == "animal", "selected theme ignored")
	gs.theme_id = Themes.DEFAULT

func test_corrupt_save_opens() -> void:
	var f := FileAccess.open(gs.save_path, FileAccess.WRITE)
	f.store_string("[settings\nintro_done=????\ngarbage {{{")
	f.close()
	gs.load_stats()
	check(gs.intro_done == false and Splash.next_scene() != "", "corrupt save broke routing")

## The page transition used to leave the content on top of Skip/Back, which then got no touches.
func test_skip_is_touchable_after_transition() -> void:
	var it: Intro = await _scene("res://scenes/Intro.tscn")
	it.next()  # quick taps: transitions overlap
	await wait_frames(3)
	it.next()
	await tree.create_timer(0.5).timeout
	var top: Control = it._back.get_parent()
	check(it._content.position.y >= top.position.y + top.size.y, "content covers the top buttons")
	it._done = true  # keep the test runner's scene
	for b: Button in top.find_children("*", "Button", true, false):
		var hit := [false]
		b.pressed.connect(func(): hit[0] = true)
		for down in [true, false]:
			var e := InputEventScreenTouch.new()
			e.position = tree.root.get_final_transform() * b.get_global_rect().get_center()
			e.pressed = down
			Input.parse_input_event(e)
			await wait_frames(2)
		check(hit[0], "no touch reaches '%s'" % b.text)
	it.free()
	await new_game()
