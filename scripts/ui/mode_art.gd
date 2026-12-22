## Small illustration for a Game Modes card (drawn, theme-aware, no numbers in fruit themes).
class_name ModeArt
extends Control

var kind := "sling"
var accent := Color.WHITE
var _t := 0.0
var _tex: Texture2D

func _init(k := "sling", col := Color.WHITE) -> void:
	kind = k
	accent = col
	_tex = _art(k)  # load before drawing: a texture first loaded inside _draw renders blank that frame
	custom_minimum_size = Vector2(108, 108)
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN  # stays square next to long descriptions
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	set_process(not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _fruit(at: Vector2, r: float, lvl: int) -> void:
	Orb.draw_orb(self, at, r, lvl, "", Splash.art_theme())

static func _art(k: String) -> Texture2D:
	var path := "res://assets/ui/modes/%s.png" % k
	return load(path) if ResourceLoader.exists(path) else null

func _draw() -> void:
	var s := size
	var c := s / 2.0
	var b := sin(_t * 3.0)
	var tex := _tex
	if tex:  # illustrated scene (assets/ui/modes, tools/gen_ui_art.py), gently bobbing
		draw_texture_rect(tex, Rect2(Vector2(2, 2 + b * 2), s - Vector2(4, 4)), false)
		return
	draw_circle(c + Vector2(0, 4), s.x * 0.48, Color(0, 0, 0, 0.15))  # soft drop shadow
	draw_circle(c, s.x * 0.48, Color(1, 1, 1, 0.92))  # white "sticker" so the art pops on its colored card
	draw_circle(c, s.x * 0.42, Color(accent, 0.22))
	match kind:
		"sling":
			var w := Color("#8B5A2B")
			draw_line(c + Vector2(-14, 30), c + Vector2(-14, 8), w, 6)
			draw_line(c + Vector2(-14, 8), c + Vector2(-26, -10), w, 5)
			draw_line(c + Vector2(-14, 8), c + Vector2(-2, -10), w, 5)
			_fruit(c + Vector2(16, -14 + b * 3), 13, 1)
		"rain":
			draw_line(c + Vector2(0, -6), c + Vector2(0, 22), Color(1, 1, 1, 0.4), 2)
			_fruit(c + Vector2(0, -22 + b * 2), 12, 2)
			_fruit(c + Vector2(-14, 26), 10, 1)
			_fruit(c + Vector2(13, 25), 11, 3)
		"board":
			for i in 9:
				var p := c + Vector2(i % 3 - 1, i / 3 - 1) * 24.0
				draw_rect(Rect2(p - Vector2(10, 10), Vector2(20, 20)), Color(1, 1, 1, 0.12))
			_fruit(c + Vector2(-24, -24), 9, 2)
			_fruit(c + Vector2(0, -24), 9, 2)
			_fruit(c + Vector2(24, 24), 9, 4)
			_fruit(c, 10, 3)
		"target":
			draw_arc(c, 30, 0, TAU, 32, accent.lightened(0.3), 4)
			draw_arc(c, 18, 0, TAU, 32, accent.lightened(0.3), 4)
			_fruit(c, 11 + b, 4)
		"belt":
			draw_rect(Rect2(c.x - 38, c.y + 10, 76, 8), Color("#2B2346"))
			for i in 4:
				var x := fposmod(i * 22.0 + _t * 30.0, 76.0) - 38.0
				draw_line(Vector2(c.x + x, c.y + 11), Vector2(c.x + x + 6, c.y + 17), Color(1, 1, 1, 0.3), 2)
			_fruit(Vector2(c.x - 22 + fposmod(_t * 30.0, 44.0), c.y - 2), 11, 3)
