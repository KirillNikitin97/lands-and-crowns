extends RefCounted

const SIZE = 32
const DEFINITIONS = {
	"road": {"name": "Дорога", "wood": 1, "stone": 0},
	"house": {"name": "Дом", "wood": 8, "stone": 3},
	"woodcutter": {"name": "Лесоруб", "wood": 6, "stone": 2},
	"quarry": {"name": "Каменоломня", "wood": 8, "stone": 0},
	"farm": {"name": "Ферма", "wood": 8, "stone": 2},
	"mill": {"name": "Мельница", "wood": 10, "stone": 5},
	"bakery": {"name": "Пекарня", "wood": 8, "stone": 6}
}

var stock = {"wood": 80, "stone": 45, "grain": 12, "flour": 0, "bread": 30}
var buildings = {}
var terrain = {}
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
	buildings[Vector2i(15, 15)] = "hall"

func can_build(p: Vector2i, kind: String) -> bool:
	if not DEFINITIONS.has(kind) or terrain.get(p, "") != "grass" or buildings.has(p):
		return false
	var d = DEFINITIONS[kind]
	return stock.wood >= d.wood and stock.stone >= d.stone

func build(p: Vector2i, kind: String) -> bool:
	if not can_build(p, kind):
		return false
	var d = DEFINITIONS[kind]
	stock.wood -= d.wood
	stock.stone -= d.stone
	buildings[p] = kind
	return true

func nearby(p: Vector2i, kind: String) -> bool:
	for y in range(-3, 4):
		for x in range(-3, 4):
			if terrain.get(p + Vector2i(x,y), "") == kind:
				return true
	return false

func step():
	ticks += 1
	# Production phases are deterministic and independent of placement order.
	for p in buildings:
		match buildings[p]:
			"woodcutter":
				if nearby(p, "forest"):
					stock.wood += 2
			"quarry":
				if nearby(p, "rock"):
					stock.stone += 2
			"farm":
				stock.grain += 3
	for p in buildings:
		if buildings[p] == "mill" and stock.grain >= 2:
			stock.grain -= 2
			stock.flour += 2
	for p in buildings:
		if buildings[p] == "bakery" and stock.flour >= 2:
			stock.flour -= 2
			stock.bread += 3
	if ticks % 8 == 0:
		day += 1
		stock.bread = maxi(0, stock.bread - int(ceil(population / 4.0)))
