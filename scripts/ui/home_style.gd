## Home screen design tokens (colors, radii, sizes) and its painted pieces: the status bar,
## yellow PLAY button, best-score pill, feature cards and the scenic backdrop.
## Mascots are the existing theme sprites (assets/themes); everything else is drawn here.
class_name HomeStyle

# --- tokens ---------------------------------------------------------------------------------
const BG_TOP := Color("#2B2C8E")
const BG_MID := Color("#3A2C8C")
const BG_BOTTOM := Color("#45308F")
const GLASS := Color("#3A3392")
const GLASS_EDGE := Color("#7C70D8")
const PINK := Color("#FF6FA5")
const GOLD_TOP := Color("#FFE45C")
const GOLD_BOTTOM := Color("#FFB21F")
const GOLD_LIP := Color("#E8800F")
const INK := Color("#4A1E10")          # dark text on gold
const GREEN := Color("#4CC764")
const LEAF := Color("#3FA65A")
const LEAF_DARK := Color("#2A7A44")
const BUSH := Color("#2E6E5A")
const R_CARD := 26
const R_BUTTON := 40
const CARD_H := 126.0
const PLAY_H := 70.0
const PLAY_W := 280.0
## feature card: face top, face bottom, lip, label panel
const CARDS := {
	"campaign": [Color("#FFC08A"), Color("#F79068"), Color("#D9673F"), Color("#E8794E")],
	"modes": [Color("#7DE3CB"), Color("#35BC9F"), Color("#1F8C77"), Color("#29A58A")],
	"themes": [Color("#C7B0FF"), Color("#9A7CF0"), Color("#6D50C4"), Color("#8467DE")],
}

static func vgrad(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([top, top, bottom, bottom]))

## Rounded rect filled with a vertical gradient (rows of the rounded shape).
static func round_grad(ci: CanvasItem, r: Rect2, rad: float, top: Color, bottom: Color) -> void:
	rad = minf(rad, minf(r.size.x, r.size.y) / 2.0)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var corners := [[r.position + Vector2(rad, rad), PI], [Vector2(r.end.x - rad, r.position.y + rad), PI * 1.5],
			[r.end - Vector2(rad, rad), 0.0], [Vector2(r.position.x + rad, r.end.y - rad), PI * 0.5]]
	for cn in corners:
		for k in 7:
			var a: float = cn[1] + PI / 2 * k / 6.0
			var p: Vector2 = cn[0] + Vector2(cos(a), sin(a)) * rad
			pts.append(p)
			cols.append(top.lerp(bottom, clampf((p.y - r.position.y) / r.size.y, 0, 1)))
	ci.draw_polygon(pts, cols)

static func sprite(ci: CanvasItem, theme: String, lvl: int, c: Vector2, s: float, rot := 0.0) -> void:
	var tex := Themes.texture(theme, lvl)
	if tex == null:
		return
	ci.draw_set_transform(c, rot, Vector2.ONE)
	ci.draw_texture_rect(tex, Rect2(-Vector2(s, s) / 2, Vector2(s, s)), false)
	ci.draw_set_transform(Vector2.ZERO)

# --- status bar -----------------------------------------------------------------------------

## Glass status bar: avatar + level + XP, gift (shop), coins + plus. Real values only.
static func status_bar(on_profile: Callable, on_rewards: Callable) -> Control:
	var p := PanelContainer.new()
	var sb := Design.flat(Color(GLASS, 0.78), 34)
	sb.set_border_width_all(2)
	sb.border_color = Color(GLASS_EDGE, 0.7)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 6
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	p.add_child(row)
	var av := DrawButton.new()
	av.theme_type_variation = "FlatButton"
	av.custom_minimum_size = Vector2(0, 58)
	av.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	av.tooltip_text = "Profile"
	av.painter = func(ci: Control, sz: Vector2):
		var c := Vector2(29, sz.y / 2)
		ci.draw_circle(c, 27, PINK)
		ci.draw_circle(c, 22, Color("#FFD9A8"))
		Cosmetics.draw_avatar(ci, c, 21)
		var f := Design.bold_font()
		var lp := Progress.level_progress()
		ci.draw_string(f, Vector2(64, sz.y / 2 - 9), L.t("Lvl"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Design.TEXT)
		ci.draw_string(f, Vector2(64, sz.y / 2 + 12), str(lp.level), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, GOLD_TOP)
		var bar := Rect2(64, sz.y / 2 + 17, minf(74, sz.x - 70), 7)
		ci.draw_style_box(Design.flat(Color(1, 1, 1, 0.18), 4), bar)
		var fr: float = clampf(float(lp.into) / maxf(1.0, lp.need), 0.0, 1.0)
		if fr > 0:
			ci.draw_style_box(Design.flat(GOLD_BOTTOM, 4), Rect2(bar.position, Vector2(maxf(8, bar.size.x * fr), 7)))
	av.pressed.connect(on_profile)
	HomeWidgets.add_press_scale(av)
	row.add_child(av)
	row.add_child(_divider())
	var gift := DrawButton.new()
	gift.theme_type_variation = "FlatButton"
	gift.custom_minimum_size = Vector2(56, 58)
	gift.tooltip_text = "Free rewards"
	gift.painter = func(ci: Control, sz: Vector2):
		var c := sz / 2
		ci.draw_circle(c + Vector2(0, 2), 25, Color("#7A62D6"))
		ci.draw_circle(c, 25, Color("#A891F2"))
		ci.draw_circle(c - Vector2(0, 3), 20, Color("#B8A4F7"))
		gift_icon(ci, c, 26)
	gift.pressed.connect(on_rewards)
	HomeWidgets.add_press_scale(gift)
	row.add_child(gift)
	row.add_child(_divider())
	var coins := DrawButton.new()
	coins.theme_type_variation = "FlatButton"
	coins.custom_minimum_size = Vector2(126, 58)
	coins.tooltip_text = "Merge Coins"
	coins.painter = func(ci: Control, sz: Vector2):
		coin(ci, Vector2(18, sz.y / 2), 16)
		var txt := _thousands(Progress.coins)
		var f := Design.bold_font()
		var cfs := 20
		while cfs > 12 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x > sz.x - 72:
			cfs -= 1  # large balances shrink instead of being cut off
		ci.draw_string(f, Vector2(38, sz.y / 2 + 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Design.TEXT)
		var pc := Vector2(sz.x - 15, sz.y / 2)
		ci.draw_circle(pc + Vector2(0, 2), 14, GREEN.darkened(0.3))
		ci.draw_circle(pc, 14, GREEN)
		ci.draw_rect(Rect2(pc - Vector2(7, 2), Vector2(14, 4)), Color.WHITE)
		ci.draw_rect(Rect2(pc - Vector2(2, 7), Vector2(4, 14)), Color.WHITE)
	coins.pressed.connect(on_rewards)
	Progress.coins_changed.connect(coins.bump)
	HomeWidgets.add_press_scale(coins)
	row.add_child(coins)
	return p

static func _divider() -> Control:
	var d := ColorRect.new()
	d.color = Color(1, 1, 1, 0.14)
	d.custom_minimum_size = Vector2(2, 34)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return d

static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "." + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out

static func coin(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c + Vector2(0, 2), r, Color("#D98A0B"))
	ci.draw_circle(c, r, Color("#FFC21F"))
	ci.draw_circle(c, r * 0.72, Color("#F2A60F"))
	ci.draw_circle(c - Vector2(0, 1), r * 0.62, Color("#FFD447"))
	ci.draw_circle(c + Vector2(-r * 0.35, -r * 0.4), r * 0.18, Color(1, 1, 1, 0.6))

static func gift_icon(ci: CanvasItem, c: Vector2, s: float) -> void:
	var w := s * 0.8
	ci.draw_rect(Rect2(c + Vector2(-w / 2, -s * 0.12), Vector2(w, s * 0.5)), Color("#FFF4FA"))
	ci.draw_rect(Rect2(c + Vector2(-w * 0.58, -s * 0.34), Vector2(w * 1.16, s * 0.24)), Color.WHITE)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.09, -s * 0.34), Vector2(s * 0.18, s * 0.72)), PINK)

# --- play button and best pill ----------------------------------------------------------------

static func play_button(cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(PLAY_W, PLAY_H)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = "Play"
	b.painter = func(ci: Control, sz: Vector2):
		var down := 4.0 if b.is_pressed() else 0.0
		var face := Rect2(Vector2(0, down), Vector2(sz.x, sz.y - 10))
		ci.draw_style_box(Design.flat(Color(0, 0, 0, 0.3), R_BUTTON), Rect2(Vector2(4, 12), sz - Vector2(8, 8)))
		ci.draw_style_box(Design.flat(GOLD_LIP, R_BUTTON), Rect2(Vector2(0, 8), sz - Vector2(0, 8)))
		round_grad(ci, face, R_BUTTON, GOLD_TOP, GOLD_BOTTOM)
		ci.draw_style_box(Design.flat(Color(1, 1, 1, 0.38), 20), Rect2(face.position + Vector2(26, 7), Vector2(face.size.x - 52, 12)))
		var f := Design.bold_font()
		var word := L.t("PLAY")
		var fs := 34
		var tw := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cy := face.position.y + face.size.y / 2
		var x := (sz.x - tw) / 2 + 24
		var tri := Vector2(x - 40, cy)
		var pts := PackedVector2Array([tri + Vector2(-12, -17), tri + Vector2(18, 0), tri + Vector2(-12, 17)])
		ci.draw_colored_polygon(_shift(pts, Vector2(0, 3)), GOLD_LIP)
		ci.draw_colored_polygon(pts, Color.WHITE)
		ci.draw_string(f, Vector2(x, cy + fs * 0.36), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b, 0.96)
	return b

static func _shift(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var o := PackedVector2Array()
	for v in p:
		o.append(v + d)
	return o

## "Klasik • [trophy] En iyi N" pill with golden laurels on both sides (real best score).
static func best_pill() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 36)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b0: int = GameState.bests.classic
	c.tooltip_text = ("Classic · Best %d" % b0) if b0 > 0 else "Classic · No goal, just merge!"  # readable text for tests/accessibility
	c.draw.connect(func():
		var f := Design.bold_font()
		var best: int = GameState.bests.classic
		var left := L.t("Classic")
		var right := (L.t("Best %d") % best) if best > 0 else L.t("No goal, just merge!")
		var lw := f.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var rw := f.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var w := lw + rw + 74
		var r := Rect2((c.size.x - w) / 2, 4, w, 32)
		var sb := Design.flat(Color(GLASS, 0.55), 16)
		sb.set_border_width_all(2)
		sb.border_color = Color(GLASS_EDGE, 0.8)
		c.draw_style_box(sb, r)
		var x := r.position.x + 16
		c.draw_string(f, Vector2(x, r.position.y + 22), left, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Design.TEXT_DIM)
		x += lw + 12
		c.draw_circle(Vector2(x, r.position.y + 16), 3, Design.TEXT_DIM)
		x += 12
		Icons.draw(c, "trophy", Vector2(x + 8, r.position.y + 16), 18, Design.GOLD)
		x += 22
		c.draw_string(f, Vector2(x, r.position.y + 22), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Design.TEXT_DIM)
		_laurel(c, Vector2(r.position.x - 22, r.get_center().y), -1)
		_laurel(c, Vector2(r.end.x + 22, r.get_center().y), 1)
		for s in [Vector2(r.position.x - 48, r.position.y + 14), Vector2(r.end.x + 50, r.position.y + 26)]:
			_star4(c, s, 5, Color(1, 1, 1, 0.8)))
	return c

static func _laurel(ci: CanvasItem, c: Vector2, side: int) -> void:
	var col := Color("#E9B949")
	for k in 4:  # leaves climbing a curved stem toward the pill
		var t := k / 3.0
		var p := c + Vector2(side * (6 - t * 14), 12 - t * 24)
		_leaf(ci, p, 11.0, -PI / 2 + side * (0.9 - t * 0.5), col)
		_leaf(ci, p, 9.0, -PI / 2 - side * (0.4 + t * 0.3), col.darkened(0.12))

static func _star4(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.28, -r * 0.28), p + Vector2(r, 0),
			p + Vector2(r * 0.28, r * 0.28), p + Vector2(0, r), p + Vector2(-r * 0.28, r * 0.28), p + Vector2(-r, 0),
			p + Vector2(-r * 0.28, -r * 0.28)]), col)

static func _leaf(ci: CanvasItem, p: Vector2, len: float, ang: float, col: Color) -> void:
	var d := Vector2(cos(ang), sin(ang))
	var n := d.orthogonal()
	var pts := PackedVector2Array()
	for k in 9:
		var t := k / 8.0
		pts.append(p + d * len * t + n * sin(t * PI) * len * 0.32)
	for k in range(7, 0, -1):
		var t := k / 8.0
		pts.append(p + d * len * t - n * sin(t * PI) * len * 0.32)
	ci.draw_colored_polygon(pts, col)

# --- promo cards (free rewards, Remove Ads) ---------------------------------------------------

const PROMO_H := 62.0
const PROMO := {"gift": [Color("#FF9CC8"), Color("#EE5597"), Color("#B83A72")],
		"no_ads": [Color("#7CC0FF"), Color("#3F7FE6"), Color("#2A58AE")]}

## Wide button: icon on the left, title and a small line on the right, optional "!" badge.
static func promo_card(id: String, title: String, subtitle: String, badge: bool, cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, PROMO_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = title
	var cc: Array = PROMO[id]
	b.painter = func(ci: Control, sz: Vector2):
		var down := 3.0 if b.is_pressed() else 0.0
		ci.draw_style_box(Design.flat(cc[2], 20), Rect2(Vector2(0, 5), sz - Vector2(0, 5)))
		var face := Rect2(Vector2(0, down), sz - Vector2(0, 6))
		round_grad(ci, face, 20, cc[0], cc[1])
		ci.draw_style_box(Design.flat(Color(1, 1, 1, 0.28), 4), Rect2(face.position + Vector2(16, 4), Vector2(face.size.x - 32, 5)))
		var c := Vector2(30, face.get_center().y + 1)
		var f := Design.bold_font()
		ci.draw_circle(c, 20, Color(1, 1, 1, 0.24))
		if id == "gift":
			gift_icon(ci, c, 26)
		else:  # crossed-out "AD"
			ci.draw_style_box(Design.flat(Color.WHITE, 5), Rect2(c - Vector2(14, 10), Vector2(28, 20)))
			ci.draw_string(f, c + Vector2(-14, 5), "AD", HORIZONTAL_ALIGNMENT_CENTER, 28, 14, cc[2])
			ci.draw_line(c + Vector2(-15, 14), c + Vector2(15, -14), Color("#FF4F6E"), 4, true)
		var x := 56.0
		var w := sz.x - x - 8
		var t := L.t(title)
		var fs := 17
		while fs > 11 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			fs -= 1
		ci.draw_string(f, Vector2(x, c.y - 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		ci.draw_string(f, Vector2(x, c.y + 15), subtitle, HORIZONTAL_ALIGNMENT_LEFT, w, 13, Color("#FFF3C4"))
		if badge:
			var bc := Vector2(sz.x - 10, 8)
			ci.draw_circle(bc, 11, Color.WHITE)
			ci.draw_circle(bc, 9, Color("#FF3B5C"))
			ci.draw_string(f, bc + Vector2(-9, 5), "!", HORIZONTAL_ALIGNMENT_CENTER, 18, 14, Color.WHITE)
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b)
	return b

# --- feature cards ----------------------------------------------------------------------------

static func feature_card(id: String, title: String, subtitle: String, cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(0, CARD_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = title
	var cc: Array = CARDS[id]
	b.painter = func(ci: Control, sz: Vector2):
		var down := 3.0 if b.is_pressed() else 0.0
		ci.draw_style_box(Design.flat(Color(0, 0, 0, 0.28), R_CARD), Rect2(Vector2(2, 9), sz - Vector2(4, 6)))
		ci.draw_style_box(Design.flat(cc[2], R_CARD), Rect2(Vector2(0, 6), sz - Vector2(0, 6)))
		var face := Rect2(Vector2(0, down), sz - Vector2(0, 7))
		round_grad(ci, face, R_CARD, cc[0], cc[1])
		ci.draw_style_box(Design.flat(Color(1, 1, 1, 0.25), 12), Rect2(face.position + Vector2(14, 5), Vector2(face.size.x - 28, 7)))
		var art := Rect2(face.position + Vector2(6, 10), Vector2(face.size.x - 12, face.size.y * 0.52))
		_card_art(ci, id, art)
		var lab := Rect2(face.position + Vector2(7, face.size.y * 0.6), Vector2(face.size.x - 14, face.size.y * 0.37))
		ci.draw_style_box(Design.flat(cc[3], 18), lab)
		ci.draw_style_box(Design.flat(Color(1, 1, 1, 0.12), 18), Rect2(lab.position, Vector2(lab.size.x, 3)))
		var f := Design.bold_font()
		var fs := 17
		var t := L.t(title)
		while fs > 12 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > lab.size.x - 8:
			fs -= 1
		ci.draw_string(f, Vector2(lab.position.x, lab.position.y + 21), t, HORIZONTAL_ALIGNMENT_CENTER, lab.size.x, fs, Color("#FFF8F0"))
		var st := L.t(subtitle)
		var sw := f.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 22
		var sr := Rect2(lab.position.x + (lab.size.x - sw) / 2, lab.position.y + 28, sw, 20)
		ci.draw_style_box(Design.flat(Color(cc[2], 0.75), 10), sr)
		ci.draw_string(f, Vector2(sr.position.x, sr.position.y + 15), st, HORIZONTAL_ALIGNMENT_CENTER, sw, 13, Color("#FFF8F0"))
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b)
	return b

static func _card_art(ci: Control, id: String, r: Rect2) -> void:
	var c := r.get_center()
	var s := minf(r.size.x, r.size.y)
	match id:
		"campaign":  # folded adventure map with hills, a dashed trail and a pink pin
			var w := r.size.x * 0.78
			var h := s * 0.62
			var o := c + Vector2(-w / 2, -h / 2 + 8)
			var folds := [0.0, 0.33, 0.66, 1.0]
			for i in 3:
				var x0: float = o.x + w * folds[i]
				var x1: float = o.x + w * folds[i + 1]
				var dy0 := 4.0 if i % 2 == 0 else -4.0
				var col := Color("#FFF1D6") if i % 2 == 0 else Color("#F2DDB8")
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, o.y + dy0), Vector2(x1, o.y - dy0), Vector2(x1, o.y + h - dy0), Vector2(x0, o.y + h + dy0)]), col)
			for hl: Vector3 in [Vector3(0.22, 0.62, 0.2), Vector3(0.62, 0.72, 0.16)]:  # green hills on the paper
				var hc := o + Vector2(w * hl.x, h * hl.y)
				var hr := w * hl.z
				ci.draw_colored_polygon(PackedVector2Array([hc + Vector2(-hr, hr * 0.5), hc + Vector2(-hr * 0.3, -hr * 0.6), hc + Vector2(hr * 0.2, -hr * 0.7), hc + Vector2(hr, hr * 0.5)]), Color("#8CCB6A"))
			var trail := [o + Vector2(w * 0.08, h * 0.7), o + Vector2(w * 0.35, h * 0.45), o + Vector2(w * 0.55, h * 0.62), o + Vector2(w * 0.8, h * 0.3)]
			for i in trail.size() - 1:
				var a: Vector2 = trail[i]
				var bb: Vector2 = trail[i + 1]
				for k in 4:
					ci.draw_line(a.lerp(bb, k / 4.0), a.lerp(bb, (k + 0.5) / 4.0), Color("#7A5A3A"), 2.5)
			var pin: Vector2 = trail[3] + Vector2(4, -6)
			ci.draw_colored_polygon(PackedVector2Array([pin + Vector2(-9, -12), pin + Vector2(9, -12), pin + Vector2(0, 6)]), Color("#E0445E"))
			ci.draw_circle(pin + Vector2(0, -16), 11, Color("#FF5C78"))
			ci.draw_circle(pin + Vector2(0, -16), 4.5, Color.WHITE)
			_cloud(ci, o + Vector2(w * 0.02, -4), 0.28)
		"modes":  # grape, apple and pineapple mascots
			sprite(ci, "fruit", 2, c + Vector2(-s * 0.55, s * 0.12), s * 0.62, -0.1)
			sprite(ci, "fruit", 6, c + Vector2(s * 0.55, s * 0.12), s * 0.62, 0.1)
			sprite(ci, "fruit", 4, c + Vector2(0, -s * 0.06), s * 0.7)
		"themes":  # cupcake, drink can and fox
			sprite(ci, "sweet", 4, c + Vector2(-s * 0.5, -s * 0.02), s * 0.66, -0.08)
			sprite(ci, "drink", 4, c + Vector2(s * 0.5, -s * 0.1), s * 0.62, 0.12)
			sprite(ci, "animal", 4, c + Vector2(0, s * 0.2), s * 0.68)

static func _cloud(ci: CanvasItem, p: Vector2, s: float) -> void:
	for q: Vector3 in [Vector3(0, 0, 14), Vector3(14, -6, 16), Vector3(28, 0, 12), Vector3(14, 4, 13)]:
		ci.draw_circle(p + Vector2(q.x, q.y) * s * 2, q.z * s * 2, Color(1, 1, 1, 0.92))
