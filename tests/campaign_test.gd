extends SceneTree

const World = preload("res://game/world.gd")
const Mission = preload("res://game/missions.gd")
var failure = ""

func _initialize():
	for id in range(Mission.LIST.size()):
		var w = World.new(id)
		failure = ""
		if not play(w,id):
			push_error("Mission %d failed: %s; day=%d, goals=%s, food=%d, gold=%d, carriers=%d, stock=%s" % [id+1,failure,w.day,str(Mission.progress(id,w)),w.food_stock(),w.gold,w.carriers.size(),str(w.stock)])
			quit(1)
			return
		print("PASS mission %02d: %s, day %d, ticks %d" % [id+1,Mission.LIST[id].name,w.victory_day,w.ticks])
		var copy = World.new()
		if not copy.restore(w.snapshot()) or copy.snapshot() != w.snapshot() or not copy.mission_won:
			push_error("Completed mission save roundtrip failed: "+str(id+1))
			quit(1)
			return
	print("All ten peaceful campaign missions passed")
	quit(0)

# Find the nearest buildable site from the existing connected road network.
# All construction and transport use the same public commands as the player.
func place(w,kind: String) -> Vector2i:
	var queue: Array[Vector2i] = [World.HALL]
	var parent = {World.HALL:World.HALL}
	for p in w.buildings:
		if w.buildings[p] in ["road","bridge"] and not w.route(World.HALL,p).is_empty():
			queue.append(p)
			parent[p] = p
	var cursor = 0
	var target = Vector2i(-1,-1)
	while cursor < queue.size() and target.x < 0:
		var p = queue[cursor]
		cursor += 1
		for d in World.DIRS:
			var n: Vector2i = p+d
			if parent.has(n) or w.terrain.get(n,"") != "grass" or w.buildings.has(n):
				continue
			if absi(n.x-World.HALL.x)>14 or absi(n.y-World.HALL.y)>14:
				continue
			parent[n] = p
			queue.append(n)
			if p == World.HALL:
				continue
			if World.TERRAIN_NEEDS.has(kind) and not w.nearby(n,World.TERRAIN_NEEDS[kind]):
				continue
			target = n
			break
	if target.x < 0:
		failure = "no reachable site for "+kind
		return target
	var roads: Array[Vector2i] = []
	var p: Vector2i = parent[target]
	while parent[p] != p:
		roads.push_front(p)
		p = parent[p]
	for cell in roads:
		if not w.build(cell,"road"):
			failure = "cannot afford access road for "+kind
			return Vector2i(-1,-1)
	if not w.build(target,kind):
		failure = "cannot build "+kind
		return Vector2i(-1,-1)
	for i in range(480):
		w.step()
		if not w.sites.has(target):
			return target
	failure = "unfinished "+kind
	return Vector2i(-1,-1)

func construct(w,kinds: Array) -> bool:
	for kind in kinds:
		if place(w,kind).x < 0:
			return false
	return true

func carriers(w,count: int):
	while w.carriers.size() < count and w.idle_count() > 0:
		if not w.request_carrier():
			break

func wait_victory(w,limit: int = 2400) -> bool:
	for i in range(limit):
		if w.mission_won:
			return true
		w.step()
	failure = "economic goals not reached"
	return w.mission_won

func grow(w,target: int) -> bool:
	for i in range(900):
		if w.population >= target:
			return true
		w.step()
	failure = "population failed to reach "+str(target)
	return false

func play(w,id: int) -> bool:
	match id:
		0:
			if not construct(w,["house","farm"]): return false
		1:
			carriers(w,4)
			if not construct(w,["orchard","farm","mill","bakery"]): return false
		2:
			carriers(w,5)
			if not construct(w,["orchard","woodcutter","sawmill","quarry"]): return false
		3:
			carriers(w,4)
			if not construct(w,["orchard","garden","house","house"]): return false
		4:
			carriers(w,5)
			if not construct(w,["orchard","quarry","claypit","brickworks"]): return false
		5:
			carriers(w,5)
			if not construct(w,["orchard","farm","sheepfold","weaver","pigsty","butcher"]): return false
		6:
			carriers(w,4)
			if not construct(w,["orchard","woodcutter","sawmill"]): return false
			var market = place(w,"market")
			if market.x < 0: return false
			if not w.set_trade_rule(market,"wood",false,30):
				failure = "export rule"
				return false
		7:
			carriers(w,4)
			if not construct(w,["orchard","garden"]): return false
		8:
			carriers(w,4)
			if not construct(w,["orchard","garden","apiary","house","house","house","warehouse","warehouse"]): return false
		9:
			# Reserve avenues before surrounding the town hall with buildings.
			for direction in World.DIRS:
				for distance in range(1,8):
					var cell = World.HALL+direction*distance
					var ground = w.terrain.get(cell,"")
					if ground not in ["grass","water"]:
						break
					if not w.build(cell,"bridge" if ground == "water" else "road"):
						failure = "cannot establish main avenue"
						return false
			carriers(w,4)
			if not construct(w,["orchard","garden","apiary","house","house","house","woodcutter","sawmill","quarry"]): return false
			if not grow(w,20): return false
			carriers(w,8)
			if not construct(w,["farm","sheepfold","weaver","claypit","brickworks"]): return false
			var market = place(w,"market")
			if market.x < 0: return false
			if not w.set_trade_rule(market,"wood",false,35):
				failure = "final export rule"
				return false
			if not grow(w,24): return false
			carriers(w,10)
	return wait_victory(w)
