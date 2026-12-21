## Illustrated menu backdrop: gradient sky, slowly turning light rays, and glossy orbs
## drifting upward. Static (no per-frame redraw) when Reduced Motion is on.
class_name MenuBackground
extends Control

const ORBS := 12
var _t := 0.0
var _orbs := []  # [x ratio, phase, level, speed]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in ORBS:
		_orbs.append([rng.randf(), rng.randf(), rng.randi_range(1, 6), rng.randf_range(0.02, 0.05)])
	set_process(not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	Design.draw_vgradient(self, Rect2(Vector2.ZERO, size), Design.BG_TOP, Design.BG_BOTTOM)
	var c := Vector2(size.x / 2, size.y * 0.22)
	var rays := 14
	for i in rays:  # soft rays from behind the logo
		var a := TAU * i / rays + _t * 0.05
		var d := Vector2(cos(a), sin(a))
		var n := d.orthogonal() * 0.13
		draw_colored_polygon(PackedVector2Array([c, c + (d + n) * size.y, c + (d - n) * size.y]),
				Color(1, 1, 1, 0.035 if i % 2 else 0.015))
	draw_circle(c, size.x * 0.45, Color(Design.PRIMARY, 0.08))
	for o in _orbs:
		var y := fmod(o[1] - _t * o[3] + 1.0, 1.0) * (size.y + 120) - 60
		var x: float = o[0] * size.x + sin(_t * 0.6 + o[1] * 10) * 12
		var r: float = OrbData.get_level(o[2]).radius * 0.7
		Orb.draw_orb(self, Vector2(x, y), r, o[2], "")
	draw_rect(Rect2(Vector2.ZERO, size), Color(Design.BG_BOTTOM, 0.35))  # calm the orbs behind UI
