## One configurable obstacle: "wall", "bumper", "rotator" or "breakable".
## Config keys: type, pos, size (rect types), radius (bumper), strength (bumper),
## speed (rotator, rad/s, negative = counter-clockwise), health (breakable), rotation.
## AnimatableBody2D is a StaticBody2D that can also be moved safely (needed by the rotator).
class_name Obstacle
extends AnimatableBody2D

signal broken

var kind := "wall"
var size := Vector2(80, 14)
var radius := 16.0
var strength := 450.0
var speed := 1.5
var health := 3
var max_health := 3
var hits := 0  # orb contacts so far
var _flash := 0.0:
	set(v):
		_flash = v
		queue_redraw()
var _shape := CollisionShape2D.new()

static func create(cfg: Dictionary) -> Obstacle:
	var o := Obstacle.new()
	o.kind = cfg.get("type", "wall")
	o.position = cfg.get("pos", Vector2.ZERO)
	o.rotation = cfg.get("rotation", 0.0)
	o.size = cfg.get("size", o.size)
	o.radius = cfg.get("radius", o.radius)
	o.strength = cfg.get("strength", o.strength)
	o.speed = cfg.get("speed", o.speed)
	o.health = cfg.get("health", o.health)
	o.max_health = o.health
	return o

func _ready() -> void:
	add_to_group("obstacles")
	if kind == "bumper":
		var c := CircleShape2D.new()
		c.radius = radius
		_shape.shape = c
	else:
		var r := RectangleShape2D.new()
		r.size = size
		_shape.shape = r
	add_child(_shape)
	sync_to_physics = kind == "rotator"
	set_physics_process(kind == "rotator")

func _physics_process(delta: float) -> void:
	rotation += speed * delta

## Called by Orb on contact.
func on_orb_hit(orb: Orb) -> void:
	hits += 1
	match kind:
		"bumper":
			var dir := (orb.global_position - global_position).normalized()
			orb.apply_central_impulse(dir * strength * orb.mass)
			_flash = 1.0
			create_tween().tween_property(self, "_flash", 0.0, 0.25)
			Audio.play("bumper")
		"breakable":
			if health <= 0:
				return
			health -= 1
			_flash = 1.0
			create_tween().tween_property(self, "_flash", 0.0, 0.15)
			if health == 0:
				_break()

func _break() -> void:
	_shape.set_deferred("disabled", true)  # can't change shapes inside a physics callback
	broken.emit()
	Audio.play("break")
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_property(self, "scale", Vector2(1.4, 1.4), 0.3)  # body has no active shape now
	tw.chain().tween_callback(queue_free)

func _draw() -> void:
	var c := Color(1, 1, 1).lerp(Color("#FFE66D"), _flash)
	match kind:
		"bumper":
			draw_circle(Vector2.ZERO, radius * (1.0 + 0.2 * _flash), Color("#FF5D8F"))
			draw_circle(Vector2.ZERO, radius * 0.5, c)
		"breakable":
			var base := Color("#C98B4B").lerp(Color("#6B3F1E"), 1.0 - float(health) / max_health)
			draw_rect(Rect2(-size / 2, size), base.lerp(c, _flash * 0.6))
			draw_rect(Rect2(-size / 2, size), Color(0, 0, 0, 0.4), false, 2)
		"rotator":
			draw_rect(Rect2(-size / 2, size), Color("#4DA8FF"))
			draw_circle(Vector2.ZERO, 4, Color.WHITE)
		_:
			draw_rect(Rect2(-size / 2, size), Color(1, 1, 1, 0.45))
