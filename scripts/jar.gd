## Open-top jar built from thick rectangle segments. Origin = top center.
class_name Jar
extends StaticBody2D

const WIDTH := 220.0
const HEIGHT := 480.0
const THICK := 14.0
const DANGER_OFFSET := 60.0  # danger line distance below jar top

var points := PackedVector2Array()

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

func _draw() -> void:
	draw_polyline(points, Cosmetics.jar_color(), 4.0, true)
	draw_dashed_line(Vector2(-WIDTH / 2, DANGER_OFFSET), Vector2(WIDTH / 2, DANGER_OFFSET),
			Color("#FF4D4D"), 2.0, 8.0)
