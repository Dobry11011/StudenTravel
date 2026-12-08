extends "res://interaction_area.gd"

const QuestPanel := preload("res://quests/quest_panel.tscn")
const Picture := preload("res://quests/garden_picture.gd")
@export_enum("student", "monitor", "isaev", "garden", "kitchen", "stage", "board") var role := "student"
@export var existing_actor := false
@export var painted_portrait: Texture2D
var speaker := ""
var trainee: Sprite2D

func _ready() -> void:
	super._ready()
	$Actor.visible = not existing_actor
	$Tag.visible = role == "board"
	if role in ["stage", "kitchen"]:
		$Actor.scale.y = 0.77
		$Actor.position.y = -22
		$Actor.self_modulate = Color(1.18, 1.09, 0.96)
	match role:
		"student":
			speaker = "Даня"
			$Actor.frame = 2
			$Tag.text = "Студент · лаба"
		"monitor":
			speaker = "Староста"
			$Actor.texture = preload("res://textures/campus_monitor.png")
			$Actor.hframes = 1
			$Actor.frame = 0
			$Actor.flip_h = true
			$Tag.text = "Староста · фото"
		"isaev":
			speaker = "Исаев"
			$Tag.text = "Исаев · танец"
		"garden":
			speaker = "Исаев"
			$Tag.text = "Репетиция Исаева"
			$Actor.self_modulate = Color(1.12, 1.07, 1.0)
			trainee = $Actor.duplicate() as Sprite2D
			trainee.frame = 1
			trainee.position.x += 32
			add_child(trainee)
			var trainee_feet := $Body/Feet.duplicate() as CollisionShape2D
			trainee_feet.position += trainee.position - $Actor.position
			$Body.add_child(trainee_feet)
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
			if GameState.dance_steps.is_empty():
				queue_free()
		"board":
			$Body.collision_layer = 0
			if GameState.garden_photo.is_empty():
				queue_free()
				return
			$Tag.text = "Стенд · фото"
			$Actor.hide()
			_mount_picture()

func _on_interaction_body_entered(body: Node2D) -> void:
	super._on_interaction_body_entered(body)
	if body.has_method("add_interaction_target"):
		$Tag.show()

func _on_interaction_body_exited(body: Node2D) -> void:
	super._on_interaction_body_exited(body)
	if role != "board" and body.has_method("remove_interaction_target"):
		$Tag.hide()

func _mount_picture() -> void:
	var paper := ColorRect.new()
	paper.color = Color("#eee3c6")
	paper.position = Vector2(-54, -57)
	paper.size = Vector2(108, 44)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	var clip := Control.new()
	clip.position = Vector2(4, 4)
	clip.size = Vector2(100, 30)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(clip)
	var photo := Picture.new()
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(photo)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	photo.set_shot(GameState.garden_photo)

func interact() -> void:
	var panel := QuestPanel.instantiate()
	if painted_portrait:
		panel.portraits[speaker] = painted_portrait
	elif speaker != "":
		panel.set_actor_portrait(speaker, $Actor)
	if trainee:
		panel.set_actor_portrait("Первокурсник", trainee)
	get_tree().current_scene.add_child(panel)
	panel.start(role)

func interaction_prompt() -> String:
	return "Рассмотреть фото" if role == "board" else "Поговорить"
