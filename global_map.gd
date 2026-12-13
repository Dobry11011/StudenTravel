extends Node2D

const MARKER_TEXTURES := {
	"locked": preload("res://textures/globalMap/Закрыто.png"),
	"available": preload("res://textures/globalMap/Место.png"),
	"player": preload("res://textures/globalMap/Игрок.png"),
}

const LEVEL_SCENES := {
	GameState.COURTYARD_LEVEL: "res://courtyard_battle.tscn",
	"Level 2 ( no fight )": "res://Level 2 (street).tscn",
	"training": "res://training.tscn",
	"Level 3": "res://level_3.tscn",
	"Level 4 ( no fight )": "res://level 4 (public_garden).tscn",
	"Level 5": "res://level_5.tscn",
	"Level 6 ( no fight )": "res://level 6 (bridge).tscn",
	GameState.DUEL_LEVEL: "res://level_7.tscn",
	GameState.NIGHT_STREET_LEVEL: GameState.NIGHT_STREET_SCENE,
	GameState.GARAGES_LEVEL: "res://level_8.tscn",
	"Level 9 ( no fight )": "res://level 9 (hostel).tscn",
}

const LEVEL_LABELS := {
	GameState.COURTYARD_LEVEL: "Двор",
	"Level 2 ( no fight )": "Улица",
	"training": "Обучение",
	"Level 3": "Засада",
	"Level 4 ( no fight )": "Сквер",
	"Level 5": "Площадь",
	"Level 6 ( no fight )": "Мост",
	GameState.DUEL_LEVEL: "Дуэль",
	GameState.NIGHT_STREET_LEVEL: "Ночная улица",
	GameState.GARAGES_LEVEL: "Гаражи",
	"Level 9 ( no fight )": "Общежитие",
}

@onready var levels: Node2D = $Levels
@onready var unlock_hint: Label = $HUD/UnlockHint

func _ready() -> void:
	for level_node in levels.get_children():
		if level_node is Area2D:
			level_node.input_pickable = true
			level_node.input_event.connect(_on_level_input_event.bind(level_node))

			var marker := Sprite2D.new()
			marker.name = "StatusMarker"
			marker.z_index = 10
			marker.scale = Vector2(0.5, 0.5)
			level_node.add_child(marker)

			var level_label := Label.new()
			level_label.name = "LevelLabel"
			level_label.text = LEVEL_LABELS.get(level_node.name, level_node.name)
			level_label.add_theme_font_size_override("font_size", 12)
			level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			level_label.z_index = 11
			level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			level_node.add_child(level_label)
			level_label.reset_size()
			var below := level_node.name in [
				GameState.TRAINING_LEVEL, GameState.FIRST_BATTLE_LEVEL, GameState.DUEL_LEVEL,
				GameState.GARAGES_LEVEL, GameState.COURTYARD_LEVEL,
			]
			var edge: float = marker.scale.y * MARKER_TEXTURES["available"].get_height() / 2.0 + 2.0
			var label_y := edge if below else -edge - level_label.size.y
			level_label.position = Vector2(-level_label.size.x / 2.0, label_y).round()

	update_markers()
	if GameState.HOSTEL_ENTRANCE_LEVEL in GameState.completed_levels:
		var replay := Button.new()
		replay.text = "Смотреть финал"
		replay.add_theme_font_size_override("font_size", 13)
		replay.position = Vector2(910, 260)
		replay.size = Vector2(220, 48)
		replay.pressed.connect(func(): get_tree().change_scene_to_file(GameState.ENDING_SCENE))
		$HUD.add_child(replay)
	if not GameState.pending_equipment_names.is_empty():
		unlock_hint.text = "В инвентаре — " + ", ".join(GameState.pending_equipment_names)
		GameState.pending_equipment_names.clear()
		unlock_hint.show()

func _on_main_menu_button_pressed() -> void:
	GameState.save_game()
	get_tree().change_scene_to_file("res://main_menu.tscn")

func _badge(node: Area2D) -> void:
	var badge := node.get_node_or_null("QuestBadge") as Label
	if not badge:
		badge = Label.new()
		badge.name = "QuestBadge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.z_index = 12
		badge.position = Vector2(12, -22)
		badge.size = Vector2(24, 24)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_override("font", ThemeDB.fallback_font)
		badge.add_theme_font_size_override("font_size", 17)
		badge.add_theme_color_override("font_color", Color("#102338"))
		node.add_child(badge)
	badge.text = GameState.errands.badge(str(node.name), GameState) if GameState.is_level_unlocked(node.name) else ""
	badge.visible = not badge.text.is_empty()
	if badge.visible:
		var dot := StyleBoxFlat.new()
		dot.set_corner_radius_all(12)
		dot.bg_color = {"!": Color("#ffd55f"), "?": Color("#75ceff"), "✓": Color("#65edab")}[badge.text]
		dot.set_border_width_all(2)
		dot.border_color = Color("#132135")
		badge.add_theme_stylebox_override("normal", dot)

func _garage() -> void:
	var panel := preload("res://quests/quest_panel.tscn").instantiate()
	add_child(panel)
	panel.tree_exited.connect(update_markers, CONNECT_DEFERRED)
	panel.errand_dialogue.garage(_replay_garage)

func _replay_garage() -> void:
	get_tree().change_scene_to_file(LEVEL_SCENES[GameState.GARAGES_LEVEL])

func update_markers() -> void:
	for level_node in levels.get_children():
		if not level_node is Area2D:
			continue

		_badge(level_node)
		var marker := level_node.get_node_or_null("StatusMarker") as Sprite2D
		if marker == null:
			continue

		if level_node.name == GameState.TRAINING_LEVEL:
			marker.texture = MARKER_TEXTURES["available"]
		elif not GameState.is_level_unlocked(level_node.name):
			marker.texture = MARKER_TEXTURES["locked"]
		elif level_node.name == GameState.current_level_name:
			marker.texture = MARKER_TEXTURES["player"]
		else:
			marker.texture = MARKER_TEXTURES["available"]

func _on_level_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_index: int,
	level_node: Area2D
) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton:
		if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
			return
	elif event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			return
	else:
		return

	if level_node.name == GameState.TRAINING_LEVEL or GameState.select_level(level_node.name):
		if level_node.name == GameState.GARAGES_LEVEL and GameState.GARAGES_LEVEL in GameState.completed_levels:
			_garage()
			return
		var path: String = LEVEL_SCENES[level_node.name]
		GameState.arrival_marker = GameState.map_exits.get(path, "")
		get_tree().change_scene_to_file(path)
	elif level_node.name == GameState.FIRST_BATTLE_LEVEL:
		if GameState.TRAINING_LEVEL not in GameState.completed_levels:
			unlock_hint.text = "Чтобы открыть «Засаду», победи в «Обучении»."
		else:
			unlock_hint.text = "Чтобы открыть «Засаду», пройди «Улицу»."
		unlock_hint.show()
	elif level_node.name == GameState.NIGHT_STREET_LEVEL:
		unlock_hint.text = "Чтобы открыть «Ночную улицу», пройди «Дуэль»."
		unlock_hint.show()
	elif level_node.name == GameState.COURTYARD_LEVEL:
		unlock_hint.text = "Чтобы открыть «Двор», посети «Ночную улицу»."
		unlock_hint.show()
	elif level_node.name == GameState.GARAGES_LEVEL:
		unlock_hint.text = "Чтобы открыть «Гаражи», дойди до правого выхода «Ночной улицы»."
		unlock_hint.show()
