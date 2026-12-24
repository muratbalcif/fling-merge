## Splash: logo + bouncing theme objects for ~2 s while the next scene loads in the
## background, then Intro (first launch) or Menu. Never routes back to itself.
class_name Splash
extends Control

const MENU_SCENE := "res://scenes/Menu.tscn"
const INTRO_SCENE := "res://scenes/Intro.tscn"
const MIN_SECONDS := 1.0
const MAX_SECONDS := 3.0  # stop waiting for the background load; change_scene loads it anyway
const LEVELS := [1, 2, 3, 4, 7]  # fruit: strawberry, grapes, orange, apple, watermelon

var _elapsed := 0.0
var _target := ""
var _leaving := false
var _art := Control.new()
var _drops := []  # per object: [x ratio, level, y offset (animated), rotation (animated)]

## First launch goes to the intro; everyone else straight to the menu.
static func next_scene() -> String:
	return MENU_SCENE if GameState.intro_done else INTRO_SCENE

## Objects use the selected theme; Classic (numbered orbs) falls back to Fruit.
static func art_theme() -> String:
	return "fruit" if GameState.theme_id == "classic" or not Themes.is_valid(GameState.theme_id) else GameState.theme_id

func _ready() -> void:
	const BOT := "res://bot/phone_bot.gd"  # debug builds only; release exports leave res://bot out
	if OS.is_debug_build() and ResourceLoader.exists(BOT) and load(BOT).enabled():
		_leaving = true
		get_tree().root.add_child.call_deferred(load(BOT).new())
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Design.theme()
	add_child(MenuBackground.new())
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", Design.S_L)
	add_child(box)
	var logo := Logo.new()
	logo.fruits = false  # the splash has its own falling fruit
	box.add_child(logo)
	_art.custom_minimum_size = Vector2(0, 150)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	box.add_child(_art)
	_target = next_scene()
	ResourceLoader.load_threaded_request(_target)
	for i in LEVELS.size():
		_drops.append({"x": (i + 0.5) / LEVELS.size(), "lvl": LEVELS[i], "y": 0.0, "rot": 0.0})
	if UX.reduced_motion():
		return
	logo.resized.connect(func(): logo.pivot_offset = logo.size / 2.0)
	logo.modulate.a = 0.0
	logo.scale = Vector2.ONE * 0.7
	var tw := create_tween().set_parallel()  # bound to this node: stops when the scene changes
	tw.tween_property(logo, "modulate:a", 1.0, 0.35)
	tw.tween_property(logo, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in _drops.size():  # objects fall in one after another and land with a bounce
		var d: Dictionary = _drops[i]
		d.y = -420.0
		d.rot = randf_range(-0.6, 0.6)
		var td := create_tween().set_parallel()
		td.tween_method(func(v): d.y = v; _art.queue_redraw(), -420.0, 0.0, 0.5) \
				.set_delay(0.15 + i * 0.08).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		td.tween_method(func(v): d.rot = v, d.rot, 0.0, 0.5).set_delay(0.15 + i * 0.08)

func _process(delta: float) -> void:
	_elapsed += delta
	if _leaving or _elapsed < MIN_SECONDS:
		return
	var st := ResourceLoader.load_threaded_get_status(_target)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS and _elapsed < MAX_SECONDS:
		return
	_leaving = true
	var packed: PackedScene = ResourceLoader.load_threaded_get(_target) if st == ResourceLoader.THREAD_LOAD_LOADED else null
	if packed:
		get_tree().change_scene_to_packed(packed)
	else:
		get_tree().change_scene_to_file(_target)  # safe fallback: plain synchronous load

func _draw_art() -> void:
	var th := art_theme()
	var w := _art.size.x
	var r := clampf(w / 13.0, 22.0, 40.0)
	for d in _drops:
		var lvl: int = d.lvl
		var size_r := r * (0.8 + 0.08 * lvl)
		var at := Vector2(w * d.x, _art.size.y - size_r - 6 + d.y)
		Orb.draw_orb(_art, at, size_r, lvl, "", th, d.rot)
