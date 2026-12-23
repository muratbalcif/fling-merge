## Turns confirmed ad rewards and verified purchases into in-game items. Every grant goes through
## Progress.grant (once per event id), so redelivered callbacks/transactions never double-grant.
class_name RewardManager
extends RefCounted

## Rewarded ads: event ids are unique per offer (e.g. "ad_double:<completion>").
static func grant_ad_reward(event_id: String, reward: Dictionary) -> bool:
	return Progress.grant(event_id, reward)

## Verified purchase: becomes an entitlement (idempotent). Returns false if nothing new was granted.
static func grant_product(m: Node, product_id: String) -> bool:
	if MonetizationConfig.product(product_id).is_empty():
		return false
	return m.add_entitlement(product_id)
