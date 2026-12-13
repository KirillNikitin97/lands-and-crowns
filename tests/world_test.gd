extends SceneTree

const World = preload("res://game/world.gd")

func _initialize():
	var w = World.new()
	if not check(w.terrain.size() == World.SIZE * World.SIZE, "map size"): return
	if not check(not w.build(Vector2i(-1,0),"road"), "out of bounds"): return
	if not check(not w.build(World.HALL,"road"), "occupied"): return
	var farm = Vector2i(17,15)
	var mill = Vector2i(18,15)
	var bakery = Vector2i(19,15)
	if not check(w.build(farm,"farm") and w.build(mill,"mill") and w.build(bakery,"bakery"), "production buildings"): return
	if not check(w.route(World.HALL,farm).is_empty(), "disconnected"): return
	w.step()
	if not check(w.inventory[farm].grain == 3 and w.stock.grain == 12, "no teleportation"): return
	if not check(w.inventory[mill].get("flour",0) == 0, "no raw material"): return
	for x in range(15,20):
		if not check(w.build(Vector2i(x,16),"road"),"road"): return
	if not check(w.route(World.HALL,farm).size() == 5, "shortest road route"): return
	if not check(not w.build(Vector2i(15,16),"house"), "duplicate"): return
	if not check(w.build(Vector2i(20,16),"warehouse"),"warehouse"): return
	var delivered = false
	for i in range(159):
		w.step()
		if w.inventory[bakery].get("bread",0) > 0:
			delivered = true
		for p in w.inventory:
			for good in w.inventory[p]:
				if not check(w.inventory[p][good] >= 0,"nonnegative inventory"): return
	if not check(delivered, "physical supply chain"): return
	if not check(w.day == 21, "calendar"): return
	w.inventory[World.HALL].wood = 0
	w._refresh_stock()
	if not check(not w.build(Vector2i(22,16),"house"), "insufficient stock"): return
	print("World and logistics tests passed")
	quit(0)

func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error("FAILED: " + label)
		quit(1)
	return ok
