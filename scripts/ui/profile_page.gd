## Player profile page (built into the menu's page stack). Only shows data the game really
## stores: Progress (XP, stars, achievements, collection, cosmetics) and GameState (stats,
## per-mode results). Nothing online, nothing invented: unplayed modes say so.
class_name ProfilePage

const STAT_ICONS := {"games": ["play", "#4DA8FF"], "score": ["star", "#FFC93C"], "merges": ["modes", "#3EE6C1"],
		"best": ["trophy", "#FF9A3C"], "levels": ["map", "#FF5D8F"], "stars": ["star", "#FFD23F"],
		"collection": ["gift", "#A779FF"], "awards": ["trophy", "#3EE6A0"]}

## Builds the page into menu._page. nav(page) opens another menu page.
static func build(page: VBoxContainer, nav: Callable, edit_name: Callable, rebuild: Callable) -> void:
	page.add_theme_constant_override("separation", Design.S_L)
	_identity(page, edit_name)
	_level_card(page)
	_stats(page)
	_modes(page)
	_achievements(page, nav)
	_collection(page, nav)
	_customize(page, rebuild)

static func _section(page: Control, text: String) -> VBoxContainer:
	var box := UIKit.card(page)
	box.add_theme_constant_override("separation", Design.S_M)
	box.add_child(UIKit.label(text, 20, Design.TEXT, false))
	return box

# --- 2. Identity -------------------------------------------------------------------

static func _identity(page: Control, edit_name: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_M)
	var av := Control.new()
	av.custom_minimum_size = Vector2(112, 112)
	av.draw.connect(func(): Cosmetics.draw_avatar(av, av.size / 2, 52))
	row.add_child(av)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_l := UIKit.label(Progress.player_name, 28, Design.TEXT, false)
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.clip_text = true
	info.add_child(name_l)
	info.add_child(UIKit.label(Cosmetics.title_name(), UIKit.SIZE_BODY, Design.GOLD, false))
	var edit := UIKit.button("Edit Name", edit_name, 44, "FlatButton")
	edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	edit.custom_minimum_size.x = 130
	HomeWidgets.add_press_scale(edit)
	info.add_child(edit)
	row.add_child(info)
	page.add_child(row)
	UX.pop_in(av, 0.05, 0.5)

# --- 3. Level and XP ---------------------------------------------------------------

static func _level_card(page: Control) -> void:
	var lp := Progress.level_progress()
	var box := UIKit.card(page, Color(Design.PRIMARY, 0.22))
	var top := HBoxContainer.new()
	var lv := UIKit.label(L.t("LEVEL %d") % lp.level, 26, Design.TEXT, false)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(lv)
	top.add_child(UIKit.label(L.t("%d XP") % lp.total, UIKit.SIZE_BODY, Design.GOLD, false))
	box.add_child(top)
	box.add_child(XpBar.make(float(lp.into) / lp.need))
	box.add_child(UIKit.label(L.t("%d / %d · %d XP to Level %d") % [lp.into, lp.need, lp.need - lp.into, lp.level + 1],
			UIKit.SIZE_SMALL, Design.TEXT_DIM))

## Rounded progress bar that fills in on open (instant with Reduced Motion).
class XpBar extends Control:
	var ratio := 0.0
	var color := Design.GOLD

	static func make(target: float, col := Design.GOLD, h := 18.0) -> XpBar:
		var b := XpBar.new()
		b.custom_minimum_size = Vector2(0, h)
		b.color = col
		b.ratio = clampf(target, 0.0, 1.0)
		if not UX.reduced_motion():
			b.ratio = 0.0
			b.ready.connect(func():
				b.create_tween().tween_method(func(v): b.ratio = v; b.queue_redraw(), 0.0, clampf(target, 0.0, 1.0), 0.7) \
						.set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
		return b

	func _draw() -> void:
		draw_style_box(Design.flat(Color(0, 0, 0, 0.35), Design.R_PILL), Rect2(Vector2.ZERO, size))
		if ratio > 0.0:
			var w := maxf(size.y, size.x * ratio)
			draw_style_box(Design.flat(color, Design.R_PILL), Rect2(Vector2.ZERO, Vector2(w, size.y)))
			draw_style_box(Design.flat(Color(1, 1, 1, 0.25), Design.R_PILL), Rect2(Vector2(4, 3), Vector2(maxf(w - 8, 0), size.y * 0.3)))

# --- 4. Stats ----------------------------------------------------------------------

static func stat_values() -> Dictionary:
	var found := Progress.discovered.size()
	return {
		"games": [GameState.games_played, "Games"], "score": [GameState.total_score, "Total Score"],
		"merges": [GameState.total_merges, "Merges"], "best": [Progress.stat_value("best_score"), "Best Score"],
		"levels": [Progress.levels_completed(), "Levels"], "stars": [Progress.total_stars(), "Stars"],
		"collection": [found, "Collected"], "awards": [Progress.achievements.size(), "Awards"],
	}

static func _stats(page: Control) -> void:
	var box := _section(page, "Statistics")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Design.S_S)
	grid.add_theme_constant_override("v_separation", Design.S_S)
	var vals := stat_values()
	for k in vals:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := Design.flat(Color(0, 0, 0, 0.22), Design.R_MD)
		sb.set_content_margin_all(Design.S_S)
		tile.add_theme_stylebox_override("panel", sb)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Design.S_S)
		row.add_child(UIKit.icon(STAT_ICONS[k][0], 30, Color(STAT_ICONS[k][1])))
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		var v := UIKit.label("0", 20, Design.TEXT, false)
		UX.count_up(v, vals[k][0])
		col.add_child(v)
		col.add_child(UIKit.label(vals[k][1], 12, Design.TEXT_DIM, false))
		row.add_child(col)
		tile.add_child(row)
		grid.add_child(tile)
	box.add_child(grid)

# --- 5. Mode performance -----------------------------------------------------------

static func _modes(page: Control) -> void:
	var box := _section(page, "Game Modes")
	_mode_row(box, "Adventure", Color("#FF9A3C"), L.t("%d / %d levels · %d ★") % [Progress.levels_completed(), Levels.COUNT, Progress.total_stars()])
	for m in GameModeRegistry.MODES:
		var s := GameState.mode_stat(m.id)
		var line := "Not played yet"
		if s.played > 0:
			line = L.t("Best %d · %d played") % [s.best, s.played]
		elif s.best > 0:  # older saves kept only the best score
			line = L.t("Best %d") % s.best
			if m.levels != 0:
				line += L.t(" · Level %d") % s.level
		_mode_row(box, m.name, Color(m.color), line)
	_mode_row(box, "Challenges", Design.GOLD, L.t("%d completed") % GameState.challenges_completed.size())

static func _mode_row(box: Control, name: String, col: Color, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_S)
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(14, 14)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.draw.connect(func(): dot.draw_circle(dot.size / 2, 7, col))
	row.add_child(dot)
	var n := UIKit.label(name, 16, Design.TEXT, false)
	n.custom_minimum_size.x = 120
	row.add_child(n)
	var t := UIKit.label(text, 13, Design.TEXT_DIM, false)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(t)
	box.add_child(row)

# --- 6. Achievements ---------------------------------------------------------------

## Most recent first, from the reward log ("ach:<id>" events).
static func recent_achievements(n := 3) -> Array:
	var out := []
	for i in range(Progress.history.size() - 1, -1, -1):
		var e: String = str(Progress.history[i].get("event", ""))
		if e.begins_with("ach:") and Progress.achievements.has(e.substr(4)) and not e.substr(4) in out:
			out.append(e.substr(4))
			if out.size() >= n:
				break
	for id in Progress.achievements:  # unlocked before the log kept them
		if out.size() >= n:
			break
		if not id in out:
			out.append(id)
	return out

static func _ach_def(id: String) -> Dictionary:
	for a in ProgressData.ACHIEVEMENTS:
		if a.id == id:
			return a
	return {}

static func _achievements(page: Control, nav: Callable) -> void:
	var total := ProgressData.ACHIEVEMENTS.size()
	var got := Progress.achievements.size()
	var box := _section(page, L.t("Achievements · %d / %d") % [got, total])
	box.add_child(XpBar.make(float(got) / total, Design.SUCCESS, 12))
	box.add_child(UIKit.label(L.t("%d%% complete") % roundi(100.0 * got / total), UIKit.SIZE_SMALL, Design.TEXT_DIM, false))
	var recent := recent_achievements()
	if not recent.is_empty():
		box.add_child(UIKit.label("Recently earned", 14, Design.GOLD, false))
		for id in recent:
			var row := _ach_row(_ach_def(id), true)
			box.add_child(row)
			if not UX.reduced_motion():  # soft shimmer on earned awards
				var tw := row.create_tween().set_loops()
				tw.tween_property(row, "modulate", Color(1.15, 1.1, 1.0), 1.2).set_trans(Tween.TRANS_SINE)
				tw.tween_property(row, "modulate", Color.WHITE, 1.2).set_trans(Tween.TRANS_SINE)
	var locked := ProgressData.ACHIEVEMENTS.filter(func(a): return not Progress.achievements.has(a.id)).slice(0, 3)
	if not locked.is_empty():
		box.add_child(UIKit.label("Locked", 14, Design.TEXT_DIM, false))
		for a in locked:
			box.add_child(_ach_row(a, false))
	var b := UIKit.button("All Awards", nav.bind("achievements"), 48, "PrimaryButton")
	HomeWidgets.add_press_scale(b)
	box.add_child(b)

static func _ach_row(a: Dictionary, earned: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_S)
	row.add_child(UIKit.icon("trophy" if earned else "lock", 28, Design.GOLD if earned else Color(1, 1, 1, 0.4)))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	col.add_child(UIKit.label(a.name, 16, Design.TEXT if earned else Design.TEXT_DIM, false))
	var sub: String = a.text
	if not earned:
		sub += " · %d/%d" % [mini(Progress.stat_value(a.stat), a.target), a.target]
	col.add_child(UIKit.label(sub, 12, Design.TEXT_DIM, false))
	row.add_child(col)
	return row

# --- 7. Collection -----------------------------------------------------------------

static func _collection(page: Control, nav: Callable) -> void:
	var box := _section(page, "Collection")
	for t in Themes.ORDER:
		var p := Progress.theme_progress(t)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Design.S_S)
		var art := Control.new()
		art.custom_minimum_size = Vector2(40, 40)
		var theme: String = t
		art.draw.connect(func(): HomeWidgets.draw_object(art, art.size / 2, 16, 4, theme))
		row.add_child(art)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var head := HBoxContainer.new()
		var n := UIKit.label(Themes.info(t).name, 16, Design.TEXT, false)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(n)
		head.add_child(UIKit.label("%d/%d · %d%%" % [p.found, p.total, p.percent], 13, Design.TEXT_DIM, false))
		col.add_child(head)
		col.add_child(XpBar.make(p.percent / 100.0, Color(Themes.info(t).accent), 8))
		row.add_child(col)
		box.add_child(row)
	var b := UIKit.button("Open Collection", nav.bind("collection"), 48, "PrimaryButton")
	HomeWidgets.add_press_scale(b)
	box.add_child(b)

# --- 8. Customization --------------------------------------------------------------

static func _customize(page: Control, rebuild: Callable) -> void:
	var box := _section(page, "Customize Profile")
	for type in Cosmetics.PROFILE_TYPES:
		box.add_child(UIKit.label(Cosmetics.PROFILE_TYPES[type], 14, Design.TEXT_DIM, false))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", Design.S_S)
		flow.add_theme_constant_override("v_separation", Design.S_S)
		for it in Cosmetics.ITEMS:
			if it.type == type:
				flow.add_child(choice(it, rebuild))
		box.add_child(flow)

## One selectable item. Locked items are disabled and show how to unlock them.
static func choice(it: Dictionary, rebuild: Callable) -> DrawButton:
	var owned := Progress.is_owned(it.id)
	var using: bool = Cosmetics.selected(it.type) == it.id
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.tooltip_text = it.name if owned else "%s · %s" % [L.t(it.name), Cosmetics.unlock_text(it)]
	b.disabled = not owned
	b.custom_minimum_size = Vector2(118, 44) if it.type == "title" else Vector2(92, 96)
	b.set_meta("item", it.id)
	b.painter = func(ci: Control, sz: Vector2):
		var bg := Color(Design.PRIMARY, 0.35) if using else Color(0, 0, 0, 0.25)
		ci.draw_style_box(Design.flat(bg, Design.R_MD), Rect2(Vector2.ZERO, sz))
		if using:
			ci.draw_style_box(_outline(Design.PRIMARY), Rect2(Vector2.ZERO, sz))
		var f := Design.bold_font()
		var col := Design.TEXT if owned else Color(1, 1, 1, 0.45)
		if it.type == "title":
			var x0 := 4.0
			if not owned:
				Icons.draw(ci, "lock", Vector2(16, sz.y / 2), 14, col)
				x0 = 22.0
			ci.draw_string(f, Vector2(x0, sz.y / 2 + 5), L.t(it.name), HORIZONTAL_ALIGNMENT_CENTER, sz.x - x0 - 4, 13, col)
			return
		var c := Vector2(sz.x / 2, 36)
		if it.type == "avatar":
			Cosmetics.draw_avatar(ci, c, 26, it.id, "frame_none")
		else:
			Cosmetics.draw_avatar(ci, c, 26, "avatar_default", it.id)
		if not owned:
			ci.draw_circle(c, 27, Color(0, 0, 0, 0.55))
			Icons.draw(ci, "lock", c, 22, Design.TEXT)
		ci.draw_string(f, Vector2(2, sz.y - 12), L.t(it.name) if owned else Cosmetics.unlock_text(it), HORIZONTAL_ALIGNMENT_CENTER, sz.x - 4, 11, col)
	if owned and not using:
		b.pressed.connect(func():
			if Progress.select_cosmetic(it.id):
				Audio.play("click")
				rebuild.call())
	HomeWidgets.add_press_scale(b)
	return b

static func _outline(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(3)
	sb.border_color = col
	sb.set_corner_radius_all(Design.R_MD)
	return sb
