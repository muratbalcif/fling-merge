## Grid merge rules (no physics), shared by Merge Board and Target Hunt.
## Move a fruit to any free cell; if it touches same-level fruit (orthogonally), the whole
## connected group merges into one fruit one level up on the moved cell, then chains.
## After every move new small fruit appear. Pure data: fully testable, deterministic by seed.
class_name BoardModel
extends RefCounted

signal merged(cell: int, new_level: int, points: int, chain: int)
signal spawned(cell: int)

const SPAWN_WEIGHTS := [3.0, 2.0, 1.0]  # levels 1..3
const UNDO_LIMIT := 3

var n := 5
var cells: Array[int] = []      # level per cell, 0 = empty
var specials := {}              # cell -> "rock" (blocked) | "x2" (double points)
var spawn_count := 2
var score := 0
var moves_used := 0
var merges := 0
var max_chain := 0
var made := {}                  # level -> fruit created by merging
var undos_left := UNDO_LIMIT
var calm_moves := 0            # Slow-Mo power-up: moves left with no new fruit
var rng := RandomNumberGenerator.new()
var _history: Array = []

func setup(size: int, seed_value: int, start_fruit: int, special_cells := {}, per_move := 2) -> void:
	n = size
	cells.resize(n * n)
	cells.fill(0)
	specials = special_cells.duplicate()
	spawn_count = per_move
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	_spawn(start_fruit, false)

func idx(x: int, y: int) -> int:
	return y * n + x

func is_free(i: int) -> bool:
	return i >= 0 and i < cells.size() and cells[i] == 0 and specials.get(i, "") != "rock"

func free_cells() -> Array:
	return range(cells.size()).filter(is_free)

func is_full() -> bool:
	return free_cells().is_empty()

func neighbors(i: int) -> Array:
	var out := []
	var x := i % n
	var y := i / n
	if x > 0: out.append(i - 1)
	if x < n - 1: out.append(i + 1)
	if y > 0: out.append(i - n)
	if y < n - 1: out.append(i + n)
	return out

## Moves a fruit to a free cell. Returns false (nothing changes) for an invalid move.
func move(from: int, to: int) -> bool:
	if from < 0 or from >= cells.size() or cells[from] <= 0 or not is_free(to):
		return false
	_history.append(_snapshot())
	cells[to] = cells[from]
	cells[from] = 0
	moves_used += 1
	var chain := resolve(to)
	var count := spawn_count
	if calm_moves > 0:
		calm_moves -= 1
		count = 0
	for c in _spawn(count, true):  # new fruit next to its twin merges right away, combo continues
		chain = resolve(c, chain)
	return true

## Merges the same-level group around cell i, repeatedly (chain). Returns the chain length.
func resolve(i: int, chain := 0) -> int:
	while cells[i] > 0:
		var lvl := cells[i]
		var group := _group(i)
		if group.size() < 2:
			break
		chain += 1
		for g in group:
			cells[g] = 0
		var pts: int
		if lvl >= OrbData.MAX_LEVEL:
			pts = OrbData.MAX_MERGE_BONUS  # two top fruit vanish for a bonus
		else:
			cells[i] = lvl + 1
			made[lvl + 1] = made.get(lvl + 1, 0) + 1
			pts = OrbData.get_level(lvl + 1).points * (group.size() - 1)
		pts *= chain * (2 if specials.get(i, "") == "x2" else 1)
		score += pts
		merges += 1
		max_chain = maxi(max_chain, chain)
		merged.emit(i, mini(lvl + 1, OrbData.MAX_LEVEL), pts, chain)
	return chain

func _group(start: int) -> Array:
	var lvl := cells[start]
	var seen := {start: true}
	var stack := [start]
	while not stack.is_empty():
		var c: int = stack.pop_back()
		for nb in neighbors(c):
			if not seen.has(nb) and cells[nb] == lvl:
				seen[nb] = true
				stack.append(nb)
	return seen.keys()

## Places new fruit; returns their cells (after_move: announced for the pop-in animation).
func _spawn(count: int, after_move: bool) -> Array:
	var out := []
	for k in count:
		var free := free_cells()
		if free.is_empty():
			break
		var c: int = free[rng.randi_range(0, free.size() - 1)]
		cells[c] = _roll_level()
		out.append(c)
		if after_move:
			spawned.emit(c)
	return out

func _roll_level() -> int:
	var total := 0.0
	for w in SPAWN_WEIGHTS:
		total += w
	var r := rng.randf() * total
	for i in SPAWN_WEIGHTS.size():
		r -= SPAWN_WEIGHTS[i]
		if r <= 0.0:
			return i + 1
	return 1

func can_undo() -> bool:
	return undos_left > 0 and not _history.is_empty()

func undo() -> bool:
	if not can_undo():
		return false
	var s: Dictionary = _history.pop_back()
	cells = s.cells
	score = s.score
	moves_used = s.moves_used
	merges = s.merges
	max_chain = s.max_chain
	made = s.made
	calm_moves = s.calm
	rng.state = s.rng
	undos_left -= 1
	return true

func _snapshot() -> Dictionary:
	return {"cells": cells.duplicate(), "score": score, "moves_used": moves_used, "merges": merges,
			"max_chain": max_chain, "made": made.duplicate(), "calm": calm_moves, "rng": rng.state}

# --- Power-ups (no undo across them: a used power-up is never handed back) ---------------

func fruit_cells() -> Array:
	return range(cells.size()).filter(func(i): return cells[i] > 0)

## Bomb: clears the 3x3 block around cell c (rocks stay). Returns how many fruit were removed.
func bomb(c: int) -> int:
	var removed := 0
	var cx := c % n
	var cy := c / n
	for y in range(maxi(0, cy - 1), mini(n, cy + 2)):
		for x in range(maxi(0, cx - 1), mini(n, cx + 2)):
			if cells[idx(x, y)] > 0:
				cells[idx(x, y)] = 0
				removed += 1
	if removed > 0:
		_history.clear()
	return removed

## Shuffle: the same fruit, dealt randomly over the non-rock cells.
func shuffle() -> void:
	var levels: Array = fruit_cells().map(func(i): return cells[i])
	var slots := range(cells.size()).filter(func(i): return specials.get(i, "") != "rock")
	for i in slots:
		cells[i] = 0
	for k in range(slots.size() - 1, 0, -1):
		var j := rng.randi_range(0, k)
		var t = slots[k]
		slots[k] = slots[j]
		slots[j] = t
	for k in levels.size():
		cells[slots[k]] = levels[k]
	_history.clear()
