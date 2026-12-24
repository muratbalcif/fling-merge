## Plays one clip with the same touches a finger sends (Input.parse_input_event), so the
## game itself runs unchanged. Used by phone_bot.gd on the phone and on the desktop.
extends Node

signal finished

const MAX_SECONDS := 54.0       # Shorts / Reels length, end screen included
const NEXT_LEVEL_BEFORE := 30.0 # a level won earlier than this goes on to the next one
const END_HOLD := 3.0           # end screen stays in the picture
const THINK_SECONDS := 0.3      # pause before a move; also what the search is spread over
const SEARCH_USEC := 4000       # search time per frame, so a slow phone keeps its frame rate
const IN_JAR := Jar.WIDTH / 2.0 - Jar.THICK / 2.0
const BOWL_Y := Jar.HEIGHT - Jar.WIDTH / 2.0

var _elapsed := 0.0
var _over_for := 0.0
var _think := 0.0
var _scene: Node
# Search: moves still to be rated, and the best so far.
var _moves: Array = []
var _best := {}
var _searching: Variant = null  # what the search is for (held orb, or a board's move count)
# Gesture in progress: finger goes from -> to, waits, lifts.
var _drag := {}
var _finger := Vector2.ZERO
var _finger_left := 0.0
var _belt_x := {}  # conveyor fruit -> best x to drop it at
var _ring := Node2D.new()

func start(plan: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the end screen pauses the tree
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	layer.add_child(_ring)
	_ring.draw.connect(_draw_ring)
	GameState.theme_id = plan.theme
	L.apply(plan.lang)
	GameState.start(plan.mode, plan.challenge, plan.difficulty)
	get_tree().paused = false
	get_tree().change_scene_to_file(GameModeRegistry.BOARD_SCENE if plan.mode in ["board", "target_hunt"] else GameModeRegistry.MAIN_SCENE)

func _process(delta: float) -> void:
	delta /= Engine.time_scale
	_elapsed += delta
	_finger_left = maxf(_finger_left - delta, 0.0)
	_ring.queue_redraw()
	if _elapsed >= MAX_SECONDS:
		_finish()
		return
	if get_tree().current_scene != _scene:
		_scene = get_tree().current_scene
		_searching = null
		_drag = {}
		_belt_x = {}
		_over_for = 0.0
	if not _drag.is_empty():
		_move_finger(delta)
		return
	if _scene is BoardGame:
		if _scene.finished:
			_after_game(delta)
		else:
			_play_board(delta)
	elif _scene != null and _scene.get("mode") is GameMode:
		if GameState.is_over:
			_after_game(delta)
		elif _scene.mode.control == "conveyor":
			_play_belt()
		else:
			_play_jar(delta)

func _finish() -> void:
	set_process(false)
	if not _drag.is_empty():
		_touch(_finger, false)
	finished.emit()

func _after_game(delta: float) -> void:
	_over_for += delta
	if _over_for < END_HOLD:
		return
	if _elapsed < NEXT_LEVEL_BEFORE:
		for b: Button in _scene.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and "Next" in [b.tooltip_text, b.text.left(4)]:
				_over_for = 0.0
				var at := b.get_global_transform_with_canvas() * (b.size / 2.0)
				_gesture(at, at, 0.05)
				return
	_finish()

# --- Search ---------------------------------------------------------------------------

## Rates _moves a few milliseconds per frame. True once all are rated and the pause is over.
func _search(delta: float, rate: Callable) -> bool:
	_think += delta
	var until := Time.get_ticks_usec() + SEARCH_USEC
	while not _moves.is_empty() and Time.get_ticks_usec() < until:
		var m: Dictionary = _moves.pop_back()
		var v: float = rate.call(m)
		if _best.is_empty() or v > _best.value:
			_best = m
			_best.value = v
	return _moves.is_empty() and _think >= THINK_SECONDS

func _new_search(key: Variant, moves: Array) -> void:
	_searching = key
	_moves = moves
	_best = {}
	_think = 0.0

# --- Jar modes ------------------------------------------------------------------------

func _play_jar(delta: float) -> void:
	var ctl: Node2D = _scene.controller
	var holder: Node2D = ctl if ctl else _scene.slingshot
	var orb: Orb = holder.orb
	if orb == null:
		_searching = null
		return
	if not is_same(_searching, orb):
		_new_search(orb, _drops(orb) if ctl else _pulls())
	if not _search(delta, func(m): return _rate(orb, m.at, m.vel)):
		return
	if _best.is_empty():
		return
	var to_screen := holder.get_global_transform_with_canvas()
	if ctl:
		_gesture(to_screen * Vector2(ctl._x, DropController.HOLD_Y), to_screen * Vector2(_best.x, DropController.HOLD_Y), 0.3)
	else:
		_gesture(to_screen * holder._anchor, to_screen * (holder._anchor + _best.pull), 0.45)

## Every pull a finger can reach from the slingshot without leaving the screen.
func _pulls() -> Array:
	var s: Node2D = _scene.slingshot
	var out := []
	for deg in range(40, 88, 2):
		for length in range(60, 121, 5):
			var pull := Vector2.from_angle(deg_to_rad(180.0 - deg)) * length
			if (s.get_global_transform_with_canvas() * (s._anchor + pull)).x > 8.0:
				out.append({"pull": pull, "at": s.to_global(s._anchor + pull), "vel": -pull * s.LAUNCH_POWER})
	return out

func _drops(orb: Orb) -> Array:
	var ctl: DropController = _scene.controller
	var lim := Jar.WIDTH / 2.0 - Jar.THICK - orb.radius
	return range(25).map(func(i):
		var x := lerpf(-lim, lim, i / 24.0)
		return {"x": x, "at": ctl.to_global(Vector2(x, DropController.HOLD_Y)), "vel": Vector2(0, 60)})

func _play_belt() -> void:
	var ctl: ConveyorController = _scene.controller
	for o: Orb in ctl.items:
		if not is_instance_valid(o):
			continue
		var x := ctl.to_local(o.global_position).x
		var lim := Jar.WIDTH / 2.0 - Jar.THICK - o.radius - 2.0
		if x * ctl._dir < -lim:
			continue
		if not _belt_x.has(o):
			var best := -INF
			for i in 21:
				var at := lerpf(-lim, lim, i / 20.0)
				var v := _rate(o, ctl.to_global(Vector2(at, ConveyorController.BELT_Y)), Vector2(ctl.mode.belt_speed() * ctl._dir * 0.3, 40))
				if absf(at) < ConveyorMode.PERFECT_RANGE * 0.6:
					v += 25.0  # "PERFECT" drop bonus
				if v > best:
					best = v
					_belt_x[o] = at
		if (x - _belt_x[o]) * ctl._dir >= 0.0:
			_belt_x[o] = INF * ctl._dir  # one tap per fruit
			var p := o.get_global_transform_with_canvas().origin
			_gesture(p, p, 0.05)
			return

## How good it is to let an orb fly from `at` with `vel`: follows it to the first thing it
## touches. Same integrator as the game (and as the slingshot's own preview).
func _rate(orb: Orb, at: Vector2, vel: Vector2) -> float:
	var jar: Jar = _scene.jar
	var others := _settled(orb)
	var g: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	var dt := 1.0 / Engine.physics_ticks_per_second
	var lim := IN_JAR - orb.radius
	var inside := false
	for i in 240:
		vel.y += g * dt
		at += vel * dt
		var q := at - jar.global_position
		if q.y < -orb.radius:
			continue
		if not inside:
			if absf(q.x) > lim:
				if q.y > 0.0 and (q.x > 0.0 or vel.y > 0.0) or absf(q.x) < Jar.WIDTH / 2.0 + Jar.THICK + orb.radius:
					return -1000.0  # misses the jar or clips its rim
				continue
			inside = true
		if absf(q.x) > lim:  # inner wall: orbs barely bounce
			at.x = jar.global_position.x + clampf(q.x, -lim, lim)
			vel.x *= -0.15
		for ob: Node2D in _scene.get_node("Obstacles").get_children():
			var d := ob.to_local(at)
			var gap: float = d.length() - ob.radius if ob.kind == "bumper" else (d.abs() - ob.size / 2.0).max(Vector2.ZERO).length()
			if gap < orb.radius:
				return 90.0 if ob.kind == "breakable" else _rate_spot(orb, at, null, others) - 15.0
		for o: Orb in others:
			if o.global_position.distance_to(at) < o.radius + orb.radius:
				return _rate_spot(orb, at, o, others)
		if q.y > BOWL_Y and Vector2(q.x, q.y - BOWL_Y).length() > lim:
			return _rate_spot(orb, at, null, others)
	return -1000.0

func _rate_spot(orb: Orb, at: Vector2, hit: Orb, others: Array) -> float:
	var height: float = at.y - _scene.jar.danger_y()
	if orb.kind == "bomb":
		return others.filter(func(o): return o.global_position.distance_to(at) < 85.0 + o.radius * 0.5).size() * 10.0
	if hit and _merges(orb, hit):
		var v := 100.0 + 8.0 * hit.level
		for o: Orb in others:  # the merged orb may meet its own twin next
			if o.level == hit.level + 1 and o.global_position.distance_to(hit.global_position) < (o.radius + hit.radius) * 1.3:
				v += 30.0
		return v + height * 0.05
	var v := height * 0.12 - (200.0 if height < orb.radius else 0.0)
	for o: Orb in others:
		var gap: float = maxf(o.global_position.distance_to(at) - o.radius - orb.radius, 0.0)
		if _merges(orb, o):
			v = maxf(v, v + 45.0 * exp(-gap / 50.0))
		elif gap < 6.0:
			v -= 4.0 * (absi(o.level - orb.level) - 1)  # keep neighbouring levels together
	return v

func _settled(except: Orb) -> Array:
	return _scene.orbs.get_children().filter(func(o: Orb):
		return o != except and not o.freeze and not o.merged and not o.is_queued_for_deletion())

## Orb.can_merge without its "not held" rule: the orb being aimed is still frozen.
func _merges(a: Orb, b: Orb) -> bool:
	if a.theme != b.theme or "bomb" in [a.kind, b.kind] or (a.kind == "rainbow" and b.kind == "rainbow"):
		return false
	return a.level == b.level or "rainbow" in [a.kind, b.kind]

# --- Board modes ----------------------------------------------------------------------

func _play_board(delta: float) -> void:
	var m: BoardModel = _scene.model
	if not is_same(_searching, m.moves_used):
		var moves := []
		for from in m.fruit_cells():
			for to in m.free_cells():
				moves.append({"from": from, "to": to})
		_new_search(m.moves_used, moves)
	if not _search(delta, _rate_move) or _best.is_empty():
		return
	var grid: Control = _scene._grid
	var cell := grid.size.x / m.n
	var center := func(c: int) -> Vector2:
		return grid.get_global_transform_with_canvas() * (Vector2(c % m.n + 0.5, floorf(c / float(m.n)) + 0.5) * cell)
	_gesture(center.call(_best.from), center.call(_best.to), 0.35)
	_searching = null

## Tries the move on a copy of the board, without the random fruit that follows it.
func _rate_move(move: Dictionary) -> float:
	var m: BoardModel = _scene.model
	var copy := BoardModel.new()
	copy.n = m.n
	copy.cells = m.cells.duplicate()
	copy.specials = m.specials
	copy.cells[move.to] = copy.cells[move.from]
	copy.cells[move.from] = 0
	var level: int = copy.cells[move.to]
	copy.resolve(move.to)
	var v := float(copy.score) + 20.0 * copy.max_chain
	for nb in copy.neighbors(move.to):  # sets up the next chain
		if copy.cells[nb] == copy.cells[move.to] + 1:
			v += 4.0
	for nb in m.neighbors(move.from):  # a smaller neighbour was waiting for this fruit
		if m.cells[nb] == level - 1:
			v -= 2.0
	return v

# --- Finger ---------------------------------------------------------------------------

## Screen positions (root canvas). from == to is a tap.
func _gesture(from: Vector2, to: Vector2, seconds: float) -> void:
	_drag = {"from": from, "to": to, "t": 0.0, "seconds": seconds}
	_touch(from, true)

func _move_finger(delta: float) -> void:
	_drag.t += delta
	var at: Vector2 = _drag.from.lerp(_drag.to, ease(minf(_drag.t / _drag.seconds, 1.0), -2.0))
	if at != _finger:
		var e := InputEventScreenDrag.new()
		e.position = get_tree().root.get_final_transform() * at
		e.relative = get_tree().root.get_final_transform().basis_xform(at - _finger)
		Input.parse_input_event(e)
		_finger = at
	_finger_left = 0.35
	if _drag.t >= _drag.seconds + (0.12 if _drag.from != _drag.to else 0.0):
		_drag = {}
		_touch(at, false)

func _touch(at: Vector2, pressed: bool) -> void:
	_finger = at
	_finger_left = 0.35
	var e := InputEventScreenTouch.new()
	e.position = get_tree().root.get_final_transform() * at
	e.pressed = pressed
	Input.parse_input_event(e)

func _draw_ring() -> void:
	var a := _finger_left / 0.35
	if a > 0.0:
		_ring.draw_circle(_finger, 15.0, Color(1, 1, 1, 0.45 * a), true, -1.0, true)
		_ring.draw_arc(_finger, 17.0 + 14.0 * (1.0 - a), 0.0, TAU, 40, Color(1, 1, 1, 0.9 * a), 2.5, true)
