## Test double: records what would be scheduled and lets tests answer permission requests.
class_name MockNotificationProvider
extends NotificationProvider

var granted := false
var answer := true            # what the "OS dialog" answers
var scheduled := {}           # id -> {title, body, delay}
var requests := 0
var settings_opened := 0

func is_available() -> bool:
	return true

func has_permission() -> bool:
	return granted

func request_permission() -> void:
	requests += 1
	granted = answer
	permission_result.emit.call_deferred(answer)

func schedule(id: int, title: String, body: String, delay_s: int) -> bool:
	if not granted:
		return false
	scheduled[id] = {"title": title, "body": body, "delay": delay_s}
	return true

func cancel(id: int) -> void:
	scheduled.erase(id)

func open_settings() -> void:
	settings_opened += 1
