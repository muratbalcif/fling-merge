## Living, theme-based scenery behind the menus, splash, intro and board. Layers: sky
## gradient, sun glow, drifting clouds or shapes, rolling hills, theme decorations, and the
## theme's own characters bobbing upward. Each theme has its own palette and props.
## Static (no per-frame redraw) when Reduced Motion is on.
class_name MenuBackground
extends Control

## sky top, sky bottom, far hill, near hill, decoration kind
const SCENES := {
	# dusk palettes: colorful but dark enough that cards and text stay comfortable
	"fruit": ["#1E2A6E", "#5A3A8E", "#2F6B4A", "#24573C", "leaves"],
	"drink": ["#0E2E5C", "#1F6A8E", "#15507A", "#0F3E62", "bubbles"],
	"sweet": ["#3A1E6A", "#8A3E7E", "#5A3A8E", "#472C74", "candy"],
	"animal": ["#1A2E66", "#3E5E8E", "#2F6A44", "#235536", "paws"],
	"classic": ["#24186A", "#5A2E8A", "#2E3E8E", "#23307A", "shapes"],
}
const OBJECTS := 9

var theme_id := ""  # "" = the player's selected theme
var dim := 0.15      # extra veil for screens with lots of content
var calm := false   # hide the floating characters (behind gameplay)
var _t := 0.0
var _objs := []     # [x ratio, phase, level, speed, spin]
var _bits := []     # decoration particles [x, y, size, speed]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in OBJECTS:
		_objs.append([rng.randf(), rng.randf(), rng.randi_range(1, 7), rng.randf_range(0.015, 0.035), rng.randf_range(-0.4, 0.4)])
	for i in 18:
		_bits.append([rng.randf(), rng.randf(), rng.randf_range(4, 11), rng.randf_range(0.02, 0.06)])
	set_process(not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _scene_id() -> String:
	var id := theme_id if theme_id != "" else GameState.theme_id
	return id if SCENES.has(id) else "fruit"

func _draw() -> void:
	if size.x < 4 or size.y < 4:
		return  # not laid out yet (degenerate hill polygons)
	var sc: Array = SCENES[_scene_id()]
	var w := size.x
	var h := size.y
	Design.draw_vgradient(self, Rect2(Vector2.ZERO, size), Color(sc[0]), Color(sc[1]))
	for b in _bits:  # twinkling stars in the dusk sky
		var tw: float = 0.5 + 0.5 * sin(_t * 2.0 + b[0] * 20.0)
		draw_circle(Vector2(b[0] * w, b[1] * h * 0.55), 1.2 + b[2] * 0.12, Color(1, 1, 1, 0.15 + tw * 0.45))
	# moon glow with slowly turning rays
	var sun := Vector2(w * 0.5, h * 0.2)
	for i in 16:
		var a := TAU * i / 16 + _t * 0.04
		var d := Vector2(cos(a), sin(a))
		var n := d.orthogonal() * 0.11
		draw_colored_polygon(PackedVector2Array([sun, sun + (d + n) * h, sun + (d - n) * h]), Color(1, 1, 1, 0.04 if i % 2 else 0.015))
	draw_circle(sun, w * 0.42, Color(1, 0.8, 1, 0.06))  # soft moon glow
	draw_circle(sun, w * 0.26, Color(1, 0.9, 1, 0.06))
	_clouds(w, h, sc[4] == "shapes")
	# rolling hills: far and near layers drift at different speeds (parallax)
	_hill(h * 0.80, 26.0, 0.9, _t * 6.0, Color(sc[2]))
	_hill(h * 0.88, 20.0, 1.4, -_t * 10.0, Color(sc[3]))
	_decor(sc[4], w, h)
	for o in ([] if calm else _objs):  # the theme's own characters floating up, gently bobbing and tilting
		var y := fmod(o[1] - _t * o[3] + 1.0, 1.0) * (h + 160) - 80
		var x: float = o[0] * w + sin(_t * 0.7 + o[1] * 9.0) * 16
		var r: float = OrbData.get_level(o[2]).radius * 0.55
		var blink := fmod(_t + o[1] * 7.0, 3.5) < 0.12  # quick squash now and then, like a blink-bounce
		draw_set_transform(Vector2(x, y), sin(_t * 0.8 + o[1] * 6.0) * o[4], Vector2(1.08, 0.88) if blink else Vector2.ONE)
		HomeWidgets.draw_object(self, Vector2.ZERO, r, o[2], Splash.art_theme() if theme_id == "" else theme_id)
		draw_set_transform(Vector2.ZERO)
	if dim > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.05, 0.3, dim))

func _clouds(w: float, h: float, shapes: bool) -> void:
	for i in 5:
		var speed := 8.0 + i * 3.0
		var x := fmod(i * 173.0 + _t * speed, w + 260.0) - 130.0
		var y := h * (0.08 + 0.13 * i)
		var s := 0.7 + 0.15 * (i % 3)
		if shapes:  # geometric playground: soft rounded diamonds and rings
			draw_arc(Vector2(x, y), 34 * s, 0, TAU, 32, Color(1, 1, 1, 0.22), 6, true)
		else:
			var c := Color(1, 1, 1, 0.12)
			draw_circle(Vector2(x, y), 26 * s, c)
			draw_circle(Vector2(x + 26 * s, y + 6), 20 * s, c)
			draw_circle(Vector2(x - 26 * s, y + 8), 18 * s, c)
			draw_circle(Vector2(x + 2, y + 12), 22 * s, c)

func _hill(base: float, amp: float, freq: float, shift: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 24
	for i in steps + 1:
		var x := size.x * i / steps
		pts.append(Vector2(x, minf(base + sin((x + shift) / size.x * TAU * freq) * amp, size.y - 1)))  # short banners: stay above the bottom edge
	pts.append(Vector2(size.x, size.y))
	pts.append(Vector2(0, size.y))
	draw_colored_polygon(pts, col)
	var rim := PackedVector2Array()
	for i in steps + 1:
		rim.append(pts[i] + Vector2(0, 3))
	draw_polyline(rim, col.lightened(0.25), 4, true)

## Theme decorations drifting across the sky.
func _decor(kind: String, w: float, h: float) -> void:
	for b in _bits:
		var p := Vector2(fmod(b[0] * w + _t * b[3] * 120.0, w + 40) - 20, fmod(b[1] * h - _t * b[3] * 60.0 + h, h))
		var s: float = b[2]
		match kind:
			"leaves":
				draw_set_transform(p, _t * 0.8 + b[1] * 6.0, Vector2(1.0, 0.55))
				draw_circle(Vector2.ZERO, s, Color("#6CD45A", 0.8))
				draw_set_transform(Vector2.ZERO)
			"bubbles":
				draw_arc(p, s, 0, TAU, 20, Color(1, 1, 1, 0.6), 2, true)
				draw_circle(p + Vector2(-s * 0.35, -s * 0.35), s * 0.25, Color(1, 1, 1, 0.7))
			"candy":
				var col: Color = [Color("#FF5FA2"), Color("#FFD23F"), Color("#7AD7FF"), Color("#B58CFF")][int(b[2]) % 4]
				draw_set_transform(p, _t + b[0] * 6.0, Vector2.ONE)
				draw_rect(Rect2(-s * 0.9, -s * 0.25, s * 1.8, s * 0.5), col)
				draw_set_transform(Vector2.ZERO)
			"paws":
				var col := Color(1, 1, 1, 0.45)
				draw_circle(p, s * 0.6, col)
				for k in 3:
					draw_circle(p + Vector2((k - 1) * s * 0.55, -s * 0.75), s * 0.25, col)
			_:
				var col := Color.from_hsv(fmod(b[0] + _t * 0.05, 1.0), 0.55, 1.0, 0.7)
				draw_colored_polygon(PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0)]), col)
