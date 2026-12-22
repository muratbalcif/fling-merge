## Store lifecycle: connect -> fetch products (store prices) -> purchase -> verify -> grant ->
## finish/acknowledge -> persist. Restore syncs non-consumable entitlements from the store,
## which is authoritative (refunded/revoked items are removed).
class_name PurchaseManager
extends Node

signal products_updated
## state: purchased | pending | cancelled | failed | already_owned | unavailable
signal purchase_result(product_id: String, state: String, message: String)
signal restore_result(ok: bool, count: int)

var provider: PurchaseProvider
var analytics: Analytics
var m: Node
var available := false
var products := {}   # product_id -> {price_text, title, description} from the store
var busy := {}       # product_id -> true while a purchase is in flight

func setup(p: PurchaseProvider, a: Analytics, owner_node: Node) -> void:
	if provider:
		provider.queue_free()
	provider = p
	analytics = a
	m = owner_node
	available = false
	products = {}
	busy = {}
	add_child(p)
	p.ready_changed.connect(_on_ready_changed)
	p.products_fetched.connect(_on_products)
	p.transaction_updated.connect(_on_transaction)
	p.restore_finished.connect(_on_restore)

func start() -> void:
	if MonetizationConfig.get_value("purchases_enabled"):
		provider.connect_store()

func _on_ready_changed(ok: bool) -> void:
	available = ok
	if ok:
		provider.fetch_products(MonetizationConfig.PRODUCTS.keys())
		provider.restore()  # silent entitlement sync on start (also picks up unfinished purchases)
	products_updated.emit()

func _on_products(found: Dictionary) -> void:
	products = found
	products_updated.emit()

## Store price text, or "" when the store does not offer the product (UI shows unavailable).
func price_text(id: String) -> String:
	return products.get(id, {}).get("price_text", "")

func can_buy(id: String) -> bool:
	return available and products.has(id) and not busy.has(id) and not owns(id)

func owns(id: String) -> bool:
	return MonetizationConfig.product(id).get("type") == "non_consumable" and m.entitlements.has(id)

func buy(id: String) -> void:
	if MonetizationConfig.product(id).is_empty():
		return
	if owns(id):
		purchase_result.emit(id, "already_owned", "You already own this.")
		return
	if not available or not products.has(id):
		purchase_result.emit(id, "unavailable", "Store unavailable. Please try again later.")
		return
	if busy.has(id):
		return
	busy[id] = true
	analytics.log_event("purchase_started", {"product_id": id})
	provider.purchase(id)

func _on_transaction(txn: Dictionary) -> void:
	var id: String = txn.get("product_id", "")
	match txn.get("state", "failed"):
		"pending":
			# Waiting on the store (e.g. parental approval). Nothing granted until purchased.
			purchase_result.emit(id, "pending", "Purchase pending approval.")
		"cancelled":
			busy.erase(id)
			analytics.log_event("purchase_failed", {"product_id": id, "error": "cancelled"})
			purchase_result.emit(id, "cancelled", "Purchase cancelled.")
		"purchased":
			_complete(txn)
		_:
			busy.erase(id)
			analytics.log_event("purchase_failed", {"product_id": id, "error": str(txn.get("error", "failed"))})
			purchase_result.emit(id, "failed", "Purchase failed. You were not charged for anything not delivered.")

## Only verified transactions are granted; each transaction id is granted once.
func _complete(txn: Dictionary) -> void:
	var id: String = txn.product_id
	var tid: String = str(txn.get("id", ""))
	busy.erase(id)
	if not txn.get("verified", false) or tid == "":
		analytics.log_event("purchase_failed", {"product_id": id, "error": "unverified"})
		purchase_result.emit(id, "failed", "Purchase could not be verified.")
		return
	var consumable: bool = MonetizationConfig.product(id).get("type") == "consumable"
	if m.processed.has(tid):
		provider.finish(txn, consumable)  # redelivered: finish again, grant nothing
		return
	RewardManager.grant_product(m, id, tid)
	m.processed[tid] = true
	m.save_state()
	provider.finish(txn, consumable)
	m.ads.note_purchase()
	analytics.log_event("purchase_completed", {"product_id": id})
	purchase_result.emit(id, "purchased", "Thank you!")

func restore() -> void:
	if not available:
		restore_result.emit(false, 0)
		return
	provider.restore(true)

func _on_restore(ok: bool, owned: Array) -> void:
	if not ok:
		restore_result.emit(false, 0)
		return
	var count := 0
	for id in owned:
		if MonetizationConfig.product(id).get("type") == "non_consumable" and m.add_entitlement(id):
			count += 1
	for id in m.entitlements.keys():
		if id not in owned:
			m.revoke_entitlement(id)  # refunded / revoked by the store
	if count > 0:
		analytics.log_event("purchase_restored", {"count": count})
	restore_result.emit(true, count)
