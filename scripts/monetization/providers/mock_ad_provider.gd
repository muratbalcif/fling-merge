## Mock ads for the editor, debug builds and tests. Behavior is scriptable:
## fail init, no fill, user closes early, or a duplicate reward callback.
class_name MockAdProvider
extends AdProvider

var init_ok := true
var fill := true              # false = no-fill on load
var complete := true          # false = user closes a rewarded ad before the reward
var duplicate_reward := false # SDK bug simulation: reward callback fires twice
var instant := false          # tests: emit synchronously-deferred instead of timed
var _loaded := {}
var shows := 0

func provider_name() -> String:
	return "mock"

func initialize(_options: Dictionary) -> void:
	initialized.emit.call_deferred(init_ok)

func load_ad(format: String, _unit_id: String) -> void:
	if fill:
		_loaded[format] = true
		ad_loaded.emit.call_deferred(format)
	else:
		ad_load_failed.emit.call_deferred(format, "no_fill")

func is_loaded(format: String) -> bool:
	return _loaded.get(format, false)

func show_ad(format: String) -> void:
	if not is_loaded(format):
		ad_failed_to_show.emit.call_deferred(format, "not_loaded")
		return
	_loaded[format] = false  # one show per load, like real SDKs
	shows += 1
	ad_shown.emit.call_deferred(format)
	if format == "rewarded" and complete:
		user_earned_reward.emit.call_deferred(format)
		if duplicate_reward:
			user_earned_reward.emit.call_deferred(format)
	ad_closed.emit.call_deferred(format)
