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
	custom_minimum_size = Vector2(0, SIZE * 2 + 40)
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
	var f := Design.bold_font()
	for w in WORDS.size():
		var word: String = WORDS[w]
		var fs := SIZE if w == 1 else int(SIZE * 0.8)
		var widths := []
		var total := 0.0
		for ch in word:
			var cw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 2
			widths.append(cw)
			total += cw
		var x := (size.x - total) / 2.0
		var base_y := fs + w * (SIZE + 4) + 10
		for i in word.length():
			var y := base_y + sin(_t * 3.0 + i * 0.6 + w) * 4.0
			var p := Vector2(x, y)
			var col: Color = COLORS[(i + w * 2) % COLORS.size()] if w == 0 else Color("#FFF1D6")
			var ch: String = word[i]
			draw_string_outline(f, p + Vector2(0, DEPTH + 4), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, Color(0, 0, 0, 0.35))
			for d in range(DEPTH, 0, -1):  # 3D extrusion, darkest at the back
				draw_string_outline(f, p + Vector2(0, d), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Design.OUTLINE)
				draw_string(f, p + Vector2(0, d), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.darkened(0.55))
			draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color("#2A1366"))
			draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.darkened(0.12))
			# lighter face shifted up: the darker copy shows along the bottom edge (two-tone gradient feel)
			draw_string(f, p + Vector2(0, -2), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.08))
			draw_string(f, p + Vector2(-1, -4), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.22))
			x += widths[i]
