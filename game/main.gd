extends Node2D

const World = preload("res://game/world.gd")
const HALF_W = 32.0
const HALF_H = 16.0
var world = World.new()
var selected = "road"
var speed = 1
var inspected = Vector2i(-1,-1)
var elapsed = 0.0
var zoom_level = 1.0
var pan = Vector2.ZERO
var hover = Vector2i(-1,-1)
var dragging = false
var stats: Label
var hint: Label
var status: Label
var campaign: Label
var trade_panel: VBoxContainer
var trade_good: OptionButton
var trade_price_label: Label
var economy: Label
var minimap: TextureRect
var minimap_marker: ColorRect
var trade_note = ""

func _ready():
	pan = get_viewport_rect().size * 0.5
	pan.y -= 32 * HALF_H
	_make_ui()
	_refresh()

func _make_ui():
	var layer = CanvasLayer.new()
	add_child(layer)
	var top = PanelContainer.new()
	layer.add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 48
	var bar = HBoxContainer.new()
	top.add_child(bar)
	stats = Label.new()
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(stats)
	for value in [0,1,2,4]:
		var button = Button.new()
		button.text = "Пауза" if value == 0 else str(value) + "×"
		button.pressed.connect(_set_speed.bind(value))
		bar.add_child(button)
	var side = PanelContainer.new()
	layer.add_child(side)
	side.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	side.offset_left = -228
	side.offset_right = -12
	side.offset_top = -300
	side.offset_bottom = 300
	var column = VBoxContainer.new()
	side.add_child(column)
	var heading = Label.new()
	heading.text = "СТРОИТЕЛЬСТВО"
	column.add_child(heading)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0,240)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var catalog = VBoxContainer.new()
	catalog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(catalog)
	for kind in World.DEFINITIONS:
		var d = World.DEFINITIONS[kind]
		var button = Button.new()
		button.text = "%s · %dд / %dк" % [d.name, d.wood, d.stone]
		button.pressed.connect(_select.bind(kind))
		catalog.add_child(button)
	hint = Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	trade_panel = VBoxContainer.new()
	column.add_child(trade_panel)
	trade_good = OptionButton.new()
	for good in World.GOODS:
		trade_good.add_item(World.LABELS[good])
	trade_good.item_selected.connect(func(_index): _refresh())
	trade_panel.add_child(trade_good)
	trade_price_label = Label.new()
	trade_panel.add_child(trade_price_label)
	var trades = HBoxContainer.new()
	trade_panel.add_child(trades)
	for buying in [true,false]:
		var button = Button.new()
		button.text = "Купить 6" if buying else "Продать 6"
		button.pressed.connect(_trade.bind(buying))
		trades.add_child(button)
	var recruit = Button.new()
	recruit.text = "+ Носильщик"
	recruit.pressed.connect(_recruit)
	column.add_child(recruit)
	var actions = HBoxContainer.new()
	column.add_child(actions)
	var save_button = Button.new()
	save_button.text = "Сохранить"
	save_button.pressed.connect(_save)
	actions.add_child(save_button)
	var load_button = Button.new()
	load_button.text = "Загрузить"
	load_button.pressed.connect(_load)
	actions.add_child(load_button)
	var mission = PanelContainer.new()
	layer.add_child(mission)
	mission.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	mission.offset_left = 12
	mission.offset_top = 56
	mission.offset_right = 310
	mission.offset_bottom = 190
	campaign = Label.new()
	campaign.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission.add_child(campaign)
	var overview = PanelContainer.new()
	layer.add_child(overview)
	overview.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	overview.offset_left = 12
	overview.offset_top = -294
	overview.offset_right = 236
	overview.offset_bottom = -42
	var overview_box = VBoxContainer.new()
	overview.add_child(overview_box)
	economy = Label.new()
	economy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overview_box.add_child(economy)
	minimap = TextureRect.new()
	minimap.custom_minimum_size = Vector2(192,144)
	minimap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	minimap.stretch_mode = TextureRect.STRETCH_SCALE
	minimap.gui_input.connect(_minimap_input)
	overview_box.add_child(minimap)
	minimap_marker = ColorRect.new()
	minimap_marker.color = Color("#fff1ac")
	minimap_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_marker.size = Vector2(6,6)
	minimap.add_child(minimap_marker)
	var bottom = Label.new()
	layer.add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bottom.offset_top = -32
	bottom.offset_left = 12
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.text = "ЛКМ: строить   |   ПКМ: камера   |   Колесо: масштаб   |   WASD: камера"

func _select(kind):
	selected = kind
	_refresh()

func _set_speed(value):
	speed = value
	_refresh()

func _refresh():
	var s = world.stock
	stats.text = "  День %d  ·  Жители %d  ·  Дерево %d  Камень %d  Зерно %d  Мука %d  Хлеб %d  ·  Пища %d" % [world.day, world.population,s.wood,s.stone,s.grain,s.flour,s.bread,world.food_stock()]
	hint.text = "Выбрано: " + World.DEFINITIONS[selected].name + "\nСоединяйте производства дорогами. Носильщиков: %d" % world.carriers.size()
	campaign.text = world.campaign_text() + "\nЖильё: %d/%d · свободные: %d\n%s" % [world.population,world.housing_capacity(),world.idle_count(),"Голод: %d дн." % world.hungry_days if world.hungry_days > 0 else "Продовольствие: в норме"]
	trade_panel.visible = world.market_ready(inspected)
	if trade_panel.visible:
		var good: String = World.GOODS[trade_good.selected]
		trade_price_label.text = "Покупка %d / продажа %d" % [world.trade_price(good,true),world.trade_price(good,false)]
	economy.text = "Золото: %d · экспорт: %d\nИмпорт: %d · здания: %d\nНосильщики: %d/%d" % [world.gold,world.exports,world.imports,world.inventory.size(),world.carriers.size(),world.population]
	if world.buildings.has(inspected):
		status.text = world.building_status(inspected)
		if trade_panel.visible and trade_note != "":
			status.text += "\n" + trade_note
	_update_minimap()

func _trade(buying: bool):
	var good: String = World.GOODS[trade_good.selected]
	trade_note = "Заказ принят." if world.trade(inspected,good,buying) else "Недостаточно товара, золота или рынок занят."
	_refresh()

func _recruit():
	inspected = Vector2i(-1,-1)
	status.text = "Носильщик назначен." if world.request_carrier() else "Нет свободных жителей."
	_refresh()

func _update_minimap():
	var image = Image.create(World.SIZE,World.SIZE,false,Image.FORMAT_RGB8)
	var colors = {"grass":Color("#778b4d"),"forest":Color("#344f32"),"rock":Color("#97978a"),"water":Color("#51889f")}
	for p in world.terrain:
		image.set_pixel(p.x,p.y,colors[world.terrain[p]])
	for p in world.buildings:
		image.set_pixel(p.x,p.y,Color("#d8bb82") if world.buildings[p] in ["road","bridge"] else Color("#bc704c"))
	minimap.texture = ImageTexture.create_from_image(image)
	_update_marker()

func _update_marker():
	var cell = unproject(get_viewport_rect().size*0.5)
	var ratio = Vector2(cell)/float(World.SIZE)
	minimap_marker.position = (ratio*minimap.size).clamp(Vector2.ZERO,minimap.size-Vector2(6,6))

func _minimap_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var cell = event.position/minimap.size*World.SIZE
		pan += get_viewport_rect().size*0.5-project(cell)
		_update_marker()
		queue_redraw()

func _save():
	inspected = Vector2i(-1,-1)
	status.text = "Игра сохранена." if world.save_game() else "Не удалось сохранить игру."

func _load():
	inspected = Vector2i(-1,-1)
	if world.load_game():
		elapsed = 0.0
		speed = 0
		_refresh()
		queue_redraw()
		status.text = "Игра загружена. Пауза."
	else:
		status.text = "Сохранение отсутствует или повреждено."

func project(p: Vector2) -> Vector2:
	return pan + Vector2((p.x-p.y)*HALF_W,(p.x+p.y)*HALF_H)*zoom_level

func unproject(p: Vector2) -> Vector2i:
	var v = (p-pan)/zoom_level
	return Vector2i(roundi((v.x/HALF_W+v.y/HALF_H)*0.5),roundi((v.y/HALF_H-v.x/HALF_W)*0.5))

func _unhandled_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var old = zoom_level
			zoom_level = clampf(zoom_level * (1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.12),0.45,2.0)
			pan = event.position - (event.position-pan)*zoom_level/old
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var p = unproject(event.position)
			inspected = p
			trade_note = ""
			if not world.buildings.has(p):
				status.text = "Размещено." if world.build(p,selected) else "Здесь нельзя строить или не хватает ресурсов."
			_refresh()
	if event is InputEventMouseMotion:
		if dragging:
			pan += event.relative
		hover = unproject(event.position)
	_update_marker()
	queue_redraw()

func _process(delta):
	if dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		dragging = false
	var direction = Vector2(float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D)),float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S)))
	if direction != Vector2.ZERO:
		pan += direction.normalized() * delta * 500.0
		hover = unproject(get_viewport().get_mouse_position())
		_update_marker()
		queue_redraw()
	elapsed += delta * speed
	while elapsed >= 2.0:
		elapsed -= 2.0
		world.step()
		_refresh()
	if speed > 0:
		queue_redraw()

func _diamond(center: Vector2, color: Color):
	var w = HALF_W*zoom_level
	var h = HALF_H*zoom_level
	draw_colored_polygon(PackedVector2Array([center+Vector2(0,-h),center+Vector2(w,0),center+Vector2(0,h),center+Vector2(-w,0)]),color)

func _shape(center: Vector2, points: Array, color: Color):
	var vertices = PackedVector2Array()
	for p in points:
		vertices.append(center + p*zoom_level)
	draw_colored_polygon(vertices,color)

func _draw():
	draw_rect(get_viewport_rect(),Color("#283429"))
	for y in range(World.SIZE):
		for x in range(World.SIZE):
			var p = Vector2i(x,y)
			var c = project(Vector2(p))
			if not get_viewport_rect().grow(100*zoom_level).has_point(c):
				continue
			var kind = world.terrain[p]
			var color = Color("#75894a").lightened(float((x*13+y*7)%5)*0.017)
			if kind == "water":
				color = Color("#4b8297")
			elif kind == "forest":
				color = Color("#526b3a")
			elif kind == "rock":
				color = Color("#8a8b7b")
			_diamond(c,color)
			if world.buildings.get(p,"") in ["road","bridge"]:
				_diamond(c,Color("#b9a17c"))
			if p == hover:
				_diamond(c,Color("#a8cc75") if world.can_build(p,selected) else Color("#bc7771"))
	for depth in range(World.SIZE*2-1):
		for x in range(World.SIZE):
			var y = depth-x
			if y < 0 or y >= World.SIZE:
				continue
			var p = Vector2i(x,y)
			var c = project(Vector2(p))
			if not get_viewport_rect().grow(100*zoom_level).has_point(c):
				continue
			if world.terrain[p] == "forest":
				draw_line(c,c+Vector2(0,-15)*zoom_level,Color("#59452e"),4*zoom_level)
				_shape(c,[Vector2(-12,-10),Vector2(0,-38),Vector2(12,-10)],Color("#2f5234"))
			elif world.terrain[p] == "rock":
				_shape(c,[Vector2(-15,0),Vector2(-7,-17),Vector2(8,-20),Vector2(16,0)],Color("#b0aea0"))
			var kind = world.buildings.get(p,"")
			if world.sites.has(p):
				_diamond(c,Color("#a58a61"))
				for offset in [Vector2(-13,-3),Vector2(12,-3)]:
					draw_line(c+offset*zoom_level,c+(offset+Vector2(0,-17))*zoom_level,Color("#76502f"),3*zoom_level)
				draw_line(c+Vector2(-13,-20)*zoom_level,c+Vector2(12,-20)*zoom_level,Color("#b69b6b"),3*zoom_level)
				draw_rect(Rect2(c+Vector2(-15,8)*zoom_level,Vector2(30,4)*zoom_level),Color("#503e2b"))
				draw_rect(Rect2(c+Vector2(-15,8)*zoom_level,Vector2(10*world.sites[p].progress,4)*zoom_level),Color("#b1c774"))
			elif kind != "" and kind not in ["road","bridge"]:
				_draw_building(c,kind)

	# Carriers interpolate between the last two simulation cells.
	for carrier in world.carriers:
		var position_on_map = Vector2(carrier.prev).lerp(Vector2(carrier.pos),clampf(elapsed/2.0,0.0,1.0))
		var c = project(position_on_map)
		draw_circle(c,4*zoom_level,Color("#4c4734"))
		draw_line(c+Vector2(0,-2)*zoom_level,c+Vector2(0,-12)*zoom_level,Color("#466786"),5*zoom_level)
		draw_circle(c+Vector2(0,-15)*zoom_level,3.5*zoom_level,Color("#e4c29a"))
		if not carrier.job.is_empty() and carrier.job.loaded:
			draw_rect(Rect2(c+Vector2(3,-11)*zoom_level,Vector2(7,7)*zoom_level),Color("#cba36c"))

func _draw_building(c: Vector2, kind: String):
	if kind in ["farm","garden"]:
		_diamond(c,Color("#bda74b") if kind == "farm" else Color("#729744"))
		for i in range(-2,3):
			draw_line(c+Vector2(i*7-12,-6)*zoom_level,c+Vector2(i*7+12,6)*zoom_level,Color("#e4c66b"),2*zoom_level)
		return
	var height = 28.0 if kind == "hall" else 18.0
	var left = Vector2(-21,-7)
	var front = Vector2(0,5)
	var right = Vector2(21,-7)
	var up = Vector2(0,-height)
	_shape(c,[left,front,front+up,left+up],Color("#a89069"))
	_shape(c,[front,right,right+up,front+up],Color("#d4bf96"))
	var roof = Color("#8e4d32")
	if kind == "quarry":
		roof = Color("#777d7a")
	elif kind == "woodcutter":
		roof = Color("#a17b3d")
	elif kind == "market":
		roof = Color("#a76639")
	elif kind in ["warehouse","fishery"]:
		roof = Color("#536c82")
	elif kind in ["pigsty","sheepfold"]:
		roof = Color("#a89463")
	elif kind in ["brickworks","claypit"]:
		roof = Color("#a34d3e")
	elif kind in ["sawmill","weaver","butcher"]:
		roof = Color("#775547")
	_shape(c,[left+up,Vector2(0,-19)+up,right+up,front+up],roof)
	_shape(c,[front+up,Vector2(0,-19)+up,right+up],roof.lightened(0.20))
	if kind == "mill":
		var hub = c+Vector2(0,-height-8)*zoom_level
		draw_line(hub+Vector2(-13,-13)*zoom_level,hub+Vector2(13,13)*zoom_level,Color("#dfc59a"),4*zoom_level)
		draw_line(hub+Vector2(-13,13)*zoom_level,hub+Vector2(13,-13)*zoom_level,Color("#dfc59a"),4*zoom_level)
