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
	for i in range(640):
		w.step()
		for p in w.inventory:
			for good in w.inventory[p]:
				if not check(w.inventory[p][good] >= 0,"nonnegative inventory"): return
	if not check(w.sites.is_empty(), "construction completes"): return
	if not check(w.delivered.bread >= 12, "bread delivery"): return
	if not check(w.campaign_stage >= 2, "campaign advances"): return
	if not check(w.housing_capacity() == 16, "housing"): return
	if not check(w.workers.has(farm), "staffed production"): return
	var garden = Vector2i(16,15)
	if not check(w.build(garden,"garden"), "garden site"): return
	for i in range(180):
		w.step()
	if not check(not w.sites.has(garden) and w.delivered.vegetables > 0, "alternative food delivered"): return
	# Isolated recipe fixture: verify inputs are consumed and outputs bounded.
	var fixture = World.new()
	var cell = Vector2i(16,15)
	fixture.buildings[cell] = "sawmill"
	fixture.inventory[cell] = {"logs":4}
	fixture._produce(cell,"wood",3,"logs")
	if not check(fixture.inventory[cell].wood == 3 and fixture.inventory[cell].logs == 2, "sawmill recipe"): return
	for kind in World.RECIPES:
		if not check(World.DEFINITIONS.has(kind) and World.GOODS.has(World.OUTPUTS[kind]), "recipe catalog"): return
	var trading = World.new()
	var market = Vector2i(16,16)
	if not check(trading.build(Vector2i(15,16),"road"), "trade road"): return
	if not check(trading.build(market,"market"), "market site"): return
	for i in range(80):
		trading.step()
	if not check(trading.market_ready(market), "market built"): return
	var old_gold = trading.gold
	if not check(trading.trade(market,"wood",false), "sell order"): return
	if not check(trading.gold == old_gold, "no early payment"): return
	for i in range(40):
		trading.step()
	if not check(trading.exports == 6 and trading.gold == old_gold+trading.trade_price("wood",false), "export physically delivered"): return
	if not check(trading.trade(market,"cloth",true), "buy cloth"): return
	for i in range(40):
		trading.step()
	if not check(trading.imports == 6 and trading.stock.cloth == 6, "import delivered"): return
	if not check(trading.request_carrier() and trading.carriers.size() == 4, "carrier recruitment"): return
	var bridge_cell = Vector2i(25,0)
	if not check(trading.build(bridge_cell,"bridge"), "bridge on water"): return
	if not check(not trading.build(Vector2i(17,15),"bridge"), "bridge not on grass"): return
	var trade_clone = World.new()
	if not check(trade_clone.restore(trading.snapshot()) and trade_clone.snapshot() == trading.snapshot(), "trade save"): return
	var Mission = preload("res://game/missions.gd")
	if not check(Mission.LIST.size() == 10, "ten missions"): return
	for id in range(10):
		var scenario = World.new(id)
		if not check(scenario.terrain.size() == World.SIZE*World.SIZE and scenario.terrain[World.HALL] == "grass", "scenario terrain"): return
		if not check(not Mission.progress(id,scenario).is_empty() and not scenario.mission_won, "scenario goals"): return
		var other = World.new()
		if not check(other.restore(scenario.snapshot()) and other.terrain == scenario.terrain and other.snapshot() == scenario.snapshot(), "scenario save"): return
	var first = World.new(0)
	first.buildings[Vector2i(15,16)] = "road"
	first.buildings[Vector2i(16,16)] = "house"
	first.buildings[Vector2i(14,16)] = "farm"
	first.route_cache.clear()
	first._update_campaign()
	if not check(first.mission_won and first.victory_day == 1, "mission victory"): return
	var winter = World.new(7)
	if not check(winter.season_index() == 3, "winter starts in winter"): return
	for i in range(48):
		winter.step()
	if not check(winter.winter_record == 6 and winter.mission_won, "winter survival"): return
	if not check(World.DEFINITIONS.size() == 30 and World.GOODS.size() == 20,"expanded catalog"): return
	var town = World.new()
	var well = Vector2i(16,16)
	if not check(town.build(Vector2i(15,16),"road") and town.build(well,"well"),"well site"): return
	for i in range(60):
		town.step()
	if not check(town.service_active(well) and town.service_coverage().well == 100,"well service"): return
	if not check(town.satisfaction() >= 42,"satisfaction effect"): return
	var dairy = Vector2i(17,16)
	town.buildings[dairy] = "cheesemaker"
	town.inventory[dairy] = {"milk":4}
	town._produce(dairy,"cheese",2,"milk")
	if not check(town.produced.cheese == 2 and town.consumed.milk == 2,"statistics and recipe"): return
	town.route_cache.clear()
	town._assign_workers()
	var town_clone = World.new()
	if not check(town_clone.restore(town.snapshot()) and town_clone.snapshot() == town.snapshot(),"service and statistics save"): return
	var travel = World.new()
	var destination = Vector2i(16,16)
	travel.buildings[Vector2i(15,16)] = "road"
	travel.buildings[destination] = "garden"
	travel.inventory[destination] = {}
	travel._assign_workers()
	if not check(travel.workers.has(destination) and not travel.worker_arrived(destination),"worker not teleported"): return
	travel.step()
	if not check(travel.produced.vegetables == 0,"no production on the way"): return
	var travel_clone = World.new()
	if not check(travel_clone.restore(travel.snapshot()) and travel_clone.snapshot() == travel.snapshot(),"save worker en route"): return
	travel.step()
	travel_clone.step()
	if not check(travel.worker_arrived(destination) and travel.produced.vegetables > 0 and travel_clone.snapshot() == travel.snapshot(),"worker arrives and produces"): return
	var fresh = World.new(0)
	var fresh_clone = World.new()
	if not check(fresh_clone.restore(fresh.snapshot()) and fresh_clone.snapshot() == fresh.snapshot(),"fresh save before first tick"): return
	if not check(World.SIZE == 128 and fresh.terrain.size() == 16384,"expanded map"): return
	var old_save = fresh.snapshot()
	old_save.version = 5
	old_save.erase("journeys")
	if not check(fresh_clone.restore(old_save),"migrate version five"): return
	if not check(fresh.daylight(0.0) < fresh.daylight(1.0) and fresh.weather_kind() == fresh_clone.weather_kind(),"deterministic atmosphere"): return
	var tutorial_world = World.new(0)
	for x in range(15,18):
		if not check(tutorial_world.build(Vector2i(x,16),"road"),"mission one road"): return
	if not check(tutorial_world.build(Vector2i(16,15),"house") and tutorial_world.build(Vector2i(17,15),"farm"),"mission one construction"): return
	for i in range(240):
		tutorial_world.step()
		if tutorial_world.mission_won:
			break
	if not check(tutorial_world.mission_won,"mission one actual victory"): return
	var bread_world = World.new(1)
	for x in range(15,20):
		if not check(bread_world.build(Vector2i(x,16),"road"),"mission two road"): return
	for spec in [[Vector2i(16,15),"garden"],[Vector2i(17,15),"farm"],[Vector2i(18,15),"mill"],[Vector2i(19,15),"bakery"]]:
		if not check(bread_world.build(spec[0],spec[1]),"mission two construction"): return
	for i in range(900):
		bread_world.step()
		if bread_world.mission_won:
			break
	if not check(bread_world.mission_won,"mission two actual victory; bread=%d food=%d hunger=%d" % [bread_world.delivered.bread,bread_world.food_stock(),bread_world.hungry_days]): return
	var automatic = World.new()
	var auto_market = Vector2i(16,16)
	if not check(automatic.build(Vector2i(15,16),"road") and automatic.build(auto_market,"market"),"automatic market"): return
	for i in range(80):
		automatic.step()
	if not check(automatic.set_trade_rule(auto_market,"wood",false,60),"set sell rule"): return
	for i in range(80):
		automatic.step()
	if not check(automatic.exports == 6 and automatic.stock.wood >= 60,"automatic sale preserves reserve"): return
	if not check(automatic.set_trade_rule(auto_market,"cloth",true,6),"set buy rule"): return
	for i in range(80):
		automatic.step()
	if not check(automatic.imports == 6 and automatic.stock.cloth == 6,"automatic import stops at threshold"): return
	var auto_clone = World.new()
	if not check(auto_clone.restore(automatic.snapshot()) and auto_clone.snapshot() == automatic.snapshot(),"auto trade save"): return
	automatic.clear_trade_rule(auto_market)
	if not check(not automatic.trade_rules.has(auto_market),"disable rule"): return
	var budget = World.new()
	if not check(budget.build(Vector2i(16,15),"house"),"budget house"): return
	if not check(budget.stock.wood == 80 and budget.build_budget("wood") == 72,"construction commitments"): return
	var recovery = World.new()
	var recovery_path = "user://test-recovery.save"
	for suffix in ["",".bak",".tmp",".bak.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(recovery_path+suffix))
	var original = recovery.snapshot()
	if not check(recovery.save_game(recovery_path),"first recovery save"): return
	recovery.step()
	if not check(recovery.save_game(recovery_path),"second recovery save"): return
	var recovered = World.new()
	if not check(recovered.load_with_recovery(recovery_path) == 1 and recovered.snapshot() == recovery.snapshot(),"primary recovery"): return
	var corrupted = FileAccess.open(recovery_path,FileAccess.WRITE)
	corrupted.store_var({"version":999})
	corrupted.close()
	if not check(recovered.load_with_recovery(recovery_path) == 2 and recovered.snapshot() == original,"corrupted primary fallback"): return
	for suffix in ["",".bak",".tmp",".bak.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(recovery_path+suffix))
	if not check(w.storage_priority("cloth",0,200,12) < w.storage_priority("stone",1000,200,12),"rare goods outrank stone surplus"): return
	if not check(w.storage_priority("bricks",0,200,12) < w.storage_priority("apples",200,200,12),"rare goods outrank food surplus"): return
	if not check(w.storage_priority("apples",0,0,12) < w.storage_priority("bricks",0,0,12),"urgent food outranks industry"): return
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
