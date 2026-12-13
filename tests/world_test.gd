extends SceneTree

const World = preload("res://game/world.gd")

func _initialize():
	var w = World.new()
	if not check(w.terrain.size() == World.SIZE * World.SIZE, "map size"): return
	if not check(not w.build(Vector2i(-1,0),"road"), "out of bounds"): return
	if not check(not w.build(Vector2i(15,15),"road"), "occupied"): return
	if not check(w.build(Vector2i(16,15),"road"), "road"): return
	if not check(w.stock.wood == 79, "cost"): return
	if not check(not w.build(Vector2i(16,15),"house"), "duplicate"): return
	if not check(w.build(Vector2i(17,15),"farm"), "farm"): return
	if not check(w.build(Vector2i(18,15),"mill"), "mill"): return
	if not check(w.build(Vector2i(19,15),"bakery"), "bakery"): return
	w.step()
	if not check(w.stock.grain == 13 and w.stock.flour == 0 and w.stock.bread == 33, "production chain"): return
	for i in range(7):
		w.step()
	if not check(w.day == 2, "calendar"): return
	w.stock.wood = 0
	if not check(not w.build(Vector2i(20,15),"house"), "insufficient stock"): return
	print("World tests passed")
	quit(0)

func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error("FAILED: " + label)
		quit(1)
	return ok
