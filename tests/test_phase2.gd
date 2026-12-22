## Phase 2 tests: modes, challenges, special orbs, obstacles, power-ups, save compat.
extends "res://tests/test_case.gd"

const JAR_X := 270.0

func _hover_landed(level: int, pos: Vector2):
	var o = main._spawn(level, pos)
	o.gravity_scale = 0.0  # stays put above the danger line
	o.landed = true
	return o

func test_classic_compat() -> void:
	check(main.mode.id == "classic" and main.mode.danger_line and not main.mode.allow_specials,
			"classic mode flags changed")
	var sm = SpawnManager.new(Difficulty.get_profile("normal"), false)
	for i in 200:
		var c: Dictionary = sm.next()
		check(c.kind == "" and c.level >= 1 and c.level <= 3, "classic spawned %s" % c)
	_hover_landed(1, Vector2(JAR_X, 380))
	await wait_physics(140)  # > 2 s
	check(gs.is_over and gs.end_reason == "GAME OVER", "classic danger line did not end the game")

func test_time_attack_countdown() -> void:
	await new_game("time_attack")
	check(not main.mode.danger_line, "time attack uses danger line")
	main.mode.tick(119.0)
	check(not gs.is_over and main.mode.hud_time() > 0.5 and main.mode.hud_time() <= 1.0, "countdown %f" % main.mode.hud_time())
	gs.add_merge(40)
	main.mode.tick(2.0)
	check(gs.is_over and gs.end_reason == "TIME UP!", "timeout did not end the game")
	gs.load_stats()
	check(gs.bests.time_attack == 40 and gs.bests.classic == 0, "time attack best not saved separately")

func test_relax_no_danger_game_over() -> void:
	await new_game("relax")
	_hover_landed(1, Vector2(JAR_X, 380))
	await wait_physics(160)
	check(not gs.is_over, "relax ended by danger line")
	check(main.mode.hud_time() < 0.0, "relax has a timer")

func test_challenge_merges_complete_and_reward_once() -> void:
	await new_game("challenge", "merge_ten")
	check(main.get_node("Obstacles").get_child_count() == 1, "challenge obstacle missing")
	var shuffle_before: int = gs.powerups.shuffle
	main.mode.merges = 9
	var a = main._spawn(1, Vector2(100, 100))
	var b = main._spawn(1, Vector2(140, 100))
	main._merge(a, b)
	check(gs.is_over and gs.end_reason == "CHALLENGE COMPLETE!", "challenge not completed")
	check("merge_ten" in gs.challenges_completed, "completion not recorded")
	check(gs.powerups.shuffle == shuffle_before + 1, "reward not granted")
	gs.complete_challenge("merge_ten", {"shuffle": 1})
	check(gs.powerups.shuffle == shuffle_before + 1, "reward granted twice")

func test_challenge_min_level() -> void:
	await new_game("challenge", "big_blue")
	var a = main._spawn(4, Vector2(100, 100))
	var b = main._spawn(4, Vector2(200, 100))
	main._merge(a, b)
	check(gs.is_over and "big_blue" in gs.challenges_completed, "level-5 objective not met")

func test_challenge_out_of_launches_fails() -> void:
	await new_game("challenge", "sharp_shooter")
	main.mode.launches = 20
	check(not main.mode.can_launch(), "launch limit ignored")
	main.mode.tick(3.5)
	check(gs.is_over and gs.end_reason == "OUT OF LAUNCHES", "did not fail: %s" % gs.end_reason)
	check("sharp_shooter" not in gs.challenges_completed, "failed challenge marked complete")

func test_challenge_time_limit_and_difficulty() -> void:
	await new_game("challenge", "rush_250", "hard")
	check(main.mode.objective.target_score == 313, "hard target %d" % main.mode.objective.target_score)
	main.mode.tick(91.0)
	check(gs.is_over and gs.end_reason == "TIME UP - FAILED", "time limit not enforced")

func test_all_challenges_valid() -> void:
	var ids := {}
	for c in Challenges.LIST:
		for k in ["id", "name", "description", "objective", "reward", "seed"]:
			check(c.has(k), "%s missing %s" % [c.get("id", "?"), k])
		check(not ids.has(c.id), "duplicate id " + c.id)
		ids[c.id] = true
		for r in c.reward:
			check(PowerUps.DATA.has(r), "unknown reward " + r)
	check(Challenges.LIST.size() >= 5, "need 5 challenges")

func test_bomb_orb_explosion() -> void:
	var near = main._spawn(3, Vector2(JAR_X + 40, 700))
	var other_bomb = main._spawn(2, Vector2(JAR_X - 40, 700), "bomb")
	var far = main._spawn(1, Vector2(JAR_X, 500))
	for o in [near, other_bomb, far]:
		o.gravity_scale = 0.0
	var bomb = main._spawn(2, Vector2(JAR_X, 700), "bomb")
	bomb.gravity_scale = 0.0
	bomb._on_body_entered(main.jar)
	bomb._on_body_entered(main.jar)  # second contact must not re-detonate
	await wait_frames(2)
	check(not is_instance_valid(near) and not is_instance_valid(bomb), "blast did not remove orbs")
	check(not is_instance_valid(other_bomb), "bomb in blast not removed")
	check(is_instance_valid(far), "orb outside blast removed (chain reaction?)")
	check(gs.score == 0, "explosion awarded points")

func test_rainbow_merge() -> void:
	var r = main._spawn(1, Vector2(100, 100), "rainbow")
	var t = main._spawn(3, Vector2(150, 100))
	check(Orb.can_merge(r, t), "rainbow should merge with standard orb")
	var r2 = main._spawn(1, Vector2(200, 100), "rainbow")
	var bomb = main._spawn(2, Vector2(250, 100), "bomb")
	check(not Orb.can_merge(r, r2) and not Orb.can_merge(r, bomb), "invalid rainbow pairs allowed")
	var count := [0]
	r.merge_requested.connect(func(_a, _b): count[0] += 1)
	t.merge_requested.connect(func(_a, _b): count[0] += 1)
	r._on_body_entered(t)
	t._on_body_entered(r)
	r._on_body_entered(t)
	check(count[0] == 1, "rainbow merge requested %d times" % count[0])
	await wait_frames(2)
	check(gs.score == OrbData.get_level(4).points, "rainbow score %d" % gs.score)
	check(free_orbs().has(4), "no level-4 orb: %s" % [free_orbs()])

func test_heavy_orb_config() -> void:
	var n = main._spawn(2, Vector2(100, 100))
	var h = main._spawn(2, Vector2(200, 100), "heavy")
	check(is_equal_approx(h.mass, n.mass * OrbData.SPECIALS.heavy.mass_mult), "heavy mass %f" % h.mass)
	check(h.physics_material_override.bounce < n.physics_material_override.bounce, "heavy bounces")
	check(Orb.can_merge(h, n), "heavy should merge with same level")

func test_bonus_orb_scoring_once() -> void:
	var b = main._spawn(1, Vector2(100, 100), "bonus")
	var n = main._spawn(1, Vector2(140, 100))
	b._on_body_entered(n)
	n._on_body_entered(b)
	await wait_frames(2)
	var expected: int = OrbData.get_level(2).points + OrbData.SPECIALS.bonus.bonus
	check(gs.score == expected, "bonus score %d, expected %d" % [gs.score, expected])

func test_obstacle_collision() -> void:
	var wall := Obstacle.create({"type": "wall", "pos": Vector2(JAR_X, 600), "size": Vector2(120, 12)})
	var bumper := Obstacle.create({"type": "bumper", "pos": Vector2(JAR_X, 760), "radius": 16})
	main.get_node("Obstacles").add_child(wall)
	main.get_node("Obstacles").add_child(bumper)
	var o = main._spawn(1, Vector2(JAR_X, 520))
	await wait_physics(90)
	check(wall.hits > 0, "wall never hit")
	check(is_instance_valid(o) and o.global_position.y < 600, "orb passed through wall")
	var b = main._spawn(1, Vector2(JAR_X, 700))
	await wait_physics(30)
	check(bumper.hits > 0, "bumper never hit")
	var v_before: Vector2 = b.linear_velocity
	bumper.on_orb_hit(b)
	await wait_physics(1)  # impulses apply on the next physics step
	check(b.linear_velocity.y < v_before.y, "bumper did not push the orb away")

func test_rotating_obstacle_moves() -> void:
	var rot := Obstacle.create({"type": "rotator", "pos": Vector2(JAR_X, 600), "speed": 2.0})
	main.get_node("Obstacles").add_child(rot)
	await wait_physics(30)
	check(rot.rotation > 0.5, "rotator rotation %f" % rot.rotation)

func test_breakable_destruction() -> void:
	var brk := Obstacle.create({"type": "breakable", "pos": Vector2(JAR_X, 600), "health": 3})
	main.get_node("Obstacles").add_child(brk)
	var o = main._spawn(1, Vector2(100, 100))
	brk.on_orb_hit(o)
	brk.on_orb_hit(o)
	check(is_instance_valid(brk) and brk.health == 1, "health %d" % brk.health)
	brk.on_orb_hit(o)
	brk.on_orb_hit(o)  # extra hit after breaking is ignored
	check(brk.health == 0, "health went negative")
	await tree.create_timer(0.5).timeout
	check(not is_instance_valid(brk), "breakable not removed")

func test_powerup_usage_limits() -> void:
	var pm = main.powerups
	gs.powerups.slow = 5
	check(pm.use("slow"), "first slow-mo refused")
	pm._process(5.0 * Engine.time_scale + 0.01)
	check(pm.use("slow"), "second slow-mo refused")
	pm._process(5.0 * Engine.time_scale + 0.01)
	check(gs.powerups.slow == 5, "free uses took stock: %d" % gs.powerups.slow)
	check(pm.use("slow"), "stock not used after the free uses")
	check(gs.powerups.slow == 4, "stock %d" % gs.powerups.slow)
	gs.powerups.shuffle = 0
	main._spawn(1, Vector2(JAR_X, 700)).landed = true
	check(pm.can_use("shuffle"), "free shuffle missing with empty stock")
	pm.used["shuffle"] = 1
	check(not pm.can_use("shuffle"), "used with no free use and empty stock")

func test_slow_motion_restores() -> void:
	var pm = main.powerups
	check(pm.use("slow"), "slow-mo refused")
	check(is_equal_approx(Engine.time_scale, PowerUps.DATA.slow.time_scale), "not slowed")
	pm._process(2.5 * Engine.time_scale)  # 2.5 real seconds
	check(Engine.time_scale < 1.0, "restored too early")
	pm._process(2.6 * Engine.time_scale)
	check(Engine.time_scale == 1.0, "time scale not restored: %f" % Engine.time_scale)
	pm.use("slow")
	main.end_game("GAME OVER")
	check(Engine.time_scale == 1.0, "game over kept slow motion")

func test_undo_launch() -> void:
	var sling = main.get_node("Slingshot")
	var lvl: int = sling.orb.level
	var pm = main.powerups
	check(not pm.can_use("undo"), "undo allowed before any launch")
	fling(sling)
	await wait_physics(10)
	check(pm.can_use("undo"), "undo not available after launch")
	var upcoming: Dictionary = main.next_cfg
	check(pm.use("undo"), "undo refused")
	await tree.process_frame
	check(sling.orb != null and sling.orb.level == lvl, "orb not back in slingshot")
	check(main.mode.launches == 0, "launch count not reverted")
	check(main.next_cfg == upcoming, "next orb changed by undo")
	check(free_orbs() == [], "launched orb still in play: %s" % [free_orbs()])
	# After a merge, undo must be refused.
	fling(sling)
	await wait_physics(5)
	var a = main._spawn(1, Vector2(100, 100))
	var b = main._spawn(1, Vector2(140, 100))
	main._merge(a, b)
	check(not pm.can_use("undo"), "undo allowed after a merge")

func test_shuffle_keeps_orbs_inside() -> void:
	var placed := []
	for i in 6:
		var o = main._spawn(1 + i % 3, Vector2(170 + i * 35, 300))
		o.landed = true
		placed.append(o)
	check(main.powerups.use("shuffle"), "shuffle refused")
	for i in placed.size():
		var o = placed[i]
		check(o.global_position.y > main.jar.danger_y(), "orb above danger line after shuffle")
		check(abs(o.global_position.x - JAR_X) < Jar.WIDTH / 2.0 - o.radius, "orb outside jar")
		for j in range(i + 1, placed.size()):
			var p = placed[j]
			check(o.global_position.distance_to(p.global_position) >= o.radius + p.radius, "overlap")
	check(placed.all(func(o): return is_instance_valid(o)), "shuffle destroyed orbs")

func test_bomb_powerup() -> void:
	var pm = main.powerups
	var o = main._spawn(2, Vector2(JAR_X, 700))
	o.gravity_scale = 0.0
	var stock: int = gs.powerups.bomb
	pm.use("bomb")
	check(pm.targeting and not main.slingshot.input_enabled, "not aiming")
	var up := InputEventScreenTouch.new()
	up.position = main.get_canvas_transform() * Vector2(JAR_X, 700)  # screen space
	pm._unhandled_input(up)
	await tree.process_frame
	check(not is_instance_valid(o), "bomb power-up missed")
	check(gs.powerups.bomb == stock and pm.used.get("bomb", 0) == 1 and main.slingshot.input_enabled, "free bomb not counted / input locked")

func test_spawn_seed_and_special_gap() -> void:
	var p := Difficulty.get_profile("easy")
	var a = SpawnManager.new(p, true, 42)
	var b = SpawnManager.new(p, true, 42)
	var since := 99
	var specials := 0
	for i in 300:
		var x: Dictionary = a.next()
		check(x == b.next(), "seeded sequences differ")
		if x.kind != "":
			check(since >= SpawnManager.MIN_GAP_BETWEEN_SPECIALS, "specials too close")
			since = 0
			specials += 1
		else:
			since += 1
	check(specials > 0 and specials < 60, "special count %d" % specials)

func test_save_backward_compat() -> void:
	var f := FileAccess.open(gs.save_path, FileAccess.WRITE)
	f.store_string("[stats]\nbest=123\ngames_played=4\ntotal_merges=9\ntotal_score=500\n")
	f.close()
	gs.load_stats()
	check(gs.bests.classic == 123 and gs.games_played == 4, "phase 1 save not read")
	check(gs.powerups == GameState.DEFAULT_POWERUPS, "default power-ups missing")
	gs.bests.time_attack = 77
	gs.challenges_completed = ["sharp_shooter"]
	gs.volume = 0.5
	gs.muted = true
	gs.save_stats()
	gs.load_stats()
	check(gs.bests.classic == 123 and gs.bests.time_attack == 77, "bests lost")
	check(gs.challenges_completed == ["sharp_shooter"], "challenges lost")
	check(gs.volume == 0.5 and gs.muted, "audio settings lost")
	gs.volume = 1.0
	gs.muted = false
