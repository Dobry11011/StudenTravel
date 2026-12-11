extends "res://interaction_area.gd"

@export_file("*.tscn") var next_scene := ""
@export var destination_marker := ""
@export var return_marker: Marker2D
@export var complete_level := false
@export var enter_on_approach := false


func _on_interaction_body_entered(body: Node2D) -> void:
	if enter_on_approach:
		if body.has_method("add_interaction_target"):
			interact.call_deferred()
	else:
		super._on_interaction_body_entered(body)


func interact() -> void:
	GameState.arrival_marker = destination_marker
	if return_marker:
		GameState.map_exits[get_tree().current_scene.scene_file_path] = return_marker.name
		GameState.save_game()
	if complete_level:
		GameState.complete_current_level()
	get_tree().change_scene_to_file(next_scene)
