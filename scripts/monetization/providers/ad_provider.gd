## Ad provider interface. Formats: "rewarded", "interstitial".
## Providers only present ads and report SDK callbacks; they never grant rewards.
class_name AdProvider
extends Node

signal initialized(ok: bool)
signal ad_loaded(format: String)
signal ad_load_failed(format: String, error: String)
signal ad_shown(format: String)
signal ad_failed_to_show(format: String, error: String)
signal ad_closed(format: String)
## Rewarded only: the SDK confirmed the user earned the reward.
signal user_earned_reward(format: String)

func provider_name() -> String:
	return "none"

## options: {child_directed, personalized, max_rating, test_mode}
func initialize(_options: Dictionary) -> void:
	initialized.emit.call_deferred(false)

func load_ad(format: String, _unit_id: String) -> void:
	ad_load_failed.emit.call_deferred(format, "unavailable")

func is_loaded(_format: String) -> bool:
	return false

func show_ad(format: String) -> void:
	ad_failed_to_show.emit.call_deferred(format, "unavailable")
