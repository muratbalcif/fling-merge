## A single orb. Detects same-level contacts and asks Main to merge.
class_name Orb
extends RigidBody2D

signal merge_requested(a: Orb, b: Orb)

var level := 1
var radius := 17.0
var merged := false   # set once; guards against double merges
var landed := false   # true after first contact (no longer in flight)
var danger_time := 0.0
var pop := 1.0:
	set(v):
		pop = v
		queue_redraw()

func setup(lvl: int) -> void:
	level = lvl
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
	physics_material_override = mat
	body_entered.connect(_on_body_entered)
	add_to_group("orbs")
	queue_redraw()

func _on_body_entered(body: Node) -> void:
	if freeze:
		return
	landed = true
	var other := body as Orb
	# Only the lower instance id emits, so each pair is requested once.
	if other and other.level == level and not merged and not other.merged \
			and not other.freeze and get_instance_id() < other.get_instance_id():
		merged = true
		other.merged = true
		merge_requested.emit(self, other)

func _physics_process(_delta: float) -> void:
	if global_position.y > 1200:  # missed the jar and fell off screen
		queue_free()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * pop)
	var data: Dictionary = OrbData.get_level(level)
	draw_circle(Vector2.ZERO, radius, data.color)
	draw_circle(Vector2(-radius * 0.38, -radius * 0.38), radius * 0.22, Color(1, 1, 1, 0.75))
	var eye := Color("#1B1446")
	draw_circle(Vector2(-radius * 0.3, radius * 0.05), radius * 0.1, eye)
	draw_circle(Vector2(radius * 0.3, radius * 0.05), radius * 0.1, eye)
	if level == OrbData.MAX_LEVEL:
		var y := -radius * 0.55
		var w := radius * 0.45
		draw_colored_polygon(PackedVector2Array([
			Vector2(-w, y), Vector2(-w, y - 16), Vector2(-w * 0.5, y - 8),
			Vector2(0, y - 20), Vector2(w * 0.5, y - 8), Vector2(w, y - 16), Vector2(w, y),
		]), Color("#FFF4B0"))
