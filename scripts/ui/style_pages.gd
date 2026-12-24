## Style (cosmetics) and Achievements pages in the home screen's art direction: glass
## sections, illustrated previews (orb skins, jars, backgrounds, trails), a trophy progress
## header, category tabs and reward cards. Uses HomeStyle tokens; data and actions stay in
## Progress / Cosmetics (no new rules, no dummy data).
class_name StylePages

const SECTION := Color("#3B3494")
const SECTION_EDGE := Color("#7468D6")
const CARD_TOP := Color("#5B4FC0")
const CARD_BOTTOM := Color("#463AA6")
const PINK_TOP := Color("#FF8DC0")
const PINK_BOTTOM := Color("#F05E9E")
const GREEN := Color("#4CC764")

# --- shared pieces ----------------------------------------------------------------------------

## Translucent glass section with an icon + title row; returns its content box.
static func section(parent: Control, icon: String, title: String) -> VBoxContainer:
	var p := PanelContainer.new()
	var sb := Design.flat(Color(SECTION, 0.72), 22)
	sb.set_border_width_all(2)
	sb.border_color = Color(SECTION_EDGE, 0.6)
	sb.shadow_color = Color(0, 0, 0, 0.22)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	p.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(icon_control(icon, 28))
	head.add_child(UIKit.label(title, 19, Design.TEXT, false))
	box.add_child(head)
	return box

static func icon_control(icon: String, s: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(s, s)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): page_icon(c, icon, c.size / 2, s))
	return c

## Colored illustrated icons used in headers, sections and tabs.
static func page_icon(ci: CanvasItem, icon: String, c: Vector2, s: float) -> void:
	match icon:
		"palette":
			ci.draw_circle(c, s * 0.46, Color("#F2C98A"))
			ci.draw_circle(c + Vector2(s * 0.18, s * 0.16), s * 0.12, Color("#3B3494"))
			for q in [[Vector2(-0.2, -0.16), "#FF5D8F"], [Vector2(0.04, -0.26), "#FFD23F"], [Vector2(0.24, -0.08), "#4DA8FF"], [Vector2(-0.24, 0.1), "#3EC97A"]]:
				ci.draw_circle(c + q[0] * s, s * 0.09, Color(q[1]))
		"trophy":
			trophy(ci, c, s)
		"jar":
			jar(ci, c, s * 0.9, false)
		"bg":
			ci.draw_style_box(Design.flat(Color("#6E8BEA"), 4), Rect2(c - Vector2(s, s * 0.8) / 2, Vector2(s, s * 0.8)))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.45, s * 0.35), c + Vector2(-s * 0.1, -s * 0.05), c + Vector2(s * 0.2, s * 0.35)]), Color("#E8ECFF"))
			ci.draw_circle(c + Vector2(s * 0.22, -s * 0.18), s * 0.09, Color("#FFE27A"))
		"gear", "album", "gamepad":
			HomeStyle.art(ci, "icon_" + icon, c, s)
		"sound", "globe", "bell_gold", "privacy":
			HomeStyle.art(ci, "set_" + icon, c, s)
		"trail":
			for i in 4:
				HomeStyle._star4(ci, c + Vector2(-s * 0.3 + i * s * 0.2, s * 0.2 - i * s * 0.13), s * (0.08 + i * 0.05), Color("#FFE27A"))
		"game":  # gamepad
			ci.draw_style_box(Design.flat(Color("#B9A9F5"), int(s * 0.25)), Rect2(c - Vector2(s * 0.45, s * 0.25), Vector2(s * 0.9, s * 0.5)))
			ci.draw_rect(Rect2(c + Vector2(-s * 0.3, -s * 0.04), Vector2(s * 0.2, s * 0.08)), Color("#3B3494"))
			ci.draw_rect(Rect2(c + Vector2(-s * 0.24, -s * 0.1), Vector2(s * 0.08, s * 0.2)), Color("#3B3494"))
			ci.draw_circle(c + Vector2(s * 0.2, -s * 0.05), s * 0.06, Color("#FF5D8F"))
			ci.draw_circle(c + Vector2(s * 0.3, s * 0.06), s * 0.06, Color("#FFD23F"))
		"merge":
			ci.draw_circle(c + Vector2(-s * 0.16, 0), s * 0.24, Color("#FF8FB8"))
			ci.draw_circle(c + Vector2(s * 0.16, 0), s * 0.24, Color("#7FD8FF"))
			ci.draw_circle(c, s * 0.14, Color.WHITE)
		"map":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.16, -s * 0.12), c + Vector2(s * 0.16, -s * 0.12), c + Vector2(0, s * 0.4)]), Color("#E0445E"))
			ci.draw_circle(c + Vector2(0, -s * 0.16), s * 0.24, Color("#FF5C78"))
			ci.draw_circle(c + Vector2(0, -s * 0.16), s * 0.1, Color.WHITE)
		"cards":
			ci.draw_set_transform(c, -0.25, Vector2.ONE)
			ci.draw_style_box(Design.flat(Color("#B9A9F5"), 3), Rect2(Vector2(-s * 0.3, -s * 0.36), Vector2(s * 0.44, s * 0.62)))
			ci.draw_set_transform(c, 0.2, Vector2.ONE)
			ci.draw_style_box(Design.flat(Color("#E9E3FF"), 3), Rect2(Vector2(-s * 0.16, -s * 0.34), Vector2(s * 0.44, s * 0.62)))
			ci.draw_set_transform(Vector2.ZERO)
		"crown":
			var pts := PackedVector2Array([c + Vector2(-s * 0.4, s * 0.25), c + Vector2(-s * 0.4, -s * 0.2), c + Vector2(-s * 0.18, 0),
					c + Vector2(0, -s * 0.3), c + Vector2(s * 0.18, 0), c + Vector2(s * 0.4, -s * 0.2), c + Vector2(s * 0.4, s * 0.25)])
			ci.draw_colored_polygon(pts, Color("#C7B5FF"))
			ci.draw_rect(Rect2(c + Vector2(-s * 0.4, s * 0.18), Vector2(s * 0.8, s * 0.1)), Color("#A48EF0"))

## Gold cup with handles, base and a star.
static func trophy(ci: CanvasItem, c: Vector2, s: float, dim := false) -> void:
	var g := Color("#FFC93C") if not dim else Color("#9A92B8")
	var d := g.darkened(0.3)
	ci.draw_arc(c + Vector2(-s * 0.3, -s * 0.12), s * 0.14, PI * 0.5, PI * 1.5, 12, d, s * 0.07, true)
	ci.draw_arc(c + Vector2(s * 0.3, -s * 0.12), s * 0.14, -PI * 0.5, PI * 0.5, 12, d, s * 0.07, true)
	var cup := PackedVector2Array()
	for k in 13:
		var a := PI * k / 12.0
		cup.append(c + Vector2(-cos(a) * s * 0.32, -s * 0.32 + sin(a) * s * 0.42))
	ci.draw_colored_polygon(cup, g)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.06, s * 0.08), Vector2(s * 0.12, s * 0.16)), d)
	ci.draw_style_box(Design.flat(d, 3), Rect2(c + Vector2(-s * 0.24, s * 0.22), Vector2(s * 0.48, s * 0.14)))
	ci.draw_rect(Rect2(c + Vector2(-s * 0.32, -s * 0.36), Vector2(s * 0.64, s * 0.06)), g.lightened(0.2))
	if not dim:
		HomeStyle._star4(ci, c + Vector2(0, -s * 0.12), s * 0.12, Color(1, 1, 0.85))
		ci.draw_circle(c + Vector2(-s * 0.16, -s * 0.2), s * 0.04, Color(1, 1, 1, 0.6))

## Padlock with a soft gradient body.
static func padlock(ci: CanvasItem, c: Vector2, s: float) -> void:
	ci.draw_arc(c + Vector2(0, -s * 0.1), s * 0.2, PI, TAU, 14, Color("#C9C2E6"), s * 0.09, true)
	HomeStyle.round_grad(ci, Rect2(c + Vector2(-s * 0.3, -s * 0.1), Vector2(s * 0.6, s * 0.46)), s * 0.1, Color("#B7AEE0"), Color("#8B82BC"))
	ci.draw_circle(c + Vector2(0, s * 0.08), s * 0.07, Color("#5B5290"))
	ci.draw_rect(Rect2(c + Vector2(-s * 0.025, s * 0.08), Vector2(s * 0.05, s * 0.14)), Color("#5B5290"))

## Glass jar (or gold-rimmed with a crown): translucent body, highlight and a lid.
static func jar(ci: CanvasItem, c: Vector2, s: float, gold: bool) -> void:
	var body := Rect2(c + Vector2(-s * 0.36, -s * 0.22), Vector2(s * 0.72, s * 0.62))
	ci.draw_circle(c + Vector2(0, s * 0.42), s * 0.32, Color(0, 0, 0, 0.0))
	HomeStyle.round_grad(ci, body, s * 0.16, Color(0.75, 0.88, 1.0, 0.45), Color(0.55, 0.7, 1.0, 0.6))
	ci.draw_style_box(_outline(Color(1, 1, 1, 0.65), int(s * 0.16), 2), body)
	ci.draw_rect(Rect2(body.position + Vector2(s * 0.08, s * 0.1), Vector2(s * 0.07, s * 0.36)), Color(1, 1, 1, 0.55))
	var lid := Rect2(c + Vector2(-s * 0.3, -s * 0.36), Vector2(s * 0.6, s * 0.15))
	if gold:
		HomeStyle.round_grad(ci, lid, s * 0.05, Color("#FFE27A"), Color("#E9A21F"))
		ci.draw_rect(Rect2(body.position + Vector2(0, -1), Vector2(body.size.x, s * 0.05)), Color("#FFC93C"))
		var k := c + Vector2(0, s * 0.12)
		ci.draw_colored_polygon(PackedVector2Array([k + Vector2(-s * 0.14, s * 0.06), k + Vector2(-s * 0.14, -s * 0.06), k + Vector2(-s * 0.07, 0),
				k + Vector2(0, -s * 0.1), k + Vector2(s * 0.07, 0), k + Vector2(s * 0.14, -s * 0.06), k + Vector2(s * 0.14, s * 0.06)]), Color("#FFD23F"))
	else:
		HomeStyle.round_grad(ci, lid, s * 0.05, Color("#E8F2FF"), Color("#A9C3EE"))

static func _outline(col: Color, r: int, w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_corner_radius_all(r)
	sb.set_border_width_all(w)
	sb.border_color = col
	return sb

## Stack of gold coins with the reward amount.
static func coin_reward(ci: CanvasItem, r: Rect2, amount: int, dim: bool) -> void:
	var c := Vector2(r.get_center().x, r.position.y + 16)
	for k in 3:
		HomeStyle.coin(ci, c + Vector2(-8 + k * 8, 4 - k * 3), 9)
	var pill := Rect2(r.position.x + 2, r.position.y + 30, r.size.x - 4, 24)
	ci.draw_style_box(Design.flat(Color("#2A2270", 0.85), 12), pill)
	ci.draw_string(Design.bold_font(), Vector2(pill.position.x, pill.position.y + 18), "+%d" % amount, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 16,
			Color("#FFD84A") if not dim else Color("#E6D9A8"))

## Pill action button: "selected" (gold, check), "use" (pink), "buy" (gold, coin price),
## "locked" (muted with the requirement text).
static func pill_button(kind: String, text: String, cb: Callable, enabled := true) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, 34)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = text
	b.disabled = not enabled or kind in ["selected", "locked"]
	b.painter = func(ci: Control, sz: Vector2):
		var top := PINK_TOP
		var bot := PINK_BOTTOM
		var ink := Color.WHITE
		match kind:
			"selected", "buy":
				top = HomeStyle.GOLD_TOP
				bot = HomeStyle.GOLD_BOTTOM
				ink = HomeStyle.INK
			"locked":
				top = Color("#6F66A8")
				bot = Color("#5A5294")
				ink = Design.TEXT_DIM
		if kind == "buy" and not enabled:
			top = top.lerp(Color("#8A82B0"), 0.6)
			bot = bot.lerp(Color("#77709E"), 0.6)
		ci.draw_style_box(Design.flat(bot.darkened(0.3), 17), Rect2(Vector2(0, 3), sz - Vector2(0, 3)))
		HomeStyle.round_grad(ci, Rect2(Vector2.ZERO, sz - Vector2(0, 3)), 15, top, bot)
		var f := Design.bold_font()
		var t := L.t(text)
		var fs := 14
		while fs > 10 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > sz.x - 34:
			fs -= 1
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := (sz.x - tw) / 2
		if kind == "selected":
			x += 8
			ci.draw_polyline(PackedVector2Array([Vector2(x - 16, sz.y / 2 - 1), Vector2(x - 11, sz.y / 2 + 4), Vector2(x - 3, sz.y / 2 - 6)]), ink, 2.5, true)
		elif kind == "buy":
			x += 9
			HomeStyle.coin(ci, Vector2(x - 11, sz.y / 2 - 1), 7)
		ci.draw_string(f, Vector2(x, sz.y / 2 + fs * 0.36 - 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b, 0.94)
	return b

static func coin_pill(cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(140, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = "Merge Coins"
	b.painter = func(ci: Control, sz: Vector2):
		var sb := Design.flat(Color(HomeStyle.GLASS, 0.85), 22)
		sb.set_border_width_all(2)
		sb.border_color = Color(HomeStyle.GLASS_EDGE, 0.7)
		ci.draw_style_box(sb, Rect2(Vector2(0, 2), sz - Vector2(0, 4)))
		HomeStyle.coin(ci, Vector2(24, sz.y / 2), 13)
		ci.draw_string(Design.bold_font(), Vector2(42, sz.y / 2 + 7), HomeStyle._thousands(Progress.coins), HORIZONTAL_ALIGNMENT_LEFT, sz.x - 50, 19, Design.TEXT)
	b.pressed.connect(cb)
	Progress.coins_changed.connect(b.bump)
	return b

## Card frame drawn behind an option; gold border when selected.
static func option_box(selected: bool) -> StyleBoxFlat:
	var sb := Design.flat(Color(CARD_TOP, 0.9), 18)
	sb.set_border_width_all(3 if selected else 1)
	sb.border_color = Design.GOLD if selected else Color(1, 1, 1, 0.12)
	if selected:
		sb.shadow_color = Color(Design.GOLD, 0.35)
		sb.shadow_size = 8
	sb.set_content_margin_all(8)
	return sb

# --- Style page -------------------------------------------------------------------------------

static func build_style(page: VBoxContainer, menu) -> void:
	page.add_child(coin_pill(menu.show_page.bind("rewards")))
	var orb := section(page, "palette", Cosmetics.TYPES.orb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for it in _items("orb"):
		row.add_child(_option(it, menu, 96, "orb"))
	orb.add_child(row)
	var jars := section(page, "jar", Cosmetics.TYPES.jar)
	var jrow := HBoxContainer.new()
	jrow.add_theme_constant_override("separation", 8)
	for it in _items("jar"):
		jrow.add_child(_option(it, menu, 84, "jar"))
	jars.add_child(jrow)
	var bgs := section(page, "bg", Cosmetics.TYPES.bg)
	for it in _items("bg"):
		bgs.add_child(_option(it, menu, 86, "bg", true))
	var tr := section(page, "trail", Cosmetics.TYPES.trail)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	for it in _items("trail"):
		trow.add_child(_option(it, menu, 64, "trail"))
	tr.add_child(trow)

static func _items(type: String) -> Array:
	return Cosmetics.ITEMS.filter(func(it): return it.type == type)

## One selectable item: illustrated preview, name and the action (logic unchanged).
static func _option(it: Dictionary, menu, art_h: float, type: String, side := false) -> Control:
	var selected: bool = Cosmetics.selected(type) == it.id
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", option_box(selected))
	var box: BoxContainer = HBoxContainer.new() if side else VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	p.add_child(box)
	var art := Control.new()
	art.custom_minimum_size = Vector2(art_h * (1.7 if type == "bg" else 1.0) if side else 0, art_h)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func(): _preview(art, it))
	box.add_child(art)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 6)
	box.add_child(info)
	var name_l := UIKit.label(it.name, 16, Design.TEXT, not side)
	info.add_child(name_l)
	info.add_child(_action(it, type, menu))
	if not Progress.is_owned(it.id):
		info.add_child(pill_button("use", "Preview", menu._open_preview.bind(it.name, Themes.DEFAULT, {type: it.id})))
	return p

static func _action(it: Dictionary, type: String, menu) -> DrawButton:
	var u: Dictionary = it.unlock
	if Cosmetics.selected(type) == it.id:
		return pill_button("selected", "Using", func(): pass)
	if Progress.is_owned(it.id):
		return pill_button("use", "Use", func():
			Progress.select_cosmetic(it.id)
			Audio.play("reward")
			menu._rebuild_page())
	if u.has("coins"):
		return pill_button("buy", str(u.coins), func():
			if Progress.buy_cosmetic(it.id):
				Audio.play("coin")
				menu._rebuild_page(), Progress.coins >= u.coins)
	if u.has("stars"):
		return pill_button("locked", "★ %d" % u.stars, func(): pass)
	return pill_button("locked", "Award", func(): pass)

## Illustrated previews of what each item changes in the game.
static func _preview(ci: Control, it: Dictionary) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	var c := r.get_center()
	match it.type:
		"orb":
			var top := Color("#5C8CFF")
			var bot := Color("#3E4FC9")
			match it.id:
				"orb_pastel":
					top = Color("#FFC6E2")
					bot = Color("#B9A6FF")
				"orb_neon":
					top = Color("#1A0F48")
					bot = Color("#2B0F5E")
			HomeStyle.round_grad(ci, r, 14, top, bot)
			if it.id == "orb_neon":  # neon grid
				for k in 6:
					ci.draw_line(Vector2(r.size.x * k / 5.0, r.size.y * 0.55), Vector2(r.size.x * 0.5 + (k / 5.0 - 0.5) * r.size.x * 2, r.size.y), Color("#FF4FD8", 0.35), 1)
				for k in 3:
					ci.draw_line(Vector2(0, r.size.y * (0.62 + k * 0.13)), Vector2(r.size.x, r.size.y * (0.62 + k * 0.13)), Color("#4FE3FF", 0.3), 1)
			else:
				for k in 5:
					ci.draw_circle(c, r.size.y * (0.5 - k * 0.07), Color(1, 1, 1, 0.05))
			var tex := Themes.texture("fruit", 1)
			var s := r.size.y * 0.72
			match it.id:
				"orb_pastel":
					ci.draw_texture_rect(tex, Rect2(c - Vector2(s, s) / 2, Vector2(s, s)), false, Color(1.0, 0.88, 0.9).lerp(Color.WHITE, 0.3))
				"orb_neon":
					ci.draw_circle(c, s * 0.48, Color("#4FE3FF", 0.25))
					ci.draw_arc(c, s * 0.44, 0, TAU, 40, Color("#4FE3FF"), 3, true)
					ci.draw_texture_rect(tex, Rect2(c - Vector2(s, s) / 2, Vector2(s, s)), false, Color(0.75, 0.6, 1.4))
				_:
					ci.draw_texture_rect(tex, Rect2(c - Vector2(s, s) / 2, Vector2(s, s)), false)
		"jar":
			ci.draw_circle(c + Vector2(0, r.size.y * 0.36), r.size.y * 0.3, Color(0, 0, 0, 0.0))
			jar(ci, c, minf(r.size.x, r.size.y), it.id == "jar_gold")
		"bg":
			var sunset: bool = it.id == "bg_sunset"
			HomeStyle.round_grad(ci, r, 12, Color("#F79A6E") if sunset else Color("#24306E"), Color("#9B4B8E") if sunset else Color("#4A3D96"))
			if not sunset:
				for k in 7:
					HomeStyle._star4(ci, Vector2(r.size.x * (0.12 + k * 0.13), r.size.y * (0.15 + (k % 3) * 0.1)), 2.5, Color(1, 1, 1, 0.8))
				ci.draw_circle(Vector2(r.size.x * 0.66, r.size.y * 0.26), 9, Color("#FFE27A"))
				ci.draw_circle(Vector2(r.size.x * 0.66 + 4, r.size.y * 0.26 - 3), 8, Color("#30387A"))
			else:
				ci.draw_circle(Vector2(r.size.x * 0.62, r.size.y * 0.52), 14, Color("#FFD36B"))
			var hill := Color("#7A3E6E") if sunset else Color("#5A4BB0")
			var hill2 := Color("#5E2E58") if sunset else Color("#2F4A86")
			ci.draw_colored_polygon(PackedVector2Array([Vector2(4, r.size.y - 4), Vector2(r.size.x * 0.3, r.size.y * 0.45), Vector2(r.size.x * 0.55, r.size.y - 4)]), hill)
			ci.draw_colored_polygon(PackedVector2Array([Vector2(r.size.x * 0.35, r.size.y - 4), Vector2(r.size.x * 0.7, r.size.y * 0.52), Vector2(r.size.x - 4, r.size.y - 4)]), hill)
			var band := Rect2(4, r.size.y * 0.78, r.size.x - 8, r.size.y * 0.22 - 4)
			ci.draw_style_box(Design.flat(hill2, 8), band)
		"trail":
			HomeStyle.round_grad(ci, r, 12, Color("#2E2A7E"), Color("#3E3496"))
			var p0 := Vector2(r.size.x * 0.2, r.size.y * 0.75)
			var p1 := Vector2(r.size.x * 0.72, r.size.y * 0.3)
			if it.id == "trail_sparkle":
				for k in 6:
					var t := k / 5.0
					HomeStyle._star4(ci, p0.lerp(p1, t), 2.0 + t * 4.0, Color(1, 0.95, 0.65, 0.3 + t * 0.6))
			else:
				ci.draw_line(p0, p1, Color(1, 1, 1, 0.25), 2)
			ci.draw_circle(p1, 9, Color("#FF6F91"))
			ci.draw_circle(p1 + Vector2(-3, -3), 3, Color(1, 1, 1, 0.7))

# --- Achievements page ------------------------------------------------------------------------

static func build_achievements(page: VBoxContainer, menu, group: int) -> void:
	var total := ProgressData.ACHIEVEMENTS.size()
	var done := Progress.achievements.size()
	page.add_child(_progress_header(done, total))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	const ICONS := ["game", "merge", "map", "cards", "crown"]
	for i in ProgressData.ACHIEVEMENT_GROUPS.size():
		var g: Array = ProgressData.ACHIEVEMENT_GROUPS[i]
		var defs := _group_defs(g)
		var gd := defs.filter(func(d): return Progress.achievements.has(d.id)).size()
		tabs.add_child(_tab(ICONS[i % ICONS.size()], g[0], gd, defs.size(), i == group, func():
			menu._ach_group = i
			menu._rebuild_page()
			UX.stagger_in(menu._page)))
	page.add_child(tabs)
	var defs := _group_defs(ProgressData.ACHIEVEMENT_GROUPS[group])
	for def in defs:
		page.add_child(_achievement_card(def))

static func _group_defs(g: Array) -> Array:
	return ProgressData.ACHIEVEMENTS.filter(func(d): return d.stat in g[1])

static func _progress_header(done: int, total: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 96)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("fill", 0.0)
	var target := float(done) / maxf(1, total)
	c.draw.connect(func():
		var sb := Design.flat(Color(SECTION, 0.72), 22)
		sb.set_border_width_all(2)
		sb.border_color = Color(SECTION_EDGE, 0.6)
		c.draw_style_box(sb, Rect2(Vector2.ZERO, c.size))
		var tc := Vector2(56, c.size.y / 2 + 2)
		for k in 4:
			c.draw_circle(tc, 40 - k * 7, Color(1, 0.85, 0.4, 0.06))
		trophy(c, tc, 70)
		HomeStyle._laurel(c, tc + Vector2(-34, 16), -1)
		HomeStyle._laurel(c, tc + Vector2(34, 16), 1)
		HomeStyle._star4(c, Vector2(20, 22), 5, Color(1, 0.95, 0.7, 0.8))
		HomeStyle._star4(c, Vector2(c.size.x - 22, 24), 6, Color(1, 0.95, 0.7, 0.8))
		HomeStyle._star4(c, Vector2(c.size.x - 44, 14), 3, Color(1, 0.95, 0.7, 0.6))
		var f := Design.bold_font()
		var x := 112.0
		var w := c.size.x - x - 22
		c.draw_string(f, Vector2(x, 42), str(done), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, HomeStyle.GOLD_TOP)
		var dw := f.get_string_size(str(done), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		c.draw_string(f, Vector2(x + dw + 6, 42), L.t("/ %d unlocked") % total, HORIZONTAL_ALIGNMENT_LEFT, w - dw, 17, Design.TEXT)
		var bar := Rect2(x, 56, w, 14)
		c.draw_style_box(Design.flat(Color(0, 0, 0, 0.3), 7), bar)
		var fr: float = c.get_meta("fill")
		if fr > 0:
			HomeStyle.round_grad(c, Rect2(bar.position, Vector2(maxf(14, bar.size.x * fr), 14)), 7, HomeStyle.GOLD_TOP, HomeStyle.GOLD_BOTTOM)
		c.draw_string(f, Vector2(x, 88), "%d%%" % int(round(target * 100)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Design.TEXT_DIM))
	c.ready.connect(func():  # progress bar fills in
		if UX.reduced_motion():
			c.set_meta("fill", target)
			c.queue_redraw()
			return
		var tw := c.create_tween()
		tw.tween_method(func(v: float):
			c.set_meta("fill", v)
			c.queue_redraw(), 0.0, target, 0.7).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
	return c

static func _tab(icon: String, title: String, done: int, total: int, active: bool, cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, 66)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = title
	b.painter = func(ci: Control, sz: Vector2):
		var r := Rect2(Vector2.ZERO, sz - Vector2(0, 3))
		if active:
			ci.draw_style_box(Design.flat(HomeStyle.GOLD_LIP, 14), Rect2(Vector2(0, 3), sz - Vector2(0, 3)))
			HomeStyle.round_grad(ci, r, 14, HomeStyle.GOLD_TOP, HomeStyle.GOLD_BOTTOM)
		else:
			var sb := Design.flat(Color(SECTION, 0.85), 14)
			sb.set_border_width_all(1)
			sb.border_color = Color(SECTION_EDGE, 0.5)
			ci.draw_style_box(sb, r)
		page_icon(ci, icon, Vector2(sz.x / 2, 18), 22)
		var f := Design.bold_font()
		var t := L.t(title)
		var fs := 12
		while fs > 8 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > sz.x - 4:
			fs -= 1
		var ink := HomeStyle.INK if active else Design.TEXT
		ci.draw_string(f, Vector2(0, 44), t, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, ink)
		ci.draw_string(f, Vector2(0, 58), "%d/%d" % [done, total], HORIZONTAL_ALIGNMENT_CENTER, sz.x, 10, Color(ink, 0.75))
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b, 0.94)
	return b

static func _achievement_card(def: Dictionary) -> Control:
	var got: bool = Progress.achievements.has(def.id)
	var v := mini(Progress.stat_value(def.stat), def.target)
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 84)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.tooltip_text = "%s · %s" % [L.t(def.name), L.t(def.text)]
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size - Vector2(0, 4))
		if got:
			c.draw_style_box(Design.flat(Color(Design.GOLD, 0.18), 20), r.grow(2))  # subtle glow
			c.draw_style_box(Design.flat(Color("#4A2FA0"), 18), Rect2(Vector2(0, 4), c.size - Vector2(0, 4)))
			HomeStyle.round_grad(c, r, 18, Color("#8A62E8"), Color("#6146C8"))
			c.draw_style_box(_outline(Color("#C9A8FF", 0.7), 18, 2), r)
			for k in 3:
				c.draw_circle(Vector2(38, r.size.y / 2), 30 - k * 8, Color(1, 0.85, 0.4, 0.07))
			trophy(c, Vector2(38, r.size.y / 2 + 2), 46)
		else:
			HomeStyle.round_grad(c, r, 18, Color("#4E4796"), Color("#433D86"))
			c.draw_style_box(_outline(Color(1, 1, 1, 0.1), 18, 1), r)
			padlock(c, Vector2(38, r.size.y / 2 + 2), 40)
		var f := Design.bold_font()
		var x := 72.0
		var right := r.size.x - 74
		var count := "%d / %d" % [v, def.target]
		var cw := f.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		c.draw_string(f, Vector2(x, 28), L.t(def.name), HORIZONTAL_ALIGNMENT_LEFT, right - x - cw - 32, 17, HomeStyle.GOLD_TOP if got else Design.TEXT)
		c.draw_string(f, Vector2(x, 48), L.t(def.text), HORIZONTAL_ALIGNMENT_LEFT, right - x - (26 if got else 0), 12, Design.TEXT_DIM)
		c.draw_string(f, Vector2(right - cw - (26 if got else 0), 28), count, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Design.TEXT)
		var bar := Rect2(x, 58, right - x - (26 if got else 0), 9)
		c.draw_style_box(Design.flat(Color(0, 0, 0, 0.3), 5), bar)
		var fr := float(v) / maxf(1, def.target)
		if fr > 0:
			HomeStyle.round_grad(c, Rect2(bar.position, Vector2(maxf(9, bar.size.x * fr), 9)), 5, HomeStyle.GOLD_TOP, HomeStyle.GOLD_BOTTOM)
		if got:  # completion check
			var cc := Vector2(right - 8, r.size.y / 2 + 4)
			c.draw_circle(cc, 13, GREEN.darkened(0.25))
			c.draw_circle(cc - Vector2(0, 1), 12, GREEN)
			c.draw_polyline(PackedVector2Array([cc + Vector2(-6, 0), cc + Vector2(-2, 4), cc + Vector2(6, -5)]), Color.WHITE, 3, true)
		coin_reward(c, Rect2(r.size.x - 64, 10, 56, 60), def.coins, not got))
	return c
