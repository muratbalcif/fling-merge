## Power-ups: undo, bomb (tap to aim), slow motion, shuffle.
## Every game starts with "per_game" free uses of each; saved stock (GameState.powerups,
## from rewards and ads) is spent only after the free uses run out.
class_name PowerUps
extends Node2D

signal changed

const DATA := {
	"undo": {"name": "Undo", "per_game": 3},
	"bomb": {"name": "Bomb", "per_game": 2, "radius": 90.0},
	"slow": {"name": "Slow-Mo", "per_game": 2, "duration": 5.0, "time_scale": 0.35},
	"shuffle": {"name": "Shuffle", "per_game": 1},
}
const SHUFFLE_TRIES := 60

var main: Node
var used := {}
var targeting := false
var slow_left := 0.0
var _target_pos := Vector2.ZERO
var _snap := {}
var _rng := RandomNumberGenerator.new()

func setup(m: Node) -> void:
	main = m
	z_index = 10
	_rng.randomize()

func _exit_tree() -> void:
	Engine.time_scale = 1.0  # never leak slow motion into the next scene

func count(id: String) -> int:
	return GameState.powerups.get(id, 0)

func free_left(id: String) -> int:
	return maxi(0, DATA[id].per_game - used.get(id, 0))

func uses_left(id: String) -> int:
	return free_left(id) + count(id)

## False when the current mode/level does not offer this power-up.
func is_allowed(id: String) -> bool:
	var allowed: Variant = main.mode.allowed_powerups
	return allowed == null or id in allowed

func can_use(id: String) -> bool:
	if GameState.is_over or not is_allowed(id) or uses_left(id) <= 0:
		return false
	match id:
		"undo":
			return _undo_valid()
		"slow":
			return slow_left <= 0.0
		"shuffle":
			return not _shuffle_targets().is_empty()
	return true

## Returns true if the power-up started. Bomb is consumed when it detonates.
func use(id: String) -> bool:
	if id == "bomb" and targeting:
		_set_targeting(false)  # pressing again cancels aiming
		return true
	if can_watch_for(id):
		return _watch_for(id)
	if not can_use(id):
		return false
	match id:
		"undo":
			main.undo_launch(_snap)
			_snap = {}
		"bomb":
			_set_targeting(true)
			return true
		"slow":
			slow_left = DATA.slow.duration
			Engine.time_scale = DATA.slow.time_scale
		"shuffle":
			if not _shuffle():
				return false
	_consume(id)
	return true

## Out of stock but still usable this game: an optional rewarded ad gives +1.
func can_watch_for(id: String) -> bool:
	return not GameState.is_over and is_allowed(id) and uses_left(id) <= 0 \
			and Monetization.ads.rewarded_available()

## Game pauses during the ad; the power-up is granted (and used) only after the SDK reward.
func _watch_for(id: String) -> bool:
	var event := "ad_powerup_refill:%s:%d" % [id, Time.get_ticks_usec()]
	var tree := get_tree()
	tree.paused = true
	var ok := Monetization.offer_rewarded("powerup_" + id,
			func(): RewardManager.grant_ad_reward(event, {id: 1}),
			func(earned: bool):
				tree.paused = false
				changed.emit()
				if earned:
					use(id))
	if not ok:
		tree.paused = false
	return ok

func _consume(id: String) -> void:
	if free_left(id) <= 0:
		GameState.powerups[id] = count(id) - 1
	used[id] = used.get(id, 0) + 1
	GameState.save_stats()
	Audio.play("powerup")
	changed.emit()

# --- Undo -------------------------------------------------------------------

## Called by Main right after a launch, before physics moves anything.
func record_launch(orb: Orb) -> void:
	var others := []
	for o: Orb in main.orbs.get_children():
		if o != orb and not o.freeze and not o.merged:
			others.append([o, o.global_position, o.linear_velocity])
	_snap = {"orb": orb, "level": orb.level, "kind": orb.kind,
			"merges": GameState.total_merges, "others": others}

## Safe only while the launched orb still exists and nothing merged since the launch,
## so no score or merge is ever reverted.
func _undo_valid() -> bool:
	if _snap.is_empty():
		return false
	var o: Variant = _snap.orb
	return is_instance_valid(o) and not o.merged and not o.is_queued_for_deletion() \
			and GameState.total_merges == _snap.merges

# --- Bomb -------------------------------------------------------------------

func _set_targeting(on: bool) -> void:
	targeting = on
	main.slingshot.input_enabled = not on
	if main.controller:
		main.controller.set_process_unhandled_input(not on)
	_target_pos = main.jar.global_position + Vector2(0, 200)
	queue_redraw()
	changed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not targeting:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_target_pos = make_input_local(event).position
		queue_redraw()
		get_viewport().set_input_as_handled()
		if event is InputEventScreenTouch and not event.pressed:
			main.explode(_target_pos, DATA.bomb.radius, null)
			_set_targeting(false)
			_consume("bomb")

func _draw() -> void:
	if targeting:
		draw_circle(_target_pos, DATA.bomb.radius, Color(1, 0.3, 0.3, 0.15))
		draw_arc(_target_pos, DATA.bomb.radius, 0, TAU, 48, Color(1, 0.4, 0.4, 0.9), 2)

# --- Slow motion ------------------------------------------------------------

func _process(delta: float) -> void:
	if slow_left > 0.0:
		slow_left -= delta / Engine.time_scale  # count in real seconds
		if slow_left <= 0.0:
			slow_left = 0.0
			Engine.time_scale = 1.0
			changed.emit()

# --- Shuffle ----------------------------------------------------------------

func _shuffle_targets() -> Array:
	return main.orbs.get_children().filter(func(o: Orb):
		return o.landed and not o.freeze and not o.merged and not o.is_queued_for_deletion())

## Places every landed orb at a random free spot inside the jar, below the danger line.
## All-or-nothing: if no overlap-free layout is found, nothing moves.
func _shuffle() -> bool:
	var targets := _shuffle_targets()
	targets.sort_custom(func(a: Orb, b: Orb): return a.radius > b.radius)
	for attempt in 5:
		var spots := _layout(targets)
		if spots.size() == targets.size():
			for i in targets.size():
				var o: Orb = targets[i]
				o.global_position = spots[i]
				o.linear_velocity = Vector2.ZERO
				o.angular_velocity = 0.0
				o.danger_time = 0.0
				o.sleeping = false
			return true
	return false

func _layout(targets: Array) -> Array:
	var jar: Jar = main.jar
	var half := Jar.WIDTH / 2.0 - Jar.THICK / 2.0 - 2.0
	var bowl := jar.global_position + Vector2(0, Jar.HEIGHT - Jar.WIDTH / 2.0)
	var top: float = jar.danger_y()
	var spots := []
	for o: Orb in targets:
		var r: float = o.radius
		var found := false
		for t in SHUFFLE_TRIES:
			var p := Vector2(_rng.randf_range(bowl.x - half + r, bowl.x + half - r),
					_rng.randf_range(top + r + 4, bowl.y + half - r))
			if p.y > bowl.y and p.distance_to(bowl) > half - r:
				continue  # outside the round bottom
			var ok := true
			for i in spots.size():
				if p.distance_to(spots[i]) < r + targets[i].radius + 2.0:
					ok = false
					break
			if ok:
				spots.append(p)
				found = true
				break
		if not found:
			return spots
	return spots
