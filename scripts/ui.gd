## In-game HUD, built in code with anchors/containers (portrait, any height).
extends CanvasLayer

signal restart_pressed
signal menu_pressed
signal next_pressed
signal powerup_pressed(id: String)

var _score := Label.new()
var _time := Label.new()
var _combo := Label.new()
var _objective := Label.new()
var _next := Control.new()
var _next_kind := Label.new()
var _next_cfg := {"level": 1, "kind": ""}
var _pause_btn := Button.new()
var _pause_panel: PanelContainer
var _panel: PanelContainer
var _title := Label.new()
var _result := Label.new()
var _restart: Button
var _pu_buttons := {}
var _stars_row := HBoxContainer.new()
var _coins := Label.new()
var _next_btn: Button
var _toast := Label.new()
var _last_secs := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # must work while the tree is paused

	var root := _full_rect(Control.new())
	add_child(root)

	# Score, time, combo, objective: top-centered column.
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 20
	top.offset_left = 60
	top.offset_right = -90
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	for l: Label in [_score, _time, _combo, _objective]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		top.add_child(l)
	_score.add_theme_font_size_override("font_size", 32)
	_time.add_theme_font_size_override("font_size", 26)
	_time.visible = false
	_combo.add_theme_font_size_override("font_size", 24)
	_combo.add_theme_color_override("font_color", Color("#FFD23F"))
	_objective.add_theme_font_size_override("font_size", 13)
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# Pause button: top-left.
	_pause_btn.text = "II"
	_pause_btn.custom_minimum_size = Vector2(44, 44)
	_pause_btn.position = Vector2(10, 16)
	_pause_btn.pressed.connect(_set_paused.bind(true))
	root.add_child(_pause_btn)

	# NEXT preview: top-right corner.
	var next_box := VBoxContainer.new()
	next_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	next_box.offset_left = -84
	next_box.offset_right = -6
	next_box.offset_top = 12
	next_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(next_box)
	var next_label := Label.new()
	next_label.text = "NEXT"
	next_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_box.add_child(next_label)
	_next.custom_minimum_size = Vector2(78, 56)
	_next.draw.connect(_draw_next)
	next_box.add_child(_next)
	_next_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_kind.add_theme_font_size_override("font_size", 12)
	_next_kind.add_theme_color_override("font_color", Color("#FFE66D"))
	next_box.add_child(_next_kind)

	# Power-up bar: bottom-left column, under the slingshot and clear of the jar.
	var pu_box := VBoxContainer.new()
	pu_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	pu_box.offset_left = 8
	pu_box.offset_right = 148
	pu_box.offset_top = -196
	pu_box.offset_bottom = -8
	pu_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(pu_box)
	for id in PowerUps.DATA:
		var b := Button.new()
		b.custom_minimum_size = Vector2(140, 40)
		b.pressed.connect(func(): powerup_pressed.emit(id))
		pu_box.add_child(b)
		_pu_buttons[id] = b

	# Pause and end panels: centered.
	_pause_panel = _make_panel(root, [_label("PAUSED"),
			_button("Resume", _set_paused.bind(false)),
			_button("Restart", _on_restart), _button("Menu", _on_menu)])
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 24)
	_restart = _button("Restart", _on_restart)
	_next_btn = _button("Next Level", func(): next_pressed.emit())
	_stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		var s := _label("★")
		s.add_theme_font_size_override("font_size", 44)
		s.pivot_offset = Vector2(16, 28)
		_stars_row.add_child(s)
	_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coins.add_theme_color_override("font_color", Color("#FFD23F"))
	_panel = _make_panel(root, [_title, _stars_row, _result, _coins, _next_btn, _restart,
			_button("Menu", _on_menu)])

	# Achievement toast: slides in at the top.
	_toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast.offset_top = -60
	_toast.custom_minimum_size = Vector2(0, 48)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FFD23F")
	_toast.add_theme_stylebox_override("normal", sb)
	_toast.add_theme_color_override("font_color", Color("#1B1446"))
	root.add_child(_toast)
	Progress.achievement_unlocked.connect(_on_achievement)

	# Bound methods are auto-disconnected when this node is freed on restart.
	GameState.score_changed.connect(_on_score)
	GameState.combo_changed.connect(_on_combo)
	GameState.game_over.connect(_on_game_over)
	_on_score(GameState.score)
	_on_combo(GameState.combo)

func setup(mode: GameMode) -> void:
	_time.visible = mode.hud_time() >= 0.0

func set_next(cfg: Dictionary) -> void:
	_next_cfg = cfg
	_next_kind.text = OrbData.SPECIALS[cfg.kind].name if cfg.kind != "" else ""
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
	_time.add_theme_color_override("font_color", Color("#FF4D4D") if warn else Color.WHITE)
	if warn:
		_time.pivot_offset = _time.size / 2.0
		_time.scale = Vector2.ONE * 1.25
		create_tween().tween_property(_time, "scale", Vector2.ONE, 0.3)

func set_objective(text: String) -> void:
	_objective.text = text
	_objective.visible = text != ""

func refresh_powerups(pm: PowerUps) -> void:
	for id in _pu_buttons:
		var b: Button = _pu_buttons[id]
		var aiming: bool = id == "bomb" and pm.targeting
		b.text = "Cancel bomb" if aiming else "%s  x%d" % [PowerUps.DATA[id].name, pm.uses_left(id)]
		b.disabled = not aiming and not pm.can_use(id)
		b.visible = pm.is_allowed(id)

func is_game_over_visible() -> bool:
	return _panel.visible

func is_paused_visible() -> bool:
	return _pause_panel.visible

func _set_paused(on: bool) -> void:
	if GameState.is_over:
		return
	get_tree().paused = on
	_pause_panel.visible = on

func _draw_next() -> void:
	var r: float = OrbData.get_level(_next_cfg.level).radius * 0.7
	Orb.draw_orb(_next, _next.size / 2.0, r, _next_cfg.level, _next_cfg.kind)

func _on_score(s: int) -> void:
	_score.text = str(s)

func _on_combo(c: int) -> void:
	_combo.text = "COMBO x%d!" % c if c >= 2 else ""

func _on_game_over(s: int, b: int) -> void:
	_title.text = GameState.end_reason if GameState.end_reason != "" else "GAME OVER"
	_result.text = "Score: %d" % s
	if GameState.bests.has(GameState.mode_id):
		_result.text += "\nBest: %d" % b
	var info := GameState.end_info
	_stars_row.visible = info.has("stars")
	_coins.text = "+%d Merge Coins" % info.coins if info.get("coins", 0) > 0 else ""
	_coins.visible = _coins.text != ""
	_next_btn.visible = info.get("next_id", "") != ""
	_pause_panel.visible = false
	_pause_btn.disabled = true
	_panel.visible = true
	if info.has("stars"):
		_animate_stars(info.stars)

## Earned stars pop in one after another; missing ones stay dim.
func _animate_stars(count: int) -> void:
	var tw := create_tween()
	for i in 3:
		var s: Label = _stars_row.get_child(i)
		s.modulate = Color(1, 1, 1, 0.2)
		if i < count:
			s.scale = Vector2.ZERO
			tw.tween_callback(func(): s.modulate = Color("#FFD23F"))
			tw.tween_property(s, "scale", Vector2.ONE * 1.3, 0.15)
			tw.tween_property(s, "scale", Vector2.ONE, 0.1)

func _on_achievement(def: Dictionary) -> void:
	_toast.text = "Achievement: %s  +%d coins" % [def.name, def.coins]
	var tw := create_tween()
	tw.tween_property(_toast, "offset_top", 0.0, 0.25)
	tw.tween_interval(2.0)
	tw.tween_property(_toast, "offset_top", -60.0, 0.25)

func _on_restart() -> void:
	_restart.disabled = true  # one restart per click
	restart_pressed.emit()

func _on_menu() -> void:
	menu_pressed.emit()

# --- small builders ---

func _full_rect(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE  # let touches reach the slingshot
	return c

func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	return l

func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	return b

func _make_panel(root: Control, items: Array) -> PanelContainer:
	var center := _full_rect(CenterContainer.new())
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(230, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	for it in items:
		box.add_child(it)
	panel.add_child(box)
	panel.visible = false
	center.add_child(panel)
	return panel
