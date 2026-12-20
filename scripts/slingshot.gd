## Holds the next orb; drag back and release to launch it.
extends Node2D

signal launched(orb: Orb)

const MAX_PULL := 120.0
const LAUNCH_POWER := 9.0   # velocity = pull * power (px/s per px)
const GRAB_RADIUS := 70.0
const PREVIEW_STEPS := 45

var orb: Orb
var dragging := false
var input_enabled := true  # off while a power-up (bomb aiming) owns the touch
var pull := Vector2.ZERO
var _touch_index := -1  # only the finger that grabbed the orb can launch it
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

## Removes and returns the waiting orb (used by undo), or null.
func take_orb() -> Orb:
	_cancel_drag()
	var o := orb
	orb = null
	return o

func load_orb(o: Orb) -> void:
	orb = o
	orb.freeze = true
	orb.global_position = to_global(_anchor)

# _unhandled_input: touches that hit UI controls never reach here.
func _unhandled_input(event: InputEvent) -> void:
	if orb == null or GameState.is_over or not input_enabled:
		_cancel_drag()
		return
	if event is InputEventScreenTouch:
		# make_input_local applies the stretch/canvas transform for any screen size.
		var p: Vector2 = make_input_local(event).position
		if event.pressed and not dragging and p.distance_to(_anchor) < GRAB_RADIUS:
			dragging = true
			_touch_index = event.index
		elif not event.pressed and dragging and event.index == _touch_index:
			dragging = false
			_release()
		else:
			return
	elif event is InputEventScreenDrag and dragging and event.index == _touch_index:
		var p: Vector2 = make_input_local(event).position
		pull = (p - _anchor).limit_length(MAX_PULL)
		orb.global_position = to_global(_anchor + pull)
	else:
		return
	get_viewport().set_input_as_handled()
	_update_visuals()

func _cancel_drag() -> void:
	if not dragging:
		return
	dragging = false
	pull = Vector2.ZERO
	if orb:
		orb.global_position = to_global(_anchor)
	_update_visuals()

func launch_velocity() -> Vector2:
	return -pull * LAUNCH_POWER

func _release() -> void:
	if pull.length() < 10:  # too small: treat as cancel
		pull = Vector2.ZERO
		orb.global_position = to_global(_anchor)
		return
	var v := launch_velocity()
	var o := orb
	o.global_position = to_global(_anchor + pull)
	o.freeze = false
	o.linear_velocity = v
	orb = null
	pull = Vector2.ZERO
	_update_visuals()
	launched.emit(o)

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
