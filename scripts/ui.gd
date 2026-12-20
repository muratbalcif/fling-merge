## HUD: score, combo, next preview, game over panel. Built in code.
extends CanvasLayer

signal restart_pressed

var _score := Label.new()
var _combo := Label.new()
var _next := Control.new()
var _next_level := 1
var _panel := PanelContainer.new()
var _result := Label.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_score.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_score.position = Vector2(145, 30)
	_score.size = Vector2(100, 40)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.add_theme_font_size_override("font_size", 32)
	add_child(_score)

	_combo.position = Vector2(95, 80)
	_combo.size = Vector2(200, 40)
	_combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo.add_theme_font_size_override("font_size", 26)
	_combo.add_theme_color_override("font_color", Color("#FFD23F"))
	add_child(_combo)

	var next_label := Label.new()
	next_label.text = "NEXT"
	next_label.position = Vector2(320, 20)
	add_child(next_label)
	_next.position = Vector2(340, 70)
	_next.draw.connect(func():
		var d: Dictionary = OrbData.get_level(_next_level)
		_next.draw_circle(Vector2.ZERO, d.radius * 0.8, d.color))
	add_child(_next)

	var box := VBoxContainer.new()
	box.add_child(_result)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn := Button.new()
	btn.text = "Restart"
	btn.pressed.connect(func(): restart_pressed.emit())
	box.add_child(btn)
	_panel.add_child(box)
	_panel.position = Vector2(95, 340)
	_panel.custom_minimum_size = Vector2(200, 140)
	_panel.visible = false
	add_child(_panel)

	GameState.score_changed.connect(func(s): _score.text = str(s))
	GameState.combo_changed.connect(func(c): _combo.text = "COMBO x%d!" % c if c >= 2 else "")
	GameState.game_over.connect(func(s, b):
		_result.text = "GAME OVER\nScore: %d\nBest: %d" % [s, b]
		_panel.visible = true)
	_score.text = "0"

func set_next(level: int) -> void:
	_next_level = level
	_next.queue_redraw()
