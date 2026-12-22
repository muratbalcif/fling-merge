## A theme's 7 collectible characters in a row on the theme's own backdrop, each bobbing
## and squashing on its own beat (idle animation). Undiscovered ones show as silhouettes.
class_name CharacterStrip
extends Control

var theme_id := "fruit"
var show_locked := false
var _t := 0.0

func _init(id := "fruit", locked_silhouettes := false) -> void:
	theme_id = id
	show_locked = locked_silhouettes
	custom_minimum_size = Vector2(0, 86)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	set_process(not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(Design.flat(Color(0, 0, 0, 0.18), Design.R_MD), r)
	Themes.draw_background(self, r.grow(-3), theme_id)
	var step := size.x / 7.0
	for l in range(1, 8):
		var hop := maxf(0.0, sin(_t * 2.6 - l * 0.7))  # little jumps, a wave across the row
		var c := Vector2(step * (l - 0.5), size.y / 2.0 + 6 - hop * 9.0)
		var rad := minf(13.0 + l * 2.2, step * 0.42)
		if show_locked and not Progress.is_discovered(theme_id, l):
			draw_circle(c, rad, Color(0, 0, 0, 0.35))
			draw_string(Design.bold_font(), c + Vector2(-rad, 7), "?", HORIZONTAL_ALIGNMENT_CENTER, rad * 2, 20, Color(1, 1, 1, 0.7))
		else:
			Orb.draw_orb(self, c, rad, l, "", theme_id)
