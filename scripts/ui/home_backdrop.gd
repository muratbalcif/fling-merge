## Home screen scenery: royal blue / purple night gradient, soft light behind the logo,
## clouds, a hill horizon, leaves in the top corners, bushes along the bottom and twinkling
## stars. Shown only on the home page (MenuBackground covers the other pages).
class_name HomeBackdrop
extends Control

var _t := 0.0
var _stars := []  # [x ratio, y ratio, size, phase]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 26:
		_stars.append([rng.randf(), rng.randf_range(0.08, 0.62), rng.randf_range(3, 7), rng.randf() * TAU])
	set_process(not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree():
		queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	HomeStyle.vgrad(self, Rect2(0, 0, w, h * 0.5), HomeStyle.BG_TOP, HomeStyle.BG_MID)
	HomeStyle.vgrad(self, Rect2(0, h * 0.5, w, h * 0.5 + 1), HomeStyle.BG_MID, HomeStyle.BG_BOTTOM)
	# radial light behind the logo
	var lc := Vector2(w / 2, h * 0.36)
	for k in 10:
		draw_circle(lc, w * (0.62 - k * 0.05), Color(0.62, 0.5, 1.0, 0.035))
	for k in 12:  # soft rays
		var a := TAU * k / 12.0 + _t * 0.03
		var d := Vector2(cos(a), sin(a))
		var n := d.orthogonal() * 0.09
		draw_colored_polygon(PackedVector2Array([lc, lc + (d + n) * w, lc + (d - n) * w]), Color(1, 1, 1, 0.022))
	# clouds
	_cloud(Vector2(w * 0.02, h * 0.15), 1.1, 0.09)
	_cloud(Vector2(w * 0.98, h * 0.2), 1.0, 0.09)
	_cloud(Vector2(w * 0.62, h * 0.09), 0.5, 0.07)
	# horizon hills behind the mascots
	_hill(h * 0.47, 16, Color("#3B4E9E"), 0.6)
	_hill(h * 0.5, 12, Color("#46398F"), 1.7)
	# bushes beside the logo and along the bottom
	_bush(Vector2(-10, h * 0.48), 1.0)
	_bush(Vector2(w + 10, h * 0.47), 1.0)
	_bush(Vector2(w * 0.05, h * 1.0), 1.2)
	_bush(Vector2(w * 0.95, h * 1.0), 1.2)
	_bush(Vector2(w * 0.5, h * 1.03), 0.9)
	# leaves in the top corners
	for k in 5:
		HomeStyle._leaf(self, Vector2(-8, -6 + k * 10), 48 - k * 4, 0.35 + k * 0.28, HomeStyle.LEAF.darkened(k * 0.06))
		HomeStyle._leaf(self, Vector2(w + 8, -6 + k * 10), 48 - k * 4, PI - 0.35 - k * 0.28, HomeStyle.LEAF.darkened(k * 0.06))
	for s in _stars:
		var a := 0.35 + 0.45 * (0.5 + 0.5 * sin(_t * 2.0 + s[3]))
		HomeStyle._star4(self, Vector2(s[0] * w, s[1] * h), s[2], Color(1, 0.95, 0.75, a))

func _cloud(p: Vector2, s: float, a: float) -> void:
	for q: Vector3 in [Vector3(-30, 6, 22), Vector3(0, -6, 30), Vector3(32, 4, 24), Vector3(0, 12, 22)]:
		draw_circle(p + Vector2(q.x, q.y) * s, q.z * s, Color(0.78, 0.74, 1.0, a))

func _hill(y: float, amp: float, col: Color, ph: float) -> void:
	var pts := PackedVector2Array()
	for i in 21:
		var x := size.x * i / 20.0
		pts.append(Vector2(x, y + sin(x / size.x * TAU * 1.2 + ph) * amp))
	pts.append(Vector2(size.x, y + 140))
	pts.append(Vector2(0, y + 140))
	var cols := PackedColorArray()
	for i in 21:
		cols.append(Color(col, 0.75))
	cols.append(Color(col, 0.0))
	cols.append(Color(col, 0.0))
	draw_polygon(pts, cols)

func _bush(p: Vector2, s: float) -> void:
	for q: Vector3 in [Vector3(-34, 0, 30), Vector3(0, -16, 36), Vector3(34, -2, 30), Vector3(0, 10, 34)]:
		draw_circle(p + Vector2(q.x, q.y) * s, q.z * s, HomeStyle.BUSH)
	for q: Vector3 in [Vector3(-26, -10, 14), Vector3(6, -30, 16), Vector3(30, -14, 12)]:
		draw_circle(p + Vector2(q.x, q.y) * s, q.z * s, HomeStyle.LEAF_DARK)
