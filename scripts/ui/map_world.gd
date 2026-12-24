## One world of the adventure map: a river landscape with floating scenery and a wide winding
## road through its level nodes. Nodes are DrawButtons (level_pressed signal). Node positions
## come from the level count and a repeating S pattern, scenery fills the side the road leaves
## free (the first level is at the bottom, the journey climbs), so any number of levels and any screen width works. Only this world's art is loaded.
class_name MapWorld
extends Control

signal level_pressed(index: int)

const ROW_H := 104.0
const TOP := 70.0      # space above the last level
const BOTTOM := 150.0  # space below the first level (the play button floats there)
const NODE := 84.0
const MARGIN := 58.0   # road stays this far from the screen edges
const ROAD := 50.0
## x of each node, 0 = left, 1 = right (mirrored on odd worlds); repeats for longer worlds.
const XS := [0.5, 0.82, 0.96, 0.66, 0.3, 0.04, 0.16, 0.5, 0.84, 0.97, 0.72, 0.38, 0.1, 0.03, 0.3, 0.64, 0.92, 0.82, 0.46, 0.14]
## Per world: river top, river bottom, road, road side, node, ripple tint.
const LOOK := [
	["#6FB4F4", "#7C8CF0", "#FFD6E2", "#D486AE", "#F0408C", "#FFFFFF"],
	["#2FA9C4", "#2C6FB8", "#D8F6FF", "#6FA6CC", "#7A5CF0", "#B8FFF4"],
	["#D95A32", "#A02C38", "#F6D2A6", "#8E4A44", "#E8501E", "#FFC45A"],
	["#7FB8F2", "#5C86DE", "#F2F8FF", "#94B4E4", "#3E7CE8", "#FFFFFF"],
	["#8C9CFA", "#B486EE", "#FFFFFF", "#B79AE4", "#A04CE0", "#FFFFFF"],
]

var world := 0
var current_button: DrawButton
var _buttons: Array[DrawButton] = []
var _centers: Array[Vector2] = []
var _path := PackedVector2Array()
var _isles: Array[Texture2D] = []

func setup(w: int) -> void:
	world = w
	custom_minimum_size = Vector2(0, TOP + (Levels.PER_WORLD - 1) * ROW_H + NODE + BOTTOM)
	mouse_filter = Control.MOUSE_FILTER_PASS
	for k in 3:
		_isles.append(load("res://assets/ui/map/isle_%d_%d.png" % [w, k]))
	for i in Levels.PER_WORLD:
		var n := w * Levels.PER_WORLD + i + 1
		var unlocked := Progress.is_unlocked(n)
		var stars := Progress.level_stars(Levels.id_for(n))
		var current := unlocked and stars == 0
		var b := DrawButton.new()
		b.theme_type_variation = "FlatButton"
		b.size = Vector2(NODE, NODE)
		b.disabled = not unlocked
		b.tooltip_text = L.t("Level %d") % n
		b.accessibility_name = b.tooltip_text + ("" if unlocked else ", " + L.t("Locked"))
		b.painter = func(ci: Control, sz: Vector2): _paint_node(ci, sz, n, stars, unlocked, current, b.is_pressed())
		b.pressed.connect(func(): level_pressed.emit(n))
		add_child(b)
		_buttons.append(b)
		if current:
			current_button = b
	resized.connect(_layout)

func _ready() -> void:
	_layout()
	if current_button:
		UX.pulse(current_button, 0.07)

func _look(i: int) -> Color:
	return Color(LOOK[world % LOOK.size()][i])

func _layout() -> void:
	_centers.clear()
	for i in _buttons.size():
		var xr: float = XS[i % XS.size()]
		if world % 2 == 1:
			xr = 1.0 - xr
		var c := Vector2(MARGIN + xr * (size.x - 2 * MARGIN), TOP + (_buttons.size() - 1 - i) * ROW_H + NODE / 2)
		_centers.append(c)
		_buttons[i].position = c - Vector2(NODE, NODE) / 2
		_buttons[i].pivot_offset = Vector2(NODE, NODE) / 2
	var down := _centers.duplicate()  # top to bottom
	down.reverse()
	_path = road_through(down, size.x)
	queue_redraw()

## Smooth curve (Catmull-Rom) through the nodes. Midpoints swing sideways in turn, so the road
## meanders between levels; it runs on past both ends. Nodes are given top to bottom.
static func road_through(nodes: Array[Vector2], width: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if nodes.size() < 2:
		return out
	var stops: Array[Vector2] = [nodes[0] + Vector2(90, -290), nodes[0] + Vector2(76, -180), nodes[0] + Vector2(46, -74)]
	for i in nodes.size():
		stops.append(nodes[i])
		if i < nodes.size() - 1:
			var d := nodes[i + 1] - nodes[i]
			var mid := nodes[i] + d / 2 + d.orthogonal().normalized() * minf(d.length() * 0.13, 22) * (1 if i % 2 == 0 else -1)
			stops.append(Vector2(clampf(mid.x, ROAD * 0.7, width - ROAD * 0.7), mid.y))
	stops.append(nodes[-1] + Vector2(40, 90))
	stops.append(nodes[-1] + Vector2(110, 240))
	stops.append(nodes[-1] + Vector2(120, 340))
	for i in range(1, stops.size() - 2):
		for k in 8:
			out.append(stops[i].cubic_interpolate(stops[i + 1], stops[i - 1], stops[i + 2], k / 8.0))
	out.append(stops[-2])
	return out

func _draw() -> void:
	if size.x < 4 or _path.is_empty():
		return
	HomeStyle.vgrad(self, Rect2(Vector2.ZERO, size), _look(0), _look(1))
	_ripples()
	_scenery()
	# road: shadow on the water, thick side, surface, lit upper edge
	draw_polyline(_shift(_path, 14), Color(0.08, 0.05, 0.25, 0.22), ROAD + 8, true)
	draw_polyline(_shift(_path, 8), _look(3).darkened(0.12), ROAD, true)
	draw_polyline(_path, _look(3).lightened(0.35), ROAD, true)
	if world == 4:  # rainbow road: the hue drifts along the way
		var cols := PackedColorArray()
		for i in _path.size():
			cols.append(Color.from_hsv(fmod(i / 90.0, 1.0), 0.26, 1.0))
		draw_polyline_colors(_path, cols, ROAD - 7, true)
	else:
		draw_polyline(_path, _look(2), ROAD - 7, true)
	draw_polyline(_shift(_path, -9), Color(1, 1, 1, 0.4), 9, true)

static func _shift(p: PackedVector2Array, dy: float) -> PackedVector2Array:
	return Transform2D(0, Vector2(0, dy)) * p

## Soft current lines and light patches on the river, same place every time.
func _ripples() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + world
	var col := _look(5)
	for k in int(size.y / 34):
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var l := rng.randf_range(24, 80)
		var pts := PackedVector2Array()
		for i in 9:
			pts.append(p + Vector2((i / 8.0 - 0.5) * l, sin(i / 8.0 * PI) * l * 0.13))
		draw_polyline(pts, Color(col, rng.randf_range(0.1, 0.3)), rng.randf_range(2, 5), true)
	for k in int(size.y / 110):
		HomeStyle._star4(self, Vector2(rng.randf() * size.x, rng.randf() * size.y), rng.randf_range(4, 8), Color(1, 1, 1, 0.55))

## One island per bend, growing out of the edge the road leaves free.
func _scenery() -> void:
	var free: Array[Rect2] = []
	var s := 340.0 * clampf(size.x / 390.0, 1.0, 1.5)
	var first := 0
	var k := 0
	for i in range(1, _centers.size() + 1):
		var right := _centers[first].x > size.x / 2 - 1  # the road is on the right half here
		if i < _centers.size() and (_centers[i].x > size.x / 2 - 1) == right:
			continue
		var y := (_centers[first].y + _centers[i - 1].y) / 2 - s * 0.52
		if right:
			draw_texture_rect(_isles[k % 3], Rect2(0, y, s, s), false)
			free.append(Rect2(0, y, s * 0.75, s))
		else:  # mirrored on the right edge
			draw_texture_rect(_isles[k % 3], Rect2(size.x - s, y, -s, s), false)
			free.append(Rect2(size.x - s * 0.75, y, s * 0.75, s))
		k += 1
		first = i
	_pebbles(free)

## Candy pebbles (gems, embers, ice) in the open water, clear of the road and the islands.
func _pebbles(taken: Array[Rect2]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 70 + world
	for i in int(size.y / 24):
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y)
		var r := rng.randf_range(9, 21)
		var near := false
		for q in range(0, _path.size(), 3):
			near = near or _path[q].distance_to(p) < 52 + r
		if near or taken.any(func(t: Rect2): return t.grow(r).has_point(p)):
			continue
		taken.append(Rect2(p, Vector2.ZERO).grow(r + 12))
		var col := _look(4).lerp(_look(2), rng.randf_range(0.25, 0.7))
		draw_set_transform(p + Vector2(0, r * 0.4), 0, Vector2(1, 0.45))
		draw_circle(Vector2.ZERO, r * 1.5, Color(_look(5), 0.3), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		var box := Rect2(p - Vector2(r, r * 0.65), Vector2(r * 2, r * 1.3))
		HomeStyle.round_grad(self, box, r, col.lightened(0.3), col.darkened(0.3))
		draw_style_box(Design.flat(Color(1, 1, 1, 0.5), 4), Rect2(box.position + Vector2(r * 0.45, r * 0.2), Vector2(r * 0.7, r * 0.22)))

func _paint_node(ci: Control, sz: Vector2, n: int, stars: int, unlocked: bool, current: bool, down: bool) -> void:
	var c := sz / 2 + Vector2(0, -6 + (3 if down else 0))
	var r := 38.0 if current else (33.0 if unlocked else 29.0)
	var f := Design.bold_font()
	var face := Color("#FFA51F") if current else (_look(4) if unlocked else Color("#7A7396"))
	if current:
		for g in 4:  # warm glow
			ci.draw_circle(c, r + 22 - g * 5, Color(1.0, 0.93, 0.5, 0.16), true, -1, true)
	ci.draw_circle(c + Vector2(0, 11), r + 1, Color(0.1, 0.04, 0.25, 0.28), true, -1, true)
	ci.draw_circle(c + Vector2(0, 7), r, face.darkened(0.4), true, -1, true)
	ci.draw_circle(c, r, face.lightened(0.45), true, -1, true)
	HomeStyle.round_grad(ci, Rect2(c - Vector2(r - 3, r - 3), Vector2(r - 3, r - 3) * 2), r, face.lightened(0.22), face.darkened(0.12))
	ci.draw_arc(c, r - 8, 0, TAU, 40, Color(face.darkened(0.3), 0.35), 2, true)
	ci.draw_set_transform(c + Vector2(-r * 0.36, -r * 0.58), -0.5, Vector2(1, 0.45))
	ci.draw_circle(Vector2.ZERO, r * 0.26, Color(1, 1, 1, 0.6), true, -1, true)
	ci.draw_set_transform(Vector2.ZERO)
	var fs := (30 if current else 26) - (4 if n > 99 else 0)
	if not unlocked:
		Icons.draw(ci, "lock", c + Vector2(0, -7), 22, Color(1, 1, 1, 0.9))
		ci.draw_string(f, c + Vector2(-r, 19), str(n), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 14, Color(1, 1, 1, 0.9))
		return
	var at := c + Vector2(-r, fs * 0.36)
	ci.draw_string_outline(f, at + Vector2(0, 1.5), str(n), HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, 6, face.darkened(0.5))
	ci.draw_string(f, at, str(n), HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, Color.WHITE)
	if current:
		var k := c + Vector2(0, -r - 5)
		var crown := PackedVector2Array([Vector2(-17, 8), Vector2(-19, -9), Vector2(-8, 0), Vector2(0, -14), Vector2(8, 0), Vector2(19, -9), Vector2(17, 8)])
		ci.draw_colored_polygon(Transform2D(0, k + Vector2(0, 3)) * crown, Color("#B8620E"))
		ci.draw_colored_polygon(Transform2D(0, k) * crown, Color("#FFD43A"))
		for j in 3:
			ci.draw_circle(k + Vector2((j - 1) * 9, 3), 2.2, Color("#FF6F8E"), true, -1, true)
	for i in 3:
		star(ci, c + Vector2((i - 1) * 20, r + 7 + (3 if i == 1 else 0)), 11.5, i < stars)

## Chunky star with a darker lip; gray when not earned.
static func star(ci: CanvasItem, c: Vector2, r: float, earned: bool) -> void:
	ci.draw_colored_polygon(Icons.star_points(c + Vector2(0, 1), r + 2.5, r * 0.55 + 2.5), Color("#A85A10") if earned else Color("#6A6488"))
	ci.draw_colored_polygon(Icons.star_points(c, r, r * 0.55), Color("#FFCF2E") if earned else Color("#C9C4DA"))
	ci.draw_colored_polygon(Icons.star_points(c - Vector2(0, r * 0.12), r * 0.6, r * 0.34), Color(1, 1, 1, 0.4))
