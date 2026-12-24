## A single orb (standard or special). Detects contacts and asks Main to merge or detonate.
class_name Orb
extends RigidBody2D

signal merge_requested(a: Orb, b: Orb)
signal detonated(orb: Orb)

## Orbs that miss the jar and leave the play area are freed.
const KILL_RECT := Rect2(-300, -2000, 990, 3200)
const HIT_SOUND_SPEED := 160.0

var level := 1
var kind := ""        # "" = standard, else a key of OrbData.SPECIALS
var theme := Themes.DEFAULT  # visual theme; only same-theme objects merge
var radius := 17.0
var merged := false   # set once; guards against double merges / double detonation
var landed := false   # true after first contact (no longer in flight)
var danger_time := 0.0
var _trail := PackedVector2Array()  # cosmetic flight trail (global positions)
var _trail_on := false
var _visual := Node2D.new()  # drawn upright on top of the rolling body (visual only)
var _last_bump := 0
var pop := 1.0:  # draw-only scale for spawn/merge/bump animations
	set(v):
		pop = v
		_visual.queue_redraw()

func setup(lvl: int, k := "", t := "") -> void:
	level = clampi(lvl, 1, OrbData.MAX_LEVEL)
	theme = t if Themes.is_valid(t) else GameState.theme_id
	kind = k if OrbData.SPECIALS.has(k) else ""
	radius = OrbData.get_level(level).radius
	var shape := CircleShape2D.new()
	shape.radius = radius
	var col := CollisionShape2D.new()
	col.shape = shape
	add_child(col)
	mass = radius / 17.0
	contact_monitor = true
	max_contacts_reported = 6
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 0.0  # so the trajectory preview matches real flight
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	var mat := PhysicsMaterial.new()
	mat.bounce = 0.15
	mat.friction = 0.4
	if kind == "heavy":
		mass *= OrbData.SPECIALS.heavy.mass_mult
		mat.bounce = 0.02
		mat.friction = 0.9
	physics_material_override = mat
	body_entered.connect(_on_body_entered)
	add_to_group("orbs")
	_trail_on = Cosmetics.has_trail()
	_visual.draw.connect(_draw_visual)
	add_child(_visual)

## Merge rules: same theme, and equal levels or a rainbow with any non-bomb, non-rainbow orb.
static func can_merge(a: Orb, b: Orb) -> bool:
	if a.merged or b.merged or a.freeze or b.freeze or a.theme != b.theme:
		return false
	if a.kind == "bomb" or b.kind == "bomb":
		return false
	var ra := a.kind == "rainbow"
	var rb := b.kind == "rainbow"
	if ra and rb:
		return false
	return ra or rb or a.level == b.level

func _on_body_entered(body: Node) -> void:
	if freeze or merged:
		return
	landed = true
	if body.has_method("on_orb_hit"):
		body.on_orb_hit(self)
	if linear_velocity.length() > HIT_SOUND_SPEED:
		Audio.play("collide")
		_bump()
	if kind == "bomb":
		merged = true
		detonated.emit(self)
		return
	var other := body as Orb
	if other == null or other.is_queued_for_deletion():
		return
	# Only the lower instance id emits, so each pair is requested once.
	if can_merge(self, other) and get_instance_id() < other.get_instance_id():
		merged = true
		other.merged = true
		merge_requested.emit(self, other)

func _physics_process(_delta: float) -> void:
	if not KILL_RECT.has_point(global_position):
		queue_free()
	elif _trail_on and not freeze and not landed:
		_trail.append(global_position)
		if _trail.size() > 12:
			_trail.remove_at(0)
		_visual.queue_redraw()
	elif not _trail.is_empty():
		_trail.clear()
		_visual.queue_redraw()

# Counter-rotate the visual so lighting and the level number stay upright.
# Only a transform change: no redraw, no effect on physics.
func _process(_delta: float) -> void:
	_visual.global_rotation = 0.0

## Small squash on a hard hit (throttled; skipped with Reduced Motion).
func _bump() -> void:
	var now := Time.get_ticks_msec()
	if GameState.reduced_motion or now - _last_bump < 150:
		return
	_last_bump = now
	var tw := create_tween()
	tw.tween_property(self, "pop", 0.9, 0.05)
	tw.tween_property(self, "pop", 1.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _draw_visual() -> void:
	for i in _trail.size():
		_visual.draw_circle(_visual.to_local(_trail[i]), radius * 0.45 * i / _trail.size(),
				Color(1, 0.95, 0.7, 0.4 * i / _trail.size()))
	draw_orb(_visual, Vector2.ZERO, radius * pop, level, kind, theme)

## Shared by orbs, the NEXT preview, menus and onboarding.
## Look: soft drop shadow, darker rim, layered body shading lit from the top-left,
## glossy highlight, rim light, and the level number (so levels never rely on color alone).
## Higher levels get a halo; level 7 a crown and sparkles.
## Resets the canvas transform, so pass the place and tilt as at/rot. rot tilts only a theme's
## picture: shadow, shading and number stay upright.
static func draw_orb(ci: CanvasItem, at: Vector2, r: float, lvl: int, k: String, theme := Themes.DEFAULT, rot := 0.0) -> void:
	if theme != Themes.DEFAULT and k != "bomb" and Themes.texture(theme, lvl):
		_draw_object(ci, at, r, lvl, k, theme, rot)
		return
	var color: Color = Cosmetics.orb_color(OrbData.get_level(lvl).color)
	match k:
		"bomb":
			color = Color("#34304A")
		"rainbow":
			color = Color("#F4F0FF")
		"heavy":
			color = color.darkened(0.25)
	if lvl >= 5 and k == "":
		ci.draw_circle(at, r * (1.1 + 0.04 * (lvl - 5)), Color(color, 0.18))  # halo
	ci.draw_circle(at + Vector2(0, r * 0.12), r, Color(0, 0, 0, 0.22))  # drop shadow
	ci.draw_circle(at, r, color.darkened(0.3))  # rim
	for i in 5:  # body shading, light from the top-left
		var t := i / 4.0
		ci.draw_circle(at + Vector2(-r, -r) * 0.06 * t, r * (0.94 - 0.16 * t), color.lerp(color.lightened(0.35), t * 0.8))
	match k:
		"rainbow":
			var cols := [Color("#FF5D8F"), Color("#FF9A3C"), Color("#FFD23F"), Color("#3EE6C1"), Color("#4DA8FF"), Color("#A779FF")]
			for i in cols.size():
				ci.draw_arc(at, r * 0.74, TAU * i / 6.0, TAU * (i + 1) / 6.0, 8, cols[i], r * 0.26)
		"heavy":
			ci.draw_arc(at, r * 0.86, 0, TAU, 32, Color("#1B1446", 0.7), r * 0.14)
		"bonus":
			ci.draw_arc(at, r + 2, 0, TAU, 32, Design.GOLD, 3)
		"bomb":
			ci.draw_line(at + Vector2(r * 0.3, -r * 0.8), at + Vector2(r * 0.6, -r * 1.2), Color("#C8A165"), maxf(2.0, r * 0.12))
			ci.draw_circle(at + Vector2(r * 0.6, -r * 1.25), maxf(3.0, r * 0.16), Color("#FF7A2F"))
			ci.draw_circle(at + Vector2(r * 0.6, -r * 1.25), maxf(1.5, r * 0.07), Design.GOLD)
	# Gloss: a soft ellipse plus a crisp dot.
	ci.draw_set_transform(at + Vector2(-r * 0.3, -r * 0.45), -0.5, Vector2(1.0, 0.55))
	ci.draw_circle(Vector2.ZERO, r * 0.36, Color(1, 1, 1, 0.42))
	ci.draw_set_transform(Vector2.ZERO)
	ci.draw_circle(at + Vector2(-r * 0.42, -r * 0.42), r * 0.1, Color(1, 1, 1, 0.9))
	ci.draw_arc(at, r * 0.86, PI * 0.15, PI * 0.85, 16, Color(1, 1, 1, 0.18), r * 0.08)  # rim light
	# Center mark: level number, or the special's symbol.
	var mark := str(lvl)
	match k:
		"bomb": mark = "!"
		"rainbow": mark = "?"
		"bonus": mark = "$"
		"heavy": mark = str(lvl)
	var fs := int(maxf(10.0, r * 0.85))
	var f := Design.bold_font()
	var pos := at + Vector2(-r, fs * 0.36)
	ci.draw_string_outline(f, pos, mark, HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, maxi(2, fs / 6), color.darkened(0.55))
	ci.draw_string(f, pos, mark, HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, Color.WHITE)
	if lvl == OrbData.MAX_LEVEL and k == "":
		var y := -r * 0.78
		var w := r * 0.42
		var crown := PackedVector2Array([
			at + Vector2(-w, y), at + Vector2(-w * 1.1, y - r * 0.32), at + Vector2(-w * 0.5, y - r * 0.14),
			at + Vector2(0, y - r * 0.4), at + Vector2(w * 0.5, y - r * 0.14), at + Vector2(w * 1.1, y - r * 0.32), at + Vector2(w, y)])
		ci.draw_colored_polygon(crown, Color("#FFE680"))
		ci.draw_polyline(crown, Color("#C98A00"), 2.0, true)
		for p in [Vector2(-0.95, -0.2), Vector2(0.9, 0.35), Vector2(0.55, -0.85)]:
			ci.draw_colored_polygon(Icons.star_points(at + p * r, r * 0.13, r * 0.05), Color(1, 1, 1, 0.9))

## Themed object: sprite with soft shadow, a halo for high levels, the special's marker, and a
## small level badge (levels never rely on the picture alone).
static func _draw_object(ci: CanvasItem, at: Vector2, r: float, lvl: int, k: String, theme: String, rot: float) -> void:
	var def := Themes.object(theme, lvl)
	var color: Color = def.color
	if lvl >= 5:
		ci.draw_circle(at, r * (1.12 + 0.04 * (lvl - 5)), Color(color, 0.2))
	ci.draw_set_transform(at + Vector2(0, r * 0.88), 0, Vector2(1, 0.3))
	ci.draw_circle(Vector2.ZERO, r * 0.8, Color(0, 0, 0, 0.22))
	var s: float = r * 2.0 * def.scale
	var tint := Color(0.75, 0.75, 0.8) if k == "heavy" else Color.WHITE
	ci.draw_set_transform(at, rot)
	ci.draw_texture_rect(Themes.texture(theme, lvl), Rect2(-Vector2(s, s) / 2.0, Vector2(s, s)), false, tint)
	ci.draw_set_transform(Vector2.ZERO)
	match k:
		"rainbow":
			var cols := [Color("#FF5D8F"), Color("#FF9A3C"), Color("#FFD23F"), Color("#3EE6C1"), Color("#4DA8FF"), Color("#A779FF")]
			for i in cols.size():
				ci.draw_arc(at, r * 1.02, TAU * i / 6.0, TAU * (i + 1) / 6.0, 8, cols[i], maxf(3.0, r * 0.14))
		"heavy":
			ci.draw_arc(at, r * 1.0, 0, TAU, 32, Color("#1B1446", 0.8), maxf(3.0, r * 0.12))
		"bonus":
			ci.draw_arc(at, r + 2, 0, TAU, 32, Design.GOLD, 3)
	var br := maxf(7.0, r * 0.26)
	var bp := at + Vector2(r * 0.72, r * 0.72)
	ci.draw_circle(bp, br + 1.5, Color("#1E0F5C"))
	ci.draw_circle(bp, br, Design.GOLD if k == "bonus" else Color.WHITE)
	var fs := int(br * 1.5)
	var mark := "?" if k == "rainbow" else ("$" if k == "bonus" else str(lvl))
	ci.draw_string(Design.bold_font(), bp + Vector2(-br, fs * 0.36), mark, HORIZONTAL_ALIGNMENT_CENTER, br * 2, fs, Color("#1E0F5C"))
