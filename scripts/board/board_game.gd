## Grid modes screen: Merge Board (endless or levels) and Target Hunt (data-driven goals).
## GameState.mode_id = "board" | "target_hunt"; challenge_id = level number ("" = endless board).
## Tap a fruit, then a free cell (or drag it there). Container layout, theme-aware art.
class_name BoardGame
extends Control

const MENU_SCENE := "res://scenes/Menu.tscn"

var model := BoardModel.new()
var level := {}        # level data ({} = endless board)
var level_no := 0
var mode_id := "board"
var theme_name := "fruit"
var finished := false
var _sel := -1
var _drag_from := -1
var _drag_pos := Vector2.ZERO
var _dragging := false  # finger moved off the start cell: the fruit follows it
var _pops := {}        # cell -> pop animation 0..1
var _grid := Control.new()
var _score_l: Label
var _moves_l: Label
var _goal_l: Label
var _pu_b := {}
var _pu_used := {}
var bombing := false  # Bomb armed: the next tap on the board explodes there
var _end_layer: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Design.theme()
	mode_id = GameState.mode_id if GameState.mode_id in ["board", "target_hunt"] else "board"
	theme_name = GameState.theme_id
	level_no = GameState.challenge_id.to_int()
	if mode_id == "target_hunt":
		level_no = clampi(level_no, 1, TargetHunt.count())
		level = TargetHunt.get_level(level_no)
	elif level_no > 0:
		level = TargetHunt.board_level(level_no)
	GameState.reset()
	_setup_model()
	_build_ui()
	_refresh()

func _setup_model() -> void:
	var size := int(level.get("size", 5))
	var seed_value := int(level.get("seed", 0))
	var specials := place_specials(size, int(level.get("rocks", 0)), int(level.get("x2", 0)), seed_value)
	model.setup(size, seed_value, int(level.get("start", 6)), specials, 2 if size == 5 else 3)
	model.merged.connect(_on_merged)
	model.spawned.connect(_pop)
	model.undos_left = 1 << 20  # undo is limited by the shared power-up counts instead

## Special cells at seeded positions (rocks block a cell, x2 doubles merge points).
static func place_specials(size: int, rocks: int, x2: int, seed_value: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value + 17
	var out := {}
	var cells := range(size * size)
	for k in rocks + x2:
		var c: int = cells.pop_at(r.randi_range(0, cells.size() - 1))
		out[c] = "rock" if k < rocks else "x2"
	return out

func moves_left() -> int:
	return int(level.get("moves", 0)) - model.moves_used if level.has("moves") else -1

func goal() -> Dictionary:
	return level.get("goal", {})

# --- UI ------------------------------------------------------------------------------

func _build_ui() -> void:
	var bg := MenuBackground.new()
	bg.calm = true  # scenery only: no characters drifting behind the playfield
	add_child(bg)
	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var insets := UX.safe_insets(get_viewport())
	for side in ["left", "right"]:
		safe.add_theme_constant_override("margin_" + side, Design.S_L)
	safe.add_theme_constant_override("margin_top", int(Design.S_M + insets.x))
	safe.add_theme_constant_override("margin_bottom", int(Design.S_L + insets.y))
	add_child(safe)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Design.S_M)
	safe.add_child(col)

	var top := HBoxContainer.new()
	var home := DrawButton.icon("home", Vector2(56, 56), "", "")
	home.tooltip_text = "Menu"
	home.pressed.connect(_leave.bind(MENU_SCENE))
	top.add_child(home)
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m := GameModeRegistry.get_mode(mode_id)
	title_col.add_child(UIKit.label(m.name + (L.t(" · Level %d") % level_no if level_no > 0 else ""), 22, Design.TEXT))
	_score_l = UIKit.label("", UIKit.SIZE_BODY, Design.GOLD)
	title_col.add_child(_score_l)
	top.add_child(title_col)
	var restart := DrawButton.icon("replay", Vector2(56, 56), "", "")
	restart.tooltip_text = "Restart"
	restart.pressed.connect(_restart)
	top.add_child(restart)
	col.add_child(top)

	var info := UIKit.card(col)
	_goal_l = UIKit.label("", UIKit.SIZE_BODY, Design.TEXT)
	info.add_child(_goal_l)
	_moves_l = UIKit.label("", UIKit.SIZE_SMALL, UIKit.DIM)
	info.add_child(_moves_l)

	var ar := AspectRatioContainer.new()
	ar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ar.ratio = 1.0
	col.add_child(ar)
	_grid.mouse_filter = Control.MOUSE_FILTER_STOP
	_grid.draw.connect(_draw_grid)
	_grid.gui_input.connect(_on_grid_input)
	ar.add_child(_grid)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", Design.S_M)
	for id in PowerUps.DATA:
		var b := DrawButton.icon(id, Vector2(64, 64), "", PowerUps.DATA[id].name)
		b.pressed.connect(use_powerup.bind(id))
		row.add_child(b)
		_pu_b[id] = b
	col.add_child(row)

func _refresh() -> void:
	_score_l.text = L.t("Score %d") % model.score + (L.t("   Best %d") % GameState.bests.get(mode_id, 0) if level.is_empty() else "")
	if goal().is_empty():
		_goal_l.text = "Merge as much as you can before the board fills up!"
	else:
		var p := TargetHunt.progress(goal(), model)
		_goal_l.text = "%s   %d / %d" % [TargetHunt.text(goal(), theme_name), mini(p[0], p[1]), p[1]]
	_moves_l.text = (L.t("Moves left: %d") % moves_left()) if moves_left() >= 0 else L.t("Moves: %d") % model.moves_used
	if model.calm_moves > 0:
		_moves_l.text += "   " + L.t("Slow-Mo: no new fruit for %d moves") % model.calm_moves
	for id in _pu_b:
		var b: DrawButton = _pu_b[id]
		var aiming: bool = id == "bomb" and bombing
		b.disabled = not aiming and not can_use(id)
		b.theme_type_variation = "PrimaryButton" if aiming else ""
		b.tooltip_text = "Cancel bomb" if aiming else PowerUps.DATA[id].name
		b.set_badge(uses_left(id))
	_grid.queue_redraw()

# --- Input -----------------------------------------------------------------------------

func cell_at(p: Vector2) -> int:
	var cs := _grid.size.x / model.n
	var x := int(p.x / cs)
	var y := int(p.y / cs)
	if p.x < 0 or p.y < 0 or x >= model.n or y >= model.n:
		return -1
	return model.idx(x, y)

func _on_grid_input(e: InputEvent) -> void:
	if finished:
		return
	if bombing and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			bomb_at(cell_at(e.position))
		_grid.accept_event()
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var c := cell_at(e.position)
		if e.pressed:
			_drag_from = c if c >= 0 and model.cells[c] > 0 else -1
			_drag_pos = e.position
			_dragging = false
		else:
			if _dragging:
				if c >= 0 and model.is_free(c):
					try_move(_drag_from, c)  # drag-and-drop
				else:
					_sel = -1  # dropped on a taken cell: the fruit snaps back
			else:
				tap(c)
			_drag_from = -1
			_dragging = false
			_grid.queue_redraw()
		_grid.accept_event()
	elif e is InputEventMouseMotion and _drag_from >= 0:
		_drag_pos = e.position
		if not _dragging and cell_at(e.position) != _drag_from:
			_dragging = true
			_sel = _drag_from
		_grid.queue_redraw()
		_grid.accept_event()

## Tap: select a fruit, or move the selected fruit to a free cell.
func tap(c: int) -> void:
	if c < 0:
		return
	if model.cells[c] > 0:
		_sel = -1 if _sel == c else c
		UX.haptic(8)
	elif _sel >= 0 and model.is_free(c):
		try_move(_sel, c)
	_grid.queue_redraw()

func try_move(from: int, to: int) -> bool:
	if finished or not model.move(from, to):
		return false
	_sel = -1
	Audio.play("launch")
	_refresh()
	_check_end()
	return true

# --- Power-ups: per_game free uses each game, then the saved stock ----------------------

func uses_left(id: String) -> int:
	return maxi(0, PowerUps.DATA[id].per_game - _pu_used.get(id, 0)) + GameState.powerups.get(id, 0)

func can_use(id: String) -> bool:
	if finished or uses_left(id) <= 0:
		return false
	match id:
		"undo": return model.can_undo()
		"slow": return model.calm_moves == 0 and not model.is_full()
		"shuffle": return model.fruit_cells().size() >= 2
	return not model.fruit_cells().is_empty()

func use_powerup(id: String) -> bool:
	if id == "bomb" and bombing:
		bombing = false  # pressing again cancels
		_refresh()
		return true
	if not can_use(id):
		return false
	match id:
		"undo":
			model.undo()
		"bomb":
			bombing = true
			_refresh()
			return true
		"slow":
			model.calm_moves = 3
		"shuffle":
			model.shuffle()
	_consume(id)
	return true

func bomb_at(c: int) -> void:
	bombing = false
	if c >= 0 and model.bomb(c) > 0:
		_consume("bomb")
	_refresh()

func _consume(id: String) -> void:
	if PowerUps.DATA[id].per_game - _pu_used.get(id, 0) <= 0:
		GameState.powerups[id] = GameState.powerups.get(id, 0) - 1
	_pu_used[id] = _pu_used.get(id, 0) + 1
	GameState.save_stats()
	Audio.play("powerup")
	_sel = -1
	_refresh()

func _on_merged(cell: int, new_level: int, _pts: int, chain: int) -> void:
	Audio.play(Themes.info(theme_name).sound)
	UX.haptic(15 if chain > 1 else 8)
	Progress.record_merge(new_level, _pts, false)
	if new_level <= OrbData.MAX_LEVEL:
		Progress.discover(theme_name, new_level)
	if chain >= 2:
		_combo_text(L.t("COMBO x%d") % chain)
	_pop(cell)

func _pop(cell: int) -> void:
	if UX.reduced_motion():
		return
	_pops[cell] = 0.0
	var tw := create_tween()
	tw.tween_method(func(v): _pops[cell] = v; _grid.queue_redraw(), 0.0, 1.0, 0.25)
	tw.tween_callback(func(): _pops.erase(cell))

## Floating combo text above the board.
func _combo_text(t: String) -> void:
	var l := UIKit.label(t, 30, Design.GOLD)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.position = _grid.global_position + Vector2(0, _grid.size.y * 0.35)
	l.size = Vector2(_grid.size.x, 40)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y - 60, 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)

# --- End of game --------------------------------------------------------------------------

func _check_end() -> void:
	if not goal().is_empty() and TargetHunt.done(goal(), model):
		_finish(true, "LEVEL COMPLETE!")
	elif model.is_full():
		_finish(false, "BOARD FULL")
	elif moves_left() == 0:
		_finish(false, "OUT OF MOVES")

func _finish(won: bool, reason: String) -> void:
	if finished:
		return
	finished = true
	var info := {}
	if won and level_no > 0:
		var count := TargetHunt.count() if mode_id == "target_hunt" else GameModeRegistry.level_count("board")
		info = GameModes.level_won(mode_id, level_no, count, TargetHunt.stars(level, model.moves_used))
	GameState.score = model.score
	GameState.record_mode_result(mode_id, model.score, won, model.merges, int(info.get("coins", 0)), level_no if won else 0)
	GameState.games_played += 1
	GameState.save_stats()
	Progress.record_game(model.score)
	Monetization.ads.note_level_completed()
	Audio.play("challenge_complete" if won else "game_over")
	_refresh()
	_show_end(won, reason, info)

func _show_end(won: bool, reason: String, info: Dictionary) -> void:
	_end_layer = ColorRect.new()
	_end_layer.color = Color(0, 0, 0, 0.55)
	_end_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_end_layer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_layer.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "ModalPanel"
	panel.custom_minimum_size = Vector2(300, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Design.S_M)
	panel.add_child(box)
	box.add_child(UIKit.label(reason, 30, Design.SUCCESS if won else Design.PRIMARY))
	if info.has("stars"):
		box.add_child(UIKit.label("★".repeat(info.stars) + "☆".repeat(3 - info.stars) + L.t("  (%d/3 stars)") % info.stars, 26, Design.GOLD))
	box.add_child(UIKit.label(L.t("Score %d") % model.score, 22, Design.TEXT))
	if int(info.get("coins", 0)) > 0:
		box.add_child(UIKit.label(L.t("+%d coins") % info.coins, UIKit.SIZE_BODY, Design.GOLD))
	if info.get("next_id", "") != "":
		box.add_child(UIKit.button("Next level", _go_level.bind(int(info.next_id)), 60, "PrimaryButton"))
	box.add_child(UIKit.button("Try again" if not won else "Play again", _restart, 56))
	box.add_child(UIKit.button("Menu", _leave.bind(MENU_SCENE), 56))
	UX.pop_in(panel)

func _restart() -> void:
	_go_level(level_no)

func _go_level(n: int) -> void:
	await _break()
	GameModes.start(get_tree(), mode_id, n, GameState.difficulty)

func _leave(scene: String) -> void:
	await _break()
	GameState.return_page = "modes"
	get_tree().change_scene_to_file(scene)

## Natural break after a finished game: shared interstitial rules (never mid-game).
func _break() -> void:
	if finished and Monetization.ads.maybe_show_interstitial("board_end"):
		await Monetization.ads.interstitial_finished

# --- Drawing ----------------------------------------------------------------------------

func _draw_grid() -> void:
	var cs := _grid.size.x / model.n
	var tray := Design.flat(Color("#5238D4"), Design.R_MD, Design.SHADOW_2)  # toy tray with a 3D lip
	tray.set_border_width_all(4)
	tray.border_width_bottom = 9
	tray.border_color = Color("#3A23A8")
	_grid.draw_style_box(tray, Rect2(Vector2(-6, -6), _grid.size + Vector2(12, 14)))
	for i in model.cells.size():
		var r := Rect2(Vector2(i % model.n, i / model.n) * cs, Vector2(cs, cs)).grow(-3)
		var sp: String = model.specials.get(i, "")
		var lvl0 := model.cells[i]
		# checkerboard pastel cells; occupied cells get a brighter "socket" so they stand out
		var bg := Color("#7B63F0") if (i % model.n + i / model.n) % 2 == 0 else Color("#8A74F5")
		if lvl0 > 0:
			bg = Color("#B9A9FF")
		if sp == "x2":
			bg = Color(Design.GOLD, 0.22)
		elif sp == "rock":
			bg = Color("#3A3150")
		if i == _sel:
			bg = Color(Design.PRIMARY, 0.45)
		elif _sel >= 0 and model.is_free(i):
			bg = bg.lightened(0.08)
		_grid.draw_style_box(Design.flat(bg, 10), r)
		if lvl0 > 0:
			_grid.draw_style_box(Design.flat(Color(1, 1, 1, 0.25), 8), Rect2(r.position + Vector2(4, 3), Vector2(r.size.x - 8, r.size.y * 0.3)))
		var c := r.get_center()
		if sp == "rock":  # pattern + shape, not color alone
			_grid.draw_circle(c, cs * 0.28, Color("#6B6080"))
			_grid.draw_circle(c + Vector2(-cs * 0.08, -cs * 0.08), cs * 0.1, Color("#8A80A0"))
		elif sp == "x2":
			_grid.draw_string(Design.bold_font(), r.position + Vector2(4, 16), "x2", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Design.GOLD)
		var lvl := model.cells[i]
		if lvl > 0 and not (_dragging and i == _drag_from):
			var pop := 1.0 + 0.3 * sin(_pops.get(i, 1.0) * PI) if _pops.has(i) else 1.0
			var rad := cs * (0.26 + 0.025 * lvl) * pop
			Orb.draw_orb(_grid, c, rad, lvl, "", theme_name)
	if _dragging and _drag_from >= 0 and model.cells[_drag_from] > 0:  # dragged fruit under the finger
		var lv := model.cells[_drag_from]
		var target := cell_at(_drag_pos)
		if target >= 0 and model.is_free(target):
			_grid.draw_rect(Rect2(Vector2(target % model.n, target / model.n) * cs, Vector2(cs, cs)).grow(-3), Color(Design.SUCCESS, 0.35))
		Orb.draw_orb(_grid, _drag_pos + Vector2(0, -cs * 0.3), cs * (0.3 + 0.025 * lv), lv, "", theme_name)
