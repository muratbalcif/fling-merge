## Ad consent state. The game may be played by children (config child_directed), so ads are
## always requested as non-personalized, child-directed, max rating G, and ATT is never shown.
## Real consent collection (Google UMP) needs a native plugin; without one, release builds
## do not request ads at all (can_request_ads() is false). Test mode treats consent as not required.
class_name ConsentManager
extends RefCounted

signal changed

const UNKNOWN := "unknown"
const OBTAINED := "obtained"
const NOT_REQUIRED := "not_required"
const DECLINED := "declined"

var state := UNKNOWN
var personalized_choice := false  # user's choice; ignored when child_directed
var ump_available := false        # set by a native UMP bridge when one is installed

func child_directed() -> bool:
	return MonetizationConfig.get_value("child_directed") == true

## Personalized ads only for non-child audiences with consent.
func personalized() -> bool:
	return not child_directed() and state == OBTAINED and personalized_choice

## Runs the consent flow. Without a UMP bridge only test mode may proceed.
func request() -> void:
	if ump_available:
		return  # the native bridge sets state and emits changed
	state = NOT_REQUIRED if MonetizationConfig.is_test_mode() else UNKNOWN
	changed.emit()

## Declined still allows limited, non-personalized ads where regulations allow.
func can_request_ads() -> bool:
	return state in [OBTAINED, NOT_REQUIRED, DECLINED]

func set_personalized(on: bool) -> void:
	personalized_choice = on and not child_directed()
	changed.emit()

func ad_options() -> Dictionary:
	return {"child_directed": child_directed(), "personalized": personalized(),
			"max_rating": MonetizationConfig.get_value("max_ad_content_rating"),
			"test_mode": MonetizationConfig.is_test_mode()}

func to_dict() -> Dictionary:
	return {"state": state, "personalized": personalized_choice}

func from_dict(d: Dictionary) -> void:
	var s: Variant = d.get("state", UNKNOWN)
	state = s if s in [UNKNOWN, OBTAINED, NOT_REQUIRED, DECLINED] else UNKNOWN
	personalized_choice = d.get("personalized", false) == true and not child_directed()
