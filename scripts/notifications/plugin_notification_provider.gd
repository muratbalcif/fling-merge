## Android + iOS local notifications via the Godot Notification Scheduler plugin v6.0
## (addons/NotificationSchedulerPlugin; API checked against its NotificationScheduler.gd).
## Its wrapper returns OK even when the native singleton is missing, so availability is
## checked here instead of trusting those results.
class_name PluginNotificationProvider
extends NotificationProvider

const CHANNEL_ID := "reminders"

var _ns: NotificationScheduler

static func native_present() -> bool:
	return Engine.has_singleton(NotificationScheduler.PLUGIN_SINGLETON_NAME)

func _ready() -> void:
	_ns = NotificationScheduler.new()
	add_child(_ns)
	_ns.post_notifications_permission_granted.connect(func(_p): permission_result.emit(true))
	_ns.post_notifications_permission_denied.connect(func(_p): permission_result.emit(false))
	_ns.notification_opened.connect(func(d: NotificationData): opened.emit(d.get_id()))
	_ns.initialize()
	if OS.get_name() != "Android":
		return
	# Android 8+ shows nothing without a channel (ERR_ALREADY_EXISTS on later launches is fine).
	_ns.create_notification_channel(NotificationChannel.new()
			.set_id(CHANNEL_ID)
			.set_name("Reminders")
			.set_description("Daily missions and comeback reminders")
			.set_importance(NotificationChannel.Importance.DEFAULT))

func is_available() -> bool:
	return native_present()

func has_permission() -> bool:
	return _ns.has_post_notifications_permission()

func request_permission() -> void:
	_ns.request_post_notifications_permission()

func schedule(id: int, title: String, body: String, delay_s: int) -> bool:
	var data := NotificationData.new() \
			.set_id(id) \
			.set_channel_id(CHANNEL_ID) \
			.set_title(title) \
			.set_content(body) \
			.set_small_icon_name(NotificationScheduler.DEFAULT_ICON_NAME) \
			.set_delay(maxi(delay_s, 1))
	return _ns.schedule(data) == OK

func cancel(id: int) -> void:
	_ns.cancel(id)

func launch_notification_id() -> int:
	return _ns.get_notification_id(-1)

func open_settings() -> void:
	_ns.open_app_info_settings()
