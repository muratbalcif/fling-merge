## Wires everything: mode, spawning, merges, explosions, danger line, end of game.
extends Node2D

const ORB_SCENE := preload("res://scenes/Orb.tscn")
const MENU_SCENE := "res://scenes/Menu.tscn"
const RELOAD_DELAY := 0.4
const POP_SCALE := 1.25  # merge "pop" tween peak scale

@onready var jar: Jar = $Jar
@onready var orbs := $Orbs
@onready var slingshot := $Slingshot
@onready var ui := $UI
@onready var powerups: PowerUps = $PowerUps

var mode: GameMode
var spawner: SpawnManager
var next_cfg := {}
var _reload_timer := Timer.new()  # child node, so it dies with the scene on restart
var effects := Effects.new()
var theme := Themes.DEFAULT  # fixed for the whole run
var continues_used := 0
var _danger := 0.0
var controller: Node2D  # drop / conveyor input; null in slingshot modes
## Praise shown for big merges (resulting level -> text).
const PRAISE := {5: "GREAT!", 6: "AMAZING!", 7: "LEGENDARY!", 8: "MEGA BONUS!"}

func _ready() -> void:
	Engine.time_scale = 1.0
	add_child(effects)
	theme = GameState.theme_id
	GameState.reset()
	mode = _create_mode()
	mode.main = self
	var profile := Difficulty.get_profile(GameState.difficulty)
	spawner = SpawnManager.new(profile, mode.allow_specials, mode.spawn_seed(), mode.allowed_specials)
	for cfg in mode.obstacles():
		var ob := Obstacle.create(cfg)
		ob.broken.connect(mode.on_obstacle_broken)
		$Obstacles.add_child(ob)
	_reload_timer.one_shot = true
	_reload_timer.wait_time = RELOAD_DELAY
	_reload_timer.ignore_time_scale = true  # slow motion must not delay reloading
	_reload_timer.timeout.connect(_load_next)
	add_child(_reload_timer)
	slingshot.launched.connect(_on_launched)
	if mode.control != "slingshot":
		slingshot.hide()
		slingshot.process_mode = Node.PROCESS_MODE_DISABLED
		controller = mode.create_controller()
		add_child(controller)
		controller.setup(self)
		controller.launched.connect(_on_launched)
	powerups.setup(self)
	powerups.changed.connect(_refresh_hud)
	Monetization.ads.availability_changed.connect(_refresh_hud)
	ui.restart_pressed.connect(_on_restart)
	ui.menu_pressed.connect(_on_menu)
	ui.next_pressed.connect(_on_next_level)
	ui.continue_requested.connect(_on_continue_requested)
	ui.double_requested.connect(_on_double_requested)
	ui.powerup_pressed.connect(powerups.use)
	ui.setup(mode)
	next_cfg = spawner.next()
	_load_next()
	if _tutorial_due():
		add_child(Onboarding.new())

func _tutorial_due() -> bool:
	return not GameState.onboarding_done and mode.id in ["classic", "campaign"]

func _create_mode() -> GameMode:
	match GameState.mode_id:
		"time_attack":
			return TimeAttackMode.new()
		"relax":
			return RelaxMode.new()
		"fruit_rain":
			return FruitRainMode.new(clampi(GameState.challenge_id.to_int(), 0, GameModeRegistry.level_count("fruit_rain")))
		"conveyor":
			return ConveyorMode.new(clampi(GameState.challenge_id.to_int(), 0, GameModeRegistry.level_count("conveyor")))
		"campaign":  # challenge_id holds the level id
			var level := Levels.get_by_id(GameState.challenge_id)
			if not level.is_empty():
				return CampaignMode.new(level)
			push_warning("unknown level '%s', playing Classic" % GameState.challenge_id)
		"challenge":
			var cfg := Challenges.get_by_id(GameState.challenge_id)
			if not cfg.is_empty():
				return ChallengeMode.new(cfg, Difficulty.get_profile(GameState.difficulty).target_mult)
			push_warning("unknown challenge '%s', playing Classic" % GameState.challenge_id)
	return GameMode.new()

func _holder() -> Node2D:
	return controller if controller else slingshot

func _load_next() -> void:
	if mode.control == "conveyor" or GameState.is_over or _holder().orb != null or not mode.can_launch():
		_refresh_hud()
		return
	var o := _spawn(next_cfg.level, _holder().hold_position() if controller else slingshot.global_position, next_cfg.kind)
	_holder().load_orb(o)
	_spawn_pop(o)
	Progress.discover(theme, o.level)
	next_cfg = spawner.next()
	ui.set_next(next_cfg)
	_refresh_hud()

## Conveyor belt pulls fruit itself (keeps its own spacing).
func feed_controller() -> void:
	if GameState.is_over or controller == null:
		return
	var o := _spawn(next_cfg.level, controller.hold_position(), next_cfg.kind)
	controller.load_orb(o)
	Progress.discover(theme, o.level)
	next_cfg = spawner.next()
	ui.set_next(next_cfg)

func _on_launched(orb: Orb) -> void:
	powerups.record_launch(orb)
	mode.on_launch()
	Audio.play("launch")
	_reload_timer.start()
	_refresh_hud()

## Puts the last launched orb back in the slingshot. Caller (PowerUps) checks it is safe.
func undo_launch(snap: Dictionary) -> void:
	_reload_timer.stop()
	var waiting: Orb = _holder().take_orb()
	if waiting:
		spawner.push_front(next_cfg)  # keep the upcoming sequence intact
		next_cfg = {"level": waiting.level, "kind": waiting.kind}
		waiting.queue_free()
	var launched: Orb = snap.orb
	launched.merged = true
	launched.queue_free()
	for e in snap.others:
		var o: Orb = e[0]
		if is_instance_valid(o) and not o.merged:
			o.global_position = e[1]
			o.linear_velocity = e[2]
			o.danger_time = 0.0
			o.sleeping = false
	mode.on_undo_launch()
	_holder().load_orb(_spawn(snap.level, controller.hold_position() if controller else slingshot.global_position, snap.kind))
	ui.set_next(next_cfg)

## New orb in the slingshot grows in with a little overshoot (draw-only).
func _spawn_pop(o: Orb) -> void:
	Audio.play("spawn")
	if GameState.reduced_motion or _tutorial_due():  # paused under the tutorial, the orb would stay invisible
		return
	o.pop = 0.0
	o.create_tween().tween_property(o, "pop", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _spawn(level: int, pos: Vector2, kind := "", obj_theme := "") -> Orb:
	var o: Orb = ORB_SCENE.instantiate()
	o.setup(level, kind, obj_theme if obj_theme != "" else theme)
	o.global_position = pos
	o.merge_requested.connect(_on_merge_requested)
	o.detonated.connect(_on_detonated)
	orbs.add_child(o)
	return o

func _on_merge_requested(a: Orb, b: Orb) -> void:
	_merge.call_deferred(a, b)  # can't add/remove bodies inside a physics callback

func _on_detonated(o: Orb) -> void:
	explode.call_deferred(o.global_position, OrbData.SPECIALS.bomb.blast_radius, o)

func _merge(a: Orb, b: Orb) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b) \
			or a.is_queued_for_deletion() or b.is_queued_for_deletion():
		return
	var pos := (a.global_position + b.global_position) / 2.0
	var vel := (a.linear_velocity + b.linear_velocity) / 2.0
	var lvl := b.level if a.kind == "rainbow" else a.level  # rainbow adopts its partner's level
	var bonus := 0
	var special := a.kind != "" or b.kind != ""
	for o in [a, b]:
		if o.kind == "bonus":
			bonus += OrbData.SPECIALS.bonus.bonus
		o.queue_free()
	var base: int
	if lvl == OrbData.MAX_LEVEL:
		base = OrbData.MAX_MERGE_BONUS
	else:
		base = OrbData.get_level(lvl + 1).points
		var o := _spawn(lvl + 1, pos, "", a.theme)  # same theme in, same theme out
		o.landed = true
		o.linear_velocity = vel
		# RigidBody2D scale is reset by physics, so the pop is a draw-only scale.
		o.pop = 0.6
		var tw := o.create_tween()
		tw.tween_property(o, "pop", POP_SCALE, 0.08)
		tw.tween_property(o, "pop", 1.0, 0.1)
	var pts := GameState.add_merge(base + bonus)
	_merge_feedback(pos, lvl + 1, pts)
	Progress.record_merge(lvl + 1, pts, special)
	Audio.play(Themes.info(a.theme).sound)
	if lvl < OrbData.MAX_LEVEL:
		Progress.discover(a.theme, lvl + 1)
	mode.on_merge(lvl + 1)
	_refresh_hud()

## Removes orbs within radius (no points). Used by bomb orbs and the bomb power-up.
## Bombs caught in the blast are removed without detonating, so there are no chains.
func explode(pos: Vector2, radius: float, source: Orb) -> void:
	for o: Orb in orbs.get_children():
		if o == source or o.freeze or o.merged or o.is_queued_for_deletion():
			continue
		if o.global_position.distance_to(pos) < radius + o.radius * 0.5:
			o.merged = true
			o.queue_free()
	if is_instance_valid(source):
		source.queue_free()
	effects.ring(pos, radius, Color("#FF9A3C"))
	effects.burst(pos, Color("#FF9A3C"), true)
	effects.shake(8.0)
	UX.haptic(40)
	Audio.play("special")
	_refresh_hud()

## Merge juice: particles in the new orb's color, floating points, shake scaled by
## level, and a ring + praise for big merges. All visual; physics is untouched.
func _merge_feedback(pos: Vector2, new_level: int, pts: int) -> void:
	var lvl := mini(new_level, OrbData.MAX_LEVEL)
	var color: Color = Themes.object(theme, lvl).color
	if theme == Themes.DEFAULT:
		color = Cosmetics.orb_color(color)
	var big := new_level >= 5
	effects.burst(pos, color, big, Themes.particle_texture(theme))
	var combo := GameState.combo
	effects.float_text(pos, "+%d" % pts + (" x%d" % combo if combo >= 2 else ""), Design.GOLD if combo >= 2 else Design.TEXT)
	effects.shake_for_level(new_level)
	if big:
		effects.ring(pos, 40.0 + new_level * 10.0, color.lightened(0.3))
		effects.float_text(pos + Vector2(0, -50), PRAISE.get(new_level, "GREAT!"), Design.GOLD, 34)
	UX.haptic(20 if big else 10)

func _process(delta: float) -> void:
	if GameState.is_over:
		return
	mode.tick(delta / Engine.time_scale)  # modes count real seconds, even in slow motion
	ui.set_time(mode.hud_time(), mode.warn_at)

func _physics_process(delta: float) -> void:
	if GameState.is_over or not mode.danger_line:
		return
	var line: float = jar.danger_y()
	var worst := 0.0
	for o: Orb in orbs.get_children():
		if o.landed and not o.freeze and o.global_position.y < line:
			o.danger_time += delta
			worst = maxf(worst, o.danger_time / mode.danger_time)
			if o.danger_time >= mode.danger_time:
				end_game("GAME OVER")
				return
		else:
			o.danger_time = 0.0
	if not is_equal_approx(worst, _danger):
		_danger = worst
		jar.set_danger(worst)
		ui.set_danger(worst)

func end_game(reason: String, won := false) -> void:
	if GameState.is_over:
		return
	Engine.time_scale = 1.0
	GameState.end_reason = reason
	if won:
		GameState.end_info = mode.on_won()
		# Unique per completion, so the "double coins" ad reward can be granted once.
		GameState.end_info["completion_id"] = "%s:%d" % [GameState.challenge_id, Time.get_ticks_usec()]
	if continues_used == 0:  # a revived game counts once
		Monetization.ads.note_level_completed()
	GameState.record_mode_result(mode.id, GameState.score, won, mode.merges,
			int(GameState.end_info.get("coins", 0)), int(GameState.end_info.get("level", 0)))
	GameState.trigger_game_over()
	Progress.record_game(GameState.score)
	Audio.play("challenge_complete" if won else "game_over")
	get_tree().paused = true

func _refresh_hud() -> void:
	ui.set_objective(mode.objective_text())
	ui.refresh_powerups(powerups)

func _on_restart() -> void:
	if GameState.is_over:
		await _break_interstitial()
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()

## Starts the next campaign level (shown on the level-complete screen).
func _on_next_level() -> void:
	var next: String = GameState.end_info.get("next_id", "")
	if next == "":
		return
	await _break_interstitial()
	if GameState.mode_id == "campaign":
		GameState.start("campaign", next, Levels.get_by_id(next).difficulty)
	else:
		GameState.start(GameState.mode_id, next, GameState.difficulty)
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()

## Natural break after a finished game: an interstitial may show here (one per 4 games,
## never during play, never with Remove Ads). The flow continues either way.
func _break_interstitial() -> void:
	if not GameState.is_over:
		return
	ui.close_modals()
	if Monetization.ads.maybe_show_interstitial("level_complete"):
		await Monetization.ads.interstitial_finished

# --- Rewarded ad offers (always optional, reward only after the SDK confirms) ---------------

func can_offer_continue() -> bool:
	return GameState.end_reason == "GAME OVER" and mode.danger_line \
			and continues_used < int(MonetizationConfig.get_value("continue_per_game")) \
			and Monetization.ads.rewarded_available()

func _on_continue_requested() -> void:
	if not can_offer_continue():
		return
	if not Monetization.offer_rewarded("continue", revive, ui.on_ad_finished):
		ui.on_ad_finished(false)

## Clears the orbs that crossed the danger line and the top layer, then play resumes.
func revive() -> void:
	if not GameState.is_over:
		return
	continues_used += 1
	var line: float = jar.danger_y()
	var all: Array = orbs.get_children().filter(func(o): return not o.freeze and not o.is_queued_for_deletion())
	all.sort_custom(func(a, b): return a.global_position.y < b.global_position.y)
	for i in all.size():
		var o: Orb = all[i]
		if o.global_position.y < line + 90.0 or i < 3:
			o.merged = true
			o.queue_free()
	_danger = 0.0
	jar.set_danger(0.0)
	ui.set_danger(0.0)
	GameState.resume_after_continue()
	ui.hide_end_screen()
	get_tree().paused = false
	if _holder().orb == null and _reload_timer.is_stopped():
		_load_next()

func _on_double_requested() -> void:
	var info := GameState.end_info
	var coins := int(info.get("coins", 0))
	if coins <= 0 or not MonetizationConfig.get_value("double_level_coins"):
		return
	var event := "ad_double:" + str(info.get("completion_id", ""))
	if not Monetization.offer_rewarded("double_coins",
			func(): if RewardManager.grant_ad_reward(event, {"coins": coins}): ui.on_coins_doubled(coins * 2),
			ui.on_ad_finished):
		ui.on_ad_finished(false)

func _on_menu() -> void:
	GameState.return_page = "campaign" if mode.id == "campaign" else ("modes" if mode.id != "classic" else "")
	await _break_interstitial()
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MENU_SCENE)

## Background: vertical gradient (cosmetic color) with soft bokeh circles and a dot grid.
## Drawn once; extends past the play field for wider/taller screens.
func _draw() -> void:
	if theme != Themes.DEFAULT:
		Themes.draw_background(self, Rect2(-400, -300, 1190, 1450), theme)
		return
	var base := Cosmetics.bg_color()
	Design.draw_vgradient(self, Rect2(-400, -300, 1190, 1450), base.lightened(0.18), base.darkened(0.35))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 14:
		draw_circle(Vector2(rng.randf_range(-100, 490), rng.randf_range(0, 844)), rng.randf_range(20, 70),
				Color(1, 1, 1, 0.025))
	var dot := Color(1, 1, 1, 0.05)
	for x in range(-390, 790, 26):
		for y in range(-260, 1120, 26):
			draw_circle(Vector2(x, y), 1.5, dot)
