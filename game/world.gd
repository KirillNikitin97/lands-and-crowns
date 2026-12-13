extends RefCounted

const SIZE = 32
const HALL = Vector2i(15,15)
const DIRS = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const GOODS = ["bread","flour","grain","wood","stone"]
const CAPACITY = 12
const DEFINITIONS = {
	"road": {"name": "Дорога", "wood": 1, "stone": 0},
	"house": {"name": "Дом", "wood": 8, "stone": 3},
	"woodcutter": {"name": "Лесоруб", "wood": 6, "stone": 2},
	"quarry": {"name": "Каменоломня", "wood": 8, "stone": 0},
	"farm": {"name": "Ферма", "wood": 8, "stone": 2},
	"mill": {"name": "Мельница", "wood": 10, "stone": 5},
	"bakery": {"name": "Пекарня", "wood": 8, "stone": 6},
	"warehouse": {"name": "Склад", "wood": 10, "stone": 5}
}
const OUTPUTS = {"farm":"grain","mill":"flour","bakery":"bread","woodcutter":"wood","quarry":"stone"}
const INPUTS = {"mill":"grain","bakery":"flour"}

var stock = {"wood": 80, "stone": 45, "grain": 12, "flour": 0, "bread": 30}
var buildings = {}
var terrain = {}
var inventory = {}
var carriers: Array[Dictionary] = []
var sites = {}
var residents: Array[Dictionary] = []
var workers = {}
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

func _init():
	var rng = RandomNumberGenerator.new()
	rng.seed = 74531
	for y in range(SIZE):
		for x in range(SIZE):
			var p = Vector2i(x, y)
			var river_x = 25 + int(round(sin(y * 0.3) * 2))
			var kind = "grass"
			if abs(x - river_x) <= 1:
				kind = "water"
			elif x < 8 and rng.randf() < 0.55:
				kind = "forest"
			elif y < 5 and x > 12 and x < 23 and rng.randf() < 0.55:
				kind = "rock"
			terrain[p] = kind
	buildings[HALL] = "hall"
	inventory[HALL] = stock.duplicate()
	for i in range(population):
		residents.append({"id":i+1,"role":"carrier" if i < 3 else "idle","workplace":HALL})
	for i in range(3):
		carriers.append({"id":i+1,"pos":HALL,"prev":HALL,"path":[],"job":{}})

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
		amount -= used
		if amount == 0:
			break

func can_build(p: Vector2i, kind: String) -> bool:
	if not DEFINITIONS.has(kind) or terrain.get(p, "") != "grass" or buildings.has(p):
		return false
	var d = DEFINITIONS[kind]
	return stock.wood >= d.wood and stock.stone >= d.stone

func build(p: Vector2i, kind: String) -> bool:
	if not can_build(p, kind):
		return false
	var d = DEFINITIONS[kind]
	buildings[p] = kind
	if kind == "road":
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
				if p == start and buildings.get(start) != "road" and buildings.get(finish) != "road":
					continue
				parent[n] = p
				var result = [n]
				while n != start:
					n = parent[n]
					result.push_front(n)
				return result
			if buildings.get(n,"") == "road":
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
	items[good] = items.get(good,0)+amount

func _assign(carrier: Dictionary):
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
			if not is_storage(source) and OUTPUTS.get(source_kind,"") != good:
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
				elif INPUTS.get(target_kind,"") == good:
					demand = 6-inventory[target].get(good,0)-reserved(target,good,true)
				elif not is_storage(source) and is_storage(target):
					demand = (100000 if target_kind == "hall" else 60)-inventory[target].get(good,0)-reserved(target,good,true)
					priority = 100
				if demand <= 0:
					continue
				var second = route(source,target)
				if second.is_empty():
					continue
				var score = priority + first.size()+second.size()
				if score < best_score:
					best_score = score
					best = {"source":source,"target":target,"good":good,"amount":mini(3,mini(demand,available)),"loaded":false,"first":first,"second":second}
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

func step():
	ticks += 1
	for carrier in carriers:
		carrier.prev = carrier.pos
		if not carrier.path.is_empty():
			carrier.pos = carrier.path.pop_front()
		_arrive(carrier)
	_assign_workers()
	_advance_sites()
	for p in inventory:
		if sites.has(p) or not workers.has(p):
			continue
		match buildings[p]:
			"woodcutter":
				if nearby(p,"forest"):
					_produce(p,"wood",2)
			"quarry":
				if nearby(p,"rock"):
					_produce(p,"stone",2)
			"farm":
				_produce(p,"grain",3)
			"mill":
				_produce(p,"flour",2,"grain")
			"bakery":
				_produce(p,"bread",3,"flour")
	for carrier in carriers:
		if carrier.job.is_empty():
			_assign(carrier)
	_refresh_stock()
	if ticks % 8 == 0:
		day += 1

		var need = int(ceil(population/4.0))
		var fed = stock.bread >= need
		_spend("bread",mini(stock.bread,need))
		hungry_days = 0 if fed else hungry_days+1
		_refresh_stock()
		if fed and day % 3 == 0 and population < housing_capacity() and stock.bread >= need:
			population += 1
			residents.append({"id":population,"role":"idle","workplace":HALL})
	_update_campaign()

func building_status(p: Vector2i) -> String:
	var kind: String = buildings.get(p,"")
	if kind == "":
		return ""
	if kind == "road":
		return "Дорога"
	var name = "Ратуша" if kind == "hall" else DEFINITIONS[kind].name
	var lines = [name]
	if sites.has(p):
		var site: Dictionary = sites[p]
		lines.append("Стройка: %d/3" % site.progress)
		lines.append("Дерево %d/%d · камень %d/%d" % [inventory[p].get("wood",0),site.wood,inventory[p].get("stone",0),site.stone])
	elif OUTPUTS.has(kind):
		lines.append("Работник назначен" if workers.has(p) else "Нет работника")
	if route(HALL,p).is_empty():
		lines.append("Нет связи с ратушей по дорогам")
	var labels = {"wood":"Дерево","stone":"Камень","grain":"Зерно","flour":"Мука","bread":"Хлеб"}
	for good in GOODS:
		var amount = inventory[p].get(good,0)
		if amount > 0 or OUTPUTS.get(kind,"") == good or INPUTS.get(kind,"") == good:
			lines.append("%s: %d" % [labels[good],amount])
	return "\n".join(lines)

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
	workers.clear()
	for person in residents:
		if person.role != "carrier":
			person.role = "idle"
			person.workplace = HALL
	var tasks: Array = []
	for p in sites:
		if _materials_ready(p) and not route(HALL,p).is_empty():
			tasks.append(p)
	for p in buildings:
		if OUTPUTS.has(buildings[p]) and not sites.has(p) and not route(HALL,p).is_empty():
			tasks.append(p)
	for p in tasks:
		for person in residents:
			if person.role == "idle":
				person.role = "builder" if sites.has(p) else buildings[p]
				person.workplace = p
				workers[p] = person.id
				break

func _advance_sites():
	for p in sites.keys():
		if not workers.has(p) or not _materials_ready(p):
			continue
		sites[p].progress += 1
		if sites[p].progress >= 3:
			inventory[p].clear()
			sites.erase(p)
			workers.erase(p)

func _count_completed(kind: String) -> int:
	var count = 0
	for p in buildings:
		if buildings[p] == kind and not sites.has(p) and not route(HALL,p).is_empty():
			count += 1
	return count

func _update_campaign():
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
	return {"version":1,"buildings":buildings.duplicate(true),"inventory":inventory.duplicate(true),"sites":sites.duplicate(true),"carriers":carriers.duplicate(true),"residents":residents.duplicate(true),"delivered":delivered.duplicate(true),"population":population,"day":day,"ticks":ticks,"hungry_days":hungry_days,"campaign_stage":campaign_stage}

func restore(data: Dictionary) -> bool:
	if data.get("version") != 1:
		return false
	for field in ["buildings","inventory","sites","delivered"]:
		if not data.get(field) is Dictionary:
			return false
	for field in ["carriers","residents"]:
		if not data.get(field) is Array:
			return false
	for field in ["population","day","ticks","hungry_days","campaign_stage"]:
		if not data.get(field) is int or data[field] < 0:
			return false
	if data.buildings.get(HALL) != "hall" or not data.inventory.has(HALL) or data.residents.size() != data.population or data.carriers.size() != 3 or data.campaign_stage > GOALS.size():
		return false
	for p in data.buildings:
		if not p is Vector2i or terrain.get(p,"") != "grass" or (p != HALL and not DEFINITIONS.has(data.buildings[p])):
			return false
	for p in data.inventory:
		if not data.buildings.has(p) or not data.inventory[p] is Dictionary:
			return false
		for good in data.inventory[p]:
			if good not in GOODS or not data.inventory[p][good] is int or data.inventory[p][good] < 0:
				return false
	for p in data.buildings:
		if data.buildings[p] != "road" and not data.inventory.has(p):
			return false
	for p in data.sites:
		if not data.inventory.has(p) or p == HALL or not data.sites[p] is Dictionary:
			return false
		for field in ["wood","stone","progress"]:
			if not data.sites[p].get(field) is int or data.sites[p][field] < 0:
				return false
	for good in GOODS:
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
	buildings = data.buildings.duplicate(true)
	inventory = data.inventory.duplicate(true)
	sites = data.sites.duplicate(true)
	carriers.assign(data.carriers.duplicate(true))
	residents.assign(data.residents.duplicate(true))
	delivered = data.delivered.duplicate(true)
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
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path)) == OK

func load_game(path: String = "user://peaceful.save") -> bool:
	var file = FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() > 8*1024*1024:
		return false
	var data = file.get_var(false)
	file.close()
	return data is Dictionary and restore(data)
