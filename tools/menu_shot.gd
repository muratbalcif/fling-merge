## Dev tool: renders the menu home page to a PNG. godot --path . --script tools/menu_shot.gd -- <out.png> [page]
extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://menu.png"
	if args.size() > 1:
		root.get_node("GameState").return_page = args[1]  # the menu opens this page
	var menu = load("res://scenes/Menu.tscn").instantiate()
	root.add_child(menu)
	for i in 40:
		await process_frame
	if args.size() > 3:
		TranslationServer.set_locale(args[3])
		menu._rebuild_page()
		for i in 60:  # let entrance animations finish
			await process_frame
	if args.size() > 2:
		menu._scroll.scroll_vertical = int(args[2])
		for i in 5:
			await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
