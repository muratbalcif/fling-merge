## Fixed controls around the adventure map: title bar, world progress panel, world cards,
## and the play button or the unlock notice. Pure UI; every number comes from Progress.
class_name MapHud

const PANEL := Color("#5B35A8")
const BAND := Color("#3B2C86")  # behind the panel and cards, melts into the map below
const PINK := Color("#F0408C")

static func thumb(w: int) -> Texture2D:
	return load("res://assets/ui/map/thumb_%d.png" % w)

static func title_bar(on_back: Callable, on_info: Callable) -> Control:
	var row := HBoxContainer.new()
	row.set_meta("toolbar", true)
	row.add_child(_round("Back", PINK, on_back, func(ci: Control, c: Vector2):
		ci.draw_polyline(PackedVector2Array([c + Vector2(5, -10), c + Vector2(-6, 0), c + Vector2(5, 10)]), Color.WHITE, 6, true)))
	var t := Control.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.custom_minimum_size = Vector2(0, 60)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.draw.connect(func():
		var f := Design.bold_font()
		var word := L.t("Adventure")
		var fs := 28
		var w := minf(f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 64, t.size.x - 16)
		var r := Rect2((t.size.x - w) / 2, 6, w, 46)
		t.draw_style_box(Design.flat(Color(0.1, 0.05, 0.3, 0.25), 26), Rect2(r.position + Vector2(-2, 8), r.size + Vector2(4, 4)))
		t.draw_style_box(Design.flat(Color("#FFC9DE"), 26), r.grow(4))
		t.draw_style_box(Design.flat(PINK.darkened(0.3), 24), r)
		HomeStyle.round_grad(t, Rect2(r.position, r.size - Vector2(0, 5)), 22, PINK.lightened(0.25), PINK.darkened(0.08))
		t.draw_style_box(Design.flat(Color(1, 1, 1, 0.32), 4), Rect2(r.position + Vector2(20, 5), Vector2(w - 40, 6)))
		for i in 3:
			MapWorld.star(t, Vector2(t.size.x / 2 + (i - 1) * 27, 3 - (4 if i == 1 else 0)), 13 if i == 1 else 10, true)
		var at := Vector2(r.position.x, r.position.y + 34)
		t.draw_string_outline(f, at + Vector2(0, 2), word, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 6, PINK.darkened(0.45))
		t.draw_string(f, at, word, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Color.WHITE))
	row.add_child(t)
	row.add_child(_round("How Adventure works", Color("#2F9BF0"), on_info, func(ci: Control, c: Vector2):
		ci.draw_circle(c + Vector2(0, -9), 3.6, Color.WHITE, true, -1, true)
		ci.draw_line(c + Vector2(0, -1), c + Vector2(0, 11), Color.WHITE, 6.5, true)))
	return row

static func _round(tip: String, face: Color, cb: Callable, art: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(56, 60)
	b.tooltip_text = tip
	b.painter = func(ci: Control, sz: Vector2):
		var c := sz / 2 - Vector2(0, 2)
		ci.draw_circle(c + Vector2(0, 5), 26, face.darkened(0.4), true, -1, true)
		ci.draw_circle(c, 26, face.lightened(0.7), true, -1, true)
		HomeStyle.round_grad(ci, Rect2(c - Vector2(22, 22), Vector2(44, 44)), 22, face.lightened(0.25), face.darkened(0.1))
		ci.draw_set_transform(c + Vector2(-7, -14), -0.4, Vector2(1, 0.45))
		ci.draw_circle(Vector2.ZERO, 7, Color(1, 1, 1, 0.5), true, -1, true)
		ci.draw_set_transform(Vector2.ZERO)
		art.call(ci, c)
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b)
	return b

## Picture, name, finished levels, stars with their bar, and the reward chest (explains rewards).
static func progress_panel(w: int, on_chest: Callable) -> Control:
	var prog := Progress.world_progress(w)
	var most := Levels.PER_WORLD * 3
	var p := PanelContainer.new()
	var sb := Design.flat(PANEL, 20)
	sb.set_border_width_all(2)
	sb.border_color = PANEL.lightened(0.22)
	sb.set_content_margin_all(6)
	p.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	p.add_child(row)
	var tex := thumb(w)
	var name := L.t(Levels.WORLDS[w].name)
	var done := L.t("%d / %d levels") % [prog.done, Levels.PER_WORLD]
	var stars := "%d / %d" % [prog.stars, most]
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 62)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.tooltip_text = "%s, %s, ★ %s" % [name, done, stars]
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var f := Design.bold_font()
		c.draw_style_box(Design.flat(Color("#FFE3F0"), 16), Rect2(0, 0, 62, 62))
		_rounded_tex(c, tex, Rect2(3, 3, 56, 56), 13, Color.WHITE)
		var fs := 18
		var room := c.size.x - 72
		while fs > 12 and f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		c.draw_string(f, Vector2(72, 18), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		c.draw_string(f, Vector2(72, 38), done, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#D9CCFF"))
		var sw := f.get_string_size(stars, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		c.draw_string(f, Vector2(c.size.x - sw - 4, 39), stars, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		MapWorld.star(c, Vector2(c.size.x - sw - 20, 32), 9, true)
		var bar := Rect2(72, 48, room, 12)
		c.draw_style_box(Design.flat(Color(0, 0, 0, 0.35), 6), bar)
		if prog.stars > 0:
			HomeStyle.round_grad(c, Rect2(bar.position, Vector2(maxf(12, room * prog.stars / most), 12)), 6, HomeStyle.GOLD_TOP, HomeStyle.GOLD_BOTTOM))
	row.add_child(c)
	var chest: Texture2D = load("res://assets/ui/map/chest.png")
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(66, 62)
	b.tooltip_text = "How Adventure works"
	b.painter = func(ci: Control, sz: Vector2):
		ci.draw_texture_rect(chest, Rect2(sz / 2 - Vector2(32, 27), Vector2(64, 55)), false)
	b.pressed.connect(on_chest)
	HomeWidgets.add_press_scale(b)
	row.add_child(b)
	return p

static func _rounded_tex(ci: CanvasItem, tex: Texture2D, r: Rect2, rad: float, tint: Color) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for k in 4:
		var o := Vector2(r.end.x - rad if k in [0, 3] else r.position.x + rad, r.end.y - rad if k < 2 else r.position.y + rad)
		for i in 7:
			var q := o + Vector2.from_angle(PI / 2 * (k + i / 6.0)) * rad
			pts.append(q)
			uvs.append((q - r.position) / r.size)
	ci.draw_colored_polygon(pts, tint, uvs, tex)

## All worlds in one row that scrolls sideways once they no longer fit.
static func world_row(selected: int, on_pick: Callable) -> Control:
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.scroll_deadzone = 10
	sc.custom_minimum_size = Vector2(0, 88)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	sc.add_child(row)
	for w in Levels.WORLDS.size():
		var b := _world_card(w, w == selected)
		b.pressed.connect(on_pick.bind(w))
		row.add_child(b)
		if w == selected:
			sc.ready.connect(func(): sc.ensure_control_visible.call_deferred(b))
	return sc

static func _world_card(w: int, sel: bool) -> DrawButton:
	var tex := thumb(w)
	var col: Color = Color(MapWorld.LOOK[w % MapWorld.LOOK.size()][4])
	var open: bool = Progress.is_unlocked(w * Levels.PER_WORLD + 1)
	var done: bool = Progress.world_progress(w).done >= Levels.PER_WORLD
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(66, 88)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS  # sideways drags reach the row
	b.accessibility_name = L.t(Levels.WORLDS[w].name) + ("" if open else ", " + L.t("Locked"))
	b.painter = func(ci: Control, sz: Vector2):
		var r := Rect2(Vector2(3, 3), sz - Vector2(6, 6)) if sel else Rect2(Vector2(4, 6), sz - Vector2(8, 12))
		if sel:
			ci.draw_style_box(Design.flat(Color(1, 0.85, 0.3, 0.35), 20), r.grow(3))
			ci.draw_style_box(Design.flat(HomeStyle.GOLD_TOP, 18), r)
			r = r.grow(-3)
		var body := col.darkened(0.12) if sel else col.lerp(PANEL.darkened(0.15), 0.6)
		ci.draw_style_box(Design.flat(body, 15), r)
		var pic := Rect2(r.position + Vector2(3, 3), Vector2(r.size.x - 6, r.size.y - 26))
		var crop := tex.get_size() * Vector2(1, minf(1, pic.size.y / pic.size.x))
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(Vector2(0, (tex.get_height() - crop.y) * 0.6), crop)
		ci.draw_texture_rect(at, pic, false, Color.WHITE if open else Color(0.55, 0.52, 0.75))
		ci.set_meta("tex", at)  # keep alive until the frame is drawn
		var name := L.t(Levels.WORLDS[w].name).get_slice(" ", 0)
		var f := Design.bold_font()
		var fs := 14
		while fs > 9 and f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 6:
			fs -= 1
		ci.draw_string(f, Vector2(r.position.x, r.end.y - 7), name, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color.WHITE if open else Color("#CFC6F2"))
		var k := Vector2(r.end.x - 13, r.position.y + 14)
		if not open:
			ci.draw_circle(k, 11, Color(0.12, 0.08, 0.3, 0.7), true, -1, true)
			Icons.draw(ci, "lock", k, 14, Color.WHITE)
		elif done:
			ci.draw_circle(k, 10, HomeStyle.GREEN, true, -1, true)
			ci.draw_polyline(PackedVector2Array([k + Vector2(-4.5, 0), k + Vector2(-1, 4), k + Vector2(5, -4)]), Color.WHITE, 2.5, true)
	HomeWidgets.add_press_scale(b)
	return b

## Big green button that starts the next level to beat.
static func play_button(n: int, cb: Callable) -> DrawButton:
	var word := L.t("Play Level %d") % n
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(290, 72)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.accessibility_name = word
	b.painter = func(ci: Control, sz: Vector2):
		var down := 4.0 if b.is_pressed() else 0.0
		var green := Color("#4FBE1E")
		ci.draw_style_box(Design.flat(Color(0.1, 0.05, 0.25, 0.3), 36), Rect2(Vector2(2, 8), sz - Vector2(4, 4)))
		ci.draw_style_box(Design.flat(Color("#F2FFE0"), 35), Rect2(Vector2.ZERO, sz))
		ci.draw_style_box(Design.flat(green.darkened(0.4), 31), Rect2(Vector2(4, 4), sz - Vector2(8, 8)))
		var r := Rect2(Vector2(4, 4 + down), sz - Vector2(8, 14))
		HomeStyle.round_grad(ci, r, 30, green.lightened(0.25), green.darkened(0.08))
		ci.draw_style_box(Design.flat(Color(1, 1, 1, 0.35), 5), Rect2(r.position + Vector2(24, 5), Vector2(r.size.x - 48, 8)))
		var f := Design.bold_font()
		var fs := 25
		while fs > 14 and f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > sz.x - 90:
			fs -= 1
		var tw := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := (sz.x - tw) / 2 + 20
		var c := Vector2(x - 28, r.get_center().y)
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -14), c + Vector2(15, 0), c + Vector2(-10, 14)]), Color.WHITE)
		var at := Vector2(x, c.y + fs * 0.36)
		ci.draw_string_outline(f, at + Vector2(0, 1.5), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, green.darkened(0.55))
		ci.draw_string(f, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b, 0.96)
	return b

## Shown instead of the play button on a locked world: the level that opens it.
static func locked_note(n: int) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_END
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := Design.flat(Color(BAND, 0.94), 24)
	sb.set_border_width_all(2)
	sb.border_color = PANEL.lightened(0.3)
	sb.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	p.add_child(row)
	row.add_child(UIKit.icon("lock", 26, Color.WHITE))
	var l := UIKit.label(L.t("Finish level %d to open this world") % n, 16, Color.WHITE)
	l.custom_minimum_size = Vector2(230, 0)
	row.add_child(l)
	return p

## Behind the fixed controls: the world's sky at the top, then the violet band.
static func paint_backdrop(ci: Control, head: Texture2D, w: int, band_top: float, band_bottom: float) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color(MapWorld.LOOK[w % MapWorld.LOOK.size()][1]))
	var s := maxf(ci.size.x / head.get_width(), (band_top + 24) / (head.get_height() * 0.6))
	var sz := head.get_size() * s
	ci.draw_texture_rect(head, Rect2(Vector2(ci.size.x - sz.x, 0), sz), false)
	HomeStyle.vgrad(ci, Rect2(0, band_top - 22, ci.size.x, 44), Color(BAND, 0), BAND)
	ci.draw_rect(Rect2(0, band_top + 22, ci.size.x, band_bottom - band_top - 22), BAND)
