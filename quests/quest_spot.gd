extends "res://interaction_area.gd"

const QuestPanel := preload("res://quests/quest_panel.tscn")
@export_enum("student", "isaev", "freshman", "vendor", "bell") var role := "student"
@export var existing_actor := false
@export var painted_portrait: Texture2D
var speaker := ""

func _ready() -> void:
	super._ready()
	$Actor.visible = not existing_actor
	$Tag.hide()
	match role:
		"vendor":
			speaker = "Продавец"
			$Actor.frame = 4
			$Tag.text = "Продавец · газета"
			if GameState.errands.paper == "": $Tag.show()
		"bell":
			speaker = "Студент"
			$Actor.frame = 3
			$Tag.text = "Студент · звонок"
			if not GameState.errands.needed("bell"):
				queue_free()
			else:
				$Tag.show()
		"student":
			speaker = "Даня"
			$Actor.frame = 2
			$Tag.text = "Студент · лаба"
		"isaev":
			speaker = "Исаев"
			$Actor.self_modulate = Color(1.5, 1.42, 1.35)
			$Tag.text = "Исаев · танец"
		"freshman":
			speaker = "Первокурсник"
			$Actor.self_modulate = Color(1.5, 1.42, 1.35)
			$Actor.frame = 1
			$Tag.text = speaker

func _on_interaction_body_entered(body: Node2D) -> void:
	super._on_interaction_body_entered(body)
	if body.has_method("add_interaction_target"):
		$Tag.show()

func _on_interaction_body_exited(body: Node2D) -> void:
	super._on_interaction_body_exited(body)
	if role == "bell" or (role == "vendor" and GameState.errands.paper == ""):
		return
	if body.has_method("remove_interaction_target"):
		$Tag.hide()

func interact() -> void:
	var panel := QuestPanel.instantiate()
	if painted_portrait:
		panel.portraits[speaker] = painted_portrait
	elif speaker != "":
		panel.set_actor_portrait(speaker, $Actor)
	get_tree().current_scene.add_child(panel)
	panel.start(role)
	if role == "bell":
		panel.tree_exited.connect(_check_bell)

func _check_bell() -> void:
	if not GameState.errands.needed("bell"):
		queue_free()

func interaction_prompt() -> String:
	return "Поговорить"
