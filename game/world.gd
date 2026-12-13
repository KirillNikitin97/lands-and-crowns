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
var population = 12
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
	for i in range(3):
		carriers.append({"pos":HALL,"prev":HALL,"path":[],"job":{}})

func is_storage(p: Vector2i) -> bool:
	return buildings.get(p,"") in ["hall","warehouse"]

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
	_spend("wood",d.wood)
	_spend("stone",d.stone)
	buildings[p] = kind
	if kind != "road":
		inventory[p] = {}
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
				if INPUTS.get(target_kind,"") == good:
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
		carrier.job = {}

func step():
	ticks += 1
	for carrier in carriers:
		carrier.prev = carrier.pos
		if not carrier.path.is_empty():
			carrier.pos = carrier.path.pop_front()
		_arrive(carrier)
	for p in inventory:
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
		_spend("bread",mini(stock.bread,int(ceil(population/4.0))))
		_refresh_stock()

func building_status(p: Vector2i) -> String:
	var kind: String = buildings.get(p,"")
	if kind == "":
		return ""
	if kind == "road":
		return "Дорога"
	var name = "Ратуша" if kind == "hall" else DEFINITIONS[kind].name
	var lines = [name]
	if route(HALL,p).is_empty():
		lines.append("Нет связи с ратушей по дорогам")
	var labels = {"wood":"Дерево","stone":"Камень","grain":"Зерно","flour":"Мука","bread":"Хлеб"}
	for good in GOODS:
		var amount = inventory[p].get(good,0)
		if amount > 0 or OUTPUTS.get(kind,"") == good or INPUTS.get(kind,"") == good:
			lines.append("%s: %d" % [labels[good],amount])
	return "\n".join(lines)
