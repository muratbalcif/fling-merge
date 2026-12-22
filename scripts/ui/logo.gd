## Animated "FLING MERGE" logo: chunky candy letters with a stacked 3D extrusion, a two-tone
## face (darker lower half) and a gloss line, framed by a few bobbing fruit characters.
## Original art, drawn with the bold UI font. Static when Reduced Motion is on.
class_name Logo
extends Control

const WORDS := ["FLING", "MERGE"]
const COLORS := [Color("#FF5D8F"), Color("#FF9A3C"), Color("#FFD23F"), Color("#3EE6C1"), Color("#4DA8FF")]
const SIZE := 54
const DEPTH := 4  # extrusion layers
## Mascots around the title: [x ratio, y ratio, fruit level, size, phase]
## orange top-left, banana top-right, pineapple bottom-left, grapes bottom-right
const FRUITS := [[0.11, 0.4, 3, 58.0, 0.0], [0.89, 0.38, 5, 56.0, 1.7], [0.1, 0.9, 6, 60.0, 3.1], [0.9, 0.9, 2, 62.0, 4.4]]
## word face top, face bottom, extrusion
const WORD_COLORS := [[Color("#E9E3F7"), Color("#C8BCE6"), Color("#5E4A9E")], [Color("#F2CF6E"), Color("#E3A94E"), Color("#B9743A")]]

var fruits := true  # splash/intro reuse the logo without the frame
var _t := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(0, SIZE * 2 + (128 if fruits else 40))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	if fruits:
		var lc := Vector2(size.x / 2, 74 + SIZE)
		for k in 6:
			draw_circle(lc, 110 - k * 14, Color(1.0, 0.85, 0.55, 0.025))
		# golden orbit swoosh around the title
		draw_set_transform(lc, -0.32, Vector2(1, 0.42))
		draw_arc(Vector2.ZERO, 128, PI * 0.95, PI * 1.55, 40, Color("#FFD36B", 0.22), 3, true)
		draw_arc(Vector2.ZERO, 128, PI * 1.95, PI * 2.5, 40, Color("#FFD36B", 0.22), 3, true)
		draw_set_transform(Vector2.ZERO)
		for fr in FRUITS:
			var p := Vector2(fr[0] * size.x, fr[1] * size.y + sin(_t * 1.6 + fr[4]) * 5.0)
			draw_circle(p + Vector2(0, fr[3] * 0.38), fr[3] * 0.3, Color(0, 0, 0, 0.15))
			HomeStyle.sprite(self, "fruit", fr[2], p, fr[3], sin(_t * 1.2 + fr[4]) * 0.05)
		_hero(Vector2(size.x / 2, 38 + sin(_t * 2.0) * 3.0))
	var f := Design.bold_font()
	var top := 72.0 if fruits else 0.0
	for w in WORDS.size():
		var word: String = WORDS[w]
		var fs := SIZE if w == 1 else int(SIZE * 0.94)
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
			draw_string_outline(f, p + Vector2(0, DEPTH + 3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color(0.1, 0.02, 0.25, 0.3))
			var wc: Array = WORD_COLORS[w]
			for d in range(DEPTH, 0, -1):  # colored extrusion under the face
				draw_string_outline(f, p + Vector2(0, d), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color("#33205E"))
				draw_string(f, p + Vector2(0, d), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, wc[2])
			draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color("#33205E"))
			draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, wc[1])
			draw_string(f, p + Vector2(0, -3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, wc[0])  # light face, darker rim below
			draw_string(f, p + Vector2(-1, -6), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 0.9, 0.12))  # gloss
			draw_set_transform(Vector2.ZERO)
			x += widths[i]

## Crowned strawberry mascot with sparkles, like the app icon.
func _hero(c: Vector2) -> void:
	for k in 4:
		var a := _t * 0.8 + k * TAU / 4
		var sp := c + Vector2(cos(a) * 58, sin(a) * 20)
		var r := 5.0 + 2.0 * sin(_t * 4 + k)
		draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -r), sp + Vector2(r * 0.3, 0), sp + Vector2(0, r), sp + Vector2(-r * 0.3, 0)]), Color("#FFE27A"))
		draw_colored_polygon(PackedVector2Array([sp + Vector2(-r, 0), sp + Vector2(0, r * 0.3), sp + Vector2(r, 0), sp + Vector2(0, -r * 0.3)]), Color("#FFE27A"))
	HomeStyle.sprite(self, "fruit", 1, c, 66.0)
	var cr := c + Vector2(5, -32)  # tilted gold crown
	draw_set_transform(cr, 0.25, Vector2.ONE)
	var pts := PackedVector2Array([Vector2(-16, 6), Vector2(-16, -6), Vector2(-9, 0), Vector2(0, -10), Vector2(9, 0), Vector2(16, -6), Vector2(16, 6)])
	draw_colored_polygon(pts, Color("#FFC21F"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color("#B5700E"), 2, true)
	for q in [Vector2(-16, -7), Vector2(0, -11), Vector2(16, -7)]:
		draw_circle(q, 3, Color("#FFE27A"))
	draw_set_transform(Vector2.ZERO)
