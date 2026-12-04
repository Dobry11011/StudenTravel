extends "res://interaction_area.gd"

const DialoguePanel := preload("res://quests/quest_panel.tscn")
@export var speakers: PackedStringArray
@export var meeting_place := ""
@export var reach := Vector2.ZERO

func _ready() -> void:
	super._ready()
	if reach != Vector2.ZERO:
		var area := RectangleShape2D.new()
		area.size = reach
		interaction_shape.shape = area

func interaction_prompt() -> String:
	return "Поговорить" if not speakers.is_empty() else "Взаимодействовать"

func interact() -> void:
	var panel := DialoguePanel.instantiate()
	var lecturer := get_node_or_null("Lecturer") as Sprite2D
	if lecturer and speakers.size() == 1:
		var portrait := AtlasTexture.new()
		portrait.atlas = lecturer.texture
		portrait.region = lecturer.region_rect
		panel.portraits[speakers[0]] = portrait
	get_tree().current_scene.add_child(panel)
	panel.converse(speakers, meeting_place)
