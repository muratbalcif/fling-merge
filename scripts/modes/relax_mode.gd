## No pressure: no danger line, no timer. Score still counts.
class_name RelaxMode
extends GameMode

func _init() -> void:
	id = "relax"
	title = "Relax"
	danger_line = false
	allow_specials = true
