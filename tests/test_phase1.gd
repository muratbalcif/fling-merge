## Phase 1 tests: core merge, score, save, game over, restart. Run via tests/run_tests.gd.
extends "res://tests/test_case.gd"

# 1
func test_two_level1_merge() -> void:
	main._spawn(1, Vector2(250, 700))
	main._spawn(1, Vector2(290, 700))
	await wait_physics(180)
	check(free_orbs() == [2], "expected [2], got %s" % [free_orbs()])

# 2
func test_merge_score() -> void:
	main._spawn(2, Vector2(250, 700))
	main._spawn(2, Vector2(300, 700))
	await wait_physics(180)
	check(gs.score == OrbData.get_level(3).points, "score %d" % gs.score)

# 3: the same orb touching two partners emits only one merge request.
func test_orb_merges_once() -> void:
	var a = main._spawn(1, Vector2(100, 100))
	var b = main._spawn(1, Vector2(140, 100))
	var c = main._spawn(1, Vector2(180, 100))
	var count := [0]
	a.merge_requested.connect(func(_x, _y): count[0] += 1)
	a._on_body_entered(b)
	a._on_body_entered(b)
	a._on_body_entered(c)
	check(count[0] == 1, "merge requested %d times" % count[0])
	await wait_frames(2)
	check(free_orbs().count(2) == 1, "expected one level-2, got %s" % [free_orbs()])

# 4: three touching level-1 orbs -> one level-2 + one level-1, score paid once.
func test_simultaneous_collision() -> void:
	main._spawn(1, Vector2(235, 700))
	main._spawn(1, Vector2(270, 700))
	main._spawn(1, Vector2(305, 700))
	await wait_physics(180)
	check(free_orbs() == [1, 2], "got %s" % [free_orbs()])
	check(gs.score == 3, "score %d" % gs.score)

# 5
func test_level7_bonus() -> void:
	var a = main._spawn(7, Vector2(100, 100))
	var b = main._spawn(7, Vector2(300, 100))
	a.merged = true
	b.merged = true
	main._merge(a, b)
	await tree.process_frame
	check(gs.score == OrbData.MAX_MERGE_BONUS, "score %d" % gs.score)
	check(free_orbs() == [], "level-7 pair should vanish, got %s" % [free_orbs()])

# 6
func test_reset_clears() -> void:
	gs.add_merge(10)
	gs.add_merge(10)
	gs.trigger_game_over()
	gs.reset()
	check(gs.score == 0 and gs.combo == 0 and not gs.is_over, "state not cleared")

# 7
func test_reset_emits() -> void:
	var got := {}
	var on_score := func(s): got.score = s
	var on_combo := func(c): got.combo = c
	gs.score_changed.connect(on_score)
	gs.combo_changed.connect(on_combo)
	gs.add_merge(5)
	gs.reset()
	gs.score_changed.disconnect(on_score)
	gs.combo_changed.disconnect(on_combo)
	check(got.get("score") == 0 and got.get("combo") == 0, "got %s" % got)

# 8
func test_best_score_persisted() -> void:
	gs.best = 0
	gs.save_stats()
	gs.add_merge(999)
	var merges: int = gs.total_merges
	gs.load_stats()  # reload from disk
	check(gs.best == 999, "best on disk %d" % gs.best)
	check(gs.total_merges == merges, "total_merges %d vs %d" % [gs.total_merges, merges])
	var played: int = gs.games_played
	gs.trigger_game_over()
	gs.load_stats()
	check(gs.games_played == played + 1, "games_played not saved")
	check(gs.add_merge(10) == 0 and gs.score == 999, "score changed after game over")

func test_corrupt_save() -> void:
	var f := FileAccess.open(gs.save_path, FileAccess.WRITE)
	f.store_string("[stats]\nbest=\"oops\"\ngames_played=-5\n{{{garbage")
	f.close()
	gs.load_stats()
	check(gs.best == 0 and gs.games_played == 0, "corrupt save not handled")

# 9
func test_no_launch_after_game_over() -> void:
	var sling: Node2D = main.get_node("Slingshot")
	var orb = sling.orb
	fling(sling)
	check(not orb.freeze and sling.orb == null, "sanity: normal launch should work")
	await wait_physics(40)  # reload delay
	orb = sling.orb
	gs.trigger_game_over()
	fling(sling)
	check(orb.freeze and sling.orb == orb, "orb was launched after game over")

# 10
func test_restart_clean() -> void:
	main._spawn(3, Vector2(270, 700))
	gs.add_merge(10)
	gs.trigger_game_over()
	tree.paused = true
	main._on_restart()
	await wait_frames(2)
	main = tree.current_scene
	check(not tree.paused, "tree still paused")
	check(gs.score == 0 and gs.combo == 0 and not gs.is_over, "state not reset")
	check(free_orbs() == [], "old orbs remain: %s" % [free_orbs()])
	check(main.get_node("Slingshot").orb != null, "slingshot not reloaded")
	check(not main.get_node("UI").is_game_over_visible(), "game over panel still shown")
