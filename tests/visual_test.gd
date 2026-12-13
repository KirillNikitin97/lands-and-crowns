extends SceneTree

const World = preload("res://game/world.gd")

func _initialize():
	call_deferred("_run")

func _run():
	for kind in World.DEFINITIONS:
		if kind in ["road","bridge"]:
			continue
		var image = load("res://assets/buildings/"+kind+".svg")
		if not image is Texture2D or image.get_width() != 128:
			push_error("Missing or invalid building art: "+kind)
			quit(1)
			return
	var scene = load("res://game/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene._start_mission(0)
	scene.world.build(Vector2i(15,16),"road")
	scene.world.build(Vector2i(16,16),"house")
	scene.world.build(Vector2i(14,16),"farm")
	for i in range(40):
		scene.world.step()
	scene._refresh()
	scene.queue_redraw()
	await process_frame
	await process_frame
	# Exercise the UI at two window sizes, including search, mission selection and menu.
	for dimensions in [Vector2i(1280,800),Vector2i(1600,900)]:
		root.size = dimensions
		await process_frame
		scene._show_menu()
		await process_frame
		if not scene.menu.visible or not scene.menu_layer.visible:
			push_error("Menu visibility failure")
			quit(1)
			return
		scene._hide_menu()
		scene.search_buildings.text = "Дом"
		scene._populate_catalog(0)
		if not scene.selected_buttons.has("house") or scene.selected_buttons.size() != 1:
			push_error("Building search failure")
			quit(1)
			return
		scene.search_buildings.clear()
		scene._populate_catalog(0)
		scene._refresh()
		await process_frame
	print("Visual integration: assets, active mission, menu and search passed")
	quit(0)
