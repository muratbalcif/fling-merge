## A campaign level: challenge rules from the level config, plus stars and progression.
class_name CampaignMode
extends ChallengeMode

func _init(cfg: Dictionary) -> void:
	super(cfg, 1.0)  # level targets are already tuned per level
	id = "campaign"
	title = "%d. %s" % [cfg.index, L.t(cfg.name)]

func on_won() -> Dictionary:
	var stars := Objectives.stars(config.stars, stats())
	return Progress.complete_level(config.id, stars, GameState.score)
