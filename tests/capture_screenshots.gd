extends SceneTree

func _initialize():
	call_deferred("_capture")

func save_frame(filename: String):
	await process_frame
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	if img == null or img.is_empty():
		push_error("No rendered frame")
		quit(1)
		return
	img.convert(Image.FORMAT_RGB8)
	var result = img.save_png("res://screenshots/"+filename+".png")
	if result != OK:
		push_error("Screenshot failed: "+str(result))
		quit(1)
	print("CAPTURED "+filename+" "+str(img.get_size()))

func _capture():
	root.size = Vector2i(1280,800)
	var scene = load("res://game/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.autosave_enabled = false
	scene.sound.set_volume(0,"music")
	scene.sound.set_volume(0,"ambience")
	scene.sound.set_volume(0,"effects")
	scene.queue_redraw()
	await save_frame("01-main-menu")
	scene._start_mission(0)
	scene.speed = 0
	scene.world.build(Vector2i(15,16),"road")
	scene.world.build(Vector2i(16,16),"house")
	scene.world.build(Vector2i(14,16),"farm")
	for i in range(10):
		scene.world.step()
	scene._refresh()
	scene.queue_redraw()
	await save_frame("02-first-settlement")
	# A separate late campaign preview uses normal construction and simulation.
	scene.mission_progress = 9
	scene._start_mission(9)
	scene.speed = 0
	var w = scene.world
	for direction in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
		for distance in range(1,5):
			var cell = Vector2i(15,15)+direction*distance
			if w.terrain.get(cell,"") == "grass":
				w.build(cell,"road")
	for spec in [[Vector2i(16,16),"orchard"],[Vector2i(14,16),"garden"],[Vector2i(16,14),"house"],[Vector2i(14,14),"house"],[Vector2i(17,16),"farm"],[Vector2i(18,16),"mill"],[Vector2i(19,16),"bakery"],[Vector2i(16,17),"market"],[Vector2i(16,18),"warehouse"],[Vector2i(14,17),"well"],[Vector2i(13,14),"chapel"],[Vector2i(14,18),"apiary"]]:
		w.build(spec[0],spec[1])
	for i in range(3):
		w.request_carrier()
	for i in range(220):
		w.step()
	scene.zoom_level = 1.08
	scene.pan = root.size*0.5-Vector2(0,32*16)*scene.zoom_level
	scene.inspected = Vector2i(16,17)
	scene._refresh()
	scene.queue_redraw()
	await save_frame("03-developed-settlement")
	quit(0)
