## Home scenery: painted lake landscape melting into the purple lower screen, with leaves in
## the corners. Static (no per-frame redraw). Style and Awards use it too, under a purple veil.
class_name HomeBackdrop
extends Control

const SCENE := preload("res://assets/ui/home/scene.png")
const LEAVES := preload("res://assets/ui/home/foliage.png")

var veil := 0.0:
	set(v):
		veil = v
		queue_redraw()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var w := size.x
	var h := size.y
	HomeStyle.vgrad(self, Rect2(0, 0, w, h * 0.5), HomeStyle.BG_TOP, HomeStyle.BG_MID)
	HomeStyle.vgrad(self, Rect2(0, h * 0.5, w, h * 0.5 + 1), HomeStyle.BG_MID, HomeStyle.BG_BOTTOM)
	# keep the meadow under the logo at any aspect: wide enough to cover, ending at 64% height
	var s := maxf(w / SCENE.get_width(), h * 0.62 / SCENE.get_height())
	var sz := SCENE.get_size() * s
	draw_texture_rect(SCENE, Rect2(Vector2((w - sz.x) / 2, minf(0.0, h * 0.64 - sz.y)), sz), false)
	var lw := minf(w * 0.27, 130.0)
	var leaf := Rect2(0, 0, lw, lw * LEAVES.get_height() / LEAVES.get_width())
	for corner: Array in [[Vector2.ZERO, Vector2(1, 1)], [Vector2(w, 0), Vector2(-1, 1)],
			[Vector2(0, h), Vector2(0.75, -0.6)], [Vector2(w, h), Vector2(-0.75, -0.6)]]:
		draw_set_transform(corner[0], 0, corner[1])
		draw_texture_rect(LEAVES, leaf, false)
	draw_set_transform(Vector2.ZERO)
	if veil > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(HomeStyle.BG_MID.darkened(0.15), veil))
