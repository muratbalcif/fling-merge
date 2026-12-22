## Conveyor Merge belt above the jar. Fruit enters at one end and rides across; a tap
## drops the fruit that is over the jar opening. Spacing keeps one fruit at a time in
## the drop zone, so every fruit gets a fair chance.
class_name ConveyorController
extends Node2D

signal launched(orb: Orb)

const BELT_Y := -70.0      # jar-local
const HALF := 250.0        # belt half length
const SPACING := 150.0

var main: Node
var mode: ConveyorMode
var items: Array[Orb] = []
var _dir := 1.0
var _belt_t := 0.0

func setup(m: Node) -> void:
	main = m
	mode = m.mode
	position = m.jar.position
	z_index = 5

func hold_position() -> Vector2:
	return to_global(Vector2(-HALF * _dir, BELT_Y))

func load_orb(o: Orb) -> void:  # fed by Main: a new fruit enters the belt
	o.freeze = true
	o.global_position = hold_position()
	items.append(o)

func take_orb() -> Orb:
	return null

## Main asks whether a new fruit may enter (keeps spacing).
func wants_orb() -> bool:
	if _wanted_dir() != _dir:
		return false  # let the belt empty, then flip
	for o in items:
		if absf(to_local(o.global_position).x - (-HALF * _dir)) < SPACING:
			return false
	return true

func _wanted_dir() -> float:
	if mode.layout == "pingpong":
		return 1.0 if int(mode.elapsed / 12.0) % 2 == 0 else -1.0
	return -1.0 if mode.layout == "reverse" else 1.0

func _physics_process(delta: float) -> void:
	if GameState.is_over or mode == null:
		return
	var want := _wanted_dir()
	if want != _dir and items.is_empty():
		_dir = want  # direction only flips when the belt is empty: no surprise reversals
	var v := mode.belt_speed() * _dir * delta
	_belt_t += v
	for o in items.duplicate():
		if not is_instance_valid(o):
			items.erase(o)
			continue
		o.global_position.x += v
		if absf(to_local(o.global_position).x) > HALF + 10:
			items.erase(o)
			o.queue_free()
			mode.on_missed()
			main.effects.float_text(o.global_position, "MISS", Design.DANGER)
	if wants_orb():
		main.feed_controller()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_over or main.powerups.targeting:
		return
	if event is InputEventScreenTouch and event.pressed:
		drop()
		get_viewport().set_input_as_handled()

## Drops the fruit over the opening (closest to center). Returns false if none is there.
func drop() -> bool:
	var best: Orb = null
	for o in items:
		var x := to_local(o.global_position).x
		if absf(x) < Jar.WIDTH / 2.0 - Jar.THICK - o.radius and (best == null or absf(x) < absf(to_local(best.global_position).x)):
			best = o
	if best == null:
		return false
	items.erase(best)
	var dx := to_local(best.global_position).x
	best.freeze = false
	best.linear_velocity = Vector2(mode.belt_speed() * _dir * 0.3, 40)
	var bonus := mode.on_drop_timing(dx)
	if bonus > 0:
		main.effects.float_text(best.global_position, L.t("PERFECT +%d") % bonus, Design.GOLD)
		Audio.play("star")
	launched.emit(best)
	return true

func _draw() -> void:
	var y := BELT_Y + 26
	draw_rect(Rect2(-HALF, y, HALF * 2, 12), Color("#2B2346"))
	for i in 24:  # moving stripes show direction and speed
		var x := fposmod(i * 42.0 + _belt_t, HALF * 2) - HALF
		draw_line(Vector2(x, y + 2), Vector2(x + 14, y + 10), Color(1, 1, 1, 0.25), 3.0)
	draw_circle(Vector2(-HALF, y + 6), 9, Color("#4A3F75"))
	draw_circle(Vector2(HALF, y + 6), 9, Color("#4A3F75"))
	var zone := Jar.WIDTH / 2.0 - Jar.THICK
	draw_rect(Rect2(-zone, BELT_Y - 34, zone * 2, 60), Color(1, 1, 1, 0.05))
	draw_line(Vector2(0, BELT_Y - 40), Vector2(0, BELT_Y - 30), Design.GOLD, 4.0)  # perfect marker
	draw_line(Vector2(0, y + 14), Vector2(0, y + 24), Design.GOLD, 4.0)
