## Game-feel effects for the play field: particle bursts (pooled), floating text,
## expanding rings and camera shake. Visual only: nothing here touches physics.
## Also owns the Camera2D, which keeps the 390-wide play field centered on any aspect.
class_name Effects
extends Node2D

const POOL_SIZE := 6          # particle emitters, reused round-robin
const PARTICLES := 14
const MAX_TEXTS := 6          # floating labels alive at once
const SHAKE_DECAY := 9.0
const SHAKE_MAX := 14.0
## Shake strength per merged level (pixels); 0 for low levels keeps small merges calm.
const SHAKE_BY_LEVEL := {4: 2.0, 5: 4.0, 6: 6.0, 7: 9.0, 8: 12.0}
const PLAY_FIELD := Vector2(390, 844)
## Shows the play field this many px higher on screen (jar off the bottom edge). Visual only:
## world coordinates, physics and level layouts are unchanged.
const VIEW_SHIFT := 70.0

var shake_scale := 1.0        # configurable intensity multiplier
var camera := Camera2D.new()
var _pool: Array[CPUParticles2D] = []
var _next := 0
var _shake := 0.0
var _texts: Array[Label] = []

func _ready() -> void:
	z_index = 20
	camera.position = PLAY_FIELD / 2.0 + Vector2(0, VIEW_SHIFT)
	add_child(camera)
	camera.make_current()
	for i in POOL_SIZE:
		var p := CPUParticles2D.new()
		p.emitting = false
		p.one_shot = true
		p.amount = PARTICLES
		p.lifetime = 0.55
		p.explosiveness = 1.0
		p.spread = 180.0
		p.direction = Vector2.UP
		p.initial_velocity_min = 120.0
		p.initial_velocity_max = 280.0
		p.gravity = Vector2(0, 520)
		p.scale_amount_min = 3.0
		p.scale_amount_max = 6.0
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0))
		p.scale_amount_curve = curve
		add_child(p)
		_pool.append(p)
	set_process(false)

## Particle burst in the orb's color. big = higher-level merge (two emitters, faster).
func burst(pos: Vector2, color: Color, big := false, tex: Texture2D = null) -> void:
	for i in (2 if big and not GameState.reduced_motion else 1):
		var p := _pool[_next]
		_next = (_next + 1) % POOL_SIZE
		p.position = pos
		p.color = color.lightened(0.2 * i)
		p.initial_velocity_max = 380.0 if big else 280.0
		p.texture = tex  # theme particle (drop, bubble, sprinkle, heart); null = squares
		p.scale_amount_min = 0.25 if tex else 3.0
		p.scale_amount_max = 0.5 if tex else 6.0
		p.angle_max = 360.0 if tex else 0.0
		p.restart()

## Floating "+points" style text. Old labels are recycled past MAX_TEXTS.
func float_text(pos: Vector2, text: String, color := Design.TEXT, size := 26) -> void:
	if _texts.size() >= MAX_TEXTS:
		var old: Label = _texts.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Design.OUTLINE)
	l.add_theme_constant_override("outline_size", 7)
	l.size = Vector2(240, size * 1.6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = pos - l.size / 2.0
	l.pivot_offset = l.size / 2.0
	add_child(l)
	_texts.append(l)
	var tw := l.create_tween().set_ignore_time_scale().set_parallel()
	if not GameState.reduced_motion:
		l.scale = Vector2.ONE * 0.5
		tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 60, 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)
	tw.chain().tween_callback(func():
		_texts.erase(l)
		l.queue_free())

## Expanding ring for big merges and explosions.
func ring(pos: Vector2, radius: float, color: Color) -> void:
	if GameState.reduced_motion:
		return
	var fx := Node2D.new()
	fx.position = pos
	fx.draw.connect(func(): fx.draw_arc(Vector2.ZERO, radius, 0, TAU, 40, color, 6.0, true))
	fx.scale = Vector2.ONE * 0.3
	add_child(fx)
	var tw := fx.create_tween().set_ignore_time_scale().set_parallel()
	tw.tween_property(fx, "scale", Vector2.ONE, 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(fx, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(fx.queue_free)

## Adds shake (capped). Disabled by Reduced Motion.
func shake(amount: float) -> void:
	if GameState.reduced_motion or amount <= 0.0:
		return
	_shake = minf(_shake + amount * shake_scale, SHAKE_MAX)
	set_process(true)

func shake_for_level(level: int) -> void:
	shake(SHAKE_BY_LEVEL.get(level, 0.0))

# Only runs while shaking.
func _process(delta: float) -> void:
	_shake = maxf(_shake - SHAKE_DECAY * delta * maxf(_shake, 1.0) * 0.5, 0.0)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	if _shake <= 0.05:
		camera.offset = Vector2.ZERO
		set_process(false)

func active_effect_count() -> int:
	return get_child_count() - POOL_SIZE - 1  # minus emitters and camera
