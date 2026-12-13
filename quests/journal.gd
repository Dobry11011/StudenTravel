extends CanvasLayer

const INK := Color("#20364a")
const GREEN := Color("#156856")
const BLUE := Color("#165b90")
const OCHRE := Color("#965715")
var list := VBoxContainer.new()

func _ready() -> void:
	layer = 38
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var shade := ColorRect.new()
	shade.color = Color("#081625cd")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := PanelContainer.new()
	shade.add_child(page)
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.anchor_left = 0.14
	page.anchor_right = 0.86
	page.anchor_top = 0.055
	page.anchor_bottom = 0.945
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("#fff7df")
	paper.set_corner_radius_all(10)
	paper.border_width_left = 14
	paper.border_color = Color("#29665e")
	paper.set_content_margin_all(20)
	paper.content_margin_left = 46
	paper.shadow_size = 12
	page.add_theme_stylebox_override("panel", paper)
	page.draw.connect(func() -> void:
		page.draw_line(Vector2(33, 0), Vector2(33, page.size.y), Color("#e8a39a"), 1)
		for y in range(25, int(page.size.y) - 8, 34):
			page.draw_circle(Vector2(19, y), 4, Color("#455466"))
	)
	var column := VBoxContainer.new()
	page.add_child(column)
	column.add_theme_constant_override("separation", 10)
	var header := HBoxContainer.new()
	column.add_child(header)
	header.add_child(_label("Журнал заданий", 26, INK))
	var close := Button.new()
	close.text = "  Закрыть  "
	close.custom_minimum_size = Vector2(125, 42)
	close.pressed.connect(queue_free)
	header.add_child(close)
	close.grab_focus()
	var key := HBoxContainer.new()
	column.add_child(key)
	key.add_child(_label("!  Доступно", 15, OCHRE))
	key.add_child(_label("?  В процессе", 15, BLUE))
	key.add_child(_label("✓  Забрать награду", 15, GREEN))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	_entries()

func _label(words: String, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font", ThemeDB.fallback_font)
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _entry(title: String, body: String, done := false, available := false) -> void:
	var line := ColorRect.new()
	line.custom_minimum_size.y = 1
	line.color = Color("#c1cfcd")
	list.add_child(line)
	var flag := "Выполнено" if done else ("Доступно" if available else "В процессе")
	list.add_child(_label(title + "   ·   " + flag, 19, GREEN if done else (OCHRE if available else BLUE)))
	list.add_child(_label(body, 16, INK))

func _entries() -> void:
	var q := GameState.errands
	var lab := {"": "Поговори с Даней у университета.", "asked": "Сквер · обыщи правую урну у южной лестницы.", "found": "Улица · вернись к Дане и реши судьбу тетради.", "kept": "Шпаргалка отличника · +10 п. п. к шансу крита.", "returned": "Тетрадь у Дани. Худи ОмГТУ доступно в инвентаре."}
	_entry("Лаба за прошлый год", lab[GameState.lab_stage], GameState.lab_stage in ["kept", "returned"], GameState.lab_stage == "")
	var dance := "Успешные танцы · %d/3. Найди Исаева на улице или в сквере." % GameState.dance_wins
	if GameState.dance_wins >= 3: dance = "Олимпийка Исаева доступна в инвентаре."
	if GameState.disco_unlocked: dance += " Получен скин «Дискотечный енот»."
	_entry("Репетиция Исаева", dance, GameState.dance_wins >= 3, GameState.dance_wins == 0 and not GameState.disco_unlocked)
	if q.paper != "" or GameState.is_level_unlocked(GameState.NIGHT_STREET_LEVEL):
		var text := "Ночная улица · поговори с продавцом справа от киоска."
		if q.paper == "read" or q.ready_for_reward(true):
			text = "Сквер · поговори с Газетчиком на скамейке справа от фонтана."
		elif q.paper == "collect":
			text = "Улица · снято %d/3. Осталось проверить" % q.posters.size()
			for id in q.POSTERS:
				if q.needed(id): text += "\n– " + {"west": "левую доску", "stairs": "стену слева от лестницы", "east": "правую доску"}[id]
		elif q.paper in q.PRESS:
			text = "Награда · " + q.PRESS[q.paper] + (" и 50 монет" if q.paper == "vest" else "")
		_entry("Газета завтрашнего дня", text, q.paper in q.PRESS, q.paper == "")
	if q.bike != "" or GameState.GARAGES_LEVEL in GameState.completed_levels:
		var text := "Нажми «Гаражи» на карте и поговори с Механиком."
		if q.ready_for_reward(false):
			text = "Все три детали собраны! Вернись к Механику в Гаражи."
		elif q.bike == "collect":
			text = "Детали · %d/3" % q.parts.size()
			for id in q.PARTS:
				text += ("\n✓ " if id in q.parts else "\n– ") + {"pump": "Насос · под скамейкой справа от фонтана в сквере", "bell": "Звонок · обыграй студента справа от входа в университет", "wheel": "Колесо · поймай на мосту и дойди до финиша"}[id]
		elif q.bike in q.GARAGE:
			text = "Награда · " + q.GARAGE[q.bike] + (" и скин «Енот-велосипедист»" if q.with_pet else "")
		_entry("Легендарный велосипед", text, q.bike in q.GARAGE, q.bike == "")

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()

func _exit_tree() -> void:
	get_tree().paused = false
