extends "res://dialogues/conversation_area.gd"

@export var frames := Vector2i(1, 4)
@export var exchange: PackedStringArray

func _ready() -> void:
	super._ready()
	$Left.frame = frames.x
	$Right.frame = frames.y
	var chat := create_tween().set_loops()
	chat.tween_interval(1.5)
	for index in exchange.size():
		chat.tween_callback(_say.bind(index))
		chat.tween_interval(2.8)
		chat.tween_callback($Bubble.hide)
		chat.tween_interval(0.35)
	chat.tween_interval(5.0)

func _say(index: int) -> void:
	$Bubble.position.x = -100 + (-22 if index == 0 else 22)
	$Bubble.text = exchange[index]
	$Bubble.show()

func interact() -> void:
	var panel := DialoguePanel.instantiate()
	panel.set_actor_portrait(speakers[0], $Left)
	panel.set_actor_portrait(speakers[1], $Right)
	get_tree().current_scene.add_child(panel)
	panel.converse(speakers, "На перемене")
