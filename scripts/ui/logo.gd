## Animated "FLING MERGE" logo: chunky candy letters with a stacked 3D extrusion, a two-tone
## face (darker lower half) and a gloss line, framed by a few bobbing fruit characters.
## Original art, drawn with the bold UI font. Static when Reduced Motion is on.
class_name Logo
extends Control

const WORDS := ["FLING", "MERGE"]
const COLORS := [Color("#FF5D8F"), Color("#FF9A3C"), Color("#FFD23F"), Color("#3EE6C1"), Color("#4DA8FF")]
const SIZE := 64
const DEPTH := 6  # extrusion layers
## Decorative fruit: [x ratio, y ratio, level, phase]
const FRUITS := [[0.08, 0.22, 3, 0.0], [0.93, 0.3, 5, 1.7], [0.1, 0.86, 6, 3.1], [0.9, 0.88, 2, 4.4]]

var fruits := true  # splash/intro reuse the logo without the frame
var _t := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(0, SIZE * 2 + (110 if fruits else 40))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	if fruits:
		for fr in FRUITS:
			var p := Vector2(fr[0] * size.x, fr[1] * size.y + sin(_t * 1.6 + fr[3]) * 5.0)
			HomeWidgets.draw_object(self, p, 22.0, fr[2], "fruit")
		_hero(Vector2(size.x / 2, 34 + sin(_t * 2.0) * 4.0))
	var f := Design.bold_font()
	var top := 70.0 if fruits else 0.0
	for w in WORDS.size():
		var word: String = WORDS[w]
		var fs := SIZE if w == 1 else int(SIZE * 0.86)
		var widths := []
		var total := 0.0
		for ch in word:
			var cw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 3
			widths.append(cw)
			total += cw
		var x := (size.x - total) / 2.0
		var base_y := top + fs + w * (SIZE + 2) + 6
		for i in word.length():
			var mid := (i - (word.length() - 1) / 2.0)
			# arched, slightly tilted bubbly letters that bob one after another
			var y := base_y + mid * mid * 1.6 + sin(_t * 3.0 + i * 0.6 + w) * 3.0
			var rot := mid * 0.05 + sin(_t * 2.0 + i) * 0.02
			var ch: String = word[i]
			draw_set_transform(Vector2(x + widths[i] / 2.0, y), rot, Vector2.ONE)
			var p := Vector2(-widths[i] / 2.0, 0)
			draw_string_outline(f, p + Vector2(0, DEPTH + 3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 18, Color(0.1, 0.02, 0.25, 0.45))
			for d in range(DEPTH, 0, -1):  # orange extrusion under the gold face
				draw_string_outline(f, p + Vector2(0, d), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color("#3A1670"))
				draw_string(f, p + Vector2(0, d), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#E8731C"))
			draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color("#3A1670"))
			draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#FFB51F"))
			draw_string(f, p + Vector2(0, -3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#FFD84A"))  # gold face, darker rim below
			draw_string(f, p + Vector2(-1, -6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 0.85, 0.35))  # gloss
			draw_set_transform(Vector2.ZERO)
			x += widths[i]
	if fruits:  # little juice splashes at the word ends
		for side in [-1, 1]:
			var c := Vector2(size.x / 2 + side * size.x * 0.4, top + SIZE * 1.9)
			for k in 3:
				var a: float = -PI / 2 + side * (0.5 + k * 0.45)
				var q := c + Vector2(cos(a), sin(a)) * (14 + k * 4)
				draw_circle(q, 5 - k, Color("#FFC93C"))

## Crowned strawberry mascot with sparkles, like the app icon.
func _hero(c: Vector2) -> void:
	for k in 4:
		var a := _t * 0.8 + k * TAU / 4
		var sp := c + Vector2(cos(a) * 62, sin(a) * 22)
		var r := 5.0 + 2.0 * sin(_t * 4 + k)
		draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -r), sp + Vector2(r * 0.3, 0), sp + Vector2(0, r), sp + Vector2(-r * 0.3, 0)]), Color("#FFE27A"))
		draw_colored_polygon(PackedVector2Array([sp + Vector2(-r, 0), sp + Vector2(0, r * 0.3), sp + Vector2(r, 0), sp + Vector2(0, -r * 0.3)]), Color("#FFE27A"))
	HomeWidgets.draw_object(self, c, 30.0, 1, "fruit")
	var cr := c + Vector2(6, -30)  # tilted gold crown
	draw_set_transform(cr, 0.25, Vector2.ONE)
	var pts := PackedVector2Array([Vector2(-16, 6), Vector2(-16, -6), Vector2(-9, 0), Vector2(0, -10), Vector2(9, 0), Vector2(16, -6), Vector2(16, 6)])
	draw_colored_polygon(pts, Color("#FFC21F"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#B5700E"), 2, true)
	for q in [Vector2(-16, -7), Vector2(0, -11), Vector2(16, -7)]:
		draw_circle(q, 3, Color("#FFE27A"))
	draw_set_transform(Vector2.ZERO)
