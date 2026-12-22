## In-game HUD and in-game modals (pause, game over, victory), built from the design system.
## Layout: containers + anchors inside a safe-area margin, so it fits any portrait size.
extends CanvasLayer

signal restart_pressed
signal menu_pressed
signal next_pressed
signal powerup_pressed(id: String)
signal continue_requested
signal double_requested

const PU_ICONS := {"undo": "undo", "bomb": "bomb", "slow": "slow", "shuffle": "shuffle"}

var _score := Label.new()
var _best := Label.new()
var _time := Label.new()
var _time_chip: PanelContainer
var _combo := Label.new()
var _objective := Label.new()
var _objective_chip: PanelContainer
var _danger_chip: PanelContainer
var _next := Control.new()
var _next_kind := Label.new()
var _next_cfg := {"level": 1, "kind": ""}
var _pause_btn: DrawButton
var _pu_buttons := {}
var _toast := Label.new()
var _toast_box := PanelContainer.new()
var _theme_label := Label.new()
var _discovery_box := PanelContainer.new()
var _discovery_icon := Control.new()
var _discovery_text := Label.new()
var _discovery_def := {}
var _discovery_tw: Tween
var _modal_layer := Control.new()
var _pause_modal: Control
var _end_modal: Control
var _last_secs := -1
var _last_combo := 0
var _mode_has_best := false
var _coin_label: Label
var _ad_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # must work while the tree is paused
	var root := _ignore(Control.new())
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = Design.theme()  # CanvasLayer children do not inherit the window theme
	add_child(root)
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var insets := UX.safe_insets(get_viewport())
	for side in ["left", "right"]:
		safe.add_theme_constant_override("margin_" + side, Design.S_M)
	safe.add_theme_constant_override("margin_top", int(Design.S_M + insets.x))
	safe.add_theme_constant_override("margin_bottom", int(Design.S_M + insets.y))
	root.add_child(safe)
	var layout := _ignore(VBoxContainer.new())
	layout.add_theme_constant_override("separation", Design.S_S)
	safe.add_child(layout)

	# --- Top bar: pause | score + best | next ---
	var top := _ignore(HBoxContainer.new())
	top.add_theme_constant_override("separation", Design.S_S)
	layout.add_child(top)
	_pause_btn = DrawButton.icon("pause", Vector2(56, 56), "", "Pause")
	_pause_btn.pressed.connect(_set_paused.bind(true))
	top.add_child(_pause_btn)
	var score_box := _ignore(VBoxContainer.new())
	score_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_box.add_theme_constant_override("separation", -6)
	top.add_child(score_box)
	_score.theme_type_variation = "HeroLabel"
	_score.add_theme_font_size_override("font_size", 40)
	_best.theme_type_variation = "CaptionLabel"
	# Current theme indicator (only for non-default themes, to keep the HUD quiet).
	_theme_label.theme_type_variation = "CaptionLabel"
	_theme_label.add_theme_font_size_override("font_size", 12)
	_theme_label.add_theme_color_override("font_color", Color(Themes.info(GameState.theme_id).accent))
	_theme_label.text = L.t(Themes.info(GameState.theme_id).name).to_upper()
	_theme_label.visible = GameState.theme_id != Themes.DEFAULT
	for l: Label in [_score, _best, _theme_label]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		score_box.add_child(l)
	var next_card := PanelContainer.new()
	next_card.theme_type_variation = "ChipPanel"
	next_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(next_card)
	var next_box := _ignore(VBoxContainer.new())
	next_box.add_theme_constant_override("separation", 0)
	next_card.add_child(next_box)
	var next_label := Label.new()
	next_label.text = "NEXT"
	next_label.theme_type_variation = "CaptionLabel"
	next_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_box.add_child(next_label)
	_next.custom_minimum_size = Vector2(60, 48)
	_next.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next.draw.connect(_draw_next)
	next_box.add_child(_next)
	_next_kind.theme_type_variation = "CaptionLabel"
	_next_kind.add_theme_color_override("font_color", Design.GOLD)
	_next_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_kind.add_theme_font_size_override("font_size", 12)
	_next_kind.visible = false
	next_box.add_child(_next_kind)

	# --- Info chips: timer, objective, danger warning ---
	var chips := _ignore(HFlowContainer.new())
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override("h_separation", Design.S_S)
	chips.add_theme_constant_override("v_separation", Design.S_XS)
	layout.add_child(chips)
	_time_chip = _chip(chips, _time)
	_time.add_theme_font_size_override("font_size", 24)
	_time_chip.visible = false
	_objective_chip = _chip(chips, _objective)
	_objective.add_theme_font_size_override("font_size", Design.CAPTION)
	_objective_chip.visible = false
	var danger_label := Label.new()
	danger_label.text = "! TOO HIGH !"
	_danger_chip = _chip(chips, danger_label)
	_danger_chip.add_theme_stylebox_override("panel", _pill(Design.DANGER))
	_danger_chip.visible = false

	# --- Combo: big, centered, never blocks input ---
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo.theme_type_variation = "TitleLabel"
	_combo.add_theme_color_override("font_color", Design.GOLD)
	_combo.add_theme_font_size_override("font_size", 30)
	layout.add_child(_combo)

	var spacer := _ignore(Control.new())
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(spacer)

	# --- Power-ups: 2x2 icon grid bottom-left (under the slingshot, clear of the jar) ---
	var pu_row := _ignore(HBoxContainer.new())
	layout.add_child(pu_row)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Design.S_S)
	grid.add_theme_constant_override("v_separation", Design.S_S)
	pu_row.add_child(grid)
	for id in PowerUps.DATA:
		var b := DrawButton.icon(PU_ICONS[id], Vector2(64, 64), "", PowerUps.DATA[id].name)
		b.pressed.connect(func(): powerup_pressed.emit(id))
		grid.add_child(b)
		_pu_buttons[id] = b

	# --- Achievement toast: slides down from the top ---
	_toast_box.add_theme_stylebox_override("panel", _pill(Design.GOLD))
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_box.position.y = -90
	_toast.add_theme_color_override("font_color", Design.OUTLINE)
	_toast_box.add_child(_toast)
	root.add_child(_toast_box)

	# --- Discovery card: new collection object pops in under the top bar ---
	_discovery_box.add_theme_stylebox_override("panel", _pill(Design.MODAL))
	_discovery_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_discovery_box.visible = false
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", Design.S_S)
	_discovery_icon.custom_minimum_size = Vector2(52, 52)
	_discovery_icon.draw.connect(func():
		if not _discovery_def.is_empty():
			Orb.draw_orb(_discovery_icon, _discovery_icon.size / 2.0, 20, _discovery_def.level, "", _discovery_def.theme))
	drow.add_child(_discovery_icon)
	_discovery_text.add_theme_font_size_override("font_size", Design.BODY)
	drow.add_child(_discovery_text)
	_discovery_box.add_child(drow)
	root.add_child(_discovery_box)

	_modal_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_modal_layer)

	# Bound methods are auto-disconnected when this node is freed on restart.
	GameState.score_changed.connect(_on_score)
	GameState.combo_changed.connect(_on_combo)
	GameState.game_over.connect(_on_game_over)
	Progress.achievement_unlocked.connect(_on_achievement)
	Progress.object_discovered.connect(_on_discovered)
	_on_score(GameState.score)
	_on_combo(GameState.combo)

func setup(mode: GameMode) -> void:
	_time_chip.visible = mode.hud_time() >= 0.0
	_mode_has_best = GameState.bests.has(GameState.mode_id)
	_best.visible = _mode_has_best
	_best.text = L.t("BEST %d") % GameState.best

func set_next(cfg: Dictionary) -> void:
	_next_cfg = cfg
	_next_kind.text = L.t(OrbData.SPECIALS[cfg.kind].name).to_upper() if cfg.kind != "" else ""
	_next_kind.visible = cfg.kind != ""
	_next.queue_redraw()

func set_time(seconds: float, warn_at: float) -> void:
	if seconds < 0.0:
		return
	var secs := ceili(seconds)
	if secs == _last_secs:
		return
	_last_secs = secs
	_time.text = "%d:%02d" % [secs / 60, secs % 60]
	var warn := seconds <= warn_at
	_time_chip.add_theme_stylebox_override("panel", _pill(Design.DANGER if warn else Color(0, 0, 0, 0.28)))
	if warn and not GameState.reduced_motion:
		_time_chip.pivot_offset = _time_chip.size / 2.0
		_time_chip.scale = Vector2.ONE * 1.15
		create_tween().tween_property(_time_chip, "scale", Vector2.ONE, 0.3)

func set_objective(text: String) -> void:
	_objective.text = text
	_objective_chip.visible = text != ""

## Danger is shown with a text chip (not color alone) plus the filling bar on the jar line.
func set_danger(ratio: float) -> void:
	var on := ratio > 0.0
	if on != _danger_chip.visible:
		_danger_chip.visible = on
		if on:
			UX.pop_in(_danger_chip, 0.0, 0.7)

func refresh_powerups(pm: PowerUps) -> void:
	for id in _pu_buttons:
		var b: DrawButton = _pu_buttons[id]
		var aiming: bool = id == "bomb" and pm.targeting
		b.visible = pm.is_allowed(id)
		var by_ad := pm.can_watch_for(id)
		b.disabled = not aiming and not pm.can_use(id) and not by_ad
		b.theme_type_variation = "PrimaryButton" if aiming else ""
		b.tooltip_text = "Cancel bomb" if aiming else (L.t("Watch an ad for +1 %s") % L.t(PowerUps.DATA[id].name) if by_ad else PowerUps.DATA[id].name)
		b.set_badge(DrawButton.AD_BADGE if by_ad else pm.uses_left(id))

func is_game_over_visible() -> bool:
	return is_instance_valid(_end_modal)

func is_paused_visible() -> bool:
	return is_instance_valid(_pause_modal)

func _draw_next() -> void:
	var r: float = minf(OrbData.get_level(_next_cfg.level).radius * 0.75, 22.0)
	Orb.draw_orb(_next, _next.size / 2.0, r, _next_cfg.level, _next_cfg.kind, GameState.theme_id)

func _on_score(s: int) -> void:
	_score.text = str(s)
	if _mode_has_best and s >= GameState.best and s > 0:
		_best.text = L.t("BEST %d") % s
	if s > 0 and not GameState.reduced_motion:
		_score.pivot_offset = _score.size / 2.0
		var tw := _score.create_tween()
		tw.tween_property(_score, "scale", Vector2.ONE * 1.15, 0.06)
		tw.tween_property(_score, "scale", Vector2.ONE, 0.12)

## Combo grows with the chain; its color changes each step (the number carries the meaning).
func _on_combo(c: int) -> void:
	_combo.text = L.t("COMBO x%d!") % c if c >= 2 else ""
	if c >= 2 and c != _last_combo:
		_combo.add_theme_color_override("font_color", [Design.GOLD, Design.PRIMARY, Design.SUCCESS][c % 3])
		if not GameState.reduced_motion:
			_combo.pivot_offset = _combo.size / 2.0
			var tw := _combo.create_tween()
			tw.tween_property(_combo, "scale", Vector2.ONE * (1.2 + 0.05 * mini(c, 6)), 0.08)
			tw.parallel().tween_property(_combo, "rotation", 0.06 * (1 if c % 2 else -1), 0.08)
			tw.tween_property(_combo, "scale", Vector2.ONE, 0.15)
			tw.parallel().tween_property(_combo, "rotation", 0.0, 0.15)
	_last_combo = c

func _on_achievement(def: Dictionary) -> void:
	_toast.text = L.t("★ %s   +%d coins") % [L.t(def.name), def.coins]
	Audio.play("reward")
	_toast_box.reset_size()
	_toast_box.position.x = (get_viewport().get_visible_rect().size.x - _toast_box.size.x) / 2.0
	var tw := create_tween()
	tw.tween_property(_toast_box, "position:y", 12.0 + UX.safe_insets(get_viewport()).x, 0.3) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.2)
	tw.tween_property(_toast_box, "position:y", -90.0, 0.25)

## "NEW! Pineapple": the collection object pops in, then fades away.
func _on_discovered(def: Dictionary) -> void:
	_discovery_def = def
	_discovery_text.text = L.t("NEW!  %s") % L.t(def.name)
	_discovery_icon.queue_redraw()
	Audio.play("discover")
	_discovery_box.visible = true
	_discovery_box.modulate.a = 1.0
	_discovery_box.reset_size()
	var vw := get_viewport().get_visible_rect().size.x
	_discovery_box.position = Vector2((vw - _discovery_box.size.x) / 2.0, 205.0 + UX.safe_insets(get_viewport()).x)
	_discovery_box.pivot_offset = _discovery_box.size / 2.0
	if _discovery_tw:
		_discovery_tw.kill()
	_discovery_tw = create_tween()
	if not GameState.reduced_motion:
		_discovery_box.scale = Vector2.ONE * 0.5
		_discovery_tw.tween_property(_discovery_box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_discovery_tw.tween_interval(1.6)
	_discovery_tw.tween_property(_discovery_box, "modulate:a", 0.0, 0.3)
	_discovery_tw.tween_callback(func(): _discovery_box.visible = false)

# --- Pause -------------------------------------------------------------------------

func _set_paused(on: bool) -> void:
	if GameState.is_over:
		return
	get_tree().paused = on
	if on and not is_instance_valid(_pause_modal):
		var box := _modal("PAUSED", Design.SECONDARY)
		box.add_child(_wide_button("Resume", "PrimaryButton", _set_paused.bind(false)))
		var row := _icon_row(box)
		_add_icon_button(row, "replay", "Restart", "", _on_restart)
		_add_icon_button(row, "home", "Menu", "", _on_menu)
		var snd := CheckButton.new()
		snd.text = "Sound"
		snd.button_pressed = not GameState.muted
		snd.toggled.connect(func(v): Audio.set_muted(not v))
		box.add_child(snd)
		_pause_modal = box.get_meta("modal")
	elif not on and is_instance_valid(_pause_modal):
		var m := _pause_modal
		_pause_modal = null
		UX.pop_out(m, m.queue_free)

# --- End screens ---------------------------------------------------------------------

## One builder, three flavors: victory (stars, coins, next) · challenge complete ·
## game over / level failed. Every button maps to a real action.
func _on_game_over(s: int, b: int) -> void:
	if is_instance_valid(_pause_modal):
		_pause_modal.queue_free()
	_pause_btn.disabled = true
	var info := GameState.end_info
	var campaign := GameState.mode_id == "campaign"
	var won := GameState.end_reason.ends_with("COMPLETE!")
	var title: String = GameState.end_reason if GameState.end_reason != "" else "GAME OVER"
	if (campaign or GameState.challenge_id != "") and not won and GameState.mode_id != "challenge":
		title = "LEVEL FAILED"
	var box := _modal(title, Design.SUCCESS.darkened(0.15) if won else Design.PRIMARY)
	if info.has("stars"):
		box.add_child(_stars(info.get("stars", 0)))
	var stats := VBoxContainer.new()
	box.add_child(stats)
	_stat(stats, "Score", str(s), "star")
	if _mode_has_best:
		_stat(stats, "Best", str(b) + ("  NEW!" if s >= b and s > 0 else ""), "trophy")
	if info.get("coins", 0) > 0:
		var coin_l := _stat(stats, "Coins", "+0", "coin")
		_coin_label = coin_l
		UX.count_up(coin_l, info.coins, "+%d")
		Audio.play("coin")
	# Optional rewarded-ad offers. Labelled as ads; shown only when an ad is ready.
	var main := get_parent()
	_ad_button = null
	if won and info.get("coins", 0) > 0 and MonetizationConfig.get_value("double_level_coins") \
			and Monetization.ads.rewarded_available():
		_ad_button = _ad_offer(box, L.t("Watch an ad: +%d coins") % info.coins, func(): double_requested.emit())
	elif not won and main.has_method("can_offer_continue") and main.can_offer_continue():
		_ad_button = _ad_offer(box, "Watch an ad to continue", func(): continue_requested.emit())
	var row := _icon_row(box)
	_add_icon_button(row, "map" if campaign else "home", "Map" if campaign else "Menu", "", _on_menu)
	_add_icon_button(row, "replay", "Retry", "", _on_restart)
	if info.get("next_id", "") != "":
		_add_icon_button(row, "next", "Next", "PrimaryButton", func(): next_pressed.emit())
	_end_modal = box.get_meta("modal")

## Three stars pop in one by one with a sound; unearned ones stay as outlines.
func _stars(count: int) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Design.S_S)
	for i in 3:
		var st := Control.new()
		st.custom_minimum_size = Vector2(80, 80) if i == 1 else Vector2(62, 62)
		st.size_flags_vertical = Control.SIZE_SHRINK_END
		var earned := i < count
		st.draw.connect(func():
			var c := st.size / 2.0
			var s := st.size.x
			if earned:
				st.draw_colored_polygon(Icons.star_points(c + Vector2(0, 3), s * 0.48, s * 0.21), Design.GOLD.darkened(0.35))
				Icons.draw(st, "star", c, s, Design.GOLD)
				st.draw_colored_polygon(Icons.star_points(c + Vector2(-s * 0.1, -s * 0.12), s * 0.12, s * 0.05), Color(1, 1, 1, 0.75))
			else:
				Icons.draw(st, "star", c, s, Color(1, 1, 1, 0.12))
				Icons.draw(st, "star_empty", c, s, Color(1, 1, 1, 0.5)))
		row.add_child(st)
		if earned:
			UX.pop_in(st, 0.25 + 0.25 * i, 0.2)
			get_tree().create_timer(0.3 + 0.25 * i, true, false, true).timeout.connect(func(): Audio.play("star"))
	return row

func _on_restart() -> void:
	restart_pressed.emit()

func _on_menu() -> void:
	menu_pressed.emit()

# --- builders ---------------------------------------------------------------------

## Dimmed scrim + framed modal with a pill ribbon title. Returns the content box;
## the modal root is stored in its "modal" meta.
func _modal(title: String, ribbon: Color) -> VBoxContainer:
	var scrim := ColorRect.new()
	scrim.color = Design.SCRIM
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_layer.add_child(scrim)
	UX.fade_in(scrim, 0.15)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.add_child(center)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", -22)
	center.add_child(stack)
	var ribbon_box := PanelContainer.new()
	var rs := _pill(ribbon)
	rs.border_width_bottom = 5
	rs.border_color = ribbon.darkened(0.3)
	rs.content_margin_left = 28
	rs.content_margin_right = 28
	ribbon_box.add_theme_stylebox_override("panel", rs)
	ribbon_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ribbon_box.z_index = 1
	var t := Label.new()
	t.text = title
	t.theme_type_variation = "TitleLabel"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon_box.add_child(t)
	stack.add_child(ribbon_box)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "ModalPanel"
	panel.custom_minimum_size = Vector2(300, 0)
	stack.add_child(panel)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 16)
	panel.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Design.S_M)
	pad.add_child(box)
	UX.pop_in(stack, 0.05)
	box.set_meta("modal", scrim)
	return box

func _pill(color: Color) -> StyleBoxFlat:
	var sb := Design.flat(color, Design.R_PILL, Design.SHADOW_1 if color.a > 0.9 else [])
	sb.content_margin_left = Design.S_M
	sb.content_margin_right = Design.S_M
	sb.content_margin_top = Design.S_XS
	sb.content_margin_bottom = Design.S_XS + 2
	return sb

func _icon_row(box: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Design.S_M)
	box.add_child(row)
	return row

## Ad offer button: says "ad" in its text and carries an AD tag, never looks like a plain action.
func _ad_offer(box: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = L.t("AD ▶  %s") % L.t(text)
	b.theme_type_variation = "GoldButton"
	b.custom_minimum_size = Vector2(0, 54)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # long (e.g. Turkish) offers wrap instead of widening the modal
	b.tooltip_text = "Optional: plays a short advertisement"
	b.pressed.connect(func():
		b.disabled = true
		b.text = "Loading ad…"
		cb.call())
	box.add_child(b)
	return b

## Called when the rewarded ad ends (earned or not).
func on_ad_finished(earned: bool) -> void:
	if is_instance_valid(_ad_button):
		_ad_button.disabled = true
		_ad_button.text = "Reward received!" if earned else "Ad not completed: no reward"

func on_coins_doubled(total: int) -> void:
	if is_instance_valid(_coin_label):
		_coin_label.text = "+%d" % total
		Audio.play("coin")

func hide_end_screen() -> void:
	if is_instance_valid(_end_modal):
		_end_modal.queue_free()
	_end_modal = null
	_pause_btn.disabled = false

func close_modals() -> void:
	for c in _modal_layer.get_children():
		c.queue_free()

func _add_icon_button(row: Control, icon: String, caption: String, variation: String, cb: Callable) -> void:
	var b := DrawButton.icon(icon, Vector2(76, 76), variation, caption)
	b.pressed.connect(cb)
	row.add_child(b)

func _wide_button(text: String, variation: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(0, 60)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(cb)
	return b

## Icon + name + value row. Returns the value label.
func _stat(parent: Control, name: String, value: String, icon: String) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Design.S_S)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(28, 28)
	ic.draw.connect(func(): Icons.draw(ic, icon, ic.size / 2.0, 24, Design.GOLD))
	row.add_child(ic)
	var n := Label.new()
	n.text = name
	n.theme_type_variation = "CaptionLabel"
	n.add_theme_font_size_override("font_size", Design.BODY)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	var v := Label.new()
	v.text = value
	v.add_theme_font_size_override("font_size", 22)
	row.add_child(v)
	parent.add_child(row)
	return v

func _chip(parent: Control, content: Label) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _pill(Color(0, 0, 0, 0.28)))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.add_child(content)
	parent.add_child(chip)
	return chip

func _ignore(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
