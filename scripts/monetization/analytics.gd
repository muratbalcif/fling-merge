## Privacy-conscious analytics: event name + a few whitelisted, non-identifying parameters.
## No SDK: events go to an in-memory buffer (mock provider / debugging). Off by default
## (config analytics_enabled). Never logs ad IDs, device IDs, receipts or payment data.
class_name Analytics
extends RefCounted

const EVENTS := ["ad_impression", "rewarded_ad_started", "rewarded_ad_completed", "rewarded_ad_failed",
		"interstitial_shown", "purchase_started", "purchase_completed", "purchase_failed",
		"purchase_restored", "remove_ads_activated", "premium_theme_unlocked"]
const ALLOWED_PARAMS := ["placement", "format", "product_id", "state", "error", "count", "theme"]
const BUFFER := 200

var enabled := false
var events: Array = []  # [{name, params}] (the mock provider)

func log_event(name: String, params := {}) -> void:
	if not enabled or name not in EVENTS:
		return
	var clean := {}
	for k in params:
		if k in ALLOWED_PARAMS:
			clean[k] = str(params[k]).left(48)
	events.append({"name": name, "params": clean})
	if events.size() > BUFFER:
		events = events.slice(-BUFFER)
