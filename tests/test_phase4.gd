## Phase 4 tests: theme, settings, onboarding, effects cleanup, menus, end-screen buttons.
extends "res://tests/test_case.gd"

func _onboarding() -> Node:
	for c in main.get_children():
		if c is Onboarding:
			return c
	return null

func _touch(pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)

func test_theme_built() -> void:
	var th := Design.theme()
	for v in ["PrimaryButton", "GoldButton", "ModalPanel", "CardPanel", "TitleLabel"]:
		check(th.get_type_variation_base(v) != &"", "missing variation " + v)
	check(tree.root.theme != null, "UX did not apply the theme")

func test_settings_persist() -> void:
	gs.haptics = false
	gs.reduced_motion = true
	gs.onboarding_done = true
	gs.save_stats()
	gs.haptics = true
	gs.reduced_motion = false
	gs.load_stats()
	check(not gs.haptics and gs.reduced_motion and gs.onboarding_done, "settings not persisted")
	gs.reduced_motion = false

func test_onboarding_first_time_and_never_again() -> void:
	check(_onboarding() == null, "tutorial shown to a returning player")
	gs.onboarding_done = false
	await new_game()
	var ob = _onboarding()
	check(ob != null, "tutorial missing for a first-time player")
	if ob == null:
		return
	check(is_equal_approx(main.slingshot.orb.pop, 1.0), "orb invisible behind the tutorial")
	# Real touches on the slingshot and the Pause button must not reach the game.
	var sling: Vector2 = main.slingshot.get_global_transform_with_canvas() * main.slingshot._anchor
	for p in [[sling, sling + Vector2(-60, 60)], [main.ui._pause_btn.get_global_rect().get_center()]]:
		_touch(p[0], true)
		var drag := InputEventScreenDrag.new()
		drag.position = p[-1]
		Input.parse_input_event(drag)
		await wait_frames(2)
		_touch(p[-1], false)
		await wait_frames(2)
	check(main.slingshot.orb != null and not main.slingshot.dragging and free_orbs().is_empty(), "played under the tutorial")
	check(not main.ui.is_paused_visible() and tree.paused and ob.step == 0, "HUD reachable under the tutorial")
	for i in Onboarding.STEPS:
		check(ob._next_btn.visible and ob.can_process(), "card %d has no working button" % i)
		ob._next_btn.pressed.emit()
	check(not tree.paused, "game still paused after the tutorial")
	fling(main.slingshot)
	check(free_orbs().size() == 1, "cannot play after the tutorial")
	await tree.process_frame
	check(gs.onboarding_done and not is_instance_valid(ob), "tutorial not finished")
	gs.load_stats()
	check(gs.onboarding_done, "onboarding flag not saved")
	await new_game()
	check(_onboarding() == null, "tutorial shown again")

func test_onboarding_skip() -> void:
	gs.onboarding_done = false
	await new_game("campaign", Levels.id_for(1))
	var ob = _onboarding()
	check(ob != null, "tutorial missing in campaign")
	if ob:
		ob.finish()
		check(gs.onboarding_done and not tree.paused, "skip not saved or game still paused")
	gs.onboarding_done = false
	await new_game("time_attack")
	check(_onboarding() == null, "tutorial shown in time attack")

func test_effects_pool_and_cleanup() -> void:
	var fx: Effects = main.effects
	for i in 30:
		fx.burst(Vector2(200, 400), Color.RED, true)
		fx.float_text(Vector2(200, 400), "+10")
	check(fx.get_children().filter(func(c): return c is CPUParticles2D).size() == Effects.POOL_SIZE, "particle pool grew")
	check(fx._texts.size() <= Effects.MAX_TEXTS, "float texts not capped")
	await tree.create_timer(1.0).timeout
	check(fx._texts.is_empty(), "float texts not cleaned up")

func test_merge_triggers_feedback() -> void:
	var fx: Effects = main.effects
	var a = main._spawn(4, Vector2(270, 700))
	var b = main._spawn(4, Vector2(270, 700))
	main._merge(a, b)
	check(fx._texts.size() >= 2, "no float text / praise on level 5 merge")
	check(fx._shake > 0.0, "no shake on high merge")

func test_shake_respects_reduced_motion() -> void:
	gs.reduced_motion = true
	main.effects.shake(10)
	check(main.effects._shake == 0.0, "shake with reduced motion")
	gs.reduced_motion = false
	main.effects.shake(100)
	check(main.effects._shake <= Effects.SHAKE_MAX, "shake not capped")

func test_danger_indicator() -> void:
	var o = main._spawn(1, Vector2(270, main.jar.danger_y() - 20))
	o.landed = true
	o.gravity_scale = 0.0
	o.freeze = true  # frozen orbs don't count; unfreeze to count
	o.freeze = false
	await wait_physics(3)
	check(main.jar.danger > 0.0 and main.ui._danger_chip.visible, "danger not shown")

func test_all_menu_pages_build() -> void:
	main.free()
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	for p in menu.PAGES:
		menu.show_page(p)
		await tree.process_frame
		check(menu.current_page == p and menu._page.get_child_count() > 0, "page %s empty" % p)
	menu.show_page("campaign")
	await wait_frames(3)
	menu._show_level_popup(1)
	check(is_instance_valid(menu._popup), "level popup missing")
	menu.free()
	await new_game()

func test_end_screen_buttons_wired() -> void:
	await new_game("campaign", Levels.id_for(1))
	main.end_game("LEVEL COMPLETE!", true)
	await tree.process_frame
	check(main.ui.is_game_over_visible(), "end screen hidden")
	var buttons: Array = main.ui._end_modal.find_children("*", "BaseButton", true, false)
	check(buttons.size() >= 3, "expected map, retry, next (got %d)" % buttons.size())
	for b: BaseButton in buttons:
		check(b.pressed.get_connections().size() > 0, "button without action: " + b.tooltip_text)
