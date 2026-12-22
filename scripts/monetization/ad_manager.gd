## Ad presentation + eligibility. Grants nothing itself: rewarded results go to the caller,
## which hands them to RewardManager. Never blocks gameplay: everything is async and optional.
class_name AdManager
extends Node

signal rewarded_finished(placement: String, earned: bool)
signal interstitial_finished
signal availability_changed

const RETRY_SECONDS := 30.0
const WATCHDOG_SECONDS := 90.0  # never leave the game waiting on a stuck ad

var provider: AdProvider
var consent: ConsentManager
var analytics: Analytics
var m: Node  # Monetization
var sdk_ready := false
var _loading := {}
var _showing := ""
var _placement := ""
var _earned := false
var _launch_ms := 0
var last_interstitial_ms := -1
var last_purchase_ms := -1
var levels_since_interstitial := 0
var _show_id := 0

func setup(p: AdProvider, c: ConsentManager, a: Analytics, owner_node: Node) -> void:
	if provider:
		provider.queue_free()
	provider = p
	consent = c
	analytics = a
	m = owner_node
	_launch_ms = Time.get_ticks_msec()
	sdk_ready = false
	_loading = {}
	_showing = ""
	add_child(p)
	p.initialized.connect(_on_initialized)
	p.ad_loaded.connect(_on_loaded)
	p.ad_load_failed.connect(_on_load_failed)
	p.ad_shown.connect(_on_shown)
	p.ad_failed_to_show.connect(_on_failed_to_show)
	p.ad_closed.connect(_on_closed)
	p.user_earned_reward.connect(_on_earned)

func start() -> void:
	if not MonetizationConfig.get_value("ads_enabled") or not consent.can_request_ads():
		return
	provider.initialize(consent.ad_options())

## Debug builds only: ad lifecycle lines in user://ad_debug.log (readable from the device).
static func _dbg(msg: String) -> void:
	if not OS.is_debug_build() or OS.has_feature("editor"):
		return
	var f := FileAccess.open("user://ad_debug.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://ad_debug.log") else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line("%s %s" % [Time.get_time_string_from_system(), msg])

func _on_initialized(ok: bool) -> void:
	_dbg("init ok=%s provider=%s" % [ok, provider.provider_name()])
	sdk_ready = ok
	if ok:
		preload_ads()
	availability_changed.emit()

func preload_ads() -> void:
	if MonetizationConfig.get_value("rewarded_ads_enabled"):
		_load("rewarded")
	if _interstitials_wanted():
		_load("interstitial")

## One request per format at a time.
func _load(format: String) -> void:
	if not sdk_ready or _loading.get(format, false) or provider.is_loaded(format):
		return
	var unit := MonetizationConfig.ad_unit(format)
	if unit == "" and provider.provider_name() != "mock":
		return  # no ad unit configured for this platform
	_loading[format] = true
	_dbg("load %s unit=%s" % [format, unit])
	provider.load_ad(format, unit)

func _on_loaded(format: String) -> void:
	_dbg("loaded " + format)
	_loading[format] = false
	availability_changed.emit()

func _on_load_failed(format: String, _error: String) -> void:
	_dbg("load_failed %s: %s" % [format, _error])
	_loading[format] = false
	availability_changed.emit()
	if is_inside_tree():  # no-fill / network: try again later, quietly
		get_tree().create_timer(RETRY_SECONDS, true, false, true).timeout.connect(_load.bind(format))

# --- Rewarded ----------------------------------------------------------------------------

func rewarded_available() -> bool:
	return sdk_ready and _showing == "" and MonetizationConfig.get_value("ads_enabled") \
			and MonetizationConfig.get_value("rewarded_ads_enabled") and consent.can_request_ads() \
			and provider.is_loaded("rewarded")

## Shows a rewarded ad; the result arrives as rewarded_finished(placement, earned).
## Returns false (and emits nothing) when no ad can be shown.
func show_rewarded(placement: String) -> bool:
	if not rewarded_available():
		return false
	_showing = "rewarded"
	_placement = placement
	_earned = false
	analytics.log_event("rewarded_ad_started", {"placement": placement})
	_start_watchdog("rewarded")
	provider.show_ad("rewarded")
	return true

func _on_earned(format: String) -> void:
	if format == "rewarded" and _showing == "rewarded" and not _earned:
		_earned = true  # duplicate callbacks are ignored here and again by the event id
		analytics.log_event("rewarded_ad_completed", {"placement": _placement})

# --- Interstitial -------------------------------------------------------------------------

func _interstitials_wanted() -> bool:
	return MonetizationConfig.get_value("ads_enabled") and MonetizationConfig.get_value("interstitial_ads_enabled") \
			and not m.has_remove_ads()

func note_level_completed() -> void:
	levels_since_interstitial += 1
	m.save_state()

func note_purchase() -> void:
	last_purchase_ms = Time.get_ticks_msec()

## All rules in one place. context_ok: the caller confirms no gameplay/modal is active.
func interstitial_allowed(context_ok := true) -> bool:
	var now := Time.get_ticks_msec()
	if not context_ok or not _interstitials_wanted() or not sdk_ready or _showing != "" or not consent.can_request_ads():
		return false
	if levels_since_interstitial < int(MonetizationConfig.get_value("interstitial_frequency_cap")):
		return false
	if now - _launch_ms < int(MonetizationConfig.get_value("launch_grace_seconds")) * 1000:
		return false
	if last_purchase_ms >= 0 and now - last_purchase_ms < int(MonetizationConfig.get_value("purchase_grace_seconds")) * 1000:
		return false
	if last_interstitial_ms >= 0 and now - last_interstitial_ms < int(MonetizationConfig.get_value("minimum_interstitial_interval")) * 1000:
		return false
	return provider.is_loaded("interstitial")

## Shows an interstitial at a natural break if every rule allows. Returns true if one started;
## then await interstitial_finished before continuing the flow.
func maybe_show_interstitial(placement: String, context_ok := true) -> bool:
	if not interstitial_allowed(context_ok):
		return false
	_showing = "interstitial"
	_placement = placement
	_start_watchdog("interstitial")
	provider.show_ad("interstitial")
	return true

# --- Shared callbacks ---------------------------------------------------------------------

func _on_shown(format: String) -> void:
	analytics.log_event("ad_impression", {"format": format, "placement": _placement})
	if format == "interstitial":
		last_interstitial_ms = Time.get_ticks_msec()
		levels_since_interstitial = 0
		analytics.log_event("interstitial_shown", {"placement": _placement})
		m.save_state()

func _on_failed_to_show(format: String, error: String) -> void:
	if format == "rewarded":
		analytics.log_event("rewarded_ad_failed", {"placement": _placement, "error": error})
	_finish(format)

func _on_closed(format: String) -> void:
	if format == "rewarded" and not _earned:
		analytics.log_event("rewarded_ad_failed", {"placement": _placement, "error": "closed_early"})
	_finish(format)

func _finish(format: String) -> void:
	if _showing != format:
		return  # late/duplicate close
	_showing = ""
	if format == "rewarded":
		rewarded_finished.emit(_placement, _earned)
		_earned = false
	else:
		interstitial_finished.emit()
	_load(format)
	availability_changed.emit()

func _start_watchdog(format: String) -> void:
	_show_id += 1
	var id := _show_id
	if is_inside_tree():
		get_tree().create_timer(WATCHDOG_SECONDS, true, false, true).timeout.connect(func():
			if _showing == format and _show_id == id:
				_finish(format))
