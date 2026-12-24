## A themed Button whose content is drawn by code (icons, level nodes). The drawing lives
## on a child canvas so it always renders above the button's own stylebox.
class_name DrawButton
extends Button

var painter: Callable  # func(canvas: Control, size: Vector2)
var _canvas := Control.new()

func _ready() -> void:
	if text == "" and accessibility_name == "":
		accessibility_name = L.t(tooltip_text)  # drawn buttons have no text for screen readers
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_canvas)
	_canvas.draw.connect(func():
		if painter.is_valid():
			painter.call(_canvas, _canvas.size))
	resized.connect(_canvas.queue_redraw)
	button_down.connect(_canvas.queue_redraw)
	button_up.connect(_canvas.queue_redraw)

func refresh() -> void:
	_canvas.queue_redraw()

## Redraw with a short pop (e.g. coin balance changed). Signal-friendly: ignores its argument.
func bump(_value: Variant = null) -> void:
	refresh()
	if UX.reduced_motion():
		return
	pivot_offset = size / 2.0
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * 1.12, 0.08)
	tw.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Icon button: icon on top, optional caption below, optional count badge (top-right).
static func icon(icon_name: String, min_size: Vector2, variation := "", caption := "") -> DrawButton:
	var b := DrawButton.new()
	b.custom_minimum_size = min_size
	b.theme_type_variation = variation
	b.tooltip_text = caption
	b.set_meta("badge", -1)
	b.painter = func(ci: Control, sz: Vector2):
		var col := Color(Design.TEXT, 0.45) if b.disabled else (Design.OUTLINE if variation == "GoldButton" else Design.TEXT)
		var down := 2.0 if b.button_pressed or b.is_pressed() else 0.0
		var icon_c := Vector2(sz.x / 2, (sz.y / 2 if caption == "" else sz.y * 0.4) - 2 + down)
		Icons.draw(ci, icon_name, icon_c, minf(sz.x, sz.y) * (0.5 if caption == "" else 0.42), col)
		if caption != "":
			var f := Design.bold_font()
			ci.draw_string(f, Vector2(0, sz.y * 0.82 + down), L.t(caption), HORIZONTAL_ALIGNMENT_CENTER, sz.x, Design.CAPTION - 2, col)
		var badge: int = b.get_meta("badge")
		if badge == AD_BADGE:  # "watch an ad for one more"
			var bc := Vector2(sz.x - 12, 10)
			ci.draw_circle(bc, 13, Design.GOLD)
			ci.draw_string(Design.bold_font(), bc + Vector2(-13, 4), L.t("AD"), HORIZONTAL_ALIGNMENT_CENTER, 26, 11, Design.BG_BOTTOM)
		elif badge >= 0:
			var bc := Vector2(sz.x - 10, 10)
			ci.draw_circle(bc, 11, Design.PRIMARY if badge > 0 else Design.OUTLINE)
			ci.draw_string(Design.bold_font(), bc + Vector2(-11, 5), str(badge), HORIZONTAL_ALIGNMENT_CENTER, 22, 13, Design.TEXT)
	return b

const AD_BADGE := -2

func set_badge(n: int) -> void:
	set_meta("badge", n)
	refresh()
