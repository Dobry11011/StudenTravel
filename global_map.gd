extends Node2D

const MARKER_TEXTURES := {
	"locked": preload("res://textures/globalMap/Закрыто.png"),
	"available": preload("res://textures/globalMap/Место.png"),
	"player": preload("res://textures/globalMap/Игрок.png"),
}

const LEVEL_SCENES := {
	"NightStreet": "res://night_street.tscn",
	"Level 2 ( no fight )": "res://Level 2 (street).tscn",
	"training": "res://training.tscn",
	"Level 3": "res://level_3.tscn",
	"Level 4 ( no fight )": "res://level 4 (public_garden).tscn",
	"Level 5": "res://level_5.tscn",
	"Level 6 ( no fight )": "res://level 6 (bridge).tscn",
	"Level 7": "res://level_7.tscn",
	"Level 8": "res://level_8.tscn",
	"Level 9 ( no fight )": "res://level 9 (hostel).tscn",
}

const LEVEL_LABELS := {
	"NightStreet": "Ночная улица",
	"Level 2 ( no fight )": "Улица",
	"training": "Обучение",
	"Level 3": "Засада",
	"Level 4 ( no fight )": "Сквер",
	"Level 5": "Площадь",
	"Level 6 ( no fight )": "Мост",
	"Level 7": "Дуэль",
	"Level 8": "Гаражи",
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
			var below := level_node.name in ["training", "Level 3", "Level 7", "Level 8"]
			var edge: float = marker.scale.y * MARKER_TEXTURES["available"].get_height() / 2.0 + 2.0
			var label_y := edge if below else -edge - level_label.size.y
			level_label.position = Vector2(-level_label.size.x / 2.0, label_y).round()

	update_markers()

func _on_main_menu_button_pressed() -> void:
	GameState.save_game()
	get_tree().change_scene_to_file("res://main_menu.tscn")

func update_markers() -> void:
	for level_node in levels.get_children():
		if not level_node is Area2D:
			continue

		var marker := level_node.get_node_or_null("StatusMarker") as Sprite2D
		if marker == null:
			continue

		if level_node.name in [GameState.TRAINING_LEVEL, "NightStreet"]:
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
	if not (
		(event is InputEventMouseButton and event.pressed) or
		(event is InputEventScreenTouch and event.pressed)
	):
		return

	if level_node.name in [GameState.TRAINING_LEVEL, "NightStreet"]:
		get_tree().change_scene_to_file(LEVEL_SCENES[level_node.name])
	elif GameState.select_level(level_node.name):
		get_tree().change_scene_to_file(LEVEL_SCENES[level_node.name])
	elif level_node.name == GameState.FIRST_BATTLE_LEVEL:
		if GameState.TRAINING_LEVEL not in GameState.completed_levels:
			unlock_hint.text = "Чтобы открыть уровень 3, выиграй бой в «Обучении»."
		else:
			unlock_hint.text = "Чтобы открыть уровень 3, пройди уровень 2."
		unlock_hint.show()
