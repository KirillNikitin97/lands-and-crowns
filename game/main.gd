extends Node2D

const World = preload("res://game/world.gd")
const Sound = preload("res://game/sound.gd")
const Mission = preload("res://game/missions.gd")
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
var auto_mode: OptionButton
var auto_threshold: SpinBox
var economy: Label
var minimap: TextureRect
var minimap_marker: ColorRect
var trade_note = ""
var sprites = {}
var terrain_sprites = {}
var catalog: VBoxContainer
var category: OptionButton
var menu: PanelContainer
var menu_layer: CanvasLayer
var selected_buttons = {}
var menu_open = true
var resume_speed = 1
var mission_select: OptionButton
var mission_brief: Label
var mission_start: Button
var mission_progress = 0
var next_mission: Button
var recorded_victory = false
var sound: Node
var audio_window: Window
var report_window: Window
var report_text: RichTextLabel
var tutorial_label: Label
var tutorial_button: Button
var tutorial_enabled = true
var autosave_enabled = true
var session_started = false
const AUTO_SAVE_PATH = "user://peaceful-auto.save"
var search_buildings: LineEdit
var minimap_dirty = true
var minimap_world_id = -1
var minimap_buildings = -1
const CATEGORIES = {
	"Все здания": [],
	"Инфраструктура":["road","bridge","house","warehouse","market"],
	"Добыча":["woodcutter","quarry","claypit","fishery"],
	"Продовольствие":["farm","mill","bakery","garden","pigsty","butcher"],
	"Ремёсла":["sawmill","sheepfold","weaver","brickworks","pottery","tailor"],
	"Общественные здания":["well","tavern","chapel","clinic","school"],
	"Сады и животноводство":["orchard","apiary","cattle","cheesemaker"]
}

func _ready():
	pan = get_viewport_rect().size * 0.5
	pan.y -= 32 * HALF_H
	sound = Sound.new()
	add_child(sound)
	_load_progress()
	_load_game_preferences()
	_load_art()
	_make_ui()
	_make_menu()
	_make_report()
	_make_audio_settings()
	_refresh()
	_show_menu()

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
	var menu_button = Button.new()
	menu_button.text = "Меню"
	menu_button.pressed.connect(_show_menu)
	bar.add_child(menu_button)
	next_mission = Button.new()
	next_mission.text = "Следующая миссия"
	next_mission.pressed.connect(_next_mission)
	bar.add_child(next_mission)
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
	category = OptionButton.new()
	for name in CATEGORIES:
		category.add_item(name)
	category.item_selected.connect(_populate_catalog)
	column.add_child(category)
	search_buildings = LineEdit.new()
	search_buildings.placeholder_text = "Поиск здания…"
	search_buildings.text_changed.connect(func(_value): _populate_catalog(category.selected))
	column.add_child(search_buildings)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0,240)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	catalog = VBoxContainer.new()
	catalog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(catalog)
	_populate_catalog(0)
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
	var auto_row = HBoxContainer.new()
	trade_panel.add_child(auto_row)
	auto_mode = OptionButton.new()
	auto_mode.add_item("Автопокупка")
	auto_mode.add_item("Автопродажа")
	auto_row.add_child(auto_mode)
	auto_threshold = SpinBox.new()
	auto_threshold.min_value = 0
	auto_threshold.max_value = 999
	auto_threshold.value = 24
	auto_threshold.tooltip_text = "Порог запаса: покупать ниже, продавать сверх порога"
	auto_row.add_child(auto_threshold)
	var auto_actions = HBoxContainer.new()
	trade_panel.add_child(auto_actions)
	var apply_rule = Button.new()
	apply_rule.text = "Авто: вкл."
	apply_rule.pressed.connect(_apply_trade_rule)
	auto_actions.add_child(apply_rule)
	var stop_rule = Button.new()
	stop_rule.text = "Выкл."
	stop_rule.pressed.connect(_clear_trade_rule)
	auto_actions.add_child(stop_rule)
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
	var tutorial = PanelContainer.new()
	layer.add_child(tutorial)
	tutorial.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tutorial.offset_left = 248
	tutorial.offset_right = -248
	tutorial.offset_top = -126
	tutorial.offset_bottom = -42
	var tutorial_box = VBoxContainer.new()
	tutorial.add_child(tutorial_box)
	tutorial_label = Label.new()
	tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_box.add_child(tutorial_label)
	tutorial_button = Button.new()
	tutorial_button.text = "Показать следующий шаг"
	tutorial_button.pressed.connect(_tutorial_select)
	tutorial_box.add_child(tutorial_button)
	var toggle = CheckButton.new()
	toggle.text = "Подсказки"
	toggle.button_pressed = true
	toggle.toggled.connect(func(value): tutorial_enabled = value; _refresh())
	column.add_child(toggle)
	var overview = PanelContainer.new()
	layer.add_child(overview)
	overview.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	overview.offset_left = 12
	overview.offset_top = -294
	overview.offset_right = 236
	overview.offset_bottom = -42
	var overview_box = VBoxContainer.new()
	overview.add_child(overview_box)
	var report_button = Button.new()
	report_button.text = "Отчёт экономики"
	report_button.pressed.connect(_show_report)
	overview_box.add_child(report_button)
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
	bottom.text = "ЛКМ: строить   |   ПКМ: камера   |   Колесо: масштаб   |   WASD: камера   |   Esc: меню"
	_apply_theme(layer,_medieval_theme())

func _select(kind):
	selected = kind
	for key in selected_buttons:
		selected_buttons[key].set_pressed_no_signal(key == selected)
	_refresh()

func _set_speed(value):
	speed = value
	_refresh()

func _refresh():
	var s = world.stock
	stats.text = "  День %d  ·  Жители %d  ·  Дерево %d  Камень %d  Зерно %d  Мука %d  Хлеб %d  ·  Пища %d" % [world.day, world.population,s.wood,s.stone,s.grain,s.flour,s.bread,world.food_stock()]
	hint.text = "Выбрано: " + World.DEFINITIONS[selected].name + "\n" + _building_help(selected)
	if world.mission_id >= 0 and world.mission_won and not recorded_victory:
		recorded_victory = true
		sound.play_effect("victory")
		_record_progress()
	next_mission.visible = world.mission_won and world.mission_id >= 0 and world.mission_id < Mission.LIST.size()-1
	campaign.text = world.season_name() + " · " + world.campaign_text() + "\nЖильё: %d/%d · свободные: %d\n%s" % [world.population,world.housing_capacity(),world.idle_count(),"Голод: %d дн." % world.hungry_days if world.hungry_days > 0 else "Продовольствие: в норме"]
	campaign.text += "\nУдовлетворённость: %d%%" % world.satisfaction()
	if report_window.visible:
		report_text.text = world.economy_report()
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
	_update_tutorial()

func _trade(buying: bool):
	var good: String = World.GOODS[trade_good.selected]
	var accepted = world.trade(inspected,good,buying)
	trade_note = "Заказ принят." if accepted else "Недостаточно товара, золота или рынок занят."
	if accepted:
		sound.play_effect("trade")
	_refresh()

func _recruit():
	inspected = Vector2i(-1,-1)
	status.text = "Носильщик назначен." if world.request_carrier() else "Нет свободных жителей."
	_refresh()

func _update_minimap():
	var identity = world.get_instance_id()
	if not minimap_dirty and minimap_world_id == identity and minimap_buildings == world.buildings.size():
		_update_marker()
		return
	minimap_dirty = false
	minimap_world_id = identity
	minimap_buildings = world.buildings.size()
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
	var result = world.load_with_recovery("user://peaceful.save")
	if result > 0:
		session_started = true
		minimap_dirty = true
		elapsed = 0.0
		speed = 0
		recorded_victory = false
		_refresh()
		queue_redraw()
		status.text = "Игра загружена. Пауза." if result == 1 else "Восстановлена резервная копия. Пауза."
	else:
		status.text = "Сохранение отсутствует или повреждено."

func project(p: Vector2) -> Vector2:
	return pan + Vector2((p.x-p.y)*HALF_W,(p.x+p.y)*HALF_H)*zoom_level

func unproject(p: Vector2) -> Vector2i:
	var v = (p-pan)/zoom_level
	return Vector2i(roundi((v.x/HALF_W+v.y/HALF_H)*0.5),roundi((v.y/HALF_H-v.x/HALF_W)*0.5))

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if menu_open:
			_hide_menu()
		else:
			_show_menu()
		return
	if menu_open:
		return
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
				var placed = world.build(p,selected)
				status.text = "Размещено." if placed else "Здесь нельзя строить или не хватает ресурсов."
				if placed:
					minimap_dirty = true
					sound.play_effect("build")
			_refresh()
	if event is InputEventMouseMotion:
		if dragging:
			pan += event.relative
		hover = unproject(event.position)
	_update_marker()
	queue_redraw()

func _process(delta):
	if menu_open:
		return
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
		var unfinished = world.sites.size()
		var previous_output = world.produced.get("wood",0)+world.produced.get("stone",0)+world.produced.get("bricks",0)
		world.step()
		if autosave_enabled and session_started and world.ticks % 32 == 0:
			_autosave()
		if world.sites.size() < unfinished:
			sound.play_effect("finish")
		elif world.ticks % 4 == 0 and world.produced.get("wood",0)+world.produced.get("stone",0)+world.produced.get("bricks",0) > previous_output:
			sound.play_effect("craft")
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

func _visible_cells() -> Rect2i:
	var r = get_viewport_rect().grow(120*zoom_level)
	var corners = [unproject(r.position),unproject(Vector2(r.end.x,r.position.y)),unproject(r.end),unproject(Vector2(r.position.x,r.end.y))]
	var low = Vector2i(World.SIZE,World.SIZE)
	var high = Vector2i.ZERO
	for cell in corners:
		low = Vector2i(mini(low.x,cell.x),mini(low.y,cell.y))
		high = Vector2i(maxi(high.x,cell.x),maxi(high.y,cell.y))
	low = Vector2i(clampi(low.x-2,0,World.SIZE),clampi(low.y-2,0,World.SIZE))
	high = Vector2i(clampi(high.x+3,0,World.SIZE),clampi(high.y+3,0,World.SIZE))
	return Rect2i(low,Vector2i(maxi(0,high.x-low.x),maxi(0,high.y-low.y)))

func _draw():
	draw_rect(get_viewport_rect(),Color("#283429"))
	var bounds = _visible_cells()
	for y in range(bounds.position.y,bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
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
			if world.mission_id >= 0 and kind in ["grass","forest","rock"]:
				if world.season_index() == 3:
					color = color.lerp(Color("#d4d9ce"),0.62)
				elif world.season_index() == 2:
					color = color.lerp(Color("#ad9351"),0.24)
			_diamond(c,color)
			if kind == "grass":
				if not world.buildings.has(p) and (x*37+y*71)%19 == 0:
					var flower = c+Vector2(-12,3)*zoom_level
					draw_circle(flower,1.5*zoom_level,Color("#d7c68c"))
					draw_circle(flower+Vector2(3,1)*zoom_level,1.0*zoom_level,Color("#ead3a2"))
				if not world.buildings.has(p) and (x*43+y*31)%43 == 0:
					_draw_sprite(terrain_sprites["shrub"],c+Vector2(11,2)*zoom_level,Color.WHITE,0.55)
				var shift = Vector2((x*17+y*11)%23-11,(x*7+y*13)%11-5)*zoom_level
				draw_line(c+shift,c+shift+Vector2(-1,-3)*zoom_level,color.darkened(0.18),zoom_level)
				draw_line(c+shift+Vector2(2,0)*zoom_level,c+shift+Vector2(3,-3)*zoom_level,color.lightened(0.13),zoom_level)
			elif kind == "water":
				for d in World.DIRS:
					if world.terrain.get(p+d,"water") != "water":
						var bank = c.lerp(project(Vector2(p+d)),0.34)
						draw_circle(bank,3*zoom_level,Color("#6f9c99"))
				var shift = Vector2(sin(float(x+y)+elapsed)*10,0)*zoom_level
				draw_line(c+shift+Vector2(-9,0)*zoom_level,c+shift+Vector2(9,0)*zoom_level,Color("#8ab3b5"),zoom_level)
			if world.buildings.get(p,"") in ["road","bridge"]:
				_draw_road(c,p)
			if p == hover:
				_draw_tile_outline(c,Color("#d4eaa0") if world.can_build(p,selected) else Color("#db8b79"))
	for depth in range(bounds.position.x+bounds.position.y,bounds.end.x+bounds.end.y):
		for x in range(bounds.position.x,bounds.end.x):
			var y = depth-x
			if y < bounds.position.y or y >= bounds.end.y:
				continue
			var p = Vector2i(x,y)
			var c = project(Vector2(p))
			if not get_viewport_rect().grow(100*zoom_level).has_point(c):
				continue
			if terrain_sprites.has(world.terrain[p]):
				var tint = Color.WHITE
				if world.terrain[p] == "forest":
					tint = Color("#d6bb84") if world.mission_id >= 0 and world.season_index() == 2 else Color("#d1e2db") if world.mission_id >= 0 and world.season_index() == 3 else Color.WHITE
				_draw_sprite(terrain_sprites[world.terrain[p]],c,tint,0.86+float((x*13+y*23)%5)*0.07)
			var kind = world.buildings.get(p,"")
			if world.sites.has(p):
				_diamond(c,Color("#a58a61"))
				for offset in [Vector2(-13,-3),Vector2(12,-3)]:
					draw_line(c+offset*zoom_level,c+(offset+Vector2(0,-17))*zoom_level,Color("#76502f"),3*zoom_level)
				draw_line(c+Vector2(-13,-20)*zoom_level,c+Vector2(12,-20)*zoom_level,Color("#b69b6b"),3*zoom_level)
				draw_rect(Rect2(c+Vector2(-15,8)*zoom_level,Vector2(30,4)*zoom_level),Color("#503e2b"))
				draw_rect(Rect2(c+Vector2(-15,8)*zoom_level,Vector2(10*world.sites[p].progress,4)*zoom_level),Color("#b1c774"))
			elif kind != "" and kind not in ["road","bridge"]:
				_draw_building(c,kind,world.worker_arrived(p))
				if (World.OUTPUTS.has(kind) or kind in World.SERVICES) and not world.worker_arrived(p):
					var marker = c+Vector2(0,-43)*zoom_level
					draw_circle(marker,4*zoom_level,Color("#40392b"))
					draw_circle(marker,2.7*zoom_level,Color("#e3bd6c") if world.workers.has(p) else Color("#cb7765"))

	# Workers travel and are rendered individually; stationary workers stand beside their jobs.
	for person in world.residents:
		if person.role == "carrier" or not world.journeys.has(person.id):
			continue
		var trip: Dictionary = world.journeys[person.id]
		if person.role == "idle" and trip.pos == World.HALL and trip.path.is_empty():
			continue
		var palette = Color("#a98a53") if person.role == "builder" else Color("#729068")
		_draw_person(trip,palette,false,person.id,person.role)
	for carrier in world.carriers:
		_draw_person(carrier,Color("#466786"),not carrier.job.is_empty() and carrier.job.loaded,carrier.id,"carrier")
	_draw_build_preview()
	_draw_atmosphere()

func _draw_person(unit: Dictionary,coat: Color,loaded: bool,id: int,role: String):
	var position_on_map = Vector2(unit.prev).lerp(Vector2(unit.pos),clampf(elapsed/2.0,0.0,1.0))
	var c = project(position_on_map)+Vector2((id%3-1)*4,4+id%2*3)*zoom_level
	if not get_viewport_rect().grow(30).has_point(c):
		return
	var moving = unit.pos != unit.prev
	var time = float(world.ticks)*2.0+elapsed+float(id%7)*0.13
	var phase = sin(time*TAU*2.0)
	var stride = phase*3.0 if moving else 0.0
	var arm = phase*3.0 if moving else 0.0
	var working = not moving and role not in ["idle","carrier"] and unit.get("path",[]).is_empty()
	var tool_angle = 0.0
	if working:
		match role:
			"builder","woodcutter","quarry":
				tool_angle = sin(time*5.0)*0.9-0.7
				arm = sin(time*5.0)*4.0
			"sawmill","weaver","tailor":
				arm = sin(time*8.0)*2.5
			"farm","garden","orchard":
				arm = sin(time*3.0)*4.0
				tool_angle = sin(time*3.0)*0.4+0.7
			"fishery":
				arm = sin(time*1.6)*2.0
				tool_angle = -0.5+sin(time*1.6)*0.2
			_:
				arm = sin(time*2.5)*1.5
	draw_circle(c,4*zoom_level,Color(0.1,0.12,0.09,0.4))
	draw_line(c+Vector2(0,-5)*zoom_level,c+Vector2(stride,1)*zoom_level,Color("#4b3b2d"),2*zoom_level)
	draw_line(c+Vector2(0,-5)*zoom_level,c+Vector2(-stride,1)*zoom_level,Color("#4b3b2d"),2*zoom_level)
	_shape(c,[Vector2(-3,-12),Vector2(3,-12),Vector2(4,-5),Vector2(-4,-5)],coat)
	draw_line(c+Vector2(-3,-7)*zoom_level,c+Vector2(3,-7)*zoom_level,Color("#66543b"),1.4*zoom_level)
	draw_line(c+Vector2(0,-11)*zoom_level,c+Vector2(4,-8+arm)*zoom_level,coat.lightened(0.2),2*zoom_level)
	draw_circle(c+Vector2(0,-15)*zoom_level,3.2*zoom_level,Color("#dcb48b"))
	draw_line(c+Vector2(-3,-17)*zoom_level,c+Vector2(3,-17)*zoom_level,coat.darkened(0.25),2.5*zoom_level)
	if loaded:
		draw_rect(Rect2(c+Vector2(3,-11)*zoom_level,Vector2(7,7)*zoom_level),Color("#cba36c"))
	if working and role in ["builder","woodcutter","quarry","farm","garden","orchard","fishery","sawmill"]:
		var hand = c+Vector2(4,-8+arm)*zoom_level
		var axis = Vector2.from_angle(tool_angle-PI/2.0)
		var length = 13.0 if role == "fishery" else 8.0
		var tip = hand+axis*length*zoom_level
		draw_line(hand,tip,Color("#785a3c"),1.6*zoom_level)
		if role == "fishery":
			draw_line(tip,tip+Vector2(0,9)*zoom_level,Color("#c8c0a3"),0.7*zoom_level)
		else:
			var side = axis.orthogonal()*3.5*zoom_level
			draw_line(tip-side,tip+side,Color("#a3a39a"),2.4*zoom_level)

func _load_art():
	for kind in World.DEFINITIONS:
		if kind not in ["road","bridge"]:
			sprites[kind] = load("res://assets/buildings/"+kind+".svg")
	sprites["hall"] = load("res://assets/buildings/hall.svg")
	terrain_sprites["forest"] = load("res://assets/terrain/tree.svg")
	terrain_sprites["rock"] = load("res://assets/terrain/rock.svg")
	terrain_sprites["shrub"] = load("res://assets/terrain/shrub.svg")

func _draw_sprite(texture: Texture2D, c: Vector2,tint: Color = Color.WHITE,scale_factor: float = 1.0):
	if texture != null:
		var factor = zoom_level*scale_factor
		draw_texture_rect(texture,Rect2(c+Vector2(-32,-50)*factor,Vector2(64,64)*factor),false,tint)

func _draw_road(c: Vector2,p: Vector2i):
	var bridge = world.buildings[p] == "bridge"
	var color = Color("#a5885c") if bridge else Color("#b6a17a")
	draw_circle(c,8*zoom_level,color)
	for d in World.DIRS:
		if world.buildings.has(p+d):
			var endpoint = project(Vector2(p+d))
			draw_line(c,c.lerp(endpoint,0.5),Color("#8e7958"),12*zoom_level)
			draw_line(c,c.lerp(endpoint,0.5),color,8*zoom_level)
	if bridge:
		for i in range(-2,3):
			draw_line(c+Vector2(i*5,-3)*zoom_level,c+Vector2(i*5+5,3)*zoom_level,Color("#d0b183"),2*zoom_level)

func _draw_building(c: Vector2, kind: String, active: bool):
	if sprites.has(kind):
		_draw_sprite(sprites[kind],c)
	var time = (float(world.ticks)*2.0+elapsed)
	if kind == "mill":
		var hub = c+Vector2(0,-22)*zoom_level
		var angle = time*0.7 if active else 0.6
		for i in range(4):
			var v = Vector2.from_angle(angle+i*PI/2.0)
			var tip = hub+v*15*zoom_level
			draw_line(hub,tip,Color("#70573b"),2*zoom_level)
			draw_line(hub+v*6*zoom_level,tip,Color("#e2cca1"),4*zoom_level)
		draw_circle(hub,2*zoom_level,Color("#59442e"))
	elif active and kind in ["bakery","brickworks","pottery","cheesemaker"]:
		for i in range(3):
			var phase = fposmod(time*0.35+float(i)/3.0,1.0)
			var smoke = c+Vector2(12+phase*10,-28-phase*20)*zoom_level
			draw_circle(smoke,(2+phase*4)*zoom_level,Color(0.78,0.78,0.70,(1.0-phase)*0.45))

func _populate_catalog(index: int):
	for child in catalog.get_children():
		catalog.remove_child(child)
		child.queue_free()
	selected_buttons.clear()
	var name = category.get_item_text(index)
	var kinds: Array = World.DEFINITIONS.keys() if index == 0 else CATEGORIES[name]
	for kind in kinds:
		var d = World.DEFINITIONS[kind]
		if not search_buildings.text.is_empty() and not d.name.to_lower().contains(search_buildings.text.to_lower()):
			continue
		var button = Button.new()
		button.text = "%s · %dд / %dк" % [d.name,d.wood,d.stone]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.set_pressed_no_signal(kind == selected)
		if sprites.has(kind):
			button.icon = sprites[kind]
			button.expand_icon = true
		button.tooltip_text = _building_help(kind)
		button.custom_minimum_size.y = 42
		button.pressed.connect(_select.bind(kind))
		catalog.add_child(button)
		selected_buttons[kind] = button

func _style(bg: String, border: String) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color(bg)
	s.border_color = Color(border)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 9
	s.content_margin_right = 9
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

func _medieval_theme() -> Theme:
	var t = Theme.new()
	t.default_font_size = 15
	t.set_stylebox("panel","PanelContainer",_style("#362e25","#b09865"))
	for type in ["Button","OptionButton"]:
		t.set_stylebox("normal",type,_style("#594735","#8d744c"))
		t.set_stylebox("hover",type,_style("#786044","#d4b77a"))
		t.set_stylebox("pressed",type,_style("#80633b","#e2c481"))
		t.set_color("font_color",type,Color("#f0dfb8"))
		t.set_color("font_hover_color",type,Color("#fff1cc"))
	t.set_color("font_color","Label",Color("#e8d5a9"))
	t.set_constant("icon_max_width","Button",38)
	t.set_constant("separation","VBoxContainer",5)
	return t

func _apply_theme(node: Node,t: Theme):
	if node is Control:
		node.theme = t
		return
	for child in node.get_children():
		_apply_theme(child,t)

func _make_menu():
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 10
	add_child(menu_layer)
	var background = ColorRect.new()
	menu_layer.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color(0.09,0.10,0.07,0.82)
	var center = CenterContainer.new()
	background.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu = PanelContainer.new()
	menu.custom_minimum_size.x = 470
	center.add_child(menu)
	var column = VBoxContainer.new()
	menu.add_child(column)
	var title = Label.new()
	title.text = "ЗЕМЛИ И КОРОНЫ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",36)
	title.add_theme_color_override("font_color",Color("#f0ce84"))
	column.add_child(title)
	var subtitle = Label.new()
	subtitle.text = "Рассвет поселения · мирная кампания"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	var crest = TextureRect.new()
	crest.texture = sprites["hall"]
	crest.custom_minimum_size = Vector2(0,115)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(crest)
	mission_select = OptionButton.new()
	column.add_child(mission_select)
	mission_select.item_selected.connect(_mission_selected)
	mission_brief = Label.new()
	mission_brief.custom_minimum_size.x = 420
	mission_brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(mission_brief)
	mission_start = Button.new()
	mission_start.text = "Начать миссию"
	mission_start.pressed.connect(_start_selected)
	column.add_child(mission_start)
	_update_mission_select()
	for option in ["Продолжить игру","Свободная игра","Загрузить сохранение","Восстановить автосохранение","Настройки звука","Выйти"]:
		var button = Button.new()
		button.text = option
		button.custom_minimum_size.y = 38
		button.pressed.connect(_menu_action.bind(option))
		column.add_child(button)
	var auto_toggle = CheckButton.new()
	auto_toggle.text = "Автосохранение каждые 4 игровых дня"
	auto_toggle.button_pressed = autosave_enabled
	auto_toggle.toggled.connect(func(value): autosave_enabled = value; _save_game_preferences())
	column.add_child(auto_toggle)
	_apply_theme(menu_layer,_medieval_theme())

func _show_menu():
	if not menu_open or speed > 0:
		resume_speed = speed
	speed = 0
	menu_open = true
	menu_layer.visible = true
	queue_redraw()

func _hide_menu():
	menu_open = false
	menu_layer.visible = false
	speed = resume_speed
	queue_redraw()

func _menu_action(option: String):
	match option:
		"Продолжить игру":
			session_started = true
			_hide_menu()
		"Свободная игра":
			session_started = true
			world = World.new()
			recorded_victory = false
			inspected = Vector2i(-1,-1)
			elapsed = 0.0
			zoom_level = 1.0
			pan = get_viewport_rect().size*0.5-Vector2(0,32*HALF_H)
			resume_speed = 1
			status.text = ""
			_hide_menu()
			_refresh()
		"Загрузить сохранение":
			_hide_menu()
			_load()
		"Восстановить автосохранение":
			_restore_autosave()
		"Настройки звука":
			audio_window.popup_centered()
		"Выйти":
			if autosave_enabled and session_started:
				_autosave()
			get_tree().quit()

func _load_progress():
	var config = ConfigFile.new()
	if config.load("user://campaign.cfg") == OK:
		mission_progress = clampi(int(config.get_value("campaign","unlocked",0)),0,Mission.LIST.size()-1)

func _record_progress():
	if world.mission_id >= mission_progress:
		mission_progress = mini(world.mission_id+1,Mission.LIST.size()-1)
		var config = ConfigFile.new()
		config.set_value("campaign","unlocked",mission_progress)
		config.save("user://campaign.cfg")
	_update_mission_select()

func _update_mission_select():
	var current = maxi(0,mission_select.selected)
	mission_select.clear()
	for i in range(Mission.LIST.size()):
		mission_select.add_item("%d. %s%s" % [i+1,Mission.LIST[i].name," · закрыта" if i > mission_progress else ""])
		mission_select.set_item_disabled(i,i > mission_progress)
	mission_select.select(mini(current,mission_progress))
	_mission_selected(mission_select.selected)

func _mission_selected(index: int):
	var spec: Dictionary = Mission.LIST[index]
	mission_brief.text = spec.map+"\n"+spec.goal+"\n"+spec.tip
	mission_start.disabled = index > mission_progress

func _start_selected():
	_start_mission(mission_select.selected)

func _next_mission():
	if world.mission_won and world.mission_id < Mission.LIST.size()-1:
		_start_mission(world.mission_id+1)

func _start_mission(id: int):
	if id < 0 or id > mission_progress or id >= Mission.LIST.size():
		return
	world = World.new(id)
	session_started = true
	recorded_victory = false
	inspected = Vector2i(-1,-1)
	selected = "road"
	hover = Vector2i(-1,-1)
	elapsed = 0.0
	zoom_level = 1.0
	pan = get_viewport_rect().size*0.5-Vector2(0,32*HALF_H)
	resume_speed = 1
	status.text = ""
	_hide_menu()
	_populate_catalog(category.selected)
	_refresh()

func _make_report():
	report_window = Window.new()
	report_window.title = "Хозяйственный отчёт"
	report_window.size = Vector2i(530,600)
	report_window.min_size = Vector2i(350,350)
	report_window.visible = false
	report_window.close_requested.connect(func(): report_window.hide())
	add_child(report_window)
	report_text = RichTextLabel.new()
	report_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	report_text.offset_left = 16
	report_text.offset_top = 12
	report_text.offset_right = -16
	report_text.offset_bottom = -12
	report_text.add_theme_font_size_override("normal_font_size",16)
	report_window.add_child(report_text)

func _show_report():
	report_text.text = world.economy_report()
	report_window.popup_centered()

func _make_audio_settings():
	audio_window = Window.new()
	audio_window.title = "Настройки звука"
	audio_window.size = Vector2i(430,270)
	audio_window.visible = false
	audio_window.close_requested.connect(func(): audio_window.hide())
	add_child(audio_window)
	var column = VBoxContainer.new()
	audio_window.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 20
	column.offset_right = -20
	column.offset_top = 16
	column.offset_bottom = -16
	for item in [["Музыка","music",sound.volume_music],["Звуки действий","effects",sound.volume_effects],["Природа","ambience",sound.volume_ambience]]:
		var label = Label.new()
		label.text = item[0]
		column.add_child(label)
		var slider = HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 1
		slider.value = item[2]
		slider.value_changed.connect(sound.set_volume.bind(item[1]))
		column.add_child(slider)
	var close = Button.new()
	close.text = "Готово"
	close.pressed.connect(func(): audio_window.hide())
	column.add_child(close)

func _draw_atmosphere():
	var size = get_viewport_rect().size
	var light = world.daylight(elapsed/2.0)
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.10,0.17,0.32,(1.0-light)*0.43))
	var weather = world.weather_kind()
	var time = float(world.ticks)*2.0+elapsed
	if weather == "fog":
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.78,0.79,0.72,0.13))
	elif weather in ["rain","snow"]:
		for i in range(85):
			var x = fposmod(float(i*97)+time*(22.0 if weather == "snow" else 85.0),size.x)
			var y = fposmod(float(i*131)+time*(34.0 if weather == "snow" else 380.0),size.y)
			if weather == "rain":
				draw_line(Vector2(x,y),Vector2(x-4,y+12),Color(0.75,0.84,0.9,0.31),1.0)
			else:
				draw_circle(Vector2(x,y),1.5+float(i%3)*0.3,Color(0.95,0.96,1.0,0.65))

func _tutorial_step() -> Dictionary:
	if world.mission_id != 0 or world.mission_won:
		return {}
	if world._count_completed("road") < 1:
		return {"kind":"road","text":"Шаг 1. Проложите дорогу от ратуши. Дороги соединяют поселение и производства."}
	if not world.buildings.values().has("house"):
		return {"kind":"house","text":"Шаг 2. Разместите дом возле дороги. Носильщики привезут доски и камень."}
	if not world.buildings.values().has("farm"):
		return {"kind":"farm","text":"Шаг 3. Разместите ферму возле дороги. Она будет выращивать зерно."}
	if world._count_completed("house") == 0 or world._count_completed("farm") == 0:
		return {"kind":"road","text":"Шаг 4. Проверьте соединение зданий с ратушей и дождитесь завершения строительства. Можно ускорить время."}
	return {}

func _update_tutorial():
	var step = _tutorial_step()
	var panel = tutorial_label.get_parent().get_parent()
	panel.visible = tutorial_enabled and not step.is_empty()
	if panel.visible:
		tutorial_label.text = step.text

func _tutorial_select():
	var step = _tutorial_step()
	if step.is_empty():
		return
	category.select(0)
	search_buildings.clear()
	_populate_catalog(0)
	_select(step.kind)

func _building_help(kind: String) -> String:
	var d: Dictionary = World.DEFINITIONS[kind]
	var lines = ["Доски: %d · камень: %d" % [d.wood,d.stone]]
	if World.OUTPUTS.has(kind):
		lines.append("Производит: "+World.LABELS[World.OUTPUTS[kind]])
	if World.INPUTS.has(kind):
		lines.append("Сырьё: "+World.LABELS[World.INPUTS[kind]])
	if World.TERRAIN_NEEDS.has(kind):
		lines.append("Рядом: "+{"water":"вода","rock":"скалы","forest":"лес"}[World.TERRAIN_NEEDS[kind]])
	if kind not in ["road","bridge"]:
		lines.append("Нужна дорога к ратуше")
	return "\n".join(lines)

func _draw_tile_outline(c: Vector2,color: Color):
	var points = PackedVector2Array([c+Vector2(0,-HALF_H)*zoom_level,c+Vector2(HALF_W,0)*zoom_level,c+Vector2(0,HALF_H)*zoom_level,c+Vector2(-HALF_W,0)*zoom_level,c+Vector2(0,-HALF_H)*zoom_level])
	draw_polyline(points,color,maxf(1.0,2.0*zoom_level),true)

func _draw_build_preview():
	if menu_open or not world.terrain.has(hover) or world.buildings.has(hover):
		return
	var c = project(Vector2(hover))
	var valid = world.can_build(hover,selected)
	var tint = Color(0.83,1.0,0.73,0.60) if valid else Color(1.0,0.46,0.35,0.52)
	if sprites.has(selected) and sprites[selected] != null:
		draw_texture_rect(sprites[selected],Rect2(c+Vector2(-32,-50)*zoom_level,Vector2(64,64)*zoom_level),false,tint)
	else:
		_diamond(c,tint)
	_draw_tile_outline(c,Color("#d4eaa0") if valid else Color("#db8b79"))

func _apply_trade_rule():
	var good: String = World.GOODS[trade_good.selected]
	var ok = world.set_trade_rule(inspected,good,auto_mode.selected == 0,int(auto_threshold.value))
	trade_note = "Правило автоторговли включено." if ok else "Не удалось создать правило."
	_refresh()

func _clear_trade_rule():
	world.clear_trade_rule(inspected)
	trade_note = "Автоторговля выключена; принятый заказ будет завершён."
	_refresh()

func _autosave():
	if not world.save_game(AUTO_SAVE_PATH):
		status.text = "Не удалось создать автосохранение."

func _restore_autosave():
	var result = world.load_with_recovery(AUTO_SAVE_PATH)
	if result == 0:
		_hide_menu()
		status.text = "Автосохранение отсутствует или повреждено."
		speed = 0
		return
	session_started = true
	recorded_victory = false
	inspected = Vector2i(-1,-1)
	elapsed = 0
	minimap_dirty = true
	_hide_menu()
	speed = 0
	_refresh()
	queue_redraw()
	status.text = "Автосохранение загружено." if result == 1 else "Восстановлена предыдущая резервная копия."

func _load_game_preferences():
	var config = ConfigFile.new()
	if config.load("user://gameplay.cfg") == OK:
		autosave_enabled = bool(config.get_value("gameplay","autosave",true))

func _save_game_preferences():
	var config = ConfigFile.new()
	config.set_value("gameplay","autosave",autosave_enabled)
	config.save("user://gameplay.cfg")

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if autosave_enabled and session_started:
			_autosave()
