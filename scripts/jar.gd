## Open-top jar built from thick rectangle segments. Origin = top center.
class_name Jar
extends StaticBody2D

const WIDTH := 220.0
const HEIGHT := 480.0
const THICK := 14.0
const DANGER_OFFSET := 60.0  # danger line distance below jar top

var points := PackedVector2Array()
var danger := 0.0  # 0..1 progress toward game over; drawn as a filling bar on the line

func _ready() -> void:
	var hw := WIDTH / 2.0
	var r := hw  # rounded bottom = half circle
	points.append(Vector2(-hw, 0))
	points.append(Vector2(-hw, HEIGHT - r))
	for i in range(1, 12):
		var a := PI - PI * i / 12.0
		points.append(Vector2(cos(a) * r, HEIGHT - r + sin(a) * r))
	points.append(Vector2(hw, HEIGHT - r))
	points.append(Vector2(hw, 0))
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var rect := RectangleShape2D.new()
		rect.size = Vector2(a.distance_to(b) + THICK, THICK)
		var col := CollisionShape2D.new()
		col.shape = rect
		col.position = (a + b) / 2.0
		col.rotation = (b - a).angle()
		add_child(col)

func danger_y() -> float:
	return global_position.y + DANGER_OFFSET

func set_danger(v: float) -> void:
	danger = v
	queue_redraw()

## Glass jar: soft inner tint, thick rim with a highlight stroke, and the danger line
## (dashed + warning icon; while an orb is too high, a bar fills toward game over).
func _draw() -> void:
	var inner := points.duplicate()
	draw_colored_polygon(inner, Color(1, 1, 1, 0.04))
	draw_polyline(points, Color(0, 0, 0, 0.25), 9.0, true)
	draw_polyline(points, Cosmetics.jar_color(), 5.0, true)
	var hl := PackedVector2Array([points[0] + Vector2(7, 10), points[1] + Vector2(7, 0)])
	draw_polyline(hl, Color(1, 1, 1, 0.22), 3.0, true)
	var y := DANGER_OFFSET
	var hw := WIDTH / 2 - 6
	var col := Design.DANGER if danger > 0.0 else Color(Design.DANGER, 0.75)
	draw_dashed_line(Vector2(-hw, y), Vector2(hw, y), col, 3.0 if danger > 0.0 else 2.0, 9.0)
	if danger > 0.0:
		draw_line(Vector2(-hw, y), Vector2(-hw + 2 * hw * danger, y), Design.DANGER, 6.0)
	Icons.draw(self, "warning", Vector2(-hw - 20, y), 18.0, col)
