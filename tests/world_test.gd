extends SceneTree

const World = preload("res://game/world.gd")

func _initialize():
	var w = World.new()
	if not check(w.terrain.size() == World.SIZE * World.SIZE, "map size"): return
	if not check(w.residents.size() == 12 and w.carriers.size() == 3, "population"): return
	if not check(not w.build(Vector2i(-1,0),"road"), "out of bounds"): return
	if not check(not w.build(World.HALL,"road"), "occupied"): return
	var farm = Vector2i(17,15)
	var mill = Vector2i(18,15)
	var bakery = Vector2i(19,15)
	var house = Vector2i(20,15)
	if not check(w.build(farm,"farm") and w.build(mill,"mill") and w.build(bakery,"bakery") and w.build(house,"house"), "place sites"): return
	w.step()
	if not check(w.sites.has(farm) and w.inventory[farm].get("grain",0) == 0 and w.stock.wood == 80, "no teleportation"): return
	for x in range(15,21):
		if not check(w.build(Vector2i(x,16),"road"),"road"): return
	if not check(w.route(World.HALL,farm).size() == 5, "shortest route"): return
	if not check(not w.build(Vector2i(15,16),"house"), "duplicate"): return
	for i in range(320):
		w.step()
		for p in w.inventory:
			for good in w.inventory[p]:
				if not check(w.inventory[p][good] >= 0,"nonnegative inventory"): return
	if not check(w.sites.is_empty(), "construction completes"): return
	if not check(w.delivered.bread >= 12, "bread delivery"): return
	if not check(w.campaign_stage >= 2, "campaign advances"): return
	if not check(w.housing_capacity() == 16, "housing"): return
	if not check(w.workers.has(farm), "staffed production"): return
	var saved = w.snapshot()
	var clone = World.new()
	if not check(clone.restore(saved), "restore"): return
	if not check(clone.snapshot() == saved, "roundtrip"): return
	for i in range(20):
		clone.step()
		w.step()
	if not check(clone.snapshot() == w.snapshot(), "deterministic continuation"): return
	var path = "user://test-peaceful.save"
	if not check(w.save_game(path) and clone.load_game(path), "disk save"): return
	if not check(clone.snapshot() == w.snapshot(), "disk roundtrip"): return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not check(not clone.restore({"version":999}), "reject unknown version"): return
	w.inventory[World.HALL].wood = 0
	w._refresh_stock()
	if not check(not w.build(Vector2i(22,16),"house"), "insufficient stock"): return
	print("Peaceful campaign, logistics, population and save tests passed")
	quit(0)

func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error("FAILED: " + label)
		quit(1)
	return ok
