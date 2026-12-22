## One world of the campaign map: themed backdrop, winding path, 20 level nodes.
## Nodes are DrawButtons on a winding (sine) trail, one per step, re-placed on resize.
## Locked = lock icon, cleared = stars (filled vs outline shapes, not color alone),
## current = gold pulsing PLAY node.
class_name MapWorld
extends Control

signal level_pressed(index: int)

const ROW_H := 86.0
const HEADER_H := 250.0
const ART := 168.0  # world illustration (assets/ui/worlds, tools/gen_ui_art.py)
const NODE := 66.0
## Per-world decoration style (drawn once into the backdrop).
const DECOR := ["candy", "crystal", "lava", "frozen", "rainbow"]

var world := 0
var current_button: DrawButton
var _buttons: Array[DrawButton] = []
var _centers: Array[Vector2] = []
var _art: Texture2D

func setup(w: int) -> void:
	world = w
	var tex_path := "res://assets/ui/worlds/world_%d.png" % w
	_art = load(tex_path) if ResourceLoader.exists(tex_path) else null  # loaded here, not in _draw (blank first frame)
	custom_minimum_size = Vector2(0, HEADER_H + Levels.PER_WORLD * ROW_H + 20)
	var color: Color = Levels.WORLDS[w].color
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
		b.painter = func(ci: Control, sz: Vector2): _paint_node(ci, sz, n, stars, unlocked, current, color)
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
	for i in _buttons.size():
		var c := _trail(float(i))
		_centers.append(c)
		_buttons[i].position = c - Vector2(NODE, NODE) / 2
		_buttons[i].pivot_offset = Vector2(NODE, NODE) / 2
	queue_redraw()

## Point on the winding trail at (fractional) step t.
func _trail(t: float) -> Vector2:
	var amp := (size.x - 110.0) / 2.0
	return Vector2(size.x / 2 + sin(t * 0.85 + world) * amp, HEADER_H + t * ROW_H + ROW_H / 2 - 6)

func _draw() -> void:
	var col: Color = Levels.WORLDS[world].color
	var bg := StyleBoxFlat.new()
	bg.set_corner_radius_all(Design.R_LG)
	bg.bg_color = col.darkened(0.5)
	bg.set_border_width_all(4)
	bg.border_width_bottom = 8
	bg.border_color = col.darkened(0.7)
	bg.shadow_size = 8
	bg.shadow_color = Color(0, 0, 0, 0.3)
	bg.shadow_offset = Vector2(0, 4)
	draw_style_box(bg, Rect2(Vector2.ZERO, size))
	Design.draw_vgradient(self, Rect2(8, HEADER_H - 10, size.x - 16, size.y - HEADER_H), Color(1, 1, 1, 0.0), Color(col.darkened(0.2), 0.35))
	_draw_decor(col)
	# Header: world name, level/star counts, progress bar.
	var f := Design.bold_font()
	var prog := Progress.world_progress(world)
	if _art:
		draw_texture_rect(_art, Rect2((size.x - ART) / 2, 10, ART, ART), false)
	draw_string_outline(f, Vector2(0, 40 + 158), L.t(Levels.WORLDS[world].name), HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, 8, Design.OUTLINE)
	draw_string(f, Vector2(0, 40 + 158), L.t(Levels.WORLDS[world].name), HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, col.lightened(0.35))
	var info := L.t("%d/%d   ★ %d/%d") % [prog.done, Levels.PER_WORLD, prog.stars, Levels.PER_WORLD * 3]
	draw_string_outline(f, Vector2(0, 64 + 158), info, HORIZONTAL_ALIGNMENT_CENTER, size.x, Design.CAPTION, 4, Design.OUTLINE)
	draw_string(f, Vector2(0, 64 + 158), info, HORIZONTAL_ALIGNMENT_CENTER, size.x, Design.CAPTION, Design.TEXT)
	var bar := Rect2(40, 74 + 158, size.x - 80, 8)
	draw_style_box(Design.flat(Color(0, 0, 0, 0.35), 4), bar)
	if prog.done > 0:
		draw_style_box(Design.flat(Design.GOLD, 4), Rect2(bar.position, Vector2(bar.size.x * prog.done / Levels.PER_WORLD, 8)))
	# Path: solid up to the current level, dotted beyond.
	var reached := 0
	for i in _buttons.size():
		if not _buttons[i].disabled:
			reached = i
	if _centers.is_empty():
		return
	var done := PackedVector2Array()
	var ahead := PackedVector2Array()
	for k in (_centers.size() - 1) * 8 + 1:
		var p := _trail(k / 8.0)
		if k <= reached * 8:
			done.append(p)
		if k >= reached * 8:
			ahead.append(p)
	draw_polyline(ahead, Color(0, 0, 0, 0.12), 26, true)  # soft dirt road
	draw_polyline(ahead, Color(1, 1, 1, 0.55), 18, true)
	if done.size() > 1:
		draw_polyline(done, Color(0, 0, 0, 0.18), 28, true)
		draw_polyline(done, Design.GOLD, 20, true)
		draw_polyline(done, Color(1, 1, 1, 0.45), 6, true)

## Theme art per world, deterministic, simple shapes.
func _draw_decor(col: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + world
	var h := size.y
	match DECOR[world]:
		"candy":
			for i in 26:
				var p := Vector2(rng.randf() * size.x, HEADER_H + rng.randf() * (h - HEADER_H))
				var a := rng.randf() * PI
				var d := Vector2(cos(a), sin(a)) * 6
				draw_line(p - d, p + d, [Color("#FF9AC1"), Color("#FFE27A"), Color("#8FE9FF")][i % 3].darkened(0.1), 4, true)
		"crystal":
			for i in 10:
				var p := Vector2(rng.randf() * size.x, HEADER_H + rng.randf() * (h - HEADER_H))
				var s := rng.randf_range(10, 26)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s * 0.45, 0), p + Vector2(0, s * 0.8), p + Vector2(-s * 0.45, 0)]), Color(col.lightened(0.4), 0.18))
		"lava":
			for i in 3:
				var pts := PackedVector2Array()
				var y := h - 30 - i * 22
				for x in range(0, int(size.x) + 20, 20):
					pts.append(Vector2(x, y + sin(x * 0.05 + i) * 6))
				draw_polyline(pts, Color("#FF7A2F", 0.25 - i * 0.06), 8, true)
			for i in 16:
				draw_circle(Vector2(rng.randf() * size.x, HEADER_H + rng.randf() * (h - HEADER_H)), rng.randf_range(1.5, 3.5), Color("#FFB347", 0.6))
		"frozen":
			for i in 22:
				var p := Vector2(rng.randf() * size.x, HEADER_H + rng.randf() * (h - HEADER_H))
				var s := rng.randf_range(3, 7)
				draw_line(p - Vector2(s, 0), p + Vector2(s, 0), Color(1, 1, 1, 0.35), 1.5)
				draw_line(p - Vector2(0, s), p + Vector2(0, s), Color(1, 1, 1, 0.35), 1.5)
		"rainbow":
			var c := Vector2(size.x / 2, h + 40)
			var cols := [Color("#FF5D8F"), Color("#FF9A3C"), Color("#FFD23F"), Color("#3EE6C1"), Color("#4DA8FF"), Color("#A779FF")]
			for i in cols.size():
				draw_arc(c, size.x * 0.75 - i * 14, PI, TAU, 48, Color(cols[i], 0.16), 12)

func _paint_node(ci: Control, sz: Vector2, n: int, stars: int, unlocked: bool, current: bool, col: Color) -> void:
	var c := sz / 2 - Vector2(0, 4)
	var r := sz.x * 0.4
	var face := Design.GOLD if current else (col if unlocked else Color("#A79FCB"))
	ci.draw_circle(c + Vector2(0, 5), r, face.darkened(0.45))  # 3D base
	ci.draw_circle(c, r, face)
	ci.draw_circle(c + Vector2(-r * 0.3, -r * 0.35), r * 0.25, Color(1, 1, 1, 0.3))
	var f := Design.bold_font()
	if not unlocked:
		Icons.draw(ci, "lock", c, r * 1.1, Color(1, 1, 1, 0.85))
		return
	var txt_col := Design.OUTLINE if current else Design.TEXT
	ci.draw_string_outline(f, c + Vector2(-r, 8), str(n), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 22, 5 if not current else 0, Design.OUTLINE)
	ci.draw_string(f, c + Vector2(-r, 8), str(n), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 22, txt_col)
	for i in 3:
		var sc := c + Vector2((i - 1) * 15, r + 6 - (4 if i == 1 else 0))
		if i < stars:
			Icons.draw(ci, "star", sc, 17, Design.GOLD)
		else:
			Icons.draw(ci, "star_empty", sc, 15, Color(1, 1, 1, 0.45 if stars > 0 else 0.0))
	if current:
		ci.draw_string(f, c + Vector2(-r, r + 14), L.t("PLAY"), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 11, Design.GOLD)
