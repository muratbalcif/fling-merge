## Hero title: the painted FLING MERGE wooden sign with the fruit mascots around it, scaled to
## the space it gets. Art: tools/gen_home_art.py. Only the mascots move (slow, small bob), and
## nothing moves with Reduced Motion.
class_name Logo
extends Control

const BOX := Vector2(372, 268)  # design space of the full hero
const SIGN_W := 262.0
## Mascots: [art, center, width, bob phase]. The first three sit behind the sign.
const FRUITS := [["hero_strawberry", Vector2(186, 62), 138.0, 0.0], ["hero_orange", Vector2(62, 96), 106.0, 1.7],
		["hero_banana", Vector2(312, 86), 96.0, 3.1], ["hero_pineapple", Vector2(42, 216), 100.0, 4.4],
		["hero_grapes", Vector2(330, 214), 94.0, 5.6]]
const BEHIND := 3

var fruits := true  # false = just the sign (splash)
var _t := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(0, 200 if fruits else 184)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(fruits and not GameState.reduced_motion)

func _process(delta: float) -> void:
	_t += delta
	queue_redraw()

func _draw() -> void:
	if not fruits:
		HomeStyle.art(self, "logo", size / 2, SIGN_W)
		return
	var k := minf(minf(size.x / BOX.x, size.y / BOX.y), 1.5)
	var o := (size - BOX * k) / 2
	for i in FRUITS.size():
		if i == BEHIND:
			HomeStyle.art(self, "logo", o + Vector2(186, 176) * k, SIGN_W * k)
		var f: Array = FRUITS[i]
		var bob := Vector2(0, sin(_t * 1.5 + f[3]) * 2.5)
		HomeStyle.art(self, f[0], o + (f[1] + bob) * k, f[2] * k, sin(_t * 1.1 + f[3]) * 0.03)
