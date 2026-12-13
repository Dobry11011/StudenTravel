extends "res://interaction_area.gd"

@export var dumpster_id := ""
@export var coin_range := Vector2i(18, 22)

@onready var result_label: Label = $ResultLabel


var hide_result: Tween


func _ready() -> void:
	super._ready()
	result_label.z_as_relative = false
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.hide()


func interact() -> void:
	for body in get_overlapping_bodies():
		if body.has_method("play_dumpster_search") and not body.searching_dumpster and not body.petting_pair.visible:
			if hide_result:
				hide_result.kill()
			result_label.hide()
			await body.play_dumpster_search(interaction_position())
			var loot := GameState.search_dumpster(dumpster_id, coin_range)
			result_label.text = "Пусто" if loot.is_empty() else "Монеты +%d" % loot.coins
			if loot.has("armor"):
				result_label.text += "\n+ " + loot.armor
			var above: bool = body.player_collider.global_position.y < interaction_position().y
			var height := maxf(34.0, result_label.get_minimum_size().y)
			result_label.position.y = 19.0 if above else -20.0 - height
			# Leave the bottom row of bins readable at the camera boundary.
			if above:
				var view_to_bin := get_global_transform_with_canvas().affine_inverse()
				var bottom := (view_to_bin * get_viewport_rect().end).y
				result_label.position.y = minf(result_label.position.y, bottom - height - 2.0)
			result_label.show()
			hide_result = create_tween()
			hide_result.tween_interval(4.0)
			hide_result.tween_callback(result_label.hide)
			_after_search()
			return


func _after_search() -> void:
	pass
