## Animated "FLING MERGE" logo: chunky letters in candy colors with a thick outline and
## a dark drop shadow; letters bob in a wave. Original art, drawn with the bold UI font.
class_name Logo
extends Control

const WORDS := ["FLING", "MERGE"]
const COLORS := [Color("#FF5D8F"), Color("#FF9A3C"), Color("#FFD23F"), Color("#3EE6C1"), Color("#4DA8FF")]
const SIZE := 64

var _t := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(0, SIZE * 2 + 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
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
		var base_y := fs + w * (SIZE + 4) + 4
		for i in word.length():
			var y := base_y + sin(_t * 3.0 + i * 0.6 + w) * 4.0
			var p := Vector2(x, y)
			var col: Color = COLORS[(i + w * 2) % COLORS.size()] if w == 0 else Color("#FFF1D6")
			draw_string_outline(f, p + Vector2(0, 6), word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 16, Design.OUTLINE)
			draw_string_outline(f, p, word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 12, Color("#2A1366"))
			draw_string(f, p, word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			draw_string(f, p + Vector2(-1, -2), word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.25))
			x += widths[i]
