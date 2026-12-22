## Power-ups in every game: free uses per game before stock, and the board versions.
extends "res://tests/test_case.gd"

func _board() -> BoardModel:
	var m := BoardModel.new()
	m.setup(5, 42, 6)
	return m

func test_board_bomb_clears_block() -> void:
	var m := _board()
	m.cells.fill(1)
	check(m.bomb(m.idx(0, 0)) == 4, "corner bomb should clear 2x2")
	check(m.bomb(m.idx(2, 2)) == 8, "center bomb should clear the rest of the 3x3")
	check(not m.can_undo(), "undo across a bomb")

func test_board_shuffle_keeps_fruit() -> void:
	var m := _board()
	var before: Array = m.fruit_cells().map(func(i): return m.cells[i])
	before.sort()
	m.shuffle()
	var after: Array = m.fruit_cells().map(func(i): return m.cells[i])
	after.sort()
	check(before == after, "shuffle changed the fruit")

func test_board_slow_skips_spawns() -> void:
	var m := _board()
	m.calm_moves = 1
	var count := m.fruit_cells().size()
	var from: int = m.fruit_cells()[0]
	m.move(from, m.free_cells()[0])
	check(m.fruit_cells().size() <= count and m.calm_moves == 0, "fruit spawned during Slow-Mo")

func test_board_free_uses_then_stock() -> void:
	GameState.mode_id = "board"
	GameState.challenge_id = ""
	var b = load("res://scenes/Board.tscn").instantiate()
	tree.root.add_child(b)
	await wait_frames(2)
	GameState.powerups.shuffle = 0
	check(b.uses_left("shuffle") == 1, "board should start with a free shuffle")
	check(b.use_powerup("shuffle") and not b.can_use("shuffle"), "free shuffle not consumed")
	check(b.use_powerup("bomb") and b.bombing, "bomb not armed")
	b.bomb_at(b.model.fruit_cells()[0])
	check(not b.bombing and b._pu_used.get("bomb", 0) == 1, "bomb not used")
	b.queue_free()
	await wait_frames(1)

func test_all_jar_modes_allow_every_powerup() -> void:
	for m in [FruitRainMode.new(), ConveyorMode.new()]:
		check(m.allowed_powerups == null, "mode restricts power-ups")
