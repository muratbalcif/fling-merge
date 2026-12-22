## Store provider interface (Google Play Billing / StoreKit / mock).
## Transactions are dictionaries:
##   {id, product_id, state: "purchased"|"pending"|"cancelled"|"failed", verified: bool, error: String}
## Providers never grant items: PurchaseManager does, only for verified "purchased" transactions.
class_name PurchaseProvider
extends Node

signal ready_changed(available: bool)
## product_id -> {price_text, title, description}; only products the store knows.
signal products_fetched(products: Dictionary)
signal transaction_updated(txn: Dictionary)
## Store-confirmed owned non-consumables (authoritative entitlement list).
signal restore_finished(ok: bool, owned: Array)

func provider_name() -> String:
	return "none"

func connect_store() -> void:
	ready_changed.emit.call_deferred(false)

func fetch_products(_ids: Array) -> void:
	products_fetched.emit.call_deferred({})

func purchase(product_id: String) -> void:
	transaction_updated.emit.call_deferred({"id": "", "product_id": product_id, "state": "failed",
			"verified": false, "error": "store_unavailable"})

## Acknowledge (non-consumable) or consume/finish (consumable) after the grant.
func finish(_txn: Dictionary, _consumable: bool) -> void:
	pass

func restore(_user_initiated := false) -> void:
	restore_finished.emit.call_deferred(false, [])
