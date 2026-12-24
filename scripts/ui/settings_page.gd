## Settings page pieces in the home art direction: grouped sections, switch / slider / value
## rows, the language selector, the time stepper and action buttons. Pure UI: every value and
## action comes from the menu (GameState, Audio, NotificationManager, Monetization).
class_name SettingsPage

const ROW_H := Design.TOUCH_MIN
const TILE := Vector2(38, 32)
const TEXT_X := 46.0  # row text starts here, after the icon tile
const SWITCH := Vector2(48, 26)
const TILE_COLOR := Color("#8C6CE8")
const PILL_COLOR := Color("#6B4FC0")
const PILL_EDGE := Color("#A58BF0")
const INSET := Color("#2C2478")
const PINK := Color("#FF6FC0")

## Titled glass card. Rows go into the returned box (a darker inset unless inset is false).
static func section(parent: Control, icon: String, title: String, inset := true) -> VBoxContainer:
	var box := StylePages.section(parent, icon, title)
	if not inset:
		return box
	var p := PanelContainer.new()
	var sb := Design.flat(Color(INSET, 0.45), 16)
	sb.set_content_margin_all(Design.S_XS)
	p.add_theme_stylebox_override("panel", sb)
	box.add_child(p)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	p.add_child(rows)
	return rows

static func _draw_tile(ci: CanvasItem, icon: String, h: float) -> void:
	var r := Rect2(Vector2(0, (h - TILE.y) / 2), TILE)
	ci.draw_style_box(Design.flat(TILE_COLOR.darkened(0.3), 11), Rect2(r.position + Vector2(0, 2), r.size))
	HomeStyle.round_grad(ci, r, 11, TILE_COLOR.lightened(0.12), TILE_COLOR.darkened(0.08))
	HomeStyle.art(ci, "set_" + icon, r.get_center(), 24)

static func _overlay(parent: Control, draw: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.draw.connect(draw.bind(c))
	parent.add_child(c)
	return c

## Hairline above every row but the first.
static func _rule(ci: CanvasItem, row_node: Control) -> void:
	if row_node.get_index() > 0:
		ci.draw_line(Vector2(TEXT_X - 6, 0), Vector2(row_node.size.x, 0), Color(1, 1, 1, 0.1), 1.0)

## Icon + label + switch. A real CheckButton (whole row is the touch target, and screen
## readers announce it as a switch with its state); only its look is drawn here.
static func switch_row(rows: Control, icon: String, text: String, on: bool, cb: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.text = text
	b.button_pressed = on
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(0, ROW_H)
	b.add_theme_font_size_override("font_size", 15)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = TEXT_X
	empty.content_margin_right = SWITCH.x + 2
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(s, empty)
	var none := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for s in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		b.add_theme_icon_override(s, none)
	var knob := [1.0 if on else 0.0]
	var face := _overlay(b, func(c: Control):
		_rule(c, b)
		_draw_tile(c, icon, c.size.y)
		var k: float = knob[0]
		var r := Rect2(Vector2(c.size.x - SWITCH.x, (c.size.y - SWITCH.y) / 2), SWITCH)
		c.draw_style_box(Design.flat(Color("#8076B4").lerp(HomeStyle.GREEN, k), 13), r)
		var p := Vector2(lerpf(r.position.x + 13, r.end.x - 13, k), r.get_center().y)
		c.draw_circle(p + Vector2(0, 1.5), 10.5, Color(0, 0, 0, 0.2), true, -1, true)
		c.draw_circle(p, 10.5, Color.WHITE, true, -1, true))
	b.toggled.connect(func(v: bool):
		var to := 1.0 if v else 0.0
		if UX.reduced_motion():
			knob[0] = to
			face.queue_redraw()
		else:
			b.create_tween().tween_method(func(x: float): knob[0] = x; face.queue_redraw(), knob[0], to, 0.16) \
					.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		cb.call(v))
	rows.add_child(b)
	return b

## Row container with an icon tile and a label; add the control on the right.
static func row(rows: Control, icon: String, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.custom_minimum_size = Vector2(0, ROW_H)
	h.add_theme_constant_override("separation", Design.S_S)
	var tile := Control.new()
	tile.custom_minimum_size = TILE
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.draw.connect(func():
		_rule(tile, h)
		_draw_tile(tile, icon, tile.size.y))
	h.add_child(tile)
	var l := UIKit.label(text, 15, Design.TEXT, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	rows.add_child(h)
	return h

## Label + live value on the right (e.g. ad consent status).
static func value_row(rows: Control, icon: String, text: String, value: String) -> void:
	var h := row(rows, icon, text)
	var v := UIKit.label(value, Design.CAPTION, Design.TEXT_DIM, false)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.size_flags_stretch_ratio = 1.6
	h.add_child(v)

## 0..1 slider: on_change while moving, on_done once when released.
static func slider_row(rows: Control, icon: String, text: String, value: float, on_change: Callable, on_done: Callable) -> HSlider:
	var h := row(rows, icon, text)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(0, ROW_H)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_stretch_ratio = 1.7
	s.accessibility_name = L.t(text)
	s.add_to_group("no_page_drag")  # the menu must not turn this drag into a scroll
	for k in ["slider", "grabber_area", "grabber_area_highlight"]:
		s.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	var none := ImageTexture.create_from_image(Image.create(26, 26, false, Image.FORMAT_RGBA8))
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(k, none)
	var face := _overlay(s, func(c: Control):
		var y := c.size.y / 2
		var x := 13 + (c.size.x - 26) * s.ratio
		c.draw_style_box(Design.flat(Color(0, 0, 0, 0.35), 6), Rect2(0, y - 6, c.size.x, 12))
		c.draw_style_box(Design.flat(PINK, 6), Rect2(0, y - 6, x, 12))
		c.draw_circle(Vector2(x, y + 2), 13, Color(0, 0, 0, 0.25), true, -1, true)
		c.draw_circle(Vector2(x, y), 13, Color("#E4DAFA"), true, -1, true)
		c.draw_circle(Vector2(x, y - 1), 11, Color.WHITE, true, -1, true))
	var dragging := [false]
	s.drag_started.connect(func(): dragging[0] = true)
	s.drag_ended.connect(func(_c):
		dragging[0] = false
		on_done.call(s.value))
	s.value_changed.connect(func(v: float):
		face.queue_redraw()
		if dragging[0]:
			on_change.call(v)
		else:  # keyboard or screen reader step
			on_done.call(v))
	h.add_child(s)
	return s

static func _pill(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var sb := Design.flat(fill, 24, [4, 2, 0.2])
	sb.set_border_width_all(width)
	sb.border_color = edge
	return sb

static func _style_pill(b: Button, fill: Color, edge: Color, width: int, left: float, right: float) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb: StyleBox = StyleBoxEmpty.new() if st == "focus" else _pill(fill.darkened(0.12) if "pressed" in st else fill, edge, width)
		sb.content_margin_left = left
		sb.content_margin_right = right
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_disabled_color", Design.TEXT_DIM)

## Pill button with an icon; chevron = it opens something. centered = icon and text in the middle.
static func action(parent: Control, icon: String, text: String, cb: Callable, centered := false) -> Button:
	var b := UIKit.button(text, cb, 52 if centered else ROW_H)
	_style_pill(b, PILL_COLOR, Color(PILL_EDGE, 0.55), 1, 52 if centered else 42, 52 if centered else 26)
	b.add_theme_font_size_override("font_size", 17 if centered else 15)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	_overlay(b, func(c: Control):
		var y := c.size.y / 2
		var x := 28.0 if centered else 23.0
		if centered:
			var tw := b.get_theme_font("font").get_string_size(L.t(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			x = maxf(28.0, (c.size.x - tw) / 2 - 24)
		HomeStyle.art(c, "set_" + icon, Vector2(x, y), 25)
		if not centered:
			c.draw_polyline(PackedVector2Array([Vector2(c.size.x - 21, y - 6), Vector2(c.size.x - 15, y), Vector2(c.size.x - 21, y + 6)]), Color.WHITE, 3.0, true))
	parent.add_child(b)
	return b

## Segmented language choice; the current one has the gold border.
static func language_selector(parent: Control, current: String, on_pick: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Design.S_S)
	var group := ButtonGroup.new()
	for code: String in L.LANGS:
		var b := UIKit.button(L.LANG_NAMES[code], func(): on_pick.call(code), ROW_H)
		var on := code == current
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = on
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.add_theme_font_size_override("font_size", 15)
		_style_pill(b, Color("#8A3FC0") if on else PILL_COLOR.darkened(0.12), HomeStyle.GOLD_BOTTOM.lightened(0.25) if on else Color(PILL_EDGE, 0.4), 3 if on else 1, 34, 6)
		var icon: String = {"": "set_device", "en": "set_flag_en", "tr": "set_flag_tr"}[code]
		_overlay(b, func(c: Control): HomeStyle.art(c, icon, Vector2(21, c.size.y / 2), 23))
		h.add_child(b)
	parent.add_child(h)

## "−  19:00  +": step(-1 / +1) changes the value, text() reads it back, can(d) greys the ends out.
static func time_row(rows: Control, icon: String, text: String, value: Callable, can: Callable, step: Callable) -> void:
	var h := row(rows, icon, text)
	h.add_theme_constant_override("separation", Design.S_XS)
	h.get_child(1).add_theme_constant_override("line_spacing", 0)
	var l := UIKit.label(value.call(), 19, HomeStyle.GOLD_TOP, false)
	l.name = "TimeValue"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 56
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var btns := {}
	for d: int in [-1, 1]:
		var b := UIKit.button("−" if d < 0 else "+", func():
			step.call(d)
			l.text = value.call()
			for k in btns:
				btns[k].disabled = not can.call(k), ROW_H)
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(ROW_H, ROW_H)
		b.accessibility_name = L.t("Earlier") if d < 0 else L.t("Later")
		_style_pill(b, PILL_COLOR, Color(PILL_EDGE, 0.5), 1, 4, 4)
		b.disabled = not can.call(d)
		btns[d] = b
		h.add_child(b)
		if d < 0:
			h.add_child(l)
