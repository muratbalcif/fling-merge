## Vector icons drawn with CanvasItem primitives (no image files, crisp at any size).
## Shape carries the meaning, so icons stay readable without relying on color.
class_name Icons

static func draw(ci: CanvasItem, name: String, c: Vector2, s: float, col: Color) -> void:
	var w := maxf(2.0, s * 0.12)
	match name:
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.3, -s * 0.35), Vector2(s * 0.2, s * 0.7)), col)
			ci.draw_rect(Rect2(c + Vector2(s * 0.1, -s * 0.35), Vector2(s * 0.2, s * 0.7)), col)
		"play":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.25, -s * 0.38),
					c + Vector2(s * 0.38, 0), c + Vector2(-s * 0.25, s * 0.38)]), col)
		"home":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.42, -s * 0.02),
					c + Vector2(0, -s * 0.42), c + Vector2(s * 0.42, -s * 0.02)]), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.3, -s * 0.05), Vector2(s * 0.6, s * 0.42)), col)
		"map":
			var pts := PackedVector2Array([c + Vector2(-s * 0.42, -s * 0.3), c + Vector2(-s * 0.14, -s * 0.4),
					c + Vector2(s * 0.14, -s * 0.3), c + Vector2(s * 0.42, -s * 0.4), c + Vector2(s * 0.42, s * 0.3),
					c + Vector2(s * 0.14, s * 0.4), c + Vector2(-s * 0.14, s * 0.3), c + Vector2(-s * 0.42, s * 0.4)])
			ci.draw_colored_polygon(pts, col)
			ci.draw_line(c + Vector2(-s * 0.14, -s * 0.4), c + Vector2(-s * 0.14, s * 0.3), Color(0, 0, 0, 0.3), w * 0.5)
			ci.draw_line(c + Vector2(s * 0.14, -s * 0.3), c + Vector2(s * 0.14, s * 0.4), Color(0, 0, 0, 0.3), w * 0.5)
		"replay":
			ci.draw_arc(c, s * 0.32, -PI * 0.35, PI * 1.45, 24, col, w)
			_arrowhead(ci, c + Vector2(cos(-PI * 0.35), sin(-PI * 0.35)) * s * 0.32, Vector2(0.4, 1).normalized(), s * 0.22, col)
		"undo":
			ci.draw_arc(c + Vector2(s * 0.05, s * 0.08), s * 0.28, -PI * 0.9, PI * 0.5, 20, col, w)
			_arrowhead(ci, c + Vector2(s * 0.05, s * 0.08) + Vector2(cos(-PI * 0.9), sin(-PI * 0.9)) * s * 0.28,
					Vector2(0.3, 1).normalized(), s * 0.22, col)
		"next":
			ci.draw_line(c + Vector2(-s * 0.32, 0), c + Vector2(s * 0.2, 0), col, w * 1.2)
			_arrowhead(ci, c + Vector2(s * 0.38, 0), Vector2.RIGHT, s * 0.3, col)
		"back":
			ci.draw_polyline(PackedVector2Array([c + Vector2(s * 0.12, -s * 0.3), c + Vector2(-s * 0.15, 0),
					c + Vector2(s * 0.12, s * 0.3)]), col, w * 1.2, true)
		"close":
			ci.draw_line(c + Vector2(-s, -s) * 0.28, c + Vector2(s, s) * 0.28, col, w * 1.2, true)
			ci.draw_line(c + Vector2(s, -s) * 0.28, c + Vector2(-s, s) * 0.28, col, w * 1.2, true)
		"bomb":
			ci.draw_circle(c + Vector2(-s * 0.04, s * 0.08), s * 0.3, col)
			ci.draw_line(c + Vector2(s * 0.12, -s * 0.16), c + Vector2(s * 0.28, -s * 0.34), col, w)
			ci.draw_circle(c + Vector2(s * 0.32, -s * 0.38), s * 0.08, Design.GOLD)
		"slow":
			ci.draw_arc(c, s * 0.36, 0, TAU, 28, col, w)
			ci.draw_line(c, c + Vector2(0, -s * 0.22), col, w)
			ci.draw_line(c, c + Vector2(s * 0.16, s * 0.06), col, w)
		"shuffle":
			ci.draw_line(c + Vector2(-s * 0.36, s * 0.22), c + Vector2(s * 0.2, -s * 0.22), col, w)
			ci.draw_line(c + Vector2(-s * 0.36, -s * 0.22), c + Vector2(s * 0.2, s * 0.22), col, w)
			_arrowhead(ci, c + Vector2(s * 0.36, -s * 0.22), Vector2.RIGHT, s * 0.2, col)
			_arrowhead(ci, c + Vector2(s * 0.36, s * 0.22), Vector2.RIGHT, s * 0.2, col)
		"settings":
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * s * 0.2, c + Vector2(cos(a), sin(a)) * s * 0.42, col, w * 1.3)
			ci.draw_circle(c, s * 0.28, col)
			ci.draw_circle(c, s * 0.1, Design.OUTLINE)
		"trophy":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.38), c + Vector2(s * 0.3, -s * 0.38),
					c + Vector2(s * 0.22, s * 0.02), c + Vector2(0, s * 0.12), c + Vector2(-s * 0.22, s * 0.02)]), col)
			ci.draw_arc(c + Vector2(-s * 0.3, -s * 0.2), s * 0.12, PI * 0.5, PI * 1.5, 10, col, w * 0.7)
			ci.draw_arc(c + Vector2(s * 0.3, -s * 0.2), s * 0.12, -PI * 0.5, PI * 0.5, 10, col, w * 0.7)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.05, s * 0.1), Vector2(s * 0.1, s * 0.16)), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.22, s * 0.26), Vector2(s * 0.44, s * 0.12)), col)
		"mission":
			ci.draw_rect(Rect2(c - Vector2(s * 0.32, s * 0.4), Vector2(s * 0.64, s * 0.8)), col, false, w)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s * 0.16, 0), c + Vector2(-s * 0.04, s * 0.14),
					c + Vector2(s * 0.18, -s * 0.14)]), col, w, true)
		"palette":
			ci.draw_circle(c, s * 0.38, col)
			for p in [Vector2(-0.15, -0.15), Vector2(0.14, -0.18), Vector2(0.2, 0.1)]:
				ci.draw_circle(c + p * s, s * 0.08, Design.OUTLINE)
		"profile":
			ci.draw_circle(c + Vector2(0, -s * 0.14), s * 0.18, col)
			ci.draw_colored_polygon(_arc_poly(c + Vector2(0, s * 0.38), s * 0.34, PI, TAU), col)
		"gift":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.34, -s * 0.12), Vector2(s * 0.68, s * 0.48)), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.38, -s * 0.24), Vector2(s * 0.76, s * 0.14)), col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.05, -s * 0.24), Vector2(s * 0.1, s * 0.6)), Design.PRIMARY)
		"lock":
			ci.draw_arc(c + Vector2(0, -s * 0.08), s * 0.17, PI, TAU, 14, col, w)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.26, -s * 0.08), Vector2(s * 0.52, s * 0.4)), col)
		"star":
			ci.draw_colored_polygon(star_points(c, s * 0.48, s * 0.2), col)
		"star_empty":
			var p := star_points(c, s * 0.46, s * 0.19)
			p.append(p[0])
			ci.draw_polyline(p, col, maxf(1.5, s * 0.07), true)
		"coin":
			ci.draw_circle(c, s * 0.42, Design.GOLD.darkened(0.2))
			ci.draw_circle(c + Vector2(0, -s * 0.03), s * 0.38, Design.GOLD)
			ci.draw_arc(c + Vector2(0, -s * 0.03), s * 0.24, 0, TAU, 20, Design.GOLD.darkened(0.25), maxf(1.5, s * 0.07))
		"warning":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.4), c + Vector2(s * 0.42, s * 0.34),
					c + Vector2(-s * 0.42, s * 0.34)]), col)
			ci.draw_line(c + Vector2(0, -s * 0.14), c + Vector2(0, s * 0.12), Design.OUTLINE, w)
			ci.draw_circle(c + Vector2(0, s * 0.22), w * 0.6, Design.OUTLINE)
		"modes":
			for i in 4:
				var o := Vector2((i % 2) * 2 - 1, (i / 2) * 2 - 1) * s * 0.19
				ci.draw_circle(c + o, s * 0.16, col)

static func star_points(c: Vector2, r_out: float, r_in: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 10:
		var a := -PI / 2 + PI * i / 5.0
		p.append(c + Vector2(cos(a), sin(a)) * (r_out if i % 2 == 0 else r_in))
	return p

static func _arrowhead(ci: CanvasItem, tip: Vector2, dir: Vector2, s: float, col: Color) -> void:
	var n := dir.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([tip, tip - dir * s + n * s * 0.6, tip - dir * s - n * s * 0.6]), col)

static func _arc_poly(c: Vector2, r: float, a0: float, a1: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 13:
		var a := lerpf(a0, a1, i / 12.0)
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p
