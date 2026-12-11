extends "res://interaction_area.gd"

const QuestPanel := preload("res://quests/quest_panel.tscn")
@export_enum("student", "isaev", "freshman", "kitchen", "stage") var role := "student"
@export var existing_actor := false
@export var painted_portrait: Texture2D
var speaker := ""

func _ready() -> void:
	super._ready()
	$Actor.visible = not existing_actor
	$Tag.hide()
	if role in ["stage", "kitchen"]:
		$Actor.scale.y = 0.77
		$Actor.position.y = -22
		$Actor.self_modulate = Color(1.18, 1.09, 0.96)
	match role:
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
		"kitchen":
			speaker = "Даня" if GameState.lab_stage == "returned" else "Преподаватель на пересдаче"
			$Actor.frame = 2
			$Tag.text = "Свои на кухне" if GameState.lab_stage == "returned" else "Пересдача"
			if GameState.lab_stage == "kept":
				$Actor.frame = 4
			if GameState.lab_stage not in ["kept", "returned"]:
				queue_free()
		"stage":
			speaker = "Исаев"
			$Tag.text = "Танцпол"

func _on_interaction_body_entered(body: Node2D) -> void:
	super._on_interaction_body_entered(body)
	if body.has_method("add_interaction_target"):
		$Tag.show()

func _on_interaction_body_exited(body: Node2D) -> void:
	super._on_interaction_body_exited(body)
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

func interaction_prompt() -> String:
	return "Поговорить"
