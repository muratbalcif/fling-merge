## Wires everything: spawns orbs, does merges, checks game over.
extends Node2D

const ORB_SCENE := preload("res://scenes/Orb.tscn")
const GAME_OVER_TIME := 2.0
const RELOAD_DELAY := 0.4
const POP_SCALE := 1.25  # merge "pop" tween peak scale

@onready var jar := $Jar
@onready var orbs := $Orbs
@onready var slingshot := $Slingshot
@onready var ui := $UI

var next_level := 1

func _ready() -> void:
	GameState.reset()
	next_level = _random_level()
	slingshot.launched.connect(_on_launched)
	ui.restart_pressed.connect(_on_restart)
	_load_next()

func _random_level() -> int:
	return randi_range(1, 3)

func _load_next() -> void:
	slingshot.load_orb(_spawn(next_level, slingshot.global_position))
	next_level = _random_level()
	ui.set_next(next_level)

func _on_launched() -> void:
	await get_tree().create_timer(RELOAD_DELAY).timeout
	if not GameState.is_over:
		_load_next()

func _spawn(level: int, pos: Vector2) -> Orb:
	var o: Orb = ORB_SCENE.instantiate()
	o.setup(level)
	o.global_position = pos
	o.merge_requested.connect(_on_merge_requested)
	orbs.add_child(o)
	return o

func _on_merge_requested(a: Orb, b: Orb) -> void:
	_merge.call_deferred(a, b)  # can't add/remove bodies inside a physics callback

func _merge(a: Orb, b: Orb) -> void:
	if not is_instance_valid(a) or not is_instance_valid(b):
		return
	var pos := (a.global_position + b.global_position) / 2.0
	var vel := (a.linear_velocity + b.linear_velocity) / 2.0
	var lvl := a.level
	a.queue_free()
	b.queue_free()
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
	_popup("+%d" % GameState.add_merge(base), pos)

func _popup(text: String, pos: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 22)
	l.position = pos - Vector2(20, 20)
	add_child(l)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 50, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(l.queue_free)

func _physics_process(delta: float) -> void:
	if GameState.is_over:
		return
	var line: float = jar.danger_y()
	for o in get_tree().get_nodes_in_group("orbs"):
		if o.landed and not o.freeze and o.global_position.y < line:
			o.danger_time += delta
			if o.danger_time >= GAME_OVER_TIME:
				GameState.trigger_game_over()
				get_tree().paused = true
				return
		else:
			o.danger_time = 0.0

func _on_restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _draw() -> void:
	var dot := Color(1, 1, 1, 0.05)
	for x in range(0, 400, 26):
		for y in range(0, 860, 26):
			draw_circle(Vector2(x, y), 1.5, dot)
