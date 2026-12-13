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
	print("Visual integration: loaded building assets and rendered active mission")
	quit(0)
