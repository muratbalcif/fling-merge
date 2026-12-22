## Home screen building blocks: avatar chip, PLAY button, category cards and the bottom nav
## bar. Everything is a DrawButton (themed Button + drawn content), sized by containers.
class_name HomeWidgets

## Colored nav icons (home reference style).
const NAV_COLORS := {"mission": Color("#FFB347"), "trophy": Color("#FFD23F"), "gift": Color("#FF9EC4"), "palette": Color("#C7B5FF"), "settings": Color("#B9AEE8")}
const CARD_COLORS := {"campaign": Color("#FF9A3C"), "modes": Color("#22C3A6"), "themes": Color("#4D8BFF")}

## Press feedback for any button: quick squash on down, springy release.
static func add_press_scale(b: Control, amount := 0.94) -> void:
	b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
	if b is BaseButton:
		b.button_down.connect(func():
			if not UX.reduced_motion():
				b.create_tween().tween_property(b, "scale", Vector2.ONE * amount, 0.07))
		b.button_up.connect(func():
			if not UX.reduced_motion():
				b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.22) \
						.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

## Round avatar with a gradient ring and a level badge; opens the profile.
static func avatar(cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(124, 56)
	b.tooltip_text = "Profile"
	b.painter = func(ci: Control, sz: Vector2):
		var c := Vector2(28, sz.y / 2)
		ci.draw_style_box(Design.flat(Color(0, 0, 0, 0.3), Design.R_PILL), Rect2(Vector2(16, 8), Vector2(sz.x - 16, sz.y - 16)))
		Cosmetics.draw_avatar(ci, c, 26)
		var f := Design.bold_font()
		ci.draw_string(f, Vector2(60, sz.y / 2 - 1), L.t("LEVEL"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Design.TEXT_DIM)
		ci.draw_string(f, Vector2(60, sz.y / 2 + 17), str(Progress.player_level()), HORIZONTAL_ALIGNMENT_LEFT, sz.x - 64, 20, Design.GOLD)
	b.pressed.connect(cb)
	add_press_scale(b)
	return b

## Small round icon button (shop).
static func round_icon(icon_name: String, tip: String, cb: Callable, tint: Color) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(52, 56)
	b.tooltip_text = tip
	b.painter = func(ci: Control, sz: Vector2):
		var c := sz / 2
		ci.draw_circle(c + Vector2(0, 3), 24, Color(0, 0, 0, 0.3))
		ci.draw_circle(c, 24, tint)
		ci.draw_circle(c - Vector2(0, 2), 20, tint.lightened(0.15))
		Icons.draw(ci, icon_name, c, 26, Design.TEXT)
	b.pressed.connect(cb)
	add_press_scale(b)
	return b

## The big pink PLAY button with a 3D lip, gloss and a play glyph.
static func play_button(cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, 92)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = "Play"
	b.painter = func(ci: Control, sz: Vector2):
		var down := 5.0 if b.is_pressed() else 0.0
		var face := Rect2(Vector2(0, down), Vector2(sz.x, sz.y - 10))
		ci.draw_style_box(Design.flat(Color(0, 0, 0, 0.28), Design.R_LG), Rect2(Vector2(0, 8), sz - Vector2(0, 4)))
		ci.draw_style_box(Design.flat(Design.PRIMARY.darkened(0.35), Design.R_LG), Rect2(Vector2(0, 10), sz - Vector2(0, 10)))
		ci.draw_style_box(Design.flat(Design.PRIMARY, Design.R_LG), face)
		var gloss := Design.flat(Color(1, 1, 1, 0.18), Design.R_LG)
		ci.draw_style_box(gloss, Rect2(face.position + Vector2(8, 5), Vector2(face.size.x - 16, face.size.y * 0.42)))
		var f := Design.bold_font()
		var fs := 40
		var word := L.t("PLAY")
		var tw := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := (sz.x - tw) / 2 + 16
		var y := face.position.y + face.size.y / 2 + fs * 0.36
		Icons.draw(ci, "play", Vector2(x - 26, face.position.y + face.size.y / 2), 30, Design.TEXT)
		ci.draw_string_outline(f, Vector2(x, y + 3), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 2, Design.PRIMARY.darkened(0.45))
		ci.draw_string(f, Vector2(x, y), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Design.TEXT)
	b.pressed.connect(cb)
	add_press_scale(b, 0.96)
	return b

## Equal-size category card: drawn art on top, title and a live subtitle.
static func category_card(id: String, title: String, subtitle: String, cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, 148)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 1.0
	b.tooltip_text = title
	var tint: Color = Design.SURFACE_HI.lerp(CARD_COLORS.get(id, Design.SECONDARY), 0.45)
	b.painter = func(ci: Control, sz: Vector2):
		var down := 3.0 if b.is_pressed() else 0.0
		ci.draw_style_box(Design.flat(tint.darkened(0.35), Design.R_MD), Rect2(Vector2(0, 6), sz - Vector2(0, 2)))  # 3D lip
		var face := Rect2(Vector2(0, down), sz - Vector2(0, 6))
		ci.draw_style_box(Design.flat(tint, Design.R_MD), face)
		var shine := Design.flat(tint.lightened(0.18), Design.R_MD)
		shine.corner_radius_bottom_left = 0
		shine.corner_radius_bottom_right = 0
		ci.draw_style_box(shine, Rect2(face.position, Vector2(face.size.x, face.size.y * 0.45)))
		var art := Rect2(face.position + Vector2(8, 8), Vector2(face.size.x - 16, face.size.y * 0.5))
		ci.draw_style_box(Design.flat(Color(1, 1, 1, 0.9), Design.R_SM + 4), art)  # white sticker behind the art
		_card_art(ci, id, art, tint)
		var f := Design.bold_font()
		var ty := art.end.y + 22
		ci.draw_string(f, Vector2(4, ty), L.t(title), HORIZONTAL_ALIGNMENT_CENTER, sz.x - 8, 15, Design.TEXT)
		ci.draw_string(f, Vector2(4, ty + 20), L.t(subtitle), HORIZONTAL_ALIGNMENT_CENTER, sz.x - 8, 12, Color(1, 1, 1, 0.9))
	b.pressed.connect(cb)
	add_press_scale(b)
	return b

static func _card_art(ci: Control, id: String, r: Rect2, tint: Color) -> void:
	var c := r.get_center()
	var s := minf(r.size.x, r.size.y)
	match id:
		"campaign":  # winding path with level dots and a flag
			var pts := [c + Vector2(-s * 0.55, s * 0.25), c + Vector2(-s * 0.15, -s * 0.1),
					c + Vector2(s * 0.2, s * 0.2), c + Vector2(s * 0.5, -s * 0.22)]
			for i in pts.size() - 1:
				ci.draw_line(pts[i], pts[i + 1], Color(tint, 0.5), 3.0)
			for i in pts.size():
				ci.draw_circle(pts[i], 7, tint if i < 3 else Design.GOLD)
				ci.draw_circle(pts[i], 3, Design.TEXT)
			Icons.draw(ci, "map", c + Vector2(0, 2), s * 0.4, Color(tint, 0.6))
		"modes":  # three mini fruits in a fan
			for i in 3:
				var p := c + Vector2((i - 1) * s * 0.36, (0.08 if i != 1 else -0.06) * s)
				draw_object(ci, p, s * 0.2, [2, 4, 6][i], "fruit")
		"themes":  # one object from each themed set
			var themes := ["fruit", "drink", "sweet", "animal"]
			for i in themes.size():
				var p := c + Vector2((i % 2 - 0.5) * s * 0.55, (i / 2 - 0.5) * s * 0.5)
				draw_object(ci, p, s * 0.19, 4, themes[i])

## Bottom navigation item: icon, short caption, optional badge, active underline.
static func nav_item(icon_name: String, caption: String, active: bool, badge: int, dot: bool, cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = caption
	b.painter = func(ci: Control, sz: Vector2):
		var col := Design.TEXT if active else Design.TEXT_DIM
		var ic := Vector2(sz.x / 2, sz.y * 0.38)
		if active:  # golden-pink highlight tile
			var hl := Design.flat(Color("#5A3E8E"), Design.R_MD)
			hl.set_border_width_all(2)
			hl.border_color = Color("#F2B66B")
			ci.draw_style_box(hl, Rect2(Vector2(2, 0), sz - Vector2(4, 0)))
		Icons.draw(ci, icon_name, ic + Vector2(0, 2), 26, Color(0, 0, 0, 0.25))
		Icons.draw(ci, icon_name, ic, 26, NAV_COLORS.get(icon_name, col))
		var cap := L.t(caption)
		var fs := 12
		while fs > 9 and Design.bold_font().get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > sz.x - 4:
			fs -= 1
		ci.draw_string(Design.bold_font(), Vector2(0, sz.y * 0.86), cap, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, col)
		if badge > 0:
			var bc := ic + Vector2(16, -13)
			ci.draw_circle(bc, 10, Color.WHITE)
			ci.draw_circle(bc, 9, HomeStyle.PINK)
			ci.draw_string(Design.bold_font(), bc + Vector2(-9, 4), str(badge), HORIZONTAL_ALIGNMENT_CENTER, 18, 11, Design.TEXT)
		elif dot:
			ci.draw_circle(ic + Vector2(13, -10), 5, Design.GOLD)
	b.pressed.connect(cb)
	add_press_scale(b, 0.9)
	return b

## Decorative theme object without the gameplay level badge (logo, cards, backdrop).
static func draw_object(ci: CanvasItem, at: Vector2, r: float, lvl: int, theme: String) -> void:
	var tex := Themes.texture(theme, lvl)
	if tex == null:
		Orb.draw_orb(ci, at, r, lvl, "", theme)
		return
	ci.draw_circle(at + Vector2(0, r * 0.15), r * 0.8, Color(0, 0, 0, 0.18))
	ci.draw_texture_rect(tex, Rect2(at - Vector2(r, r) * 1.15, Vector2(r, r) * 2.3), false)
