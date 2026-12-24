## Game Modes page pieces: the difficulty selector (sliding pink highlight) and the mode cards.
## Pure UI: the choice lives in GameState.chosen_difficulty, modes come from GameModeRegistry.
class_name ModesPage

const HINTS := {"easy": "Relaxed play", "normal": "Balanced", "hard": "A real challenge"}
const PINK := Color("#F0569A")
const SEG_H := 66.0

# --- difficulty ---------------------------------------------------------------------------------

static func difficulty_picker(on_info: Callable) -> Control:
	var p := PanelContainer.new()
	p.name = "DifficultyPicker"
	var sb := Design.flat(Color(StylePages.SECTION, 0.85), 22)
	sb.set_border_width_all(2)
	sb.border_color = Color(StylePages.SECTION_EDGE, 0.6)
	sb.set_content_margin_all(Design.S_S)
	p.add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Design.S_XS)
	p.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Design.S_S)
	var bars := Control.new()
	bars.custom_minimum_size = Vector2(30, 40)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.draw.connect(func():
		for i in 3:
			bars.draw_style_box(Design.flat([Color("#B9A6F2"), Color("#FFE28A"), Color("#FF8FBE")][i], 3), Rect2(6 + i * 9, 24 - i * 6, 7, 8 + i * 6)))
	head.add_child(bars)
	var title := UIKit.label("Difficulty", 19, Design.TEXT, false)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var info := DrawButton.new()
	info.theme_type_variation = "FlatButton"
	info.custom_minimum_size = Vector2(48, 40)
	info.tooltip_text = "About difficulty"
	info.painter = func(ci: Control, sz: Vector2):
		ci.draw_circle(sz / 2, 13, Color("#C9BCF5"), true, -1, true)
		ci.draw_string(Design.bold_font(), sz / 2 + Vector2(-13, 7), "i", HORIZONTAL_ALIGNMENT_CENTER, 26, 19, Color("#4A3796"))
	info.pressed.connect(on_info)
	head.add_child(info)
	box.add_child(head)
	box.add_child(_segments())
	return p

static func _segments() -> Control:
	var area := Control.new()
	area.custom_minimum_size = Vector2(0, SEG_H)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", Design.S_S)
	var mark := Control.new()  # the one highlight, slides to the chosen option
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.draw.connect(func():
		var r := Rect2(Vector2.ZERO, mark.size)
		mark.draw_style_box(Design.flat(HomeStyle.GOLD_TOP, 18, [6, 2, 0.25]), r)
		HomeStyle.round_grad(mark, r.grow(-3), 15, PINK.lightened(0.15), PINK.darkened(0.12)))
	area.add_child(mark)
	area.add_child(row)
	var tick := Control.new()
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tick.draw.connect(func():
		var k := Vector2(mark.size.x - 8, 5)
		tick.draw_circle(k, 11, Color.WHITE, true, -1, true)
		tick.draw_circle(k, 9, PINK, true, -1, true)
		tick.draw_polyline(PackedVector2Array([k + Vector2(-4, 0), k + Vector2(-1, 3.5), k + Vector2(4.5, -3.5)]), Color.WHITE, 2.5, true))
	var group := ButtonGroup.new()
	var place := func(animate: bool):
		var b := group.get_pressed_button()
		if b == null or b.size.x < 1:
			return
		mark.size = b.size
		mark.queue_redraw()
		tick.queue_redraw()
		if not animate or UX.reduced_motion():
			mark.position = b.position
			return
		mark.create_tween().tween_property(mark, "position", b.position, 0.22) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for id in Difficulty.PROFILES:
		var b := _segment(id)
		b.button_group = group
		b.button_pressed = id == GameState.chosen_difficulty
		b.pressed.connect(func():
			GameState.choose_difficulty(id)
			place.call(true)
			for o in group.get_buttons():
				(o as DrawButton).refresh())
		row.add_child(b)
	mark.add_child(tick)
	row.sort_children.connect(func(): place.call_deferred(false))
	return area

static func _segment(id: String) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.toggle_mode = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, SEG_H)
	var name := L.t(Difficulty.PROFILES[id].name)
	var hint := L.t(HINTS.get(id, ""))
	b.accessibility_name = "%s, %s" % [name, hint]
	b.painter = func(ci: Control, sz: Vector2):
		var on := b.button_pressed
		if not on:
			var sb := Design.flat(Color(0, 0, 0, 0.18), 18)
			sb.set_border_width_all(1)
			sb.border_color = Color(1, 1, 1, 0.12)
			ci.draw_style_box(sb, Rect2(Vector2.ZERO, sz))
		var f := Design.bold_font()
		var w := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var x := (sz.x - w - 25) / 2
		HomeStyle.art(ci, "diff_" + id, Vector2(x + 10, 24), 22)
		ci.draw_string(f, Vector2(x + 25, 30), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
		ci.draw_string(f, Vector2(4, 51), hint, HORIZONTAL_ALIGNMENT_CENTER, sz.x - 8, 12, Color(1, 1, 1, 0.92 if on else 0.65))
	return b

# --- mode card ----------------------------------------------------------------------------------

## Art, name, description and progress; play buttons on the right (endless and next level).
static func mode_card(m: Dictionary, play: Callable) -> Control:
	var accent := Color(m.color)
	var p := PanelContainer.new()
	var sb := Design.flat(accent.lerp(Color("#3A2388"), 0.36), 22, [6, 3, 0.2])
	sb.set_border_width_all(2)
	sb.border_color = accent.lightened(0.2)
	sb.set_content_margin_all(Design.S_S + 2)
	p.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_S + 2)
	p.add_child(row)
	var art := ModeArt.new(m.art, accent)
	art.custom_minimum_size = Vector2(74, 74)
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(art)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 3)
	row.add_child(col)
	for t in [[m.name, 18, Color.WHITE], [m.desc, 13, Color(1, 1, 1, 0.88)]]:
		var l := UIKit.label(t[0], t[1], t[2], false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	var st := GameState.mode_stat(m.id)
	var levels := GameModeRegistry.level_count(m.id)
	col.add_child(_best_chip(L.t("Best %d") % GameState.bests.get(m.id, st.best)))
	if levels > 0:
		col.add_child(UIKit.label(L.t("Level %d/%d") % [mini(st.level, levels), levels], 13, Color(1, 1, 1, 0.88), false))
	if not GameModeRegistry.is_unlocked(m.id):
		var need := int(m.unlock_games) - GameState.games_played
		p.modulate = Color(0.78, 0.76, 0.88)
		var lock := HBoxContainer.new()
		lock.add_child(UIKit.icon("lock", 18, Color.WHITE))
		var why := UIKit.label(L.t("Locked · play 1 more game") if need == 1 else L.t("Locked · play %d more games") % need, 13, Color.WHITE, false)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lock.add_child(why)
		col.add_child(lock)
		return p
	var btns := VBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", Design.S_XS)
	if m.id != "target_hunt":  # Target Hunt has levels only
		btns.add_child(_play_button(L.t("Play" if levels == 0 else "Endless"), false, play.bind(m.id, 0)))
	if levels > 0:
		var n := mini(st.level, levels)
		btns.add_child(_play_button(L.t("Level %d") % n, true, play.bind(m.id, n)))
	row.add_child(btns)
	return p

static func _best_chip(text: String) -> Control:
	var c := Control.new()
	var w := Design.bold_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	c.custom_minimum_size = Vector2(w + 40, 25)
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.tooltip_text = text
	c.draw.connect(func():
		c.draw_style_box(Design.flat(Color(0, 0, 0, 0.3), 12), Rect2(Vector2.ZERO, c.size))
		HomeStyle.art(c, "icon_trophy", Vector2(16, 12.5), 18)
		c.draw_string(Design.bold_font(), Vector2(30, 17.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, HomeStyle.GOLD_TOP))
	return c

static func _play_button(text: String, pink: bool, cb: Callable) -> DrawButton:
	var b := DrawButton.new()
	b.theme_type_variation = "FlatButton"
	b.custom_minimum_size = Vector2(94, 50)
	b.accessibility_name = text
	b.painter = func(ci: Control, sz: Vector2):
		var face := PINK if pink else Color("#F4EFFF")
		var ink := Color.WHITE if pink else Color("#4A2F9E")
		var down := 2.0 if b.is_pressed() else 0.0
		ci.draw_style_box(Design.flat(face.darkened(0.3), 23), Rect2(0, 4, sz.x, sz.y - 4))
		ci.draw_style_box(Design.flat(face, 23), Rect2(0, down, sz.x, sz.y - 5))
		var f := Design.bold_font()
		var fs := 16
		while fs > 11 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > sz.x - 34:
			fs -= 1
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var x := (sz.x - w - 18) / 2
		var y := down + (sz.y - 5) / 2
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x, y - 7), Vector2(x + 12, y), Vector2(x, y + 7)]), ink)
		ci.draw_string(f, Vector2(x + 18, y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	b.pressed.connect(cb)
	HomeWidgets.add_press_scale(b)
	return b
