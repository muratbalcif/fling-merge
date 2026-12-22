## Reusable menu components built on the Design theme (same type, spacing and shapes everywhere).
class_name UIKit

const GOLD := Design.GOLD
const DIM := Design.TEXT_DIM
const CARD := Color(1, 1, 1, 0.07)
const SIZE_TITLE := Design.TITLE
const SIZE_BODY := Design.BODY
const SIZE_SMALL := Design.CAPTION

static func label(text: String, size := SIZE_BODY, color := Design.TEXT, center := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if center:  # centered text spans the width and may wrap; inline labels keep their size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif text.length() > 24:  # long inline text wraps inside its row instead of widening the page
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 120
	return l

static func title(text: String) -> Label:
	var l := label(text, SIZE_TITLE)
	l.theme_type_variation = "TitleLabel"
	return l

static func button(text: String, cb: Callable, height := 56, variation := "") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(0, height)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long labels wrap instead of widening the page
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	return b

## A rounded card; returns its content stack. tint overrides the surface color.
static func card(parent: Control, tint := Color(0, 0, 0, 0)) -> VBoxContainer:
	# Cards take turns through a bright palette so stacked pages never repeat one flat color.
	if tint.a == 0:
		_next = (_next + 1) % PALETTE.size()
		return toy_card(parent, PALETTE[_next])
	return toy_card(parent, Design.SURFACE.lerp(Color(tint, 1.0), minf(1.0, tint.a * 2.5)))

const PALETTE := [Color("#7C5CFF"), Color("#F06AB0"), Color("#22B0C8"), Color("#FF8A4C"), Color("#4D8BFF"), Color("#3FBF6A")]
static var _next := -1

## Plain dark card (kept for nested content inside other cards).
static func plain_card(parent: Control, tint := Color(0, 0, 0, 0)) -> VBoxContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "CardPanel"
	if tint.a > 0:
		p.add_theme_stylebox_override("panel", Design.card_box(tint, Design.S_M + 2))
	parent.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Design.S_S)
	p.add_child(box)
	return box

## Colorful toy card: the color as a glossy gradient with a darker 3D lip and a shine band.
static func toy_card(parent: Control, color: Color) -> VBoxContainer:
	# Category accent as a tint on the calm surface (one design system, different accents).
	var p := PanelContainer.new()
	var sb := Design.card_box(Design.SURFACE.lerp(color, 0.28), Design.S_M + 2)
	sb.border_color = Color(color, 0.35)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Design.S_S)
	p.add_child(box)
	return box

## Back button + centered title.
## Pages build their toolbar row with this; the menu lifts any node marked "toolbar" out of the
## scrolling content into its fixed TopToolbar (see Menu.show_page).
## With an icon (Style, Achievements) the title gets an illustrated icon and a crowned
## strawberry mascot peeks in on the right.
static func header(parent: Control, text: String, back: Callable, icon := "") -> void:
	var row := HBoxContainer.new()
	row.set_meta("toolbar", true)
	var b := DrawButton.icon("back", Vector2(56, 56), "", "Back")
	b.pressed.connect(back)
	row.add_child(b)
	var t := title(text)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if icon != "":
		var mid := HBoxContainer.new()
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.alignment = BoxContainer.ALIGNMENT_CENTER
		mid.add_theme_constant_override("separation", 8)
		mid.add_child(StylePages.icon_control(icon, 32))
		t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_OFF
		mid.add_child(t)
		row.add_child(mid)
	else:
		row.add_child(t)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(56, 0)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon != "":
		pad.draw.connect(func():
			var c := pad.size / 2 + Vector2(4, 2)
			HomeStyle.sprite(pad, "fruit", 1, c, 46)
			var k := c + Vector2(4, -20)
			pad.draw_colored_polygon(PackedVector2Array([k + Vector2(-9, 4), k + Vector2(-9, -5), k + Vector2(-4, 0), k + Vector2(0, -8),
					k + Vector2(4, 0), k + Vector2(9, -5), k + Vector2(9, 4)]), Color("#FFC21F")))
	row.add_child(pad)
	parent.add_child(row)

static func stars_text(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)

## Name (dim) + value on one line.
static func stat_row(parent: Control, name: String, value: String) -> void:
	var row := HBoxContainer.new()
	var a := label(name, SIZE_BODY, DIM, false)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(a)
	row.add_child(label(value, SIZE_BODY, Design.TEXT, false))
	parent.add_child(row)

## Small drawn icon as a Control.
static func icon(name: String, s := 28.0, color := Design.GOLD) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): Icons.draw(c, name, c.size / 2.0, s, color))
	return c

## Coin balance pill; tapping opens the rewards history.
static func coin_pill(cb: Callable) -> Button:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(124, 48)
	b.tooltip_text = "Merge Coins"
	b.painter = func(ci: Control, sz: Vector2):
		ci.draw_style_box(Design.flat(Color(0, 0, 0, 0.35), Design.R_PILL), Rect2(Vector2(0, 6), sz - Vector2(0, 12)))
		Icons.draw(ci, "coin", Vector2(22, sz.y / 2), 30, Design.GOLD)
		ci.draw_string(Design.bold_font(), Vector2(40, sz.y / 2 + 7), str(Progress.coins), HORIZONTAL_ALIGNMENT_LEFT, sz.x - 46, 20, Design.TEXT)
	b.pressed.connect(cb)
	Progress.coins_changed.connect(b.bump)  # bound to b: disconnects when the pill is freed
	return b
