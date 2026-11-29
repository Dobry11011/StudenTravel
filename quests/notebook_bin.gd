extends "res://dumpster.gd"

const QuestPanel := preload("res://quests/quest_panel.tscn")
@onready var player := get_node("../../Player") as CharacterBody2D
var guiding := false

func _ready() -> void:
	super._ready()
	set_physics_process(GameState.lab_stage == "asked" and GameState.has_raccoon_companion())
	if GameState.lab_stage == "asked":
		result_label.text = "Лиловый уголок…"
		result_label.show()

func _mark_searched() -> void:
	# The notebook can still be found on a return visit after taking the coins.
	if GameState.lab_stage != "asked":
		super._mark_searched()

func _physics_process(_delta: float) -> void:
	var feet: Vector2 = player.player_collider.global_position
	if not guiding and Rect2(528, 428, 300, 57).has_point(feet) and not player.petting_pair.visible:
		guiding = true
		player.pet_button.disabled = true
		player.raccoon.lead_to(Vector2(802, 469))
	elif guiding and feet.distance_to(interaction_position()) > 340:
		_stop_guide()

func _stop_guide() -> void:
	if guiding:
		guiding = false
		player.raccoon.end_lead()
		player.pet_button.disabled = false

func interact() -> void:
	if GameState.lab_stage != "asked":
		super.interact()
		return
	_stop_guide()
	set_physics_process(false)
	var panel := QuestPanel.instantiate()
	get_tree().current_scene.add_child(panel)
	panel.start("notebook")
	if dumpster_id in GameState.searched_dumpsters:
		result_label.text = "Пусто"
		_mark_searched()
	else:
		super.interact()
