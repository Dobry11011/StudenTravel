extends "res://interaction_area.gd"

const Shop := preload("res://shop.tscn")


func interaction_prompt() -> String:
	return "Открыть магазин"


func interact() -> void:
	if not get_tree().paused:
		add_child(Shop.instantiate())
