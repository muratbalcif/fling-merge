## Fruit Rain input: the held fruit follows the finger horizontally above the jar;
## lifting the finger drops it. A dashed guide shows where it will fall.
class_name DropController
extends Node2D

signal launched(orb: Orb)

const HOLD_Y := -46.0  # above the jar top (jar-local)

var main: Node
var orb: Orb
var _x := 0.0          # jar-local x of the held fruit
var _touch := -1

func setup(m: Node) -> void:
	main = m
	position = m.jar.position
	z_index = 5

func hold_position() -> Vector2:
	return to_global(Vector2(_x, HOLD_Y))

func load_orb(o: Orb) -> void:
	orb = o
	orb.freeze = true
	_x = clampf(_x, -_limit(), _limit())
	orb.global_position = hold_position()
	queue_redraw()

func take_orb() -> Orb:
	var o := orb
	orb = null
	queue_redraw()
	return o

func _limit() -> float:
	return Jar.WIDTH / 2.0 - Jar.THICK - (orb.radius if orb else 20.0)

func _unhandled_input(event: InputEvent) -> void:
	if orb == null or GameState.is_over or main.powerups.targeting:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch == -1:
			_touch = event.index
			_move(make_input_local(event).position.x)
		elif not event.pressed and event.index == _touch:
			_touch = -1
			_move(make_input_local(event).position.x)
			drop()
		else:
			return
	elif event is InputEventScreenDrag and event.index == _touch:
		_move(make_input_local(event).position.x)
	else:
		return
	get_viewport().set_input_as_handled()

func _move(x: float) -> void:
	_x = clampf(x, -_limit(), _limit())
	if orb:
		orb.global_position = hold_position()
	queue_redraw()

## Releases the held fruit straight down. Returns false when nothing is held.
func drop(at_x := NAN) -> bool:
	if orb == null or GameState.is_over:
		return false
	if not is_nan(at_x):
		_move(at_x)
	var o := orb
	orb = null
	o.freeze = false
	o.linear_velocity = Vector2(0, 60)
	queue_redraw()
	launched.emit(o)
	return true

func _draw() -> void:
	if orb == null:
		return
	var y := HOLD_Y + orb.radius + 6
	while y < Jar.HEIGHT - 20:  # guide line where the fruit will fall
		draw_line(Vector2(_x, y), Vector2(_x, y + 10), Color(1, 1, 1, 0.35), 3.0)
		y += 22
