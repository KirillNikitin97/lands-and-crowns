extends RefCounted

const Mission = preload("res://game/missions.gd")
const SIZE = 128
const TRADE_PRICES = {"bread":3,"fish":3,"vegetables":2,"meat":4,"flour":2,"grain":1,"wood":3,"stone":3,"logs":1,"pigs":3,"wool":2,"cloth":5,"clay":1,"bricks":4,"apples":3,"honey":5,"milk":3,"cheese":5,"pots":4,"clothes":6}
const LOT = 6
const HALL = Vector2i(15,15)
const DIRS = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const GOODS = ["bread","fish","vegetables","meat","flour","grain","wood","stone","logs","pigs","wool","cloth","clay","bricks","apples","honey","milk","cheese","pots","clothes"]
const FOODS = ["bread","fish","vegetables","meat","apples","honey","milk","cheese"]
const SERVICES = ["well","tavern","chapel","clinic","school"]
const LABELS = {"bread":"Хлеб","fish":"Рыба","vegetables":"Овощи","meat":"Мясо","flour":"Мука","grain":"Зерно","wood":"Доски","stone":"Камень","logs":"Брёвна","pigs":"Свиньи","wool":"Шерсть","cloth":"Ткань","clay":"Глина","bricks":"Кирпич","apples":"Яблоки","honey":"Мёд","milk":"Молоко","cheese":"Сыр","pots":"Посуда","clothes":"Одежда"}
const CAPACITY = 12
const DEFINITIONS = {
	"road": {"name": "Дорога", "wood": 1, "stone": 0},
	"house": {"name": "Дом", "wood": 8, "stone": 3},
	"woodcutter": {"name": "Лесоруб", "wood": 6, "stone": 2},
	"quarry": {"name": "Каменоломня", "wood": 8, "stone": 0},
	"farm": {"name": "Ферма", "wood": 8, "stone": 2},
	"mill": {"name": "Мельница", "wood": 10, "stone": 5},
	"bakery": {"name": "Пекарня", "wood": 8, "stone": 6},
	"warehouse": {"name": "Склад", "wood": 10, "stone": 5},
	"sawmill": {"name": "Лесопилка", "wood": 6, "stone": 3},
	"fishery": {"name": "Рыбацкая хижина", "wood": 5, "stone": 1},
	"garden": {"name": "Огород", "wood": 4, "stone": 1},
	"pigsty": {"name": "Свиноферма", "wood": 7, "stone": 2},
	"butcher": {"name": "Мясная лавка", "wood": 7, "stone": 4},
	"sheepfold": {"name": "Овчарня", "wood": 7, "stone": 2},
	"weaver": {"name": "Ткацкая", "wood": 7, "stone": 4},
	"claypit": {"name": "Глиняный карьер", "wood": 5, "stone": 1},
	"brickworks": {"name": "Кирпичный цех", "wood": 8, "stone": 4},
	"market": {"name": "Рынок", "wood": 8, "stone": 4},
	"bridge": {"name": "Мост", "wood": 3, "stone": 1},
	"well": {"name": "Колодец", "wood": 3, "stone": 5},
	"tavern": {"name": "Трактир", "wood": 10, "stone": 5},
	"chapel": {"name": "Церковь", "wood": 12, "stone": 12},
	"clinic": {"name": "Лечебница", "wood": 10, "stone": 6},
	"school": {"name": "Школа", "wood": 10, "stone": 5},
	"orchard": {"name": "Плодовый сад", "wood": 5, "stone": 1},
	"apiary": {"name": "Пасека", "wood": 5, "stone": 1},
	"cattle": {"name": "Коровник", "wood": 9, "stone": 3},
	"cheesemaker": {"name": "Сыроварня", "wood": 8, "stone": 4},
	"pottery": {"name": "Гончарная", "wood": 7, "stone": 4},
	"tailor": {"name": "Портняжная", "wood": 8, "stone": 4}
}
const OUTPUTS = {"farm":"grain","mill":"flour","bakery":"bread","woodcutter":"logs","quarry":"stone","sawmill":"wood","fishery":"fish","garden":"vegetables","pigsty":"pigs","butcher":"meat","sheepfold":"wool","weaver":"cloth","claypit":"clay","brickworks":"bricks","orchard":"apples","apiary":"honey","cattle":"milk","cheesemaker":"cheese","pottery":"pots","tailor":"clothes"}
const INPUTS = {"mill":"grain","bakery":"flour","sawmill":"logs","pigsty":"grain","butcher":"pigs","sheepfold":"grain","weaver":"wool","brickworks":"clay","cattle":"grain","cheesemaker":"milk","pottery":"clay","tailor":"cloth"}
const RECIPES = {
	"farm":3,"mill":2,"bakery":3,"woodcutter":3,"quarry":2,"sawmill":3,
	"fishery":3,"garden":2,"pigsty":2,"butcher":3,"sheepfold":2,"weaver":2,"claypit":3,"brickworks":2,"orchard":3,"apiary":2,"cattle":3,"cheesemaker":2,"pottery":2,"tailor":2
}
const TERRAIN_NEEDS = {"woodcutter":"forest","quarry":"rock","fishery":"water","claypit":"water"}

var stock = {"wood": 80, "stone": 45, "grain": 12, "flour": 0, "bread": 30}
var buildings = {}
var terrain = {}
var inventory = {}
var carriers: Array[Dictionary] = []
var sites = {}
var residents: Array[Dictionary] = []
var workers = {}
var journeys = {}
var produced = {}
var consumed = {}
var gold = 60
var exports = 0
var imports = 0
var orders = {}
var trade_rules = {}
var route_cache = {}
var desired_carriers = 3
var mission_id = -1
var mission_won = false
var victory_day = 0
var winter_streak = 0
var winter_record = 0
var delivered = {"wood":0,"stone":0,"grain":0,"flour":0,"bread":0}
var hungry_days = 0
var campaign_stage = 0
var population = 12
const GOALS = [
	{"title":"1. Первое поселение","description":"Постройте связанный дорогой жилой дом и завершите строительство фермы."},
	{"title":"2. Хлеб насущный","description":"Доставьте на склады 12 единиц собственного хлеба."},
	{"title":"3. Ремесленный город","description":"Доставьте на склады по 12 единиц добытого дерева и камня."},
	{"title":"4. Процветание","description":"Достигните 20 жителей и запасов: хлеб 30, дерево 40, камень 25. Не допускайте голода."}
]
var day = 1
var ticks = 0

func _init(id: int = -1):
	mission_id = clampi(id,-1,Mission.LIST.size()-1)
	terrain = _terrain_for(mission_id)
	if mission_id >= 0:
		var spec: Dictionary = Mission.LIST[mission_id]
		stock.wood = spec.wood
		stock.stone = spec.stone
		stock.bread = spec.food
		gold = spec.gold
		if mission_id == 7:
			day = 19
			ticks = 18*8
	for good in GOODS:
		produced[good] = 0
		consumed[good] = 0
		if not stock.has(good):
			stock[good] = 0
		if not delivered.has(good):
			delivered[good] = 0
	buildings[HALL] = "hall"
	inventory[HALL] = stock.duplicate()
	for i in range(population):
		residents.append({"id":i+1,"role":"carrier" if i < 3 else "idle","workplace":HALL})
	for i in range(3):
		carriers.append({"id":i+1,"pos":HALL,"prev":HALL,"path":[],"job":{}})
	_assign_workers()

func _terrain_for(id: int) -> Dictionary:
	var terrain_data = {}
	var rng = RandomNumberGenerator.new()
	rng.seed = 74531
	for y in range(32):
		for x in range(32):
			var p = Vector2i(x, y)
			var river_x = 25 + int(round(sin(y * 0.3) * 2))
			var kind = "grass"
			if abs(x - river_x) <= 1:
				kind = "water"
			elif x < 8 and rng.randf() < 0.55:
				kind = "forest"
			elif y < 5 and x > 12 and x < 23 and rng.randf() < 0.55:
				kind = "rock"
			terrain_data[p] = kind
	# Preserve the exact old 64x64 generation and RNG order.
	for y in range(64):
		for x in range(64):
			var p = Vector2i(x,y)
			if terrain_data.has(p):
				continue
			var river_x = 25 + int(round(sin(y*0.3)*2))
			var kind = "grass"
			if abs(x-river_x) <= 1:
				kind = "water"
			elif (x < 8 or x > 53 or y > 48) and rng.randf() < 0.55:
				kind = "forest"
			elif (y < 7 or y > 52) and rng.randf() < 0.35:
				kind = "rock"
			terrain_data[p] = kind
	if id >= 0:
		# Distinct seeds and resource belts, with a clear starting zone.
		rng.seed = 91117+id*1733
		for y in range(64):
			for x in range(64):
				var p = Vector2i(x,y)
				if abs(x-15) <= 4 and abs(y-15) <= 4:
					terrain_data[p] = "grass"
				elif terrain_data[p] != "water":
					if (x < 11+id%3 or y > 45-id) and rng.randf() < 0.30:
						terrain_data[p] = "forest"
					elif (y < 10+id%4 or x > 51-id%4) and rng.randf() < 0.24:
						terrain_data[p] = "rock"
		# Guaranteed nearby deposits, shifted between scenarios.
		for i in range(4):
			terrain_data[Vector2i(10-id%2,13+i)] = "forest"
			terrain_data[Vector2i(13+i,10-id%2)] = "rock"
	# Independent extension: old save coordinates keep their original terrain.
	rng.seed = 181331+id*1733
	for y in range(SIZE):
		for x in range(SIZE):
			var p = Vector2i(x,y)
			if terrain_data.has(p):
				continue
			var river_x = 25+int(round(sin(y*0.3)*2))
			var second_river = 92+int(round(sin(y*0.12)*5))
			var kind = "grass"
			if abs(x-river_x) <= 1 or abs(x-second_river) <= 1:
				kind = "water"
			elif (x < 12 or x > 110 or y > 94 or (x > 70 and y < 22)) and rng.randf() < 0.6:
				kind = "forest"
			elif (y > 115 or (x > 70 and y > 65 and y < 80)) and rng.randf() < 0.45:
				kind = "rock"
			terrain_data[p] = kind
	return terrain_data

func is_storage(p: Vector2i) -> bool:
	return not sites.has(p) and buildings.get(p,"") in ["hall","warehouse"]

func _refresh_stock():
	for good in GOODS:
		stock[good] = 0
		for p in inventory:
			if is_storage(p):
				stock[good] += inventory[p].get(good,0) - reserved(p,good,false)

func _spend(good: String, amount: int):
	for p in inventory:
		if not is_storage(p):
			continue
		var available = maxi(0,inventory[p].get(good,0)-reserved(p,good,false))
		var used = mini(amount,available)
		inventory[p][good] = inventory[p].get(good,0)-used
		consumed[good] = consumed.get(good,0)+used
		amount -= used
		if amount == 0:
			break

func can_build(p: Vector2i, kind: String) -> bool:
	if not DEFINITIONS.has(kind) or terrain.get(p, "") != ("water" if kind == "bridge" else "grass") or buildings.has(p):
		return false
	var d = DEFINITIONS[kind]
	return build_budget("wood") >= d.wood and build_budget("stone") >= d.stone

func build(p: Vector2i, kind: String) -> bool:
	if not can_build(p, kind):
		return false
	var d = DEFINITIONS[kind]
	buildings[p] = kind
	route_cache.clear()
	if kind in ["road","bridge"]:
		_spend("wood",d.wood)
		_spend("stone",d.stone)
	else:
		inventory[p] = {}
		sites[p] = {"wood":d.wood,"stone":d.stone,"progress":0}
	_refresh_stock()
	return true

func nearby(p: Vector2i, kind: String) -> bool:
	for y in range(-3, 4):
		for x in range(-3, 4):
			if terrain.get(p + Vector2i(x,y), "") == kind:
				return true
	return false

# Shortest route on an unweighted four-neighbour road graph.
# A building is an endpoint, never a shortcut through another building.
func route(start: Vector2i, finish: Vector2i) -> Array:
	var key = Vector4i(start.x,start.y,finish.x,finish.y)
	if not route_cache.has(key):
		if route_cache.size() >= 8192:
			route_cache.clear()
		route_cache[key] = _find_route(start,finish)
	return route_cache[key]

func _find_route(start: Vector2i, finish: Vector2i) -> Array:
	if start == finish:
		return [start]
	if not buildings.has(start) or not buildings.has(finish):
		return []
	var queue: Array[Vector2i] = [start]
	var parent = {start:start}
	var cursor = 0
	while cursor < queue.size():
		var p = queue[cursor]
		cursor += 1
		for d in DIRS:
			var n: Vector2i = p+d
			if parent.has(n):
				continue
			if n == finish:
				# Distinct buildings must have a road between them.
				if p == start and buildings.get(start) not in ["road","bridge"] and buildings.get(finish) not in ["road","bridge"]:
					continue
				parent[n] = p
				var result = [n]
				while n != start:
					n = parent[n]
					result.push_front(n)
				return result
			if buildings.get(n,"") in ["road","bridge"]:
				parent[n] = p
				queue.append(n)
	return []

func reserved(p: Vector2i, good: String, incoming: bool) -> int:
	var total = 0
	for carrier in carriers:
		var j: Dictionary = carrier.job
		if j.is_empty() or j.good != good:
			continue
		if incoming and j.target == p:
			total += j.amount
		elif not incoming and j.source == p and not j.loaded:
			total += j.amount
	return total

func _produce(p: Vector2i, good: String, amount: int, input: String = ""):
	var items: Dictionary = inventory[p]
	if items.get(good,0)+amount > CAPACITY:
		return
	if input != "":
		if items.get(input,0) < 2:
			return
		items[input] -= 2
		consumed[input] = consumed.get(input,0)+2
	items[good] = items.get(good,0)+amount
	produced[good] = produced.get(good,0)+amount

func _assign(carrier: Dictionary):
	var projected = {}
	for good in GOODS:
		projected[good] = 0
	for p in inventory:
		if is_storage(p):
			for good in GOODS:
				projected[good] += maxi(0,inventory[p].get(good,0)-reserved(p,good,false))+reserved(p,good,true)
	var projected_food = 0
	for good in FOODS:
		projected_food += projected[good]
	var food_target = int(ceil(population/4.0))*4
	var best: Dictionary = {}
	var best_score = 1000000
	for source in inventory:
		if sites.has(source):
			continue
		var source_kind: String = buildings[source]
		var first: Array = route(carrier.pos,source)
		if first.is_empty():
			continue
		for good in GOODS:
			if not is_storage(source) and OUTPUTS.get(source_kind,"") != good and not (source_kind == "market" and not orders.has(source)):
				continue
			var available = inventory[source].get(good,0)-reserved(source,good,false)
			if available <= 0:
				continue
			for target in inventory:
				if source == target:
					continue
				var target_kind: String = buildings[target]
				var demand = 0
				var priority = 0
				if sites.has(target):
					demand = sites[target].get(good,0)-inventory[target].get(good,0)-reserved(target,good,true)
					priority = -200
				elif target_kind == "market" and orders.has(target) and is_storage(source):
					var order: Dictionary = orders[target]
					if order.good == good:
						demand = LOT-inventory[target].get(good,0)-reserved(target,good,true)
						priority = -35
				elif INPUTS.get(target_kind,"") == good:
					demand = 6-inventory[target].get(good,0)-reserved(target,good,true)
					priority = -65 if inventory[target].get(good,0) < 2 else -25
					var output: String = OUTPUTS[target_kind]
					# Do not spend the entire logistics capacity refilling an already blocked factory.
					if inventory[target].get(output,0) >= CAPACITY-RECIPES[target_kind]+1:
						priority += 60
					elif output in ["cloth","bricks","clothes","pots"] and projected[output] < 24:
						priority -= 30
				elif not is_storage(source) and is_storage(target):
					demand = (100000 if target_kind == "hall" else 60)-inventory[target].get(good,0)-reserved(target,good,true)
					priority = storage_priority(good,projected[good],projected_food,food_target)
					# A full buffer matters, but cannot outweigh an urgent shortage.
					if available >= CAPACITY-3:
						priority -= 12
				if demand <= 0:
					continue
				var second = route(source,target)
				if second.is_empty():
					continue
				var score = priority + first.size()+second.size()-mini(6,mini(demand,available))*2
				if score < best_score:
					best_score = score
					best = {"source":source,"target":target,"good":good,"amount":mini(6,mini(demand,available)),"loaded":false,"first":first,"second":second}
	if not best.is_empty():
		carrier.job = best
		carrier.path = best.first.slice(1)
		_arrive(carrier)

func _arrive(carrier: Dictionary):
	if carrier.job.is_empty() or not carrier.path.is_empty():
		return
	var j: Dictionary = carrier.job
	if not j.loaded:
		inventory[j.source][j.good] -= j.amount
		j.loaded = true
		carrier.path = j.second.slice(1)
	else:
		var items: Dictionary = inventory[j.target]
		items[j.good] = items.get(j.good,0)+j.amount
		if is_storage(j.target) and OUTPUTS.get(buildings[j.source],"") == j.good:
			delivered[j.good] += j.amount
		carrier.job = {}
		_finish_trade(j.target)

func step():
	ticks += 1
	for carrier in carriers:
		carrier.prev = carrier.pos
		if not carrier.path.is_empty():
			carrier.pos = carrier.path.pop_front()
		_arrive(carrier)
	_assign_workers()
	_move_workers()
	_advance_sites()
	_assign_workers()
	for p in inventory:
		if sites.has(p) or not worker_arrived(p):
			continue

		var kind: String = buildings[p]
		if not RECIPES.has(kind):
			continue
		if TERRAIN_NEEDS.has(kind) and not nearby(p,TERRAIN_NEEDS[kind]):
			continue
		var amount: int = RECIPES[kind]
		if mission_id >= 0 and kind in ["farm","garden","orchard","apiary"]:
			match season_index():
				2: amount += 1
				3: amount = 1
		_produce(p,OUTPUTS[kind],amount,INPUTS.get(kind,""))
	for carrier in carriers:
		if carrier.job.is_empty():
			_assign(carrier)
	_refresh_stock()
	if ticks % 8 == 0:
		var previous_season = season_index()
		day += 1

		var need = int(ceil(population/4.0))

		var fed = food_stock() >= need
		var remaining = need
		# Rotate food types so alternative farms are useful.
		for offset in range(FOODS.size()):
			var good: String = FOODS[(day+offset)%FOODS.size()]
			var amount = mini(stock[good],remaining)
			_spend(good,amount)
			remaining -= amount
			if remaining == 0:
				break
		hungry_days = 0 if fed else hungry_days+1
		if mission_id >= 0 and previous_season == 3:
			winter_streak = winter_streak+1 if fed else 0
			winter_record = maxi(winter_record,winter_streak)
		else:
			winter_streak = 0
		_refresh_stock()
		if fed and day % growth_interval() == 0 and population < housing_capacity() and food_stock() >= need:
			population += 1
			residents.append({"id":population,"role":"idle","workplace":HALL})
	_recruit_carrier()
	_assign_workers()
	_process_trade_rules()
	_update_campaign()

func building_status(p: Vector2i) -> String:
	var kind: String = buildings.get(p,"")
	if kind == "":
		return ""
	if kind in ["road","bridge"]:
		return DEFINITIONS[kind].name
	var name = "Ратуша" if kind == "hall" else DEFINITIONS[kind].name
	var lines = [name]
	if sites.has(p):
		var site: Dictionary = sites[p]
		lines.append("Стройка: %d/3" % site.progress)
		lines.append("Дерево %d/%d · камень %d/%d" % [inventory[p].get("wood",0),site.wood,inventory[p].get("stone",0),site.stone])
	elif OUTPUTS.has(kind):
		lines.append("Работает" if worker_arrived(p) else ("Работник в пути" if workers.has(p) else "Нет работника"))
	elif kind in SERVICES:
		lines.append("Обслуживает жителей" if service_active(p) else "Требуется дорога и работник")
	elif kind == "market":
		if orders.has(p):
			var order: Dictionary = orders[p]
			lines.append("Продажа: %s %d/%d" % [LABELS[order.good],inventory[p].get(order.good,0),LOT])
		else:
			lines.append("Торговля доступна при наличии дороги")
		if trade_rules.has(p):
			var rule: Dictionary = trade_rules[p]
			lines.append("Автоторговля: %s %s, порог %d" % ["купить" if rule.buying else "продать",LABELS[rule.good],rule.threshold])
	if route(HALL,p).is_empty():
		lines.append("Нет связи с ратушей по дорогам")
	if TERRAIN_NEEDS.has(kind) and not nearby(p,TERRAIN_NEEDS[kind]):
		lines.append("Нет подходящего сырья рядом")
	for good in GOODS:
		var amount = inventory[p].get(good,0)
		if amount > 0 or OUTPUTS.get(kind,"") == good or INPUTS.get(kind,"") == good:
			lines.append("%s: %d" % [LABELS[good],amount])
	return "\n".join(lines)

func food_stock() -> int:
	var total = 0
	for good in FOODS:
		total += stock[good]
	return total

func housing_capacity() -> int:
	var capacity = 12
	for p in buildings:
		if buildings[p] == "house" and not sites.has(p) and not route(HALL,p).is_empty():
			capacity += 4
	return capacity

func idle_count() -> int:
	var count = 0
	for person in residents:
		if person.role == "idle":
			count += 1
	return count

func _materials_ready(p: Vector2i) -> bool:
	var site: Dictionary = sites[p]
	return inventory[p].get("wood",0) >= site.wood and inventory[p].get("stone",0) >= site.stone

func _assign_workers():
	var tasks: Array = []
	for p in sites:
		if _materials_ready(p) and not route(HALL,p).is_empty():
			tasks.append(p)
	for p in buildings:
		if (OUTPUTS.has(buildings[p]) or buildings[p] in SERVICES) and not sites.has(p) and not route(HALL,p).is_empty():
			tasks.append(p)
	workers.clear()
	# Retain a worker at a valid job rather than reassigning every tick.
	for person in residents:
		if person.role == "carrier":
			journeys.erase(person.id)
			continue
		var p: Vector2i = person.workplace
		if person.role != "idle" and p in tasks and not workers.has(p):
			workers[p] = person.id
			person.role = "builder" if sites.has(p) else buildings[p]
		else:
			person.role = "idle"
			person.workplace = HALL
	for p in tasks:
		if workers.has(p):
			continue
		for person in residents:
			if person.role == "idle":
				person.role = "builder" if sites.has(p) else buildings[p]
				person.workplace = p
				workers[p] = person.id
				break
	for person in residents:
		if person.role == "carrier":
			continue
		var id: int = person.id
		var destination: Vector2i = person.workplace
		if not journeys.has(id):
			journeys[id] = {"pos":HALL,"prev":HALL,"target":HALL,"path":[]}
		var trip: Dictionary = journeys[id]
		if trip.target != destination:
			trip.target = destination
			trip.path = route(trip.pos,destination).slice(1)

func _move_workers():
	for id in journeys:
		var trip: Dictionary = journeys[id]
		trip.prev = trip.pos
		if not trip.path.is_empty():
			trip.pos = trip.path.pop_front()

func worker_arrived(p: Vector2i) -> bool:
	if not workers.has(p):
		return false
	var id: int = workers[p]
	return journeys.has(id) and journeys[id].pos == p and journeys[id].path.is_empty()

func _advance_sites():
	for p in sites.keys():
		if not worker_arrived(p) or not _materials_ready(p):
			continue
		sites[p].progress += 1
		if sites[p].progress >= 3:
			for good in ["wood","stone"]:
				consumed[good] += inventory[p].get(good,0)
			inventory[p].clear()
			sites.erase(p)
			workers.erase(p)

func _count_completed(kind: String) -> int:
	var count = 0
	for p in buildings:
		if buildings[p] == kind and not sites.has(p) and not route(HALL,p).is_empty():
			count += 1
	return count

func weather_kind() -> String:
	# Deterministic: a saved game always resumes the same weather.
	var roll = (day*37+maxi(mission_id,0)*19)%11
	if roll < 3:
		return "snow" if mission_id >= 0 and season_index() == 3 else "rain"
	if roll == 3:
		return "fog"
	return "clear"

func daylight(tick_fraction: float = 0.0) -> float:
	var hour = fposmod(float(ticks)+clampf(tick_fraction,0,1),8.0)/8.0
	return 0.42+0.58*maxf(0.0,sin(hour*TAU))

func season_index() -> int:
	return Mission.season(day)

func season_name() -> String:
	return ["Весна","Лето","Осень","Зима"][season_index()] if mission_id >= 0 else "Свободная игра"

func _update_campaign():
	if mission_id >= 0:
		if mission_won:
			return
		for row in Mission.progress(mission_id,self):
			if row[1] < row[2]:
				return
		if hungry_days == 0:
			mission_won = true
			victory_day = day
		return
	match campaign_stage:
		0:
			if _count_completed("house") >= 1 and _count_completed("farm") >= 1:
				campaign_stage += 1
		1:
			if delivered.bread >= 12:
				campaign_stage += 1
		2:
			if delivered.wood >= 12 and delivered.stone >= 12:
				campaign_stage += 1
		3:
			if population >= 20 and stock.bread >= 30 and stock.wood >= 40 and stock.stone >= 25 and hungry_days == 0:
				campaign_stage += 1

func campaign_text() -> String:
	if mission_id >= 0:
		var spec: Dictionary = Mission.LIST[mission_id]
		if mission_won:
			return "ПОБЕДА! "+spec.name+"\nЗавершено: день %d. Можно продолжать игру." % victory_day
		var lines = [spec.name+" · "+spec.map,spec.goal]
		for row in Mission.progress(mission_id,self):
			lines.append("%s: %d/%d" % [row[0],row[1],row[2]])
		return "\n".join(lines)
	if campaign_stage >= GOALS.size():
		return "ПОБЕДА! Поселение процветает. Можно продолжать свободную игру."
	var goal: Dictionary = GOALS[campaign_stage]
	var progress = ""
	match campaign_stage:
		0:
			progress = "Дома: %d/1 · фермы: %d/1" % [_count_completed("house"),_count_completed("farm")]
		1:
			progress = "Хлеб доставлен: %d/12" % delivered.bread
		2:
			progress = "Дерево: %d/12 · камень: %d/12" % [delivered.wood,delivered.stone]
		3:
			progress = "Жители: %d/20 · хлеб: %d/30 · дерево: %d/40 · камень: %d/25" % [population,stock.bread,stock.wood,stock.stone]
	return goal.title + "\n" + goal.description + "\n" + progress

func snapshot() -> Dictionary:
	return {"version":7,"trade_rules":trade_rules.duplicate(true),"journeys":journeys.duplicate(true),"produced":produced.duplicate(true),"consumed":consumed.duplicate(true),"mission_id":mission_id,"mission_won":mission_won,"victory_day":victory_day,"winter_streak":winter_streak,"winter_record":winter_record,"gold":gold,"exports":exports,"imports":imports,"orders":orders.duplicate(true),"desired_carriers":desired_carriers,"buildings":buildings.duplicate(true),"inventory":inventory.duplicate(true),"sites":sites.duplicate(true),"carriers":carriers.duplicate(true),"residents":residents.duplicate(true),"delivered":delivered.duplicate(true),"population":population,"day":day,"ticks":ticks,"hungry_days":hungry_days,"campaign_stage":campaign_stage}

func restore(data: Dictionary) -> bool:
	if data.get("version") not in [1,2,3,4,5,6,7]:
		return false
	var restored_id = -1
	if data.get("version") >= 4:
		if not data.get("mission_id") is int or data.mission_id < -1 or data.mission_id >= Mission.LIST.size() or not data.get("mission_won") is bool:
			return false
		for field in ["victory_day","winter_streak","winter_record"]:
			if not data.get(field) is int or data[field] < 0:
				return false
		restored_id = data.mission_id
	var restored_terrain = _terrain_for(restored_id)
	for field in ["buildings","inventory","sites","delivered"]:
		if not data.get(field) is Dictionary:
			return false
	for field in ["carriers","residents"]:
		if not data.get(field) is Array:
			return false
	for field in ["population","day","ticks","hungry_days","campaign_stage"]:
		if not data.get(field) is int or data[field] < 0:
			return false
	if data.buildings.get(HALL) != "hall" or not data.inventory.has(HALL) or data.residents.size() != data.population or data.carriers.size() < 3 or data.carriers.size() > data.population or data.campaign_stage > GOALS.size():
		return false
	for p in data.buildings:
		if not p is Vector2i or restored_terrain.get(p,"") != ("water" if data.buildings[p] == "bridge" else "grass") or (p != HALL and not DEFINITIONS.has(data.buildings[p])):
			return false
	for p in data.inventory:
		if not data.buildings.has(p) or not data.inventory[p] is Dictionary:
			return false
		for good in data.inventory[p]:
			if good not in GOODS or not data.inventory[p][good] is int or data.inventory[p][good] < 0:
				return false
	for p in data.buildings:
		if data.buildings[p] not in ["road","bridge"] and not data.inventory.has(p):
			return false
	for p in data.sites:
		if not data.inventory.has(p) or p == HALL or not data.sites[p] is Dictionary:
			return false
		for field in ["wood","stone","progress"]:
			if not data.sites[p].get(field) is int or data.sites[p][field] < 0:
				return false
	for good in GOODS:
		if data.get("version") < 5 and not data.delivered.has(good):
			continue
		if not data.delivered.get(good) is int or data.delivered[good] < 0:
			return false
	for c in data.carriers:
		if not c is Dictionary or not data.buildings.has(c.get("pos")) or not data.buildings.has(c.get("prev")) or not c.get("path") is Array or not c.get("job") is Dictionary:
			return false
		for p in c.path:
			if not data.buildings.has(p):
				return false
		var j: Dictionary = c.job
		if not j.is_empty():
			if not data.inventory.has(j.get("source")) or not data.inventory.has(j.get("target")) or j.get("good") not in GOODS or not j.get("amount") is int or j.amount <= 0 or not j.get("loaded") is bool or not j.get("second") is Array:
				return false
	for person in data.residents:
		if not person is Dictionary or not person.get("id") is int or not person.get("role") is String or not data.buildings.has(person.get("workplace")):
			return false
	if data.get("version") >= 3:
		for field in ["gold","exports","imports","desired_carriers"]:
			if not data.get(field) is int or data[field] < 0:
				return false
		if data.desired_carriers < data.carriers.size() or data.desired_carriers > data.population or not data.get("orders") is Dictionary:
			return false
		for p in data.orders:
			if data.buildings.get(p) != "market" or data.sites.has(p) or not data.orders[p] is Dictionary or data.orders[p].get("good") not in GOODS:
				return false
	if data.get("version") >= 5:
		for field in ["produced","consumed"]:
			if not data.get(field) is Dictionary:
				return false
			for good in GOODS:
				if not data[field].get(good) is int or data[field][good] < 0:
					return false
	if data.get("version") >= 6:
		if not data.get("journeys") is Dictionary:
			return false
		for id in data.journeys:
			var trip = data.journeys[id]
			if not id is int or id < 1 or id > data.population or not trip is Dictionary or not trip.get("path") is Array:
				return false
			for field in ["pos","prev","target"]:
				if not data.buildings.has(trip.get(field)):
					return false
			for cell in trip.path:
				if not data.buildings.has(cell):
					return false
	if data.get("version") >= 7:
		if not data.get("trade_rules") is Dictionary:
			return false
		for p in data.trade_rules:
			var rule = data.trade_rules[p]
			if data.buildings.get(p) != "market" or data.sites.has(p) or not rule is Dictionary:
				return false
			if rule.get("good") not in GOODS or not rule.get("buying") is bool or not rule.get("threshold") is int or rule.threshold < 0 or rule.threshold > 999:
				return false
	trade_rules = data.get("trade_rules",{}).duplicate(true)
	journeys = data.get("journeys",{}).duplicate(true)
	produced = data.get("produced",{}).duplicate(true)
	consumed = data.get("consumed",{}).duplicate(true)
	for good in GOODS:
		if not produced.has(good):
			produced[good] = 0
		if not consumed.has(good):
			consumed[good] = 0
	mission_id = restored_id
	terrain = restored_terrain
	mission_won = data.get("mission_won",false)
	victory_day = data.get("victory_day",0)
	winter_streak = data.get("winter_streak",0)
	winter_record = data.get("winter_record",0)
	gold = data.get("gold",60)
	exports = data.get("exports",0)
	imports = data.get("imports",0)
	desired_carriers = data.get("desired_carriers",3)
	orders = data.get("orders",{}).duplicate(true)
	route_cache.clear()
	buildings = data.buildings.duplicate(true)
	inventory = data.inventory.duplicate(true)
	sites = data.sites.duplicate(true)
	carriers.assign(data.carriers.duplicate(true))
	residents.assign(data.residents.duplicate(true))
	delivered = data.delivered.duplicate(true)
	for good in GOODS:
		if not delivered.has(good):
			delivered[good] = 0
	population = data.population
	day = data.day
	ticks = data.ticks
	hungry_days = data.hungry_days
	campaign_stage = data.campaign_stage
	_assign_workers()
	_refresh_stock()
	return true

func save_game(path: String = "user://peaceful.save") -> bool:
	var file = FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(snapshot(),false)
	file.flush()
	var ok = file.get_error() == OK
	file.close()
	if not ok:
		return false
	var absolute = ProjectSettings.globalize_path(path)
	# Keep the last known valid generation. Never replace a good backup
	# with a damaged primary after recovery.
	if FileAccess.file_exists(path):
		var verifier = get_script().new()
		if verifier.load_game(path):
			if DirAccess.copy_absolute(absolute,absolute+".bak.tmp") != OK:
				return false
			if DirAccess.rename_absolute(absolute+".bak.tmp",absolute+".bak") != OK:
				return false
	return DirAccess.rename_absolute(absolute+".tmp",absolute) == OK

func load_with_recovery(path: String = "user://peaceful-auto.save") -> int:
	if load_game(path):
		return 1
	if load_game(path+".bak"):
		return 2
	return 0

func load_game(path: String = "user://peaceful.save") -> bool:
	var file = FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() > 8*1024*1024:
		return false
	var data = file.get_var(false)
	file.close()
	return data is Dictionary and restore(data)

func market_ready(p: Vector2i) -> bool:
	return buildings.get(p,"") == "market" and not sites.has(p) and not route(HALL,p).is_empty()

func trade_price(good: String, buying: bool) -> int:
	return LOT * (TRADE_PRICES.get(good,0) + (2 if buying else 0))

func market_empty(p: Vector2i) -> bool:
	if not inventory.has(p) or orders.has(p):
		return false
	for good in GOODS:
		if inventory[p].get(good,0) > 0 or reserved(p,good,true) > 0:
			return false
	return true

func trade(p: Vector2i, good: String, buying: bool) -> bool:
	if good not in GOODS or not market_ready(p) or not market_empty(p):
		return false
	var price = trade_price(good,buying)
	if buying:
		if gold < price:
			return false
		gold -= price
		imports += LOT
		inventory[p][good] = LOT
	else:
		if stock[good] < LOT:
			return false
		orders[p] = {"good":good}
	_refresh_stock()
	return true

func _finish_trade(p: Vector2i):
	if not orders.has(p):
		return
	var good: String = orders[p].good
	if inventory[p].get(good,0) < LOT:
		return
	inventory[p][good] -= LOT
	gold += trade_price(good,false)
	exports += LOT
	orders.erase(p)

func request_carrier() -> bool:
	if desired_carriers >= population or idle_count() <= desired_carriers-carriers.size():
		return false
	desired_carriers += 1
	_recruit_carrier()
	return true

func _recruit_carrier():
	if carriers.size() >= desired_carriers:
		return
	for person in residents:
		if person.role == "idle":
			person.role = "carrier"
			journeys.erase(person.id)
			person.workplace = HALL
			carriers.append({"id":person.id,"pos":HALL,"prev":HALL,"path":[],"job":{}})
			return

func service_active(p: Vector2i) -> bool:
	return buildings.get(p,"") in SERVICES and not sites.has(p) and worker_arrived(p) and not route(HALL,p).is_empty()

func service_coverage() -> Dictionary:
	var coverage = {}
	var housing = [HALL]
	for p in buildings:
		if buildings[p] == "house" and not sites.has(p) and not route(HALL,p).is_empty():
			housing.append(p)
	for kind in SERVICES:
		var covered = 0
		for home in housing:
			for p in buildings:
				if buildings[p] != kind or not service_active(p):
					continue
				var distance = route(home,p)
				if not distance.is_empty() and distance.size() <= 15:
					covered += 1
					break
		coverage[kind] = int(round(100.0*covered/housing.size()))
	return coverage

func satisfaction() -> int:
	var result = 35 if hungry_days > 0 else 65
	var coverage = service_coverage()
	for kind in SERVICES:
		result += int(coverage[kind]*0.07)
	return clampi(result,0,100)

func growth_interval() -> int:
	return 2 if satisfaction() >= 85 else 3

func economy_report() -> String:
	var rows = [logistics_report(),"","Ресурс — запас / произведено / израсходовано"]
	for good in GOODS:
		rows.append("%s — %d / %d / %d" % [LABELS[good],stock[good],produced.get(good,0),consumed.get(good,0)])
	rows.append("")
	rows.append("Обслуживание жилых зданий (по дорогам)")
	var coverage = service_coverage()
	for kind in SERVICES:
		rows.append("%s: %d%%" % [DEFINITIONS[kind].name,coverage[kind]])
	return "\n".join(rows)

func set_trade_rule(p: Vector2i,good: String,buying: bool,threshold: int) -> bool:
	if not market_ready(p) or good not in GOODS or threshold < 0 or threshold > 999:
		return false
	trade_rules[p] = {"good":good,"buying":buying,"threshold":threshold}
	return true

func clear_trade_rule(p: Vector2i):
	trade_rules.erase(p)

func _process_trade_rules():
	# One lot per market at a time; no repeated imports while goods wait for collection.
	for p in trade_rules:
		if not market_ready(p) or not market_empty(p):
			continue
		var rule: Dictionary = trade_rules[p]
		var good: String = rule.good
		if rule.buying:
			var incoming = 0
			for c in carriers:
				if not c.job.is_empty() and c.job.good == good and c.job.loaded:
					incoming += c.job.amount
			if stock[good]+incoming < rule.threshold and gold >= trade_price(good,true):
				trade(p,good,true)
		elif stock[good] >= rule.threshold+LOT:
			trade(p,good,false)

func logistics_report() -> String:
	var active = 0
	var loaded = 0
	for carrier in carriers:
		if not carrier.job.is_empty():
			active += 1
			if carrier.job.loaded:
				loaded += 1
	var lines = ["Носильщики: %d/%d заняты, %d с грузом" % [active,carriers.size(),loaded]]
	var blocked = 0
	for p in inventory:
		if sites.has(p) or not OUTPUTS.has(buildings[p]):
			continue
		var kind: String = buildings[p]
		var output: String = OUTPUTS[kind]
		if inventory[p].get(output,0) >= CAPACITY-RECIPES[kind]+1:
			lines.append("%s: переполнен склад продукции" % DEFINITIONS[kind].name)
			blocked += 1
		elif worker_arrived(p) and INPUTS.has(kind) and inventory[p].get(INPUTS[kind],0) < 2:
			lines.append("%s: не хватает сырья" % DEFINITIONS[kind].name)
			blocked += 1
	if blocked == 0:
		lines.append("Нет выявленных заторов производства")
	return "\n".join(lines)

func build_budget(good: String) -> int:
	var committed = 0
	for p in sites:
		committed += maxi(0,sites[p].get(good,0)-inventory[p].get(good,0)-reserved(p,good,true))
	return maxi(0,stock.get(good,0)-committed)

# Stock-aware delivery priority: low score is urgent. Surplus is still
# collected whenever higher-priority deliveries have been satisfied.
func storage_priority(good: String,amount: int,total_food: int,food_target: int) -> int:
	if good in FOODS:
		if total_food < food_target:
			return -95
		if good == "bread" and amount < 18:
			return -25
		return 5 if total_food < food_target*3 else 65
	if good in ["wood","stone"]:
		return -25 if amount < 40 else (10 if amount < 80 else 75)
	if good in ["cloth","bricks","clothes","pots"]:
		return -55 if amount < 24 else 65
	return 10 if amount < 24 else 70
