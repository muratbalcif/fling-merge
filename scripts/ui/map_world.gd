## One world of the campaign map as a full-width adventure landscape (no card): layered
## terrain, landmarks placed beside the trail, a winding world-colored path and 20 level nodes.
## Nodes are DrawButtons (level_pressed signal); positions follow a hand-tuned, non-repeating
## left/right pattern scaled to the width, so they stay inside safe margins on any phone.
class_name MapWorld
extends Control

signal level_pressed(index: int)

const ROW_H := 96.0
const TOP := 70.0      # space above the first node (soft fade-in from the page)
const BOTTOM := 90.0   # space below the last node (fade-out)
const NODE := 64.0
## x position of each node, 0 = left margin, 1 = right margin (mirrored on odd worlds).
const XS := [0.5, 0.8, 0.92, 0.66, 0.34, 0.1, 0.2, 0.5, 0.8, 0.94, 0.72, 0.42, 0.14, 0.06, 0.3, 0.6, 0.88, 0.8, 0.5, 0.22]
## Per world: sky, ground, hill A, hill B, path, path edge.
const LOOK := [
	["#5E3A82", "#3E2A66", "#8A4C8C", "#3F7A68", "#F4E2C8", "#D9A7B8"],  # Candy Valley
	["#1F4C70", "#15344F", "#2B7C88", "#1E5C6E", "#BDF1FF", "#6FB8CC"],  # Crystal Forest
	["#57283C", "#36192A", "#7E3A2C", "#5C2A26", "#F2B45E", "#B86A34"],  # Lava Kingdom
	["#2C3C7C", "#1B2858", "#5470B4", "#3A5292", "#DDEBFF", "#93AEDD"],  # Frozen Galaxy
	["#4A3088", "#2C2166", "#7A4CB6", "#3D68AE", "#FFFFFF", "#B9A6E6"],  # Rainbow Universe
]

var world := 0
var current_button: DrawButton
var _buttons: Array[DrawButton] = []
var _centers: Array[Vector2] = []
var _path := PackedVector2Array()

func setup(w: int) -> void:
	world = w
	custom_minimum_size = Vector2(0, TOP + Levels.PER_WORLD * ROW_H + BOTTOM)
	mouse_filter = Control.MOUSE_FILTER_PASS
	for i in Levels.PER_WORLD:
		var n := w * Levels.PER_WORLD + i + 1
		var id := Levels.id_for(n)
		var unlocked := Progress.is_unlocked(n)
		var stars := Progress.level_stars(id)
		var current := unlocked and stars == 0
		var b := DrawButton.new()
		b.theme_type_variation = "FlatButton"
		b.size = Vector2(NODE, NODE)
		b.disabled = not unlocked
		b.tooltip_text = L.t("Level %d") % n
		b.painter = func(ci: Control, sz: Vector2): _paint_node(ci, sz, n, stars, unlocked, current)
		b.pressed.connect(func(): level_pressed.emit(n))
		add_child(b)
		_buttons.append(b)
		if current:
			current_button = b
	resized.connect(_layout)

func _ready() -> void:
	_layout()
	if current_button:
		UX.pulse(current_button, 0.08)

func _layout() -> void:
	_centers.clear()
	var m := NODE / 2 + 12.0
	for i in _buttons.size():
		var xr: float = XS[i]
		if world % 2 == 1:
			xr = 1.0 - xr
		var c := Vector2(m + xr * (size.x - 2 * m), TOP + i * ROW_H + ROW_H / 2)
		_centers.append(c)
		_buttons[i].position = c - Vector2(NODE, NODE) / 2
		_buttons[i].pivot_offset = Vector2(NODE, NODE) / 2
	# smooth trail through the nodes (Catmull-Rom), with lead-in/out beyond the ends
	_path = PackedVector2Array()
	if _centers.size() < 2:
		return
	var pts: Array[Vector2] = [_centers[0] - Vector2(0, ROW_H)]
	pts.append_array(_centers)
	pts.append(_centers[-1] + Vector2(0, ROW_H))
	for i in range(1, pts.size() - 2):
		for k in 10:
			_path.append(_catmull(pts[i - 1], pts[i], pts[i + 1], pts[i + 2], k / 10.0))
	_path.append(pts[-2])
	queue_redraw()

static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
			+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)

func _c(i: int) -> Color:
	return Color(LOOK[world][i])

func _draw() -> void:
	if size.x < 4 or _path.is_empty():
		return
	var w := size.x
	var h := size.y
	# Landscape: fades in from the page at the top and out at the bottom (no card edges).
	_band(Rect2(0, 0, w, TOP + 40), Color(_c(0), 0.0), _c(0))
	_band(Rect2(0, TOP + 40, w, h - TOP - BOTTOM - 80), _c(0), _c(1))
	_band(Rect2(0, h - BOTTOM - 40, w, BOTTOM + 40), _c(1), Color(_c(1), 0.0))
	# rolling terrain bands behind the trail
	var y := TOP + 160.0
	var band := 0
	while y < h - BOTTOM - 300:
		_terrain(y, 28.0, 0.7 + band * 0.13, band * 1.7, Color(_c(2 + band % 2), 0.45))
		y += 330.0
		band += 1
	_landmarks()
	# Trail: shadow, edge, surface, highlight.
	var reached := 0
	for i in _buttons.size():
		if not _buttons[i].disabled:
			reached = i
	draw_polyline(_shift(_path, Vector2(0, 5)), Color(0, 0, 0, 0.22), 30, true)
	draw_polyline(_path, _c(5), 30, true)
	if world == 4:  # rainbow road: hue drifts along the trail
		var cols := PackedColorArray()
		for i in _path.size():
			cols.append(Color.from_hsv(fmod(i / 60.0, 1.0), 0.32, 1.0))
		draw_polyline_colors(_path, cols, 24, true)
	else:
		draw_polyline(_path, _c(4), 24, true)
	draw_polyline(_shift(_path, Vector2(-3, -3)), Color(1, 1, 1, 0.28), 4, true)
	# walked part: warm glow on the surface up to the current level
	var walked := _path.slice(0, reached * 10 + 1)
	if walked.size() > 1:
		draw_polyline(walked, Color(Design.GOLD, 0.35), 10, true)

## Vertical gradient whose left and right edges also fade out (no hard side edges).
func _band(r: Rect2, top: Color, bot: Color) -> void:
	var xs := [r.position.x, r.position.x + 26, r.end.x - 26, r.end.x]
	var al := [0.0, 1.0, 1.0, 0.0]
	for i in 3:
		draw_polygon(PackedVector2Array([Vector2(xs[i], r.position.y), Vector2(xs[i + 1], r.position.y),
				Vector2(xs[i + 1], r.end.y), Vector2(xs[i], r.end.y)]),
				PackedColorArray([Color(top, top.a * al[i]), Color(top, top.a * al[i + 1]),
				Color(bot, bot.a * al[i + 1]), Color(bot, bot.a * al[i])]))

static func _shift(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v in p:
		out.append(v + d)
	return out

## A soft hill band that fades into the ground below it.
func _terrain(base: float, amp: float, freq: float, phase: float, col: Color) -> void:
	var top := PackedVector2Array()
	for i in 25:
		var x := size.x * i / 24.0
		top.append(Vector2(x, base + sin(x / size.x * TAU * freq + phase) * amp))
	var pts := top.duplicate()
	pts.append(Vector2(size.x, base + 240))
	pts.append(Vector2(0, base + 240))
	var cols := PackedColorArray()
	for v in top:
		cols.append(col)
	cols.append(Color(col, 0.0))
	cols.append(Color(col, 0.0))
	draw_polygon(pts, cols)

## Landmarks sit in the gap beside every third node, on the side away from the trail,
## so they never cover a node or the path.
func _landmarks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + world
	for i in range(1, _centers.size(), 3):
		var c := _centers[i]
		var left := c.x > size.x / 2
		var x := size.x * (0.16 if left else 0.84)
		if absf(x - c.x) < 110:
			continue
		_landmark(Vector2(x, c.y + 18), i / 3)
	# small ambient sparkles away from the trail
	for k in 40:
		var p := Vector2(rng.randf() * size.x, TOP + rng.randf() * (size.y - TOP - BOTTOM))
		if _near_path(p, 46):
			continue
		draw_circle(p, rng.randf_range(1.5, 3.0), Color(1, 1, 1, rng.randf_range(0.12, 0.3)))

func _near_path(p: Vector2, d: float) -> bool:
	for i in range(0, _path.size(), 3):
		if _path[i].distance_to(p) < d:
			return true
	return false

func _landmark(p: Vector2, k: int) -> void:
	match world:
		0:  # Candy Valley: lollipop trees, cupcake hills, candy canes
			match k % 3:
				0:
					draw_line(p, p + Vector2(0, -46), Color("#F7EFE6"), 5)
					draw_circle(p + Vector2(0, -58), 18, Color("#FF8FBF"))
					draw_arc(p + Vector2(0, -58), 10, 0, TAU * 0.8, 20, Color.WHITE, 4, true)
				1:
					draw_circle(p + Vector2(0, -8), 28, Color("#FFB3CF"))
					draw_rect(Rect2(p + Vector2(-24, -8), Vector2(48, 26)), Color("#E9A86A"))
					for j in 6:
						var sc: Color = [Color("#7FE3C9"), Color("#FFE27A"), Color("#8FC9FF")][j % 3]
						draw_line(p + Vector2(-18 + j * 7, -22 + (j % 2) * 8), p + Vector2(-14 + j * 7, -24 + (j % 2) * 8), sc, 3)
					draw_circle(p + Vector2(0, -38), 6, Color("#FF4D6D"))
				2:
					var cane := PackedVector2Array([p + Vector2(0, 14)])
					for j in 13:
						var a := PI + PI * j / 12.0
						cane.append(p + Vector2(10, -40) + Vector2(cos(a), sin(a)) * 10)
					draw_polyline(cane, Color.WHITE, 9, true)
					draw_polyline(cane, Color("#FF6F91"), 4, true)
		1:  # Crystal Forest: crystal clusters, glowing plants
			if k % 2 == 0:
				for j in 3:
					var o := Vector2((j - 1) * 16, 0)
					var s := 30.0 + (10.0 if j == 1 else 0.0)
					draw_colored_polygon(PackedVector2Array([p + o + Vector2(-8, 0), p + o + Vector2(0, -s), p + o + Vector2(8, 0)]), Color("#7FF3FF", 0.75))
					draw_line(p + o + Vector2(0, -s), p + o, Color(1, 1, 1, 0.5), 2)
			else:
				for q: Vector2 in [Vector2(-6, -40), Vector2(10, -32)]:
					draw_line(p, p + q, Color("#2FA88A"), 4)
					draw_circle(p + q, 12, Color("#9CFFE8", 0.2))
					draw_circle(p + q, 6, Color("#C9FFF2"))
		2:  # Lava Kingdom: volcano, lava pool
			if k % 2 == 0:
				draw_colored_polygon(PackedVector2Array([p + Vector2(-44, 14), p + Vector2(-12, -40), p + Vector2(12, -40), p + Vector2(44, 14)]), Color("#4A2430"))
				draw_colored_polygon(PackedVector2Array([p + Vector2(-12, -40), p + Vector2(12, -40), p + Vector2(4, -20), p + Vector2(-6, -24)]), Color("#FF9A3C"))
				draw_circle(p + Vector2(0, -46), 14, Color("#FFB347", 0.25))
			else:
				draw_set_transform(p, 0, Vector2(1, 0.35))
				draw_circle(Vector2.ZERO, 34, Color("#FF7A2F", 0.8))
				draw_circle(Vector2(-6, -4), 20, Color("#FFC15E", 0.8))
				draw_set_transform(Vector2.ZERO)
		3:  # Frozen Galaxy: snow mounds with ice crystals, stars
			draw_circle(p + Vector2(0, 16), 30, Color("#E6F0FF", 0.8))
			for j in 3:
				var a := PI / 3 * j
				var d := Vector2(cos(a), sin(a)) * 14
				draw_line(p + Vector2(0, -26) - d, p + Vector2(0, -26) + d, Color("#BFE3FF"), 3, true)
			Icons.draw(self, "star", p + Vector2(28, -50), 14, Color(1, 1, 1, 0.6))
		4:  # Rainbow Universe: floating islands with rainbows, clouds
			if k % 2 == 0:
				draw_colored_polygon(PackedVector2Array([p + Vector2(-36, -18), p + Vector2(36, -18), p + Vector2(0, 16)]), Color("#8A6A9E"))
				draw_set_transform(p + Vector2(0, -20), 0, Vector2(1, 0.4))
				draw_circle(Vector2.ZERO, 40, Color("#5FC98A"))
				draw_set_transform(Vector2.ZERO)
				var rc := [Color("#FF8FA8"), Color("#FFC86B"), Color("#9BE38A"), Color("#7FC6FF")]
				for j in rc.size():
					draw_arc(p + Vector2(0, -26), 30 - j * 5, PI, TAU, 24, rc[j], 4, true)
			else:
				for q: Vector2 in [Vector2(-16, 0), Vector2(0, -8), Vector2(16, 0)]:
					draw_circle(p + q, 14, Color(1, 1, 1, 0.75))

func _paint_node(ci: Control, sz: Vector2, n: int, stars: int, unlocked: bool, current: bool) -> void:
	var c := sz / 2 - Vector2(0, 4)
	var r := sz.x * 0.42
	var f := Design.bold_font()
	var col: Color = Levels.WORLDS[world].color
	if not unlocked:
		var lr := r * 0.85
		var lc := Color("#8E86A8")
		ci.draw_circle(c + Vector2(0, 4), lr, lc.darkened(0.45))
		ci.draw_circle(c, lr, lc)
		ci.draw_arc(c, lr - 1.5, 0, TAU, 32, Color(1, 1, 1, 0.22), 2, true)
		ci.draw_string(f, c + Vector2(-r, 2), str(n), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 16, Color(1, 1, 1, 0.75))
		Icons.draw(ci, "lock", c + Vector2(0, lr * 0.5), 12, Color(1, 1, 1, 0.8))
		return
	var face := Design.GOLD if current else col
	if current:
		ci.draw_circle(c, r + 10, Color(Design.GOLD, 0.16))
		ci.draw_arc(c, r + 5, 0, TAU, 40, Color(Design.GOLD, 0.65), 3, true)
		var k := c + Vector2(0, -r - 4)  # little crown
		ci.draw_colored_polygon(PackedVector2Array([k + Vector2(-11, 4), k + Vector2(-11, -6), k + Vector2(-5, 0),
				k + Vector2(0, -9), k + Vector2(5, 0), k + Vector2(11, -6), k + Vector2(11, 4)]), Color("#FFD23F"))
	ci.draw_circle(c + Vector2(0, 4), r, face.darkened(0.35))
	ci.draw_circle(c, r, face)
	ci.draw_arc(c, r - 2, 0, TAU, 40, Color(1, 1, 1, 0.45), 2.5, true)
	ci.draw_circle(c + Vector2(-r * 0.32, -r * 0.38), r * 0.22, Color(1, 1, 1, 0.28))
	var txt_col := Color("#4A2E12") if current else Design.TEXT
	ci.draw_string(f, c + Vector2(-r, 8), str(n), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 22, txt_col)
	if current:
		var pw := 56.0
		var pr := Rect2(c + Vector2(-pw / 2, r + 4), Vector2(pw, 18))
		ci.draw_style_box(Design.flat(Color("#5A2E3E"), 9), pr)
		ci.draw_string(f, pr.position + Vector2(0, 14), L.t("PLAY"), HORIZONTAL_ALIGNMENT_CENTER, pw, 11, Design.GOLD)
		return
	for i in 3:
		var sc := c + Vector2((i - 1) * 14, r + 5 - (3 if i == 1 else 0))
		if i < stars:
			Icons.draw(ci, "star", sc, 15, Design.GOLD)
		else:
			Icons.draw(ci, "star_empty", sc, 13, Color(1, 1, 1, 0.5))

## Compact world header: illustration, name, levels and stars, progress bar (real progress).
static func header_card(w: int) -> Control:
	var prog := Progress.world_progress(w)
	var col: Color = Levels.WORLDS[w].color
	var tex_path := "res://assets/ui/worlds/world_%d.png" % w
	var p := PanelContainer.new()
	var sb := Design.flat(Color(Design.SURFACE.lerp(col, 0.3), 0.92), Design.R_LG)
	sb.set_border_width_all(1)
	sb.border_color = Color(col.lightened(0.3), 0.4)
	sb.set_content_margin_all(Design.S_S)
	p.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_M)
	p.add_child(row)
	var img := TextureRect.new()
	img.texture = load(tex_path) if ResourceLoader.exists(tex_path) else null
	img.custom_minimum_size = Vector2(110, 110)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(img)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	row.add_child(box)
	box.add_child(UIKit.label(L.t(Levels.WORLDS[w].name), 23, Design.TEXT, false))
	box.add_child(UIKit.label(L.t("%d / %d levels   ★ %d / %d") % [prog.done, Levels.PER_WORLD, prog.stars, Levels.PER_WORLD * 3], 15, Design.TEXT_DIM, false))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.max_value = Levels.PER_WORLD
	bar.value = prog.done
	box.add_child(bar)
	return p
