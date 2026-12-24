## Home screen design tokens (colors, radii, sizes) and its painted pieces: the status bar,
## yellow PLAY button, best-score pill, feature cards and the scenic backdrop.
## Painted art (scenery, sign, mascots, icons) comes from tools/gen_home_art.py.
class_name HomeStyle

# --- tokens ---------------------------------------------------------------------------------
const BG_TOP := Color("#3440B0")
const BG_MID := Color("#3B3090")
const BG_BOTTOM := Color("#3A2A86")
const GLASS := Color("#3A3392")
const GLASS_EDGE := Color("#7C70D8")
const PINK := Color("#FF6FA5")
const GOLD_TOP := Color("#FFE45C")
const GOLD_BOTTOM := Color("#FFB21F")
const GOLD_LIP := Color("#E8800F")
const INK := Color("#4A1E10")          # dark text on gold
const GREEN := Color("#4CC764")
const BADGE := Color("#F0364F")
const R_CARD := 26
const R_BUTTON := 40
const CARD_H := 126.0
const PLAY_H := 80.0
const PLAY_W := 288.0
## feature card (coral, mint, lavender): face top, face bottom, lip, subtitle pill
const CARDS := {
	"campaign": [Color("#FFC08A"), Color("#F79068"), Color("#C9582F"), Color("#8E3A22")],
	"modes": [Color("#7DE3CB"), Color("#35BC9F"), Color("#1F8C77"), Color("#0F5E52")],
	"themes": [Color("#C7B0FF"), Color("#9A7CF0"), Color("#6D50C4"), Color("#4E379C")],
}

static func vgrad(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([top, top, bottom, bottom]))

## Rounded rect filled with a vertical gradient (rows of the rounded shape).
static func round_grad(ci: CanvasItem, r: Rect2, rad: float, top: Color, bottom: Color) -> void:
	if minf(r.size.x, r.size.y) < 1.0:
		return  # not laid out yet
	rad = minf(rad, minf(r.size.x, r.size.y) / 2.0 - 0.1)  # full pills would repeat points and fail to draw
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

static var _art := {}  # drawing needs the texture alive until the frame renders

## One texture from assets/ui/home, centered at c and s wide.
static func art(ci: CanvasItem, name: String, c: Vector2, s: float, rot := 0.0) -> void:
	if not _art.has(name):
		_art[name] = load("res://assets/ui/home/%s.png" % name)
	var tex: Texture2D = _art[name]
	var sz := Vector2(s, s * tex.get_height() / tex.get_width())
	ci.draw_set_transform(c, rot)
	ci.draw_texture_rect(tex, Rect2(-sz / 2, sz), false)
	ci.draw_set_transform(Vector2.ZERO)

## Red count badge with a white ring.
static func badge(ci: CanvasItem, c: Vector2, n: int) -> void:
	ci.draw_circle(c, 11, Color.WHITE, true, -1, true)
	ci.draw_circle(c, 9.5, BADGE, true, -1, true)
	ci.draw_string(Design.bold_font(), c + Vector2(-10, 5), str(n), HORIZONTAL_ALIGNMENT_CENTER, 20, 13, Color.WHITE)

# --- status bar -----------------------------------------------------------------------------

## Glass status bar: avatar + level + XP, Remove Ads (gone once owned), free rewards with a
## badge, coins. Real values only.
static var _xp_shown := -1.0  # level + XP share last drawn, so a gain animates once

static func status_bar(on_profile: Callable, on_ads: Callable, on_rewards: Callable) -> Control:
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
		var bar := Rect2(64, sz.y / 2 + 17, minf(74, sz.x - 70), 8)
		ci.draw_style_box(Design.flat(Color(1, 1, 1, 0.18), 4), bar)
		var fr: float = clampf(_xp_shown - lp.level, 0.0, 1.0)
		if fr > 0:
			ci.draw_style_box(Design.flat(GOLD_BOTTOM, 4), Rect2(bar.position, Vector2(maxf(8, bar.size.x * fr), 8)))
	av.ready.connect(_animate_xp.bind(av))
	var on_xp := func(_xp): _animate_xp(av)  # XP can land while home is open
	av.tree_entered.connect(func(): Progress.xp_changed.connect(on_xp))  # the bar is reparented into the fixed toolbar
	av.tree_exiting.connect(func(): Progress.xp_changed.disconnect(on_xp))
	av.pressed.connect(on_profile)
	HomeWidgets.add_press_scale(av)
	row.add_child(av)
	row.add_child(_divider())
	if not Monetization.has_remove_ads():
		var ads := _round_button("Remove Ads", Color("#5AA2F5"), Color("#2A58AE"), no_ads_icon, on_ads)
		Monetization.entitlements_changed.connect(ads.hide)  # startup restore can land while home is open
		row.add_child(ads)
	var gift := _round_button("Free rewards", Color("#A891F2"), Color("#7A62D6"), func(ci: Control, c: Vector2):
		art(ci, "icon_gift", c - Vector2(0, 1), 32)
		var n := Monetization.free_rewards_waiting()
		if n > 0:
			badge(ci, c + Vector2(14, -17), n), on_rewards)
	var tick := Timer.new()  # reward ads finish loading in the background
	tick.autostart = true
	tick.timeout.connect(gift.refresh)
	gift.add_child(tick)
	if not Monetization.daily_bonus_claimed():
		gift.ready.connect(func(): UX.pulse(gift, 0.05, 1.6))
	row.add_child(gift)
	var coins := DrawButton.new()
	coins.theme_type_variation = "FlatButton"
	coins.custom_minimum_size = Vector2(100, 58)
	coins.tooltip_text = "Merge Coins"
	coins.painter = func(ci: Control, sz: Vector2):
		art(ci, "icon_coin", Vector2(13, sz.y / 2), 27)
		var pc := Vector2(sz.x - 9, sz.y / 2)  # "+": more coins, same page as the balance itself
		ci.draw_circle(pc, 9, GREEN, true, -1, true)
		ci.draw_line(pc - Vector2(4.5, 0), pc + Vector2(4.5, 0), Color.WHITE, 2.5)
		ci.draw_line(pc - Vector2(0, 4.5), pc + Vector2(0, 4.5), Color.WHITE, 2.5)
		var txt := _thousands(Progress.coins)
		var f := Design.bold_font()
		var cfs := 20
		while cfs > 12 and f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x > sz.x - 50:
			cfs -= 1  # large balances shrink instead of being cut off
		ci.draw_string(f, Vector2(29, sz.y / 2 + 7), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Design.TEXT)
	coins.pressed.connect(on_rewards)
	Progress.coins_changed.connect(coins.bump)
	HomeWidgets.add_press_scale(coins)
	row.add_child(coins)
	return p

## Fills the XP bar from the last value shown (no animation on first show or Reduced Motion).
static func _animate_xp(av: DrawButton) -> void:
	var lp := Progress.level_progress()
	var now: float = lp.level + clampf(float(lp.into) / maxf(1.0, lp.need), 0.0, 0.999)
	var from := maxf(_xp_shown, lp.level)
	if _xp_shown < 0.0 or from >= now or UX.reduced_motion():
		_xp_shown = now
		av.refresh()
		return
	_xp_shown = from
	av.create_tween().tween_method(func(v: float): _xp_shown = v; av.refresh(), from, now, 0.7) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

static func _round_button(tip: String, face: Color, lip: Color, art: Callable, cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(48, 58)
	b.tooltip_text = tip
	b.painter = func(ci: Control, sz: Vector2):
		var c := sz / 2
		ci.draw_circle(c + Vector2(0, 2), 23, lip)
		ci.draw_circle(c, 23, face)
		ci.draw_circle(c - Vector2(0, 3), 18, face.lightened(0.15))
		art.call(ci, c)
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b)
	return b

## Crossed-out "AD".
static func no_ads_icon(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_style_box(Design.flat(Color.WHITE, 5), Rect2(c - Vector2(14, 10), Vector2(28, 20)))
	ci.draw_string(Design.bold_font(), c + Vector2(-14, 5), "AD", HORIZONTAL_ALIGNMENT_CENTER, 28, 14, Color("#2A58AE"))
	ci.draw_line(c + Vector2(-15, 14), c + Vector2(15, -14), Color("#FF4F6E"), 4, true)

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
		ci.draw_style_box(Design.flat(Color(1, 1, 1, 0.38), 20), Rect2(face.position + Vector2(28, 5), Vector2(face.size.x - 56, 9)))
		var f := Design.bold_font()
		var word := L.t("PLAY")
		var fs := 38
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
		c.draw_string(f, Vector2(x, r.position.y + 22), left, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Design.TEXT)
		x += lw + 12
		c.draw_circle(Vector2(x, r.position.y + 16), 3, Design.TEXT_DIM)
		x += 12
		art(c, "icon_trophy", Vector2(x + 7, r.position.y + 16), 22)
		x += 22
		c.draw_string(f, Vector2(x, r.position.y + 22), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Design.TEXT)
		_laurel(c, Vector2(r.position.x - 22, r.get_center().y), -1)
		_laurel(c, Vector2(r.end.x + 22, r.get_center().y), 1))
	return c

## Shows the chosen difficulty; opens Game Modes, where it is changed.
static func difficulty_pill(cb: Callable) -> DrawButton:
	var id: String = GameState.chosen_difficulty
	var text := "%s: %s" % [L.t("Difficulty"), L.t(Difficulty.get_profile(id).name)]
	var w := Design.bold_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(w + 74, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.accessibility_name = text
	b.painter = func(ci: Control, sz: Vector2):
		var sb := Design.flat(Color("#D9478A", 0.9), 16)
		sb.set_border_width_all(2)
		sb.border_color = Color("#FF9CC8")
		ci.draw_style_box(sb, Rect2(0, 5, sz.x, 34))
		art(ci, "diff_" + id, Vector2(22, 22), 22)
		ci.draw_string(Design.bold_font(), Vector2(40, 27.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
		var k := Vector2(sz.x - 17, 22)
		ci.draw_polyline(PackedVector2Array([k + Vector2(-3, -5), k + Vector2(3, 0), k + Vector2(-3, 5)]), Color.WHITE, 2.5, true)
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b)
	return b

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
		var edge := Design.flat(Color(0, 0, 0, 0), R_CARD)  # lit rim
		edge.draw_center = false
		edge.set_border_width_all(2)
		edge.border_color = Color(1, 1, 1, 0.35)
		ci.draw_style_box(edge, face)
		_card_art(ci, id, Rect2(face.position + Vector2(6, 8), Vector2(face.size.x - 12, face.size.y * 0.52)))
		var f := Design.bold_font()
		var fs := 17
		var t := L.t(title)
		while fs > 12 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > face.size.x - 14:
			fs -= 1
		var ty := face.position.y + face.size.y * 0.72
		ci.draw_string(f, Vector2(0, ty + 1.5), t, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, Color(cc[3], 0.7))
		ci.draw_string(f, Vector2(0, ty), t, HORIZONTAL_ALIGNMENT_CENTER, sz.x, fs, Color.WHITE)
		var st := L.t(subtitle)
		var sw := minf(f.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 26, face.size.x - 12)
		var sr := Rect2((sz.x - sw) / 2, ty + 7, sw, 21)
		ci.draw_style_box(Design.flat(Color(cc[3], 0.8), 11), sr)
		ci.draw_string(f, Vector2(sr.position.x, sr.position.y + 15), st, HORIZONTAL_ALIGNMENT_CENTER, sw, 13, Color.WHITE)
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b)
	return b

static func _card_art(ci: Control, id: String, r: Rect2) -> void:
	var c := r.get_center()
	var s := minf(r.size.x / 1.55, r.size.y)
	match id:
		"campaign":
			art(ci, "card_map", c, s * 1.55)
		"modes":  # grape, apple and pineapple mascots
			art(ci, "hero_grapes", c + Vector2(-s * 0.48, s * 0.12), s * 0.68, -0.08)
			art(ci, "hero_pineapple", c + Vector2(s * 0.5, s * 0.12), s * 0.68, 0.08)
			art(ci, "hero_apple", c + Vector2(0, -s * 0.04), s * 0.8)
		"themes":
			art(ci, "card_palette", c, s * 1.55)
