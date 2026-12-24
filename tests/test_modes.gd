## Multi-mode system: registry, Fruit Rain, Conveyor, Merge Board, Target Hunt, stats.
extends "res://tests/test_case.gd"

func test_registry_lists_playable_modes() -> void:
	for id in ["classic", "fruit_rain", "conveyor", "board", "target_hunt"]:
		var m := GameModeRegistry.get_mode(id)
		check(not m.is_empty() and ResourceLoader.exists(m.scene), "mode %s missing or no scene" % id)
	check(TargetHunt.count() >= 30, "only %d target hunt levels" % TargetHunt.count())
	for n in range(1, TargetHunt.count() + 1):
		var l := TargetHunt.get_level(n)
		check(l.has("goal") and l.has("moves") and TargetHunt.text(l.goal, "fruit") != "", "bad target level %d" % n)

func test_each_physics_mode_starts_and_ends() -> void:
	for id in ["classic", "fruit_rain", "conveyor"]:
		await new_game(id)
		check(main.mode.id == id, "%s did not start (got %s)" % [id, main.mode.id])
		check((main.controller == null) == (id == "classic"), "%s controller wrong" % id)
		main.end_game("GAME OVER")
		await wait_frames(2)
		check(gs.is_over and gs.mode_stat(id).played == 1, "%s did not end/record" % id)
	await new_game()

func test_fruit_rain_drop() -> void:
	await new_game("fruit_rain")
	await wait_frames(2)
	var dc: DropController = main.controller
	check(dc.orb != null and dc.orb.freeze, "no held fruit")
	var held := dc.orb
	check(dc.drop(30.0), "drop failed")
	check(not held.freeze and dc.orb == null, "fruit not released")
	check(absf(dc.to_local(held.global_position).x - 30.0) < 1.0, "dropped at wrong x")
	check(main.mode.launches == 1, "drop not counted")
	await tree.create_timer(0.6).timeout
	check(dc.orb != null, "next fruit not loaded")
	await new_game()

func test_fruit_rain_level_win() -> void:
	await new_game("fruit_rain", "1")
	var a = main._spawn(1, Vector2(270, 700))
	var b = main._spawn(1, Vector2(270, 700))
	gs.score = FruitRainMode.level_target(1)
	main._merge(a, b)
	check(gs.is_over and gs.end_info.get("next_id") == "2", "level not won")
	check(gs.mode_stat("fruit_rain").level == 2, "next level not unlocked")
	await new_game()

func test_conveyor_timing() -> void:
	await new_game("conveyor")
	var cc: ConveyorController = main.controller
	await wait_frames(3)
	check(cc.items.size() >= 1, "belt has no fruit")
	var o: Orb = cc.items[0]
	o.global_position.x = cc.to_global(Vector2(cc.HALF * -0.9, 0)).x
	check(not cc.drop(), "dropped fruit that is not over the jar")
	o.global_position.x = cc.to_global(Vector2(5, 0)).x
	var before: int = gs.score
	check(cc.drop() and not o.freeze, "fruit over jar not dropped")
	check(gs.score - before == ConveyorMode.PERFECT_BONUS and main.mode.timing_combo == 1, "perfect timing not scored")
	var m: ConveyorMode = main.mode
	m.elapsed = 10000.0
	check(m.belt_speed() <= ConveyorMode.MAX_SPEED, "belt speed not capped")
	await new_game()

func test_board_move_merge_chain() -> void:
	var b := BoardModel.new()
	b.setup(5, 1, 0, {}, 0)
	b.cells[b.idx(0, 0)] = 1
	b.cells[b.idx(2, 0)] = 1
	b.cells[b.idx(1, 1)] = 2
	check(not b.move(b.idx(0, 0), b.idx(2, 0)), "moved onto an occupied cell")
	check(b.move(b.idx(0, 0), b.idx(1, 0)), "valid move refused")
	# 1+1 -> 2 at (1,0), touching the 2 at (1,1) -> chain to 3
	check(b.cells[b.idx(1, 0)] == 3 and b.max_chain == 2 and b.merges == 2, "chain merge wrong: %s" % [b.cells])
	check(b.undo() and b.cells[b.idx(0, 0)] == 1 and b.score == 0, "undo did not restore")
	b.specials[b.idx(4, 4)] = "rock"
	check(not b.is_free(b.idx(4, 4)), "rock cell is free")

func test_board_fills_and_ends() -> void:
	main.free()
	gs.start("board", "")
	var g: BoardGame = load("res://scenes/Board.tscn").instantiate()
	tree.root.add_child(g)
	await tree.process_frame
	for i in g.model.cells.size():
		if g.model.is_free(i):
			g.model.cells[i] = 1 + (i + i / g.model.n) % 2 * 4  # checkerboard of 1/5: no merges
	g._check_end()
	check(g.finished and gs.mode_stat("board").played == 1, "full board did not end")
	g.free()
	await new_game()

func test_target_hunt_goal_completes() -> void:
	main.free()
	gs.start("target_hunt", "1")
	var g: BoardGame = load("res://scenes/Board.tscn").instantiate()
	tree.root.add_child(g)
	await tree.process_frame
	var goal := g.goal()
	check(goal.type == "make", "level 1 goal changed")
	g.model.made[int(goal.level)] = int(goal.count)
	g._check_end()
	check(g.finished and gs.mode_stat("target_hunt").won == 1 and gs.mode_stat("target_hunt").level == 2, "goal not completed")
	g.free()
	await new_game()

func test_mode_switch_isolation() -> void:
	await new_game("conveyor")
	gs.score = 500
	await new_game("fruit_rain")
	check(gs.score == 0 and main.mode is FruitRainMode and main.controller is DropController, "state leaked between modes")
	await new_game("classic")
	check(main.controller == null and main.slingshot.visible, "classic not restored")

func test_stats_save_load_and_migration() -> void:
	gs.record_mode_result("board", 321, true, 9, 25, 3)
	gs.load_stats()
	var s: Dictionary = gs.mode_stat("board")
	check(s.best == 321 and s.won == 1 and s.merges == 9 and s.rewards == 25 and s.level == 4, "stats not persisted: %s" % s)
	var cfg := ConfigFile.new()  # old save without [mode_stats]
	cfg.set_value("stats", "best", 777)
	cfg.save(gs.save_path)
	gs.load_stats()
	check(gs.bests.classic == 777 and gs.mode_stat("classic").best == 777, "old classic best lost")

func test_mode_select_page_builds() -> void:
	main.free()
	var menu = load("res://scenes/Menu.tscn").instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	menu.show_page("modes")
	await tree.process_frame
	check(menu._page.get_child_count() >= GameModeRegistry.MODES.size(), "modes page incomplete")
	check(menu._page.get_combined_minimum_size().x <= 350.0, "modes page too wide: %d" % menu._page.get_combined_minimum_size().x)
	menu.free()
	await new_game()

func _mouse(g: BoardGame, cell: int, pressed: bool, motion := false) -> void:
	var cs: float = g._grid.size.x / g.model.n
	var p := (Vector2(cell % g.model.n, cell / g.model.n) + Vector2(0.5, 0.5)) * cs
	var e: InputEvent
	if motion:
		e = InputEventMouseMotion.new()
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
	e.position = p
	g._on_grid_input(e)

func test_board_drag_and_drop() -> void:
	main.free()
	gs.start("board", "")
	var g: BoardGame = load("res://scenes/Board.tscn").instantiate()
	tree.root.add_child(g)
	g.size = Vector2(390, 844)
	await tree.process_frame
	await tree.process_frame
	g.model.cells.fill(0)
	g.model.spawn_count = 0
	g.model.cells[0] = 3
	_mouse(g, 0, true)
	_mouse(g, 7, false, true)
	check(g._dragging, "drag not started")
	_mouse(g, 12, false, true)
	_mouse(g, 12, false)
	check(g.model.cells[12] == 3 and g.model.cells[0] == 0, "drag-and-drop did not move: %s" % [g.model.cells])
	g.free()
	await new_game()

func test_board_spawn_auto_merges() -> void:
	# 3x3 with only the top row open: the spawn always lands in cell 0, next to a level-1 fruit.
	var merged_once := false
	for sd in range(1, 40):
		var b := BoardModel.new()
		b.setup(3, sd, 0, {3: "rock", 4: "rock", 5: "rock", 6: "rock", 7: "rock", 8: "rock"}, 0)
		b.cells[0] = 1
		b.cells[2] = 4
		b.spawn_count = 1
		b.move(0, 1)  # cell 0 is now the only free cell
		if b.cells[0] == 2 and b.cells[1] == 0 and b.merges == 1:
			merged_once = true
		check(not (b.cells[0] > 0 and b.cells[0] == b.cells[1]), "spawned fruit next to its twin did not merge (seed %d)" % sd)
	check(merged_once, "no seed produced a spawn merge")

func test_bot_plans_are_playable() -> void:
	var bot: Script = load("res://bot/phone_bot.gd")
	var seen := {}
	for n in 70:
		var p: Dictionary = bot.plan_for(n)
		seen[p.mode] = true
		check(Themes.is_valid(p.theme), "clip %d: bad theme" % n)
		if p.mode == "campaign":
			check(not Levels.get_by_id(p.challenge).is_empty(), "clip %d: no level %s" % [n, p.challenge])
		elif p.challenge != "":
			check(p.challenge.to_int() in range(1, GameModeRegistry.level_count(p.mode) + 1), "clip %d: bad level" % n)
	check(seen.size() == bot.MODES.size(), "a mode is never played")
