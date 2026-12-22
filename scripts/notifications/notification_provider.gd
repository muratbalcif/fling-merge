## Platform layer behind NotificationManager. This base class is the NoOp provider used in
## the editor, on desktop and wherever the native plugin is missing: nothing is shown.
class_name NotificationProvider
extends Node

signal permission_result(granted: bool)
signal opened(notification_id: int)

func is_available() -> bool:
	return false

func has_permission() -> bool:
	return false

## Shows the OS permission dialog; permission_result follows.
func request_permission() -> void:
	permission_result.emit.call_deferred(false)

## delay_s: seconds from now. Returns true when the OS accepted the notification.
func schedule(_id: int, _title: String, _body: String, _delay_s: int) -> bool:
	return false

func cancel(_id: int) -> void:
	pass

## Id of the notification that launched the app (cold start), or -1.
func launch_notification_id() -> int:
	return -1

func open_settings() -> void:
	pass
