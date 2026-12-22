## Fling Merge design system: color, type, radius, spacing and elevation tokens,
## plus the Godot Theme built from them (applied to the whole app by the UX autoload).
## Theme type variations: PrimaryButton, GoldButton, FlatButton, TitleLabel, HeroLabel,
## CaptionLabel, ModalPanel, CardPanel, ChipPanel.
class_name Design

# --- Color ---
const PRIMARY := Color("#FF4F8B")       # candy pink: main actions
const SECONDARY := Color("#7C5CFF")     # violet: secondary actions
const GOLD := Color("#FFC93C")          # rewards, stars, coins
const SUCCESS := Color("#3EE6A0")
const DANGER := Color("#FF4D5E")
const BG_TOP := Color("#3B2A9E")
const BG_BOTTOM := Color("#170E48")
const SURFACE := Color("#3A2A9A")       # cards
const SURFACE_HI := Color("#5A44D0")    # buttons on cards
const MODAL := Color("#34248C")
const MODAL_RIM := Color("#B9A5FF")
const TEXT := Color("#FFFFFF")
const TEXT_DIM := Color("#D6CCFF")
const OUTLINE := Color("#2A1570")
const SCRIM := Color(0.04, 0.01, 0.15, 0.7)

# --- Type scale ---
const CAPTION := 14
const BODY := 18
const TITLE := 26
const HERO := 44

# --- Radius ---
const R_SM := 10
const R_MD := 18
const R_LG := 28
const R_PILL := 999

# --- Spacing ---
const S_XS := 4
const S_S := 8
const S_M := 12
const S_L := 20
const S_XL := 32

# --- Elevation: shadow size / y-offset / alpha ---
const SHADOW_1 := [4, 3, 0.25]
const SHADOW_2 := [10, 6, 0.35]

# --- Touch ---
const TOUCH_MIN := 48  # minimum touch target (px at base resolution)

static var _bold: FontVariation
static var _theme: Theme

static func bold_font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.8
	return _bold

static func flat(color: Color, radius := R_MD, shadow: Array = []) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 6
	sb.anti_aliasing = true
	if not shadow.is_empty():
		sb.shadow_size = shadow[0]
		sb.shadow_offset = Vector2(0, shadow[1])
		sb.shadow_color = Color(0, 0, 0, shadow[2])
	return sb

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = bold_font()
	t.default_font_size = BODY
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", OUTLINE)
	t.set_constant("outline_size", "Label", 3)  # text stays readable on bright scenery
	for bt in ["Button", "CheckButton"]:
		t.set_color("font_outline_color", bt, OUTLINE)
		t.set_constant("outline_size", bt, 3)
	_label_variant(t, "TitleLabel", TITLE, TEXT, 8)
	_label_variant(t, "HeroLabel", HERO, TEXT, 12)
	_label_variant(t, "CaptionLabel", CAPTION, TEXT_DIM, 0)
	_buttons(t, "Button", SURFACE_HI, TEXT)
	t.set_type_variation("PrimaryButton", "Button")
	_buttons(t, "PrimaryButton", PRIMARY, TEXT)
	t.set_type_variation("GoldButton", "Button")
	_buttons(t, "GoldButton", GOLD, OUTLINE)
	t.set_type_variation("LightButton", "Button")  # white candy button for use on colored cards
	_buttons(t, "LightButton", Color("#FFFFFF"), OUTLINE)
	t.set_constant("outline_size", "LightButton", 0)
	t.set_type_variation("FlatButton", "Button")
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		t.set_stylebox(s, "FlatButton", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", card_box(SURFACE, S_M))
	t.set_type_variation("CardPanel", "PanelContainer")
	t.set_stylebox("panel", "CardPanel", card_box(SURFACE, S_M + 2))
	t.set_type_variation("ModalPanel", "PanelContainer")
	var modal := _padded(flat(MODAL, R_LG, SHADOW_2), S_L)
	modal.set_border_width_all(5)
	modal.border_color = MODAL_RIM
	t.set_stylebox("panel", "ModalPanel", modal)
	t.set_type_variation("ChipPanel", "PanelContainer")
	var chip := flat(Color(0, 0, 0, 0.28), R_PILL)
	chip.content_margin_left = S_M
	chip.content_margin_right = S_M
	chip.content_margin_top = S_XS
	chip.content_margin_bottom = S_XS
	t.set_stylebox("panel", "ChipPanel", chip)
	t.set_stylebox("background", "ProgressBar", flat(Color(0, 0, 0, 0.35), R_PILL))
	t.set_stylebox("fill", "ProgressBar", flat(GOLD, R_PILL))
	t.set_stylebox("slider", "HSlider", _padded(flat(Color(0, 0, 0, 0.35), R_PILL), 4))
	t.set_stylebox("grabber_area", "HSlider", flat(PRIMARY, R_PILL))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat(PRIMARY.lightened(0.15), R_PILL))
	t.set_stylebox("scroll", "VScrollBar", flat(Color(0, 0, 0, 0.15), R_PILL))
	t.set_stylebox("grabber", "VScrollBar", flat(Color(1, 1, 1, 0.35), R_PILL))
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_font_size("font_size", "CheckButton", BODY)
	_theme = t
	return t

## Toy-like card: glossy rim and a darker 3D lip at the bottom, like the buttons.
static func card_box(color: Color, margin: int) -> StyleBoxFlat:
	var sb := flat(color, R_LG, SHADOW_2)
	sb.set_border_width_all(3)
	sb.border_width_bottom = 7
	sb.border_color = color.darkened(0.3)
	sb.set_content_margin_all(margin)
	sb.content_margin_bottom = margin + 4
	return sb

static func _label_variant(t: Theme, name: String, size: int, color: Color, outline: int) -> void:
	t.set_type_variation(name, "Label")
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, color)
	t.set_color("font_outline_color", name, OUTLINE)
	t.set_constant("outline_size", name, outline)

static func _padded(sb: StyleBoxFlat, m: int) -> StyleBoxFlat:
	sb.set_content_margin_all(m)
	return sb

## Chunky candy button: rounded, darker "lip" at the bottom, drop shadow; the lip
## shrinks when pressed so the button visibly sinks.
static func _buttons(t: Theme, type: String, color: Color, font: Color) -> void:
	var normal := flat(color, R_MD, SHADOW_1)
	normal.border_width_bottom = 6
	normal.border_color = color.darkened(0.35)
	normal.content_margin_left = S_L
	normal.content_margin_right = S_L
	normal.content_margin_top = S_S
	normal.content_margin_bottom = S_S + 4
	var hover := normal.duplicate()
	hover.bg_color = color.lightened(0.08)
	var pressed := normal.duplicate()
	pressed.bg_color = color.darkened(0.05)
	pressed.border_width_bottom = 2
	pressed.content_margin_top = S_S + 4
	pressed.content_margin_bottom = S_S
	var disabled := normal.duplicate()
	disabled.bg_color = Color(color.darkened(0.45), 0.7)
	disabled.border_color = Color(color.darkened(0.6), 0.7)
	t.set_stylebox("normal", type, normal)
	t.set_stylebox("hover", type, hover)
	t.set_stylebox("pressed", type, pressed)
	t.set_stylebox("hover_pressed", type, pressed)
	t.set_stylebox("disabled", type, disabled)
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, type, font)
	t.set_color("font_disabled_color", type, Color(font, 0.45))
	t.set_font_size("font_size", type, BODY)

## Vertical gradient fill for backgrounds (drawn with one polygon, no texture).
static func draw_vgradient(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(PackedVector2Array([rect.position, rect.position + Vector2(rect.size.x, 0),
			rect.end, rect.position + Vector2(0, rect.size.y)]),
			PackedColorArray([top, top, bottom, bottom]))
