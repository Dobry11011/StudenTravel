extends "res://interaction_area.gd"

@export var dumpster_id := ""
@export var coin_range := Vector2i(18, 22)

@onready var result_label: Label = $ResultLabel


var hide_result: Tween


func _ready() -> void:
	super._ready()
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.hide()


func interact() -> void:
	for body in get_overlapping_bodies():
		if body.has_method("play_dumpster_search") and not body.searching_dumpster and not body.petting_pair.visible:
			if hide_result:
				hide_result.kill()
			result_label.hide()
			await body.play_dumpster_search(interaction_position())
			var coins := GameState.search_dumpster(dumpster_id, coin_range)
			result_label.text = "Монеты +%d" % coins if coins > 0 else "Пусто"
			result_label.show()
			hide_result = create_tween()
			hide_result.tween_interval(4.0)
			hide_result.tween_callback(result_label.hide)
			_after_search()
			return


func _after_search() -> void:
	pass
