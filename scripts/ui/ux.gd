## Autoload "UX": applies the design theme app-wide, gives every button press feedback
## (scale + click sound + light haptic), and provides the shared animation helpers.
## All motion helpers respect the Reduced Motion setting.
extends Node

const HAPTIC_GAP_MS := 80
const PRESS_SCALE := 0.94

var _last_haptic := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.theme = Design.theme()
	L.apply(GameState.language)
	get_tree().node_added.connect(_on_node_added)

func reduced_motion() -> bool:
	return GameState.reduced_motion

# Every BaseButton gets the same press feedback without per-screen wiring.
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.pressed.is_connected(_click):  # re-added nodes (toolbar lift) keep theirs
		n.button_down.connect(_press_feedback.bind(n))
		n.pressed.connect(_click)

func _press_feedback(b: Control) -> void:
	if reduced_motion() or not b.is_inside_tree():
		return
	b.pivot_offset = b.size / 2.0
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE * PRESS_SCALE, 0.05)
	tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _click() -> void:
	Audio.play("click")
	haptic(8)

## Short vibration on phones, throttled; respects the Haptics setting.
func haptic(ms: int) -> void:
	if not GameState.haptics or not OS.has_feature("mobile"):
		return
	var now := Time.get_ticks_msec()
	if now - _last_haptic < HAPTIC_GAP_MS:
		return
	_last_haptic = now
	Input.vibrate_handheld(ms)

## Safe-area insets (notch / home bar) in canvas units: Vector2(top, bottom).
func safe_insets(vp: Viewport) -> Vector2:
	if not OS.has_feature("mobile"):  # desktop "safe area" is monitor layout, not notches
		return Vector2.ZERO
	var screen := DisplayServer.screen_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if screen.y <= 0 or safe.size.y <= 0:
		return Vector2.ZERO
	var k: float = vp.get_visible_rect().size.y / float(screen.y)
	return Vector2(maxf(safe.position.y, 0) * k, maxf(screen.y - safe.end.y, 0) * k)

# --- Animation helpers ----------------------------------------------------------

## Pops a control or node in from small scale (e.g. modals, stars, new items).
func pop_in(n: CanvasItem, delay := 0.0, from := 0.6) -> void:
	if reduced_motion():
		return
	if n is Control:
		n.pivot_offset = n.size / 2.0
	n.scale = Vector2.ONE * from
	n.modulate.a = 0.0
	var tw := n.create_tween().set_parallel()
	tw.tween_property(n, "scale", Vector2.ONE, 0.32).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "modulate:a", 1.0, 0.18).set_delay(delay)

func fade_in(n: CanvasItem, dur := 0.2) -> void:
	if reduced_motion():
		return
	n.modulate.a = 0.0
	n.create_tween().tween_property(n, "modulate:a", 1.0, dur)

## Card entrance: the page's blocks pop in one after another (top to bottom).
func stagger_in(c: Control) -> void:
	if reduced_motion():
		return
	var kids := c.get_children().filter(func(k): return k is Control)
	for k in kids:
		k.modulate.a = 0.0
	await get_tree().process_frame  # sizes are known after one layout pass
	for i in kids.size():
		if not is_instance_valid(kids[i]):  # page left already; test before the typed assignment
			continue
		var k: Control = kids[i]
		k.pivot_offset = k.size / 2.0
		k.scale = Vector2.ONE * 0.9
		var d := minf(i * 0.05, 0.4)
		var tw := k.create_tween().set_parallel()
		tw.tween_property(k, "scale", Vector2.ONE, 0.34).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(k, "modulate:a", 1.0, 0.2).set_delay(d)

## Screen transition: content slides up slightly while fading in.
func page_in(c: Control) -> void:
	if reduced_motion():
		return
	c.modulate.a = 0.0
	await get_tree().process_frame  # the container places c first; before that its position is wrong
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, 0.22)
	tw.tween_property(c, "position:y", c.position.y, 0.28).from(c.position.y + 24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if c.get_parent() is Container:  # overlapping transitions must not leave c shifted
		tw.chain().tween_callback(c.get_parent().queue_sort)

## Modal exit: shrink + fade, then run cb (e.g. queue_free).
func pop_out(n: CanvasItem, cb: Callable) -> void:
	if reduced_motion():
		cb.call()
		return
	if n is Control:
		n.pivot_offset = n.size / 2.0
	var tw := n.create_tween().set_parallel()
	tw.tween_property(n, "scale", Vector2.ONE * 0.85, 0.14)
	tw.tween_property(n, "modulate:a", 0.0, 0.14)
	tw.chain().tween_callback(cb)

## Gentle endless pulse (current level node, PLAY button). One looping tween per node.
func pulse(n: CanvasItem, amount := 0.06, period := 1.2) -> void:
	if reduced_motion():
		return
	if n is Control:
		n.pivot_offset = n.size / 2.0
	var tw := n.create_tween().set_loops()
	tw.tween_property(n, "scale", Vector2.ONE * (1.0 + amount), period / 2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "scale", Vector2.ONE, period / 2).set_trans(Tween.TRANS_SINE)

## Counts a label up (coin rewards, score summary).
func count_up(l: Label, to: int, fmt := "%d", dur := 0.8) -> void:
	if reduced_motion() or to <= 0:
		l.text = fmt % to
		return
	l.create_tween().tween_method(func(v: float): l.text = fmt % int(v), 0.0, float(to), dur)
