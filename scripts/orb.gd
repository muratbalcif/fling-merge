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
var radius := 17.0
var merged := false   # set once; guards against double merges / double detonation
var landed := false   # true after first contact (no longer in flight)
var danger_time := 0.0
var _trail := PackedVector2Array()  # cosmetic flight trail (global positions)
var _trail_on := false
var pop := 1.0:
	set(v):
		pop = v
		queue_redraw()

func setup(lvl: int, k := "") -> void:
	level = clampi(lvl, 1, OrbData.MAX_LEVEL)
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
	queue_redraw()

## Merge rules: equal standard levels, or a rainbow with any non-bomb, non-rainbow orb.
static func can_merge(a: Orb, b: Orb) -> bool:
	if a.merged or b.merged or a.freeze or b.freeze:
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
		queue_redraw()
	elif not _trail.is_empty():
		_trail.clear()
		queue_redraw()

func _draw() -> void:
	for i in _trail.size():
		draw_circle(to_local(_trail[i]), radius * 0.4 * i / _trail.size(), Color(1, 1, 0.8, 0.35))
	draw_orb(self, Vector2.ZERO, radius * pop, level, kind)

## Shared by orbs and the NEXT preview.
static func draw_orb(ci: CanvasItem, at: Vector2, r: float, lvl: int, k: String) -> void:
	var color: Color = Cosmetics.orb_color(OrbData.get_level(lvl).color)
	match k:
		"bomb":
			color = Color("#2E2A3F")
		"rainbow":
			color = Color("#FFFFFF")
	ci.draw_circle(at, r, color)
	match k:
		"bomb":
			ci.draw_line(at + Vector2(r * 0.3, -r * 0.8), at + Vector2(r * 0.6, -r * 1.2), Color("#C8A165"), 3)
			ci.draw_circle(at + Vector2(r * 0.6, -r * 1.25), 4, Color("#FF7A2F"))
		"rainbow":
			var cols := [Color("#FF5D8F"), Color("#FF9A3C"), Color("#FFD23F"), Color("#3EE6C1"), Color("#4DA8FF"), Color("#A779FF")]
			for i in cols.size():
				ci.draw_arc(at, r * 0.82, TAU * i / 6.0, TAU * (i + 1) / 6.0, 8, cols[i], r * 0.3)
		"heavy":
			ci.draw_arc(at, r - 3, 0, TAU, 32, Color("#2A2550"), 6)
		"bonus":
			ci.draw_arc(at, r + 3, 0, TAU, 32, Color("#FFE66D"), 3)
	ci.draw_circle(at + Vector2(-r * 0.38, -r * 0.38), r * 0.22, Color(1, 1, 1, 0.75))
	var eye := Color("#1B1446") if k != "bomb" else Color("#FF7A2F")
	ci.draw_circle(at + Vector2(-r * 0.3, r * 0.05), r * 0.1, eye)
	ci.draw_circle(at + Vector2(r * 0.3, r * 0.05), r * 0.1, eye)
	if k == "bonus":
		ci.draw_string(ThemeDB.fallback_font, at + Vector2(-5, r * 0.75), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r * 0.6), Color("#7A5A00"))
	if lvl == OrbData.MAX_LEVEL and k == "":
		var y := -r * 0.55
		var w := r * 0.45
		ci.draw_colored_polygon(PackedVector2Array([
			at + Vector2(-w, y), at + Vector2(-w, y - 16), at + Vector2(-w * 0.5, y - 8),
			at + Vector2(0, y - 20), at + Vector2(w * 0.5, y - 8), at + Vector2(w, y - 16), at + Vector2(w, y),
		]), Color("#FFF4B0"))
