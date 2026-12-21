## First-time tutorial overlay (5 short steps, skippable, shown once).
## 1 aim (advances when the player starts dragging) · 2 launch (advances on release)
## 3 same orbs merge · 4 merging grows orbs · 5 stay below the danger line.
## Steps 1-2 let touches through to the slingshot; 3-5 are tap-to-continue cards.
class_name Onboarding
extends CanvasLayer

const STEPS := 5

var step := 0
var _root := Control.new()
var _art := Control.new()    # animated illustration for the current step
var _caption := Label.new()
var _card: PanelContainer
var _next_btn := Button.new()
var _t := 0.0
var _main: Node

func _ready() -> void:
	layer = 5
	_main = get_parent()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = Design.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	_root.add_child(_art)

	var skip := Button.new()
	skip.text = "Skip"
	skip.custom_minimum_size = Vector2(88, 48)
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -104
	skip.offset_right = -12
	skip.offset_top = 132 + UX.safe_insets(get_viewport()).x  # below the HUD top bar
	skip.offset_bottom = skip.offset_top + 48
	skip.pressed.connect(finish)
	_root.add_child(skip)

	_card = PanelContainer.new()
	_card.theme_type_variation = "ModalPanel"
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_card.offset_bottom = -170
	_card.custom_minimum_size = Vector2(300, 0)
	_root.add_child(_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", Design.S_S)
	_card.add_child(box)
	var dots := Control.new()
	dots.custom_minimum_size = Vector2(0, 12)
	dots.draw.connect(func():
		for i in STEPS:
			var c := Vector2(dots.size.x / 2 + (i - 2) * 18, 6)
			dots.draw_circle(c, 5 if i == step else 4, Design.GOLD if i <= step else Color(1, 1, 1, 0.25)))
	box.add_child(dots)
	_caption.theme_type_variation = "TitleLabel"
	_caption.add_theme_font_size_override("font_size", 22)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_caption)
	_next_btn.theme_type_variation = "PrimaryButton"
	_next_btn.custom_minimum_size = Vector2(0, 52)
	_next_btn.pressed.connect(advance)
	box.add_child(_next_btn)
	_card.set_meta("dots", dots)

	_main.slingshot.launched.connect(_on_launched)
	_show_step()

## Steps 1-2 react to the real slingshot; 3-5 advance with the button.
func _process(delta: float) -> void:
	_t += delta
	if step == 0 and _main.slingshot.dragging:
		advance()
	_art.queue_redraw()

## A launch completes steps 1-2 even if the drag was too quick for _process to see.
func _on_launched(_o) -> void:
	if step <= 1:
		step = 1
		advance()

func advance() -> void:
	step += 1
	if step >= STEPS:
		finish()
	else:
		_show_step()

func finish() -> void:
	GameState.onboarding_done = true
	GameState.save_stats()
	queue_free()

func _show_step() -> void:
	_caption.text = ["Drag the orb back to aim", "Let go to launch!", "Same numbers merge",
			"Merge to grow bigger orbs", "Keep orbs below the red line"][step]
	_next_btn.visible = step >= 2
	_next_btn.text = "Got it!" if step == STEPS - 1 else "Next"
	_card.get_meta("dots").queue_redraw()
	UX.pop_in(_card, 0.0, 0.85)

func _draw_art() -> void:
	var sling: Vector2 = _main.slingshot.get_global_transform_with_canvas() * _main.slingshot._anchor
	var k := fmod(_t, 1.6) / 1.6  # loop 0..1
	match step:
		0, 1:
			# A ghost finger drags back from the orb; dotted arrow shows the launch direction.
			var pull := Vector2(-50, 70) * (ease(minf(k * 1.6, 1.0), 0.5))
			_art.draw_circle(sling + pull, 22, Color(1, 1, 1, 0.25))
			_art.draw_arc(sling + pull, 22, 0, TAU, 24, Color(1, 1, 1, 0.8), 3)
			for i in 6:
				_art.draw_circle(sling - pull.normalized() * (40 + i * 22) + Vector2(0, -i * i * 1.5), 4 - i * 0.4, Color(1, 1, 1, 0.8 - i * 0.1))
		2:
			var c := Vector2(_art.size.x / 2, 300)
			var gap := lerpf(70.0, 22.0, minf(k * 2.0, 1.0))
			if k < 0.55:
				Orb.draw_orb(_art, c + Vector2(-gap, 0), 22, 1, "", GameState.theme_id)
				Orb.draw_orb(_art, c + Vector2(gap, 0), 22, 1, "", GameState.theme_id)
			else:
				Orb.draw_orb(_art, c, 26 + 6 * sin(minf((k - 0.55) * 10, PI)), 2, "", GameState.theme_id)
		3:
			var y := 300.0
			var x := _art.size.x / 2 - 130
			for lvl in range(1, 6):
				var r: float = OrbData.get_level(lvl).radius * 0.6
				Orb.draw_orb(_art, Vector2(x + r, y), r, lvl, "", GameState.theme_id)
				if lvl < 5:
					Icons.draw(_art, "next", Vector2(x + r * 2 + 9, y), 16, Color(1, 1, 1, 0.8))
				x += r * 2 + 18
		4:
			# Pulse a highlight around the jar's danger line.
			var jar: Node2D = _main.jar
			var line := jar.get_global_transform_with_canvas() * Vector2(0, Jar.DANGER_OFFSET)
			var a := 0.35 + 0.3 * sin(_t * 6)
			_art.draw_rect(Rect2(line + Vector2(-125, -18), Vector2(250, 36)), Color(Design.DANGER, a), false, 4)
			Icons.draw(_art, "warning", line + Vector2(0, -50), 40, Design.DANGER)
