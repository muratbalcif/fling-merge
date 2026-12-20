## Holds the next orb; drag back and release to launch it.
extends Node2D

signal launched

const MAX_PULL := 120.0
const LAUNCH_POWER := 9.0   # velocity = pull * power (px/s per px)
const GRAB_RADIUS := 70.0
const PREVIEW_STEPS := 45

var orb: Orb
var dragging := false
var pull := Vector2.ZERO
var _anchor := Vector2(0, -60)  # where the orb rests, between the fork tips
var _bands: Array[Line2D] = []

func _ready() -> void:
	for tip in [Vector2(-22, -66), Vector2(22, -66)]:
		var l := Line2D.new()
		l.width = 5
		l.default_color = Color("#FF7FB0")
		l.points = PackedVector2Array([tip, _anchor])
		add_child(l)
		_bands.append(l)

func load_orb(o: Orb) -> void:
	orb = o
	orb.freeze = true
	orb.global_position = to_global(_anchor)

func _unhandled_input(event: InputEvent) -> void:
	if orb == null or GameState.is_over:
		return
	if event is InputEventScreenTouch:
		var p := to_local(get_canvas_transform().affine_inverse() * event.position)
		if event.pressed and p.distance_to(_anchor) < GRAB_RADIUS:
			dragging = true
		elif not event.pressed and dragging:
			dragging = false
			_release()
	elif event is InputEventScreenDrag and dragging:
		var p := to_local(get_canvas_transform().affine_inverse() * event.position)
		pull = (p - _anchor).limit_length(MAX_PULL)
		orb.global_position = to_global(_anchor + pull)
	_update_visuals()

func launch_velocity() -> Vector2:
	return -pull * LAUNCH_POWER

func _release() -> void:
	if pull.length() < 10:  # too small: treat as cancel
		pull = Vector2.ZERO
		orb.global_position = to_global(_anchor)
		return
	var v := launch_velocity()
	orb.freeze = false
	orb.linear_velocity = v
	orb = null
	pull = Vector2.ZERO
	launched.emit()

func _update_visuals() -> void:
	var end := _anchor + pull
	for b in _bands:
		b.set_point_position(1, end)
	queue_redraw()

func _draw() -> void:
	var wood := Color("#8B5A2B")
	draw_line(Vector2(0, 40), Vector2(0, -20), wood, 10)
	draw_line(Vector2(0, -18), Vector2(-22, -66), wood, 8)
	draw_line(Vector2(0, -18), Vector2(22, -66), wood, 8)
	if not dragging or orb == null:
		return
	# Step exactly like Godot's integrator (semi-implicit Euler) so preview == flight.
	var g := Vector2(0, ProjectSettings.get_setting("physics/2d/default_gravity"))
	var dt := 1.0 / Engine.physics_ticks_per_second
	var pos := _anchor + pull
	var vel := launch_velocity()
	for i in PREVIEW_STEPS * 3:
		vel += g * dt
		pos += vel * dt
		if i % 3 == 0:
			draw_circle(pos, 3.0, Color(1, 1, 1, 0.8 - 0.6 * i / (PREVIEW_STEPS * 3.0)))
