## Try-before-you-buy scene: a small looping shot into a jar, drawn with the game's own orb,
## background, jar and trail looks. Never changes the player's selection or save.
class_name ItemPreview
extends Control

## Settled pile: [level, radius, offset from the jar's bottom center]
const PILE := [[7, 34.0, Vector2(-28, -46)], [6, 30.0, Vector2(36, -62)], [5, 25.0, Vector2(-50, -102)],
		[4, 21.0, Vector2(-2, -100)], [3, 17.0, Vector2(42, -111)], [2, 14.0, Vector2(-28, -136)]]
const JAR_HW := 82.0
const JAR_H := 230.0
const LOOP := 1.9  # seconds per shot, including a short rest in the jar
const FLIGHT := 1.4

var theme_id := Themes.DEFAULT
var look := {}  # cosmetic type -> item id shown instead of the player's selection
var _t := FLIGHT * 0.55  # Reduced Motion shows this mid-flight moment

func _init(theme := Themes.DEFAULT, cosmetics := {}) -> void:
	look = cosmetics
	custom_minimum_size = Vector2(0, 320)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_theme_id(theme)

func set_theme_id(theme: String) -> void:
	theme_id = theme
	for l in range(1, OrbData.MAX_LEVEL + 1):
		Themes.texture(theme, l)  # load outside _draw
	queue_redraw()

func _ready() -> void:
	set_process(not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t = fmod(_t + delta, LOOP)
	queue_redraw()

func _draw() -> void:
	Cosmetics.preview = look
	_draw_scene()
	Cosmetics.preview = {}

func _draw_scene() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if theme_id != Themes.DEFAULT:
		Themes.draw_background(self, r, theme_id)
	else:
		var base := Cosmetics.bg_color()
		Design.draw_vgradient(self, r, base.lightened(0.18), base.darkened(0.35))
	var bottom := Vector2(size.x - JAR_HW - 16, size.y - 12)
	var jar := PackedVector2Array([bottom + Vector2(-JAR_HW, -JAR_H)])
	for i in 13:
		var a := PI - PI * i / 12.0
		jar.append(bottom + Vector2(cos(a), sin(a) - 1.0) * JAR_HW)
	jar.append(bottom + Vector2(JAR_HW, -JAR_H))
	draw_colored_polygon(jar, Color(1, 1, 1, 0.04))
	for o in PILE:
		Orb.draw_orb(self, bottom + o[2], o[1], o[0], "", theme_id)
	var from := Vector2(28, size.y - 60)
	var to := bottom + Vector2(10, -133)
	var k := minf(_t / FLIGHT, 1.0)
	if Cosmetics.has_trail() and k < 1.0:
		for i in 12:
			draw_circle(_arc(from, to, maxf(0.0, k - (12 - i) * 0.02)), 13.0 * 0.45 * i / 12.0, Color(1, 0.95, 0.7, 0.4 * i / 12.0))
	Orb.draw_orb(self, _arc(from, to, k), 13.0, 1, "", theme_id)
	draw_polyline(jar, Color(0, 0, 0, 0.25), 9.0, true)
	draw_polyline(jar, Cosmetics.jar_color(), 5.0, true)

func _arc(from: Vector2, to: Vector2, k: float) -> Vector2:
	var top := Vector2(lerpf(from.x, to.x, 0.6), -90)
	return from.lerp(top, k).lerp(top.lerp(to, k), k)
