## Phase 3 tests: campaign, stars, objectives, missions, achievements, wallet, cosmetics, saves.
extends "res://tests/test_case.gd"

func _win_level(id: String, launches: int) -> Dictionary:
	await new_game("campaign", id)
	main.mode.launches = launches
	return Progress.complete_level(id, Objectives.stars(main.mode.config.stars, main.mode.stats()), 50)

func test_hundred_valid_levels() -> void:
	var ids := {}
	for n in range(1, Levels.COUNT + 1):
		var c := Levels.get_by_index(n)
		check(c.id == Levels.id_for(n) and not ids.has(c.id), "bad id at %d" % n)
		ids[c.id] = true
		check(not Objectives.rows(c.objective, {"score": 0, "merges": 0, "max_level": 0,
				"launches": 0, "broken": 0}).is_empty(), "level %d has no goal" % n)
		check(c.stars.three.max_launches < c.stars.two.max_launches, "star thresholds at %d" % n)
		if c.objective.has("max_launches"):
			check(c.stars.two.max_launches < c.objective.max_launches, "2-star impossible at %d" % n)
		var breakables: int = c.obstacles.filter(func(o): return o.type == "breakable").size()
		check(c.objective.get("break_obstacles", 0) <= breakables, "break goal > crates at %d" % n)
		for o in c.obstacles:
			check(o.pos.x > 160 and o.pos.x < 380 and o.pos.y > 420, "obstacle outside jar at %d" % n)
	check(Levels.get_by_index(1).obstacles.is_empty() and Levels.get_by_index(1).specials.is_empty(),
			"tutorial level has obstacles/specials")
	check(not Levels.get_by_index(100).obstacles.is_empty(), "late level has no obstacles")
	check(Levels.WORLDS.size() == 5, "need 5 worlds")

func test_level_unlocking() -> void:
	check(Progress.is_unlocked(1) and not Progress.is_unlocked(2), "initial unlock wrong")
	await _win_level("L001", 2)
	check(Progress.is_unlocked(2) and not Progress.is_unlocked(3), "level 2 not unlocked")

func test_campaign_play_completes_level() -> void:
	await new_game("campaign", "L002")  # goal: N merges
	check(main.mode is CampaignMode, "campaign mode not created")
	check(main.get_node("UI")._pu_buttons.undo.visible, "power-up hidden on an early level")
	main.mode.merges = Levels.get_by_id("L002").objective.merges - 1  # one merge short of the goal
	var a = main._spawn(1, Vector2(100, 100))
	var b = main._spawn(1, Vector2(140, 100))
	main._merge(a, b)
	check(gs.is_over and gs.end_reason == "LEVEL COMPLETE!", "level not completed")
	check(Progress.level_stars("L002") >= 1 and Progress.is_unlocked(3), "progress not recorded")
	check(gs.end_info.get("next_id") == "L003", "next level missing")
	check(main.get_node("UI").is_game_over_visible(), "completion screen hidden")

func test_star_calculation() -> void:
	var t := {"two": {"max_launches": 10}, "three": {"max_launches": 6}}
	check(Objectives.stars(t, {"launches": 12}) == 1, "1 star")
	check(Objectives.stars(t, {"launches": 10}) == 2, "2 stars")
	check(Objectives.stars(t, {"launches": 6}) == 3, "3 stars")

func test_replay_improves_stars_never_lowers() -> void:
	var cfg := Levels.get_by_id("L004")
	var r1 := await _win_level("L004", 999)
	check(r1.stars == 1, "first run stars %d" % r1.stars)
	var coins_after_first: int = Progress.coins
	var lvl_before: int = Progress.player_level()
	var r2 := await _win_level("L004", cfg.stars.three.max_launches)  # replay
	check(r2.stars == 3 and Progress.level_stars("L004") == 3, "replay did not improve stars")
	check(Progress.claimed.has("star:L004:2") and Progress.claimed.has("star:L004:3"), "new stars not paid")
	var expected: int = 2 * Progress.STAR_COINS + 25  # + "Perfect!" achievement for the first 3-star level
	for l in range(lvl_before + 1, Progress.player_level() + 1):  # player level-ups pay too
		expected += int(Progress.level_reward(l).get("coins", 0))
	check(Progress.coins - coins_after_first == expected, "replay paid %d" % (Progress.coins - coins_after_first))
	var before: int = Progress.coins
	await _win_level("L004", 999)
	check(Progress.level_stars("L004") == 3, "worse replay lowered stars")
	check(Progress.coins == before, "replay paid coins again")

func test_objective_evaluation() -> void:
	var obj := {"target_score": 50, "merges": 5, "min_level": 4, "break_obstacles": 2}
	var s := {"score": 60, "merges": 5, "max_level": 4, "launches": 9, "broken": 1}
	check(not Objectives.is_met(obj, s), "met with a crate left")
	s.broken = 2
	check(Objectives.is_met(obj, s), "not met when all goals done")
	s.score = 49
	check(not Objectives.is_met(obj, s), "met below target score")
	check(not Objectives.is_met({}, s), "empty objective counts as met")

func test_break_obstacle_objective() -> void:
	var n := 0
	for i in range(1, Levels.COUNT + 1):
		if Levels.get_by_index(i).objective.has("break_obstacles"):
			n = i
			break
	check(n > 0, "no level uses break_obstacles")
	await new_game("campaign", Levels.id_for(n))
	var obj: Dictionary = main.mode.objective
	main.mode.merges = 999
	main.mode.max_level = 7
	gs.score = 99999
	var crates := main.get_node("Obstacles").get_children().filter(func(o): return o.kind == "breakable")
	check(crates.size() == obj.break_obstacles, "crates %d vs goal %d" % [crates.size(), obj.break_obstacles])
	var orb = main._spawn(1, Vector2(100, 100))
	for c in crates:
		check(not gs.is_over, "won before all crates broke")
		for h in c.max_health:
			c.on_orb_hit(orb)
	check(gs.is_over and gs.end_reason == "LEVEL COMPLETE!", "breaking crates did not complete level")

func test_daily_refresh_and_clock_safety() -> void:
	Progress.today_override = "2026-12-21"
	var day1: Array = Progress.missions().map(func(m): return m.id)
	check(day1.size() == 3, "missions per day %d" % day1.size())
	Progress.record_game()
	var progressed: int = Progress.daily.missions.map(func(m): return m.progress).reduce(func(a, b): return a + b, 0)
	Progress.today_override = "2026-12-20"  # clock moved back: keep the current set and progress
	check(Progress.missions().map(func(m): return m.id) == day1, "clock rollback re-rolled missions")
	check(Progress.daily.date == "2026-12-21", "date moved backwards")
	Progress.today_override = "2026-12-22"
	Progress.missions()
	check(Progress.daily.date == "2026-12-22", "missions did not refresh on a new day")
	check(Progress.daily.missions.all(func(m): return m.progress == 0 and not m.claimed), "progress carried over")
	Progress.load_progress()
	check(Progress.daily.date == "2026-12-22", "daily state not persisted")
	check(progressed >= 0, "")

func test_mission_claim_once() -> void:
	Progress.daily = {"date": "2026-12-21", "missions": [{"id": "games3", "progress": 0, "claimed": false}]}
	check(not Progress.claim_mission("games3"), "claimed before done")
	for i in 3:
		Progress.record_game()
	var before: int = Progress.coins
	check(Progress.claim_mission("games3"), "claim refused")
	check(Progress.coins == before + 20, "mission reward %d" % (Progress.coins - before))
	check(not Progress.claim_mission("games3"), "claimed twice")
	# Even if mission state were reset, the reward event id blocks a second payout.
	Progress.daily.missions[0].claimed = false
	check(not Progress.claim_mission("games3") and Progress.coins == before + 20, "duplicate payout")

func test_achievement_unlock_once() -> void:
	var toasts := [0]
	var cb := func(_d): toasts[0] += 1
	Progress.achievement_unlocked.connect(cb)
	var a = main._spawn(1, Vector2(100, 100))
	var b = main._spawn(1, Vector2(140, 100))
	main._merge(a, b)
	check(Progress.achievements.has("first_merge"), "first merge not unlocked")
	var coins: int = Progress.coins
	Progress.check_achievements()
	Progress.check_achievements()
	Progress.achievement_unlocked.disconnect(cb)
	check(toasts[0] == 1 and Progress.coins == coins, "achievement fired/paid twice")
	await wait_frames(1)
	check(main.get_node("UI")._toast.text.contains("First Merge"), "no unlock feedback")

func test_special_merge_achievement() -> void:
	var r = main._spawn(1, Vector2(100, 100), "rainbow")
	var t = main._spawn(2, Vector2(150, 100))
	main._merge(r, t)
	check(Progress.achievements.has("first_special"), "special merge achievement missing")

func test_wallet_no_negative_no_duplicates() -> void:
	check(Progress.grant("test:a", {"coins": 30}), "grant refused")
	check(not Progress.grant("test:a", {"coins": 30}), "duplicate grant")
	check(Progress.coins == 30, "coins %d" % Progress.coins)
	check(not Progress.spend(31, "x") and Progress.coins == 30, "overspend allowed")
	check(not Progress.spend(-5, "x") and not Progress.spend(0, "x"), "non-positive spend allowed")
	Progress.grant("test:neg", {"coins": -50})
	check(Progress.coins == 30, "negative grant changed balance")
	check(Progress.spend(30, "x") and Progress.coins == 0, "valid spend failed")
	check(Progress.history.size() >= 3, "history not recorded")

func test_challenge_pays_coins_once() -> void:
	await new_game("challenge", "merge_ten")
	main.mode.merges = 9
	var a = main._spawn(1, Vector2(100, 100))
	var b = main._spawn(1, Vector2(140, 100))
	main._merge(a, b)
	check(Progress.claimed.has("challenge:merge_ten"), "challenge coins not granted")
	var c: int = Progress.coins
	check(not Progress.grant("challenge:merge_ten", {"coins": 50}) and Progress.coins == c, "paid twice")

func test_cosmetic_unlocking() -> void:
	check(Progress.is_owned("orb_default") and not Progress.is_owned("orb_pastel"), "initial cosmetics")
	check(not Progress.buy_cosmetic("orb_pastel"), "bought without coins")
	Progress.grant("test:rich", {"coins": 500})
	check(Progress.buy_cosmetic("orb_pastel") and Progress.coins == 350, "purchase failed")
	check(not Progress.buy_cosmetic("orb_pastel") and Progress.coins == 350, "bought twice")
	check(not Progress.select_cosmetic("frame_rainbow"), "selected a locked item")
	check(Progress.select_cosmetic("orb_pastel") and Cosmetics.selected("orb") == "orb_pastel", "select failed")
	check(Cosmetics.orb_color(Color.RED) != Color.RED, "skin not applied")
	# Progression unlock: 60 stars unlocks the rainbow frame.
	for n in range(1, 21):
		Progress.complete_level(Levels.id_for(n), 3, 10)
	check(Progress.is_owned("frame_rainbow"), "star unlock did not grant frame")
	Progress.load_progress()
	check(Cosmetics.selected("orb") == "orb_pastel" and Progress.is_owned("orb_pastel"), "cosmetics not persisted")

func test_cosmetics_do_not_change_physics() -> void:
	var plain = main._spawn(3, Vector2(100, 100))
	Progress.grant("test:rich", {"coins": 500})
	Progress.buy_cosmetic("orb_pastel")
	Progress.select_cosmetic("orb_pastel")
	var skinned = main._spawn(3, Vector2(200, 100))
	check(plain.mass == skinned.mass and plain.radius == skinned.radius, "cosmetic changed physics")

func test_progress_save_load_and_corruption() -> void:
	Progress.complete_level("L001", 2, 40)
	Progress.grant("test:x", {"coins": 5})
	Progress.load_progress()
	check(Progress.level_stars("L001") == 2 and Progress.levels.L001.score == 40, "level record lost")
	check(Progress.is_unlocked(2) and Progress.claimed.has("test:x"), "unlock/claims lost")
	var f := FileAccess.open(Progress.save_path, FileAccess.WRITE)
	f.store_string("[wallet]\ncoins=\"lots\"\nclaimed=5\n[campaign]\nlevels={\"L001\": 7, \"bogus\": {}}\nunlocked=9999\n{{{")
	f.close()
	Progress.load_progress()
	check(Progress.coins == 0 and Progress.levels.is_empty(), "corrupt progress not handled")
	check(Progress.unlocked >= 1 and Progress.unlocked <= Levels.COUNT, "unlocked out of range")

func test_phase2_save_still_loads() -> void:
	var f := FileAccess.open(gs.save_path, FileAccess.WRITE)
	f.store_string("[stats]\nbest=321\nbest_time_attack=50\n[challenges]\ncompleted=[\"big_blue\"]\n[powerups]\nundo=7\n")
	f.close()
	gs.load_stats()
	check(gs.bests.classic == 321 and gs.bests.time_attack == 50, "phase 2 bests lost")
	check(gs.challenges_completed == ["big_blue"] and gs.powerups.undo == 7, "phase 2 data lost")
	gs.save_stats()
	var cfg := ConfigFile.new()
	cfg.load(gs.save_path)
	check(cfg.get_value("meta", "version") == GameState.SAVE_VERSION, "save not versioned")
