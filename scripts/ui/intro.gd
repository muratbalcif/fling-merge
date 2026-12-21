## First-launch intro: 4 illustrated steps (launch, merge, grow, danger line).
## Container layout; art is drawn with the selected theme (Classic falls back to Fruit).
## Finishing or skipping saves GameState.intro_done and opens the menu.
class_name Intro
extends Control

const MENU_SCENE := "res://scenes/Menu.tscn"
const STEPS := [
	["Fırlat ve Eğlenceye Başla!", "Meyveleri hedeflediğin noktaya fırlat."],
	["Aynı Meyveleri Birleştir!", "Aynı meyveleri bir araya getirerek yeni meyveler oluştur."],
	["Daha Büyük Meyveler Oluştur!", "Birleştirmeye devam et, daha büyük ve özel meyveleri keşfet."],
	["Tehlike Çizgisine Dikkat!", "Meyveler üst sınıra ulaşırsa oyun sona erer. Stratejik hareket et!"],
]

var step := 0
var _t := 0.0
var _content := VBoxContainer.new()
var _art := Control.new()
var _title: Label
var _desc: Label
var _dots := Control.new()
var _back: Button
var _next: Button
var _done := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Design.theme()
	add_child(MenuBackground.new())
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var insets := UX.safe_insets(get_viewport())
	for side in ["left", "right"]:
		safe.add_theme_constant_override("margin_" + side, Design.S_L)
	safe.add_theme_constant_override("margin_top", int(Design.S_M + insets.x))
	safe.add_theme_constant_override("margin_bottom", int(Design.S_L + insets.y))
	add_child(safe)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Design.S_M)
	safe.add_child(col)

	var top := HBoxContainer.new()
	_back = _small_button("‹ Geri", back)
	top.add_child(_back)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(_small_button("Atla", finish))
	col.add_child(top)

	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", Design.S_M)
	col.add_child(_content)
	_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_art.custom_minimum_size = Vector2(0, 220)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	_content.add_child(_art)
	_title = UIKit.label("", 30, Design.TEXT)
	_content.add_child(_title)
	_desc = UIKit.label("", UIKit.SIZE_BODY, UIKit.DIM)
	_desc.custom_minimum_size.y = 56
	_content.add_child(_desc)

	_dots.custom_minimum_size = Vector2(0, 24)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	col.add_child(_dots)
	_next = UIKit.button("", next, 64, "PrimaryButton")
	_next.add_theme_font_size_override("font_size", 24)
	col.add_child(_next)
	_show(0)
	set_process(not UX.reduced_motion())

func _small_button(text: String, cb: Callable) -> Button:
	var b := UIKit.button(text, cb, 52)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 96
	return b

func _process(delta: float) -> void:
	_t += delta
	_art.queue_redraw()

func _show(i: int) -> void:
	step = clampi(i, 0, STEPS.size() - 1)
	_title.text = STEPS[step][0]
	_desc.text = STEPS[step][1]
	_back.visible = step > 0
	_next.text = "Oyuna Başla" if step == STEPS.size() - 1 else "Devam Et"
	_t = 0.0
	_art.queue_redraw()
	_dots.queue_redraw()
	UX.page_in(_content)

func next() -> void:
	if step >= STEPS.size() - 1:
		finish()
	else:
		_show(step + 1)

func back() -> void:
	if step > 0:
		_show(step - 1)

## Done or skipped: remember it, then open the menu (once).
func finish() -> void:
	if _done:
		return
	_done = true
	GameState.intro_done = true
	GameState.save_stats()
	if is_inside_tree():
		get_tree().change_scene_to_file(MENU_SCENE)

# --- Drawing -------------------------------------------------------------------------------

func _draw_dots() -> void:
	var n := STEPS.size()
	var c := _dots.size / 2.0
	for i in n:  # current step is a wide pill, not just a different color
		var x := c.x + (i - (n - 1) / 2.0) * 26.0
		if i == step:
			_dots.draw_rect(Rect2(x - 12, c.y - 6, 24, 12), Design.GOLD)
			_dots.draw_circle(Vector2(x - 6, c.y), 6, Design.GOLD)
			_dots.draw_circle(Vector2(x + 6, c.y), 6, Design.GOLD)
		else:
			_dots.draw_circle(Vector2(x, c.y), 6, Color(1, 1, 1, 0.35))

func _orb(at: Vector2, r: float, lvl: int, rot := 0.0) -> void:
	_art.draw_set_transform(at, rot)
	Orb.draw_orb(_art, Vector2.ZERO, r, lvl, "", Splash.art_theme())
	_art.draw_set_transform(Vector2.ZERO)

func _draw_art() -> void:
	var s := _art.size
	var u := minf(s.x, s.y) / 300.0  # scale unit: art fits any aspect ratio
	var c := s / 2.0
	var t := fmod(_t, 2.4) / 2.4 if not UX.reduced_motion() else 0.6
	match step:
		0: _art_launch(c, u, t)
		1: _art_merge(c, u, t)
		2: _art_grow(c, u, t)
		3: _art_danger(c, u, t)

func _art_launch(c: Vector2, u: float, t: float) -> void:
	var base := c + Vector2(-80, 100) * u
	var fork := Color("#8B5A2B")
	_art.draw_line(base, base + Vector2(0, -50) * u, fork, 10 * u)
	_art.draw_line(base + Vector2(0, -50) * u, base + Vector2(-22, -85) * u, fork, 9 * u)
	_art.draw_line(base + Vector2(0, -50) * u, base + Vector2(22, -85) * u, fork, 9 * u)
	var target := c + Vector2(90, -70) * u
	_art.draw_arc(target, 30 * u, 0, TAU, 32, Design.GOLD, 4 * u)
	_art.draw_arc(target, 14 * u, 0, TAU, 24, Design.GOLD, 4 * u)
	var start := base + Vector2(0, -85) * u
	var ctrl := c + Vector2(0, -150) * u
	for i in range(1, 10):  # dotted trajectory
		var k := i / 10.0
		_art.draw_circle(_bez(start, ctrl, target, k), 3 * u, Color(1, 1, 1, 0.5))
	var fly := clampf(t * 1.4, 0.0, 1.0)
	if fly < 1.0:  # band pulled back, then released
		var pull := start + Vector2(-26, 22) * u * (1.0 - fly * 4.0 if fly < 0.25 else 0.0)
		_art.draw_line(base + Vector2(-22, -85) * u, pull, Color("#5A3A1A"), 4 * u)
		_art.draw_line(base + Vector2(22, -85) * u, pull, Color("#5A3A1A"), 4 * u)
	var p := start if fly < 0.25 else _bez(start, ctrl, target, (fly - 0.25) / 0.75)
	_orb(p, 28 * u, 1, fly * TAU)

func _bez(a: Vector2, b: Vector2, d: Vector2, k: float) -> Vector2:
	return a.lerp(b, k).lerp(b.lerp(d, k), k)

func _art_merge(c: Vector2, u: float, t: float) -> void:
	if t < 0.5:
		var gap := 90.0 * (1.0 - t / 0.5) + 30.0
		_orb(c + Vector2(-gap, 0) * u, 34 * u, 2)
		_orb(c + Vector2(gap, 0) * u, 34 * u, 2)
	else:
		var k := (t - 0.5) / 0.5
		var pop := 1.0 + 0.25 * sin(minf(k * 3.0, 1.0) * PI)
		if k < 0.35:  # burst ring
			_art.draw_arc(c, (50 + 120 * k) * u, 0, TAU, 40, Color(Design.GOLD, 1.0 - k / 0.35), 6 * u)
		_orb(c, 46 * u * pop, 3)

func _art_grow(c: Vector2, u: float, t: float) -> void:
	var lv := [1, 3, 5, 7]
	var xs := [-115.0, -45.0, 35.0, 115.0]
	var rs := [18.0, 26.0, 34.0, 46.0]
	var hot := int(t * 4.0) % 4
	for i in 4:
		var bump := 1.12 if i == hot else 1.0
		_orb(c + Vector2(xs[i], 20) * u, rs[i] * u * bump, lv[i])
		if i < 3:  # arrow to the next size
			var a := c + Vector2((xs[i] + xs[i + 1]) / 2.0, 80) * u
			_art.draw_line(a + Vector2(-10, 0) * u, a + Vector2(10, 0) * u, Color(1, 1, 1, 0.7), 4 * u)
			_art.draw_line(a + Vector2(10, 0) * u, a + Vector2(3, -7) * u, Color(1, 1, 1, 0.7), 4 * u)
			_art.draw_line(a + Vector2(10, 0) * u, a + Vector2(3, 7) * u, Color(1, 1, 1, 0.7), 4 * u)

func _art_danger(c: Vector2, u: float, t: float) -> void:
	var jar := Rect2(c + Vector2(-100, -110) * u, Vector2(200, 230) * u)
	_art.draw_rect(jar, Color(1, 1, 1, 0.08))
	for e in [[jar.position, jar.position + Vector2(0, jar.size.y)],
			[jar.position + Vector2(0, jar.size.y), jar.end],
			[jar.end, jar.position + Vector2(jar.size.x, 0)]]:
		_art.draw_line(e[0], e[1], Color(1, 1, 1, 0.6), 5 * u)
	var line_y := jar.position.y + 40 * u
	var blink := 0.55 + 0.45 * sin(t * TAU * 2.0)
	var x := jar.position.x
	while x < jar.end.x:  # dashed line
		_art.draw_line(Vector2(x, line_y), Vector2(minf(x + 14 * u, jar.end.x), line_y), Color(Design.DANGER, blink), 5 * u)
		x += 24 * u
	var stack := [[-60, 85, 30, 4], [0, 88, 28, 3], [58, 86, 30, 4], [-30, 35, 26, 2], [32, 38, 26, 2], [0, -8, 24, 1]]
	for o in stack:
		_orb(c + Vector2(o[0], o[1]) * u, o[2] * u, o[3])
	var bob := 6.0 * sin(t * TAU)
	_orb(c + Vector2(0, -52 + bob) * u, 22 * u, 1)
	var w := Vector2(jar.end.x - 4 * u, line_y - 34 * u)  # warning triangle with "!"
	_art.draw_colored_polygon(PackedVector2Array([w + Vector2(0, -20) * u, w + Vector2(20, 16) * u, w + Vector2(-20, 16) * u]), Color(Design.DANGER, blink))
	_art.draw_line(w + Vector2(0, -8) * u, w + Vector2(0, 4) * u, Color.WHITE, 4 * u)
	_art.draw_circle(w + Vector2(0, 10) * u, 2.5 * u, Color.WHITE)
