## Shared UI building blocks so every screen uses the same typography and spacing.
class_name UIKit

const GOLD := Color("#FFD23F")
const DIM := Color(1, 1, 1, 0.55)
const CARD := Color(1, 1, 1, 0.07)
const SIZE_TITLE := 28
const SIZE_BODY := 16
const SIZE_SMALL := 13

static func label(text: String, size := SIZE_BODY, color := Color.WHITE, center := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if center:  # centered text spans the width and may wrap; inline labels keep their size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, cb: Callable, height := 52) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	return b

## A rounded tinted box with a vertical stack inside; returns the stack.
static func card(parent: Control, tint := CARD) -> VBoxContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = tint
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	return box

## Title row with a Back button.
static func header(parent: Control, title: String, back: Callable) -> void:
	var row := HBoxContainer.new()
	var b := Button.new()
	b.text = "‹ Back"
	b.custom_minimum_size = Vector2(80, 44)
	b.pressed.connect(back)
	row.add_child(b)
	var t := label(title, SIZE_TITLE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(80, 0)
	row.add_child(pad)
	parent.add_child(row)

static func stars_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)

## Label + value on one line.
static func stat_row(parent: Control, name: String, value: String) -> void:
	var row := HBoxContainer.new()
	var a := label(name, SIZE_BODY, DIM, false)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(a)
	row.add_child(label(value, SIZE_BODY, Color.WHITE, false))
	parent.add_child(row)

static func fade_in(c: CanvasItem) -> void:
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.18)
