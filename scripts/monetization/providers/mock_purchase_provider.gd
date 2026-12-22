## Mock store for the editor, debug builds and tests. Never created in release builds.
class_name MockPurchaseProvider
extends PurchaseProvider

var next_result := "purchased"  # purchased | pending | cancelled | failed
var owned: Array = []            # non-consumables the "store" knows the user owns
var finished: Array = []         # transaction ids finished/acknowledged
var available := true
var _counter := 0

func provider_name() -> String:
	return "mock"

func connect_store() -> void:
	ready_changed.emit.call_deferred(available)

func fetch_products(ids: Array) -> void:
	var out := {}
	if available:
		for id in ids:
			var p := MonetizationConfig.product(id)
			if not p.is_empty():
				out[id] = {"price_text": "TEST", "title": p.name, "description": p.description}
	products_fetched.emit.call_deferred(out)

func purchase(product_id: String) -> void:
	_counter += 1
	var txn := {"id": "mock-%d-%d" % [Time.get_ticks_usec(), _counter], "product_id": product_id,
			"state": next_result, "verified": next_result == "purchased", "error": ""}
	if next_result == "purchased" and MonetizationConfig.product(product_id).get("type") == "non_consumable":
		if product_id not in owned:
			owned.append(product_id)
	transaction_updated.emit.call_deferred(txn)

## Re-sends a transaction (simulates the store redelivering an unfinished purchase).
func redeliver(txn: Dictionary) -> void:
	transaction_updated.emit.call_deferred(txn)

func finish(txn: Dictionary, _consumable: bool) -> void:
	finished.append(txn.id)

func restore(_user_initiated := false) -> void:
	restore_finished.emit.call_deferred(available, owned.duplicate())
