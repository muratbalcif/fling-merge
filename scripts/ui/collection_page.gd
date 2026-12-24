## Collection album pieces: overall progress card, one themed card per category (painted
## banner, title, percent) and the item tiles. Pure UI: discovery and progress come from
## Progress, objects from Themes. Everything is static; nothing redraws unless it changes.
class_name CollectionPage

const BANNER_H := 84.0
const TILE_H := 70.0
const CELL_H := 108.0
const CELL_MIN_W := 72.0
## Category look: card, rim, banner sky top, sky bottom, far hill, near hill.
const LOOK := {
	"fruit": [Color("#A84F6C"), Color("#F58C98"), Color("#4B78D8"), Color("#A9C8F5"), Color("#3E8F62"), Color("#5DB05A")],
	"drink": [Color("#3573BE"), Color("#74BCFB"), Color("#1C5FC4"), Color("#5CB4F5"), Color("#2F86DC"), Color("#7CCBFA")],
	"sweet": [Color("#9A4A9E"), Color("#F0A0E4"), Color("#7A4AC0"), Color("#F5A8D4"), Color("#C76BC0"), Color("#F28FC4")],
	"animal": [Color("#3A8560"), Color("#8FE0A4"), Color("#3D7FC4"), Color("#BFE6D8"), Color("#2F7D58"), Color("#6CB85C")],
	"classic": [Color("#6040B0"), Color("#A27CF2"), Color("#2C2478"), Color("#5A3AA8"), Color("#46309A"), Color("#5538B0")],
}

static var _shown := -1.0  # overall progress last drawn, so new finds fill the bar once

## Fruit first like the rest of the game's art; Classic closes the album.
static func order() -> Array:
	return Themes.ORDER.filter(func(id): return id != Themes.DEFAULT) + [Themes.DEFAULT]

static func percent_text(p: int) -> String:
	return L.t("%d%%") % p

# --- overall progress ---------------------------------------------------------------------------

static func progress_card(parent: Control, found: int, total: int) -> void:
	var p := PanelContainer.new()
	var sb := Design.flat(Color(StylePages.SECTION, 0.8), 22)
	sb.set_border_width_all(2)
	sb.border_color = Color(StylePages.SECTION_EDGE, 0.6)
	sb.set_content_margin_all(Design.S_M)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 50)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var share := float(found) / maxi(total, 1)
	var text := L.t("%d / %d discovered") % [found, total]
	c.tooltip_text = text
	c.draw.connect(func():
		var f := Design.bold_font()
		var o := Vector2(25, 25)
		c.draw_circle(o, 25, Color("#5A4CC0"), true, -1, true)
		c.draw_colored_polygon(Icons.star_points(o + Vector2(0, 3), 18, 9), HomeStyle.GOLD_LIP)
		c.draw_colored_polygon(Icons.star_points(o, 18, 9), HomeStyle.GOLD_TOP)
		var pct := percent_text(roundi(share * 100))
		var pw := f.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22
		_chip(c, Rect2(c.size.x - pw, 0, pw, 26), pct, Design.TEXT)
		var count := "%d / %d" % [found, total]  # the numbers in gold, the word in white
		var fs := 19
		while fs > 13 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > c.size.x - pw - 68:
			fs -= 1
		c.draw_string(f, Vector2(62, 20), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Design.TEXT)
		if text.begins_with(count):
			c.draw_string(f, Vector2(62, 20), count, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, HomeStyle.GOLD_TOP)
		var bar := Rect2(62, 34, c.size.x - 62, 13)
		c.draw_style_box(Design.flat(Color(0, 0, 0, 0.35), 7), bar)
		if _shown > 0.0:
			HomeStyle.round_grad(c, Rect2(bar.position, Vector2(maxf(13, bar.size.x * _shown), 13)), 7, HomeStyle.GOLD_TOP, HomeStyle.GOLD_BOTTOM))
	box.add_child(c)
	box.add_child(UIKit.label("Merge to discover new objects in each theme.", 13, UIKit.DIM))
	if _shown < 0.0 or _shown >= share or UX.reduced_motion():
		_shown = share
		return
	c.create_tween().tween_method(func(v: float): _shown = v; c.queue_redraw(), _shown, share, 0.8) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

static func _chip(ci: CanvasItem, r: Rect2, text: String, color: Color, right_pad := 0.0) -> void:
	ci.draw_style_box(Design.flat(Color(0, 0, 0, 0.26), 13), r)
	ci.draw_string(Design.bold_font(), r.position + Vector2(0, r.size.y / 2 + 6), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - right_pad, 16, color)

# --- category card --------------------------------------------------------------------------------

static func category_card(parent: Control, id: String, prog: Dictionary, is_found: Callable) -> void:
	var look: Array = LOOK.get(id, LOOK.classic)
	var p := PanelContainer.new()
	var sb := Design.flat(look[0], 26, [8, 3, 0.2])
	sb.set_border_width_all(3)
	sb.border_color = look[1]
	sb.set_content_margin_all(5)
	sb.content_margin_bottom = Design.S_M
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Design.S_XS)
	p.add_child(box)
	box.add_child(banner(id))
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", Design.S_S)
	m.add_theme_constant_override("margin_right", Design.S_S)
	box.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Design.S_S)
	m.add_child(col)
	col.add_child(_title_row(id, prog, look))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", Design.S_S)
	grid.add_theme_constant_override("v_separation", Design.S_S)
	grid.resized.connect(func():  # wider screens show more per row
		grid.columns = clampi(int((grid.size.x + Design.S_S) / (CELL_MIN_W + 26 + Design.S_S)), 4, OrbData.MAX_LEVEL))
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for l in range(1, OrbData.MAX_LEVEL + 1):
		grid.add_child(item(id, l, is_found.call(id, l), group))
	col.add_child(grid)

static func _title_row(id: String, prog: Dictionary, look: Array) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 34)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := L.t(Themes.info(id).name)
	var pct := percent_text(prog.percent)
	c.tooltip_text = "%s %s" % [title, pct]
	c.draw.connect(func():
		var f := Design.bold_font()
		c.draw_circle(Vector2(17, 18), 17, Color(0, 0, 0, 0.18), true, -1, true)
		c.draw_circle(Vector2(17, 17), 17, look[1], true, -1, true)
		HomeWidgets.draw_object(c, Vector2(17, 17), 12, 2, id)
		var done: bool = prog.found >= prog.total
		var pw := f.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + (44 if done else 24)
		var r := Rect2(c.size.x - pw, 3, pw, 28)
		_chip(c, r, pct, Color("#B8F7A8") if done else Design.TEXT, 18.0 if done else 0.0)
		if done:
			var k := Vector2(r.end.x - 16, r.get_center().y)
			c.draw_circle(k, 9, HomeStyle.GREEN, true, -1, true)
			c.draw_polyline(PackedVector2Array([k + Vector2(-4, 0), k + Vector2(-1, 3.5), k + Vector2(4.5, -3.5)]), Color.WHITE, 2.5, true)
		c.draw_string(f, Vector2(44, 25.5), title, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - pw - 52, 21, Color(0, 0, 0, 0.25))
		c.draw_string(f, Vector2(44, 24), title, HORIZONTAL_ALIGNMENT_LEFT, c.size.x - pw - 52, 21, Color.WHITE))
	return c

# --- banner -----------------------------------------------------------------------------------------

## Scenery with the category's own characters standing behind the card's curved top edge.
static func banner(id: String) -> Control:
	var look: Array = LOOK.get(id, LOOK.classic)
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, BANNER_H)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var w := c.size.x
		if w < 8:
			return
		HomeStyle.round_grad(c, Rect2(0, 0, w, BANNER_H + 20), 20, look[2], look[3])
		if id == "classic":
			_shapes(c, w)
		else:
			_puffs(c, w, id)
			_curve(c, w, 40, 14, 1.3, 0.6, look[4])
			_curve(c, w, 58, 8, 1.8, 2.4, look[5])
			_props(c, w, id)
			_cast(c, w, id)
		var pts := PackedVector2Array()  # card surface sagging gently over the feet
		for i in 25:
			var t := i / 24.0
			pts.append(Vector2(w * t, BANNER_H - 14 + sin(t * PI) * 9))
		var rim := pts.duplicate()
		pts.append(Vector2(w, BANNER_H + 1))
		pts.append(Vector2(0, BANNER_H + 1))
		c.draw_colored_polygon(pts, look[0])
		c.draw_polyline(rim, look[1], 2.5, true))
	return c

static func _curve(c: Control, w: float, y: float, amp: float, freq: float, ph: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 31:
		pts.append(Vector2(w * i / 30.0, y + sin(i / 30.0 * TAU * freq + ph) * amp))
	pts.append(Vector2(w, BANNER_H))
	pts.append(Vector2(0, BANNER_H))
	c.draw_colored_polygon(pts, col)

## Soft clouds (bubbles for drinks) at fixed places.
static func _puffs(c: Control, w: float, id: String) -> void:
	for q: Vector3 in [Vector3(0.14, 20, 9), Vector3(0.6, 14, 7), Vector3(0.88, 24, 10)]:
		var p := Vector2(q.x * w, q.y)
		if id == "drink":
			for k in 3:
				c.draw_arc(p + Vector2(k * 13 - 12, k * 9 - 6), q.z * (0.8 - k * 0.2), 0, TAU, 24, Color(1, 1, 1, 0.45), 1.5, true)
			continue
		for d: Vector3 in [Vector3(-1.1, 0.25, 0.75), Vector3(0, -0.2, 1.1), Vector3(1.2, 0.2, 0.8)]:
			c.draw_circle(p + Vector2(d.x, d.y) * q.z, d.z * q.z, LOOK[id][3].lerp(Color.WHITE, 0.45), true, -1, true)

static func _props(c: Control, w: float, id: String) -> void:
	for i in 6:  # leaves, ice cubes, sprinkles or paw prints between the characters
		var p := Vector2(w * [0.05, 0.12, 0.4, 0.62, 0.9, 0.96][i], [34, 58, 16, 20, 38, 62][i])
		match id:
			"fruit":
				HomeStyle._leaf(c, p, 16.0, i * 1.1, Color("#8AD45E"))
			"drink":
				var box := Design.flat(Color(1, 1, 1, 0.35), 4)
				box.set_border_width_all(1)
				box.border_color = Color(1, 1, 1, 0.7)
				c.draw_style_box(box, Rect2(p - Vector2(7, 7), Vector2(14, 14)))
			"sweet":
				var d := Vector2(cos(i * 1.3), sin(i * 1.3)) * 6
				c.draw_line(p - d, p + d, [Color("#FFD23F"), Color("#7AD7FF"), Color("#FFFFFF")][i % 3], 4.0, true)
			"animal":
				c.draw_circle(p, 5, Color(1, 1, 1, 0.45), true, -1, true)
				for k in 3:
					c.draw_circle(p + Vector2((k - 1) * 5, -7), 2.2, Color(1, 1, 1, 0.45), true, -1, true)

## Four characters, the second one larger. Fruit uses the livelier home screen mascots.
static func _cast(c: Control, w: float, id: String) -> void:
	var spots := [Vector3(0.3, 50, 62), Vector3(0.68, 50, 62), Vector3(0.87, 56, 52), Vector3(0.49, 42, 86)]
	var heroes := ["hero_orange", "hero_grapes", "hero_apple", "hero_strawberry"]
	for i in 4:
		var s: Vector3 = spots[i]
		var at := Vector2(s.x * w, s.y)
		if id == "fruit":
			HomeStyle.art(c, heroes[i], at, s.z, [-0.08, 0.06, 0.08, 0.0][i])
		else:
			HomeStyle.sprite(c, id, [1, 3, 4, 2][i], at, s.z, [-0.1, 0.08, 0.1, 0.0][i])

## Classic: plain colored orbs and confetti shapes, no invented characters.
static func _shapes(c: Control, w: float) -> void:
	for i in 9:
		var p := Vector2(w * (0.06 + i * 0.112), 14 + (i * 29) % 44)
		var s := 5.0 + (i * 3) % 6
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]),
				Color(OrbData.get_level(i % OrbData.MAX_LEVEL + 1).color, 0.75))
	for q: Vector4 in [Vector4(0.2, 44, 17, 1), Vector4(0.4, 50, 22, 3), Vector4(0.62, 44, 27, 5), Vector4(0.85, 40, 33, 7)]:
		var col: Color = OrbData.get_level(int(q.w)).color
		var o := Vector2(q.x * w, q.y)
		c.draw_circle(o, q.z, col.darkened(0.25), true, -1, true)
		c.draw_circle(o - Vector2(1, 2), q.z * 0.92, col, true, -1, true)
		c.draw_circle(o - Vector2(q.z, q.z) * 0.32, q.z * 0.28, Color(1, 1, 1, 0.45), true, -1, true)

# --- item tile ----------------------------------------------------------------------------------------

## Discovered: picture, name, level; a tap marks it with a gold frame. Locked: silhouette with
## a lock and "???" (the name stays secret), and it does not react to taps.
static func item(id: String, l: int, found: bool, group: ButtonGroup) -> DrawButton:
	var def := Themes.object(id, l)
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, CELL_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not found
	b.toggle_mode = found
	b.button_group = group if found else null
	var name := L.t(def.name) if found else "???"
	var lv := L.t("Lv %d") % l
	b.accessibility_name = "%s, %s" % [name if found else L.t("Locked"), lv]
	b.painter = func(ci: Control, sz: Vector2):
		var r := Rect2(0, 0, sz.x, TILE_H)
		var at := r.get_center()
		var sb := Design.flat(Color(0, 0, 0, 0.24 if found else 0.32), 16)
		if b.button_pressed:
			sb.set_border_width_all(3)
			sb.border_color = HomeStyle.GOLD_TOP
		ci.draw_style_box(sb, r)
		if found:
			Orb.draw_orb(ci, at, 23, l, "", id)
		else:
			var tex := Themes.texture(id, l)
			if tex:
				ci.draw_texture_rect(tex, Rect2(at - Vector2(28, 28), Vector2(56, 56)), false, Color(0, 0, 0, 0.5))
			else:
				ci.draw_circle(at, 24, Color(0, 0, 0, 0.3), true, -1, true)
			Icons.draw(ci, "lock", at, 24, Color(1, 1, 1, 0.75))
		var f := Design.bold_font()
		var fs := 14
		while fs > 10 and f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > sz.x:
			fs -= 1
		ci.draw_string(f, Vector2(0, TILE_H + 17), name, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, Color.WHITE if found else Color(1, 1, 1, 0.75))
		ci.draw_string(f, Vector2(0, TILE_H + 33), lv, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 12, Color(1, 1, 1, 0.75))
	b.toggled.connect(func(_on): b.refresh())
	return b
