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

func _ready() -> void:
	Engine.time_scale = 1.0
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
	powerups.setup(self)
	powerups.changed.connect(_refresh_hud)
	ui.restart_pressed.connect(_on_restart)
	ui.menu_pressed.connect(_on_menu)
	ui.next_pressed.connect(_on_next_level)
	ui.powerup_pressed.connect(powerups.use)
	ui.setup(mode)
	next_cfg = spawner.next()
	_load_next()

func _create_mode() -> GameMode:
	match GameState.mode_id:
		"time_attack":
			return TimeAttackMode.new()
		"relax":
			return RelaxMode.new()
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

func _load_next() -> void:
	if GameState.is_over or slingshot.orb != null or not mode.can_launch():
		_refresh_hud()
		return
	slingshot.load_orb(_spawn(next_cfg.level, slingshot.global_position, next_cfg.kind))
	next_cfg = spawner.next()
	ui.set_next(next_cfg)
	_refresh_hud()

func _on_launched(orb: Orb) -> void:
	powerups.record_launch(orb)
	mode.on_launch()
	Audio.play("launch")
	_reload_timer.start()
	_refresh_hud()

## Puts the last launched orb back in the slingshot. Caller (PowerUps) checks it is safe.
func undo_launch(snap: Dictionary) -> void:
	_reload_timer.stop()
	var waiting: Orb = slingshot.take_orb()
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
	slingshot.load_orb(_spawn(snap.level, slingshot.global_position, snap.kind))
	ui.set_next(next_cfg)

func _spawn(level: int, pos: Vector2, kind := "") -> Orb:
	var o: Orb = ORB_SCENE.instantiate()
	o.setup(level, kind)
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
		var o := _spawn(lvl + 1, pos)
		o.landed = true
		o.linear_velocity = vel
		# RigidBody2D scale is reset by physics, so the pop is a draw-only scale.
		o.pop = 0.6
		var tw := o.create_tween()
		tw.tween_property(o, "pop", POP_SCALE, 0.08)
		tw.tween_property(o, "pop", 1.0, 0.1)
	var pts := GameState.add_merge(base + bonus)
	_popup("+%d" % pts, pos)
	Progress.record_merge(lvl + 1, pts, special)
	Audio.play("merge")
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
	_explosion_fx(pos, radius)
	Audio.play("special")
	_refresh_hud()

func _explosion_fx(pos: Vector2, radius: float) -> void:
	var fx := Node2D.new()
	fx.position = pos
	fx.draw.connect(func(): fx.draw_circle(Vector2.ZERO, radius, Color(1, 0.6, 0.2, 0.5)))
	add_child(fx)
	fx.scale = Vector2.ONE * 0.2
	var tw := fx.create_tween().set_ignore_time_scale().set_parallel()
	tw.tween_property(fx, "scale", Vector2.ONE, 0.25)
	tw.tween_property(fx, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(fx.queue_free)

func _popup(text: String, pos: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.position = pos - Vector2(20, 20)
	add_child(l)
	var tw := l.create_tween().set_ignore_time_scale().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 50, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(l.queue_free)

func _process(delta: float) -> void:
	if GameState.is_over:
		return
	mode.tick(delta / Engine.time_scale)  # modes count real seconds, even in slow motion
	ui.set_time(mode.hud_time(), mode.warn_at)

func _physics_process(delta: float) -> void:
	if GameState.is_over or not mode.danger_line:
		return
	var line: float = jar.danger_y()
	for o: Orb in orbs.get_children():
		if o.landed and not o.freeze and o.global_position.y < line:
			o.danger_time += delta
			if o.danger_time >= mode.danger_time:
				end_game("GAME OVER")
				return
		else:
			o.danger_time = 0.0

func end_game(reason: String, won := false) -> void:
	if GameState.is_over:
		return
	Engine.time_scale = 1.0
	GameState.end_reason = reason
	if won:
		GameState.end_info = mode.on_won()
	GameState.trigger_game_over()
	Progress.record_game()
	Audio.play("challenge_complete" if won else "game_over")
	get_tree().paused = true

func _refresh_hud() -> void:
	ui.set_objective(mode.objective_text())
	ui.refresh_powerups(powerups)

func _on_restart() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()

## Starts the next campaign level (shown on the level-complete screen).
func _on_next_level() -> void:
	var next: String = GameState.end_info.get("next_id", "")
	if next == "":
		return
	GameState.start("campaign", next, Levels.get_by_id(next).difficulty)
	_on_restart()

func _on_menu() -> void:
	GameState.return_page = "campaign" if mode.id == "campaign" else ""
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file(MENU_SCENE)

func _draw() -> void:
	draw_rect(Rect2(-200, -200, 800, 1300), Cosmetics.bg_color())
	var dot := Color(1, 1, 1, 0.05)
	for x in range(0, 400, 26):
		for y in range(0, 860, 26):
			draw_circle(Vector2(x, y), 1.5, dot)
