extends CharacterBody2D

const SPEED = 150.0
const Gear := preload("res://equipment_visual.gd")
var equipment_visual := Gear.new()

@onready var animated_sprite = $AnimatedSprite2D
@onready var joystick = $CanvasLayer/Joystick
@onready var interact_button: Button = $CanvasLayer/InteractButton
@onready var player_collider: CollisionShape2D = $CollisionShape2D
@onready var raccoon: Sprite2D = $Raccoon
@onready var petting_pair: Sprite2D = $PettingPair
@onready var pet_button: Button = $CanvasLayer/PetButton

var searching_dumpster := false
var last_direction := "down"
var interaction_targets: Array[Area2D] = []
var last_feet_y := INF


func _ready() -> void:
	if not GameState.arrival_marker.is_empty():
		var marker := get_parent().get_node_or_null(GameState.arrival_marker) as Marker2D
		GameState.arrival_marker = ""
		if marker:
			global_position += marker.global_position - player_collider.global_position
	animated_sprite.add_child(equipment_visual)
	petting_pair.add_child(Gear.new(Gear.View.PETTING))
	pet_button.visible = GameState.has_raccoon_companion()


func _on_pet_pressed() -> void:
	if searching_dumpster or not raccoon.is_visible_in_tree() or petting_pair.visible:
		return
	pet_button.disabled = true
	interact_button.disabled = true
	velocity = Vector2.ZERO
	petting_pair.flip_h = raccoon.global_position.x < player_collider.global_position.x
	# Anchor the student's shoes in the shared frames at the player's feet.
	var side := -1.0 if petting_pair.flip_h else 1.0
	petting_pair.position = player_collider.position + Vector2(side * 17.0, -33.0)
	petting_pair.texture = GameState.petting_texture()
	petting_pair.frame = 0
	petting_pair.show()
	animated_sprite.hide()
	raccoon.hide()
	var strokes := create_tween()
	for pose in [1, 2, 1, 2, 3, 0]:
		strokes.tween_interval(0.2)
		strokes.tween_callback(petting_pair.set_frame.bind(pose))
	strokes.tween_interval(0.15)
	await strokes.finished
	petting_pair.hide()
	raccoon.show()
	animated_sprite.show()
	pet_button.disabled = false
	interact_button.disabled = false


func play_dumpster_search(target: Vector2) -> void:
	searching_dumpster = true
	velocity = Vector2.ZERO
	interact_button.disabled = true
	var direction := target - player_collider.global_position
	choose_animation(direction)
	play_idle_animation()
	var sprite := animated_sprite as AnimatedSprite2D
	var origin := sprite.position
	var rest_scale := sprite.scale
	var rest_angle := sprite.rotation
	var reach := Vector2(clampf(direction.x, -5.0, 5.0), 5.0)
	var bend := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for depth: float in [1.0, 0.45, 1.0, 0.35, 0.85, 0.0]:
		bend.tween_property(sprite, "position", origin + reach * depth, 0.18)
		bend.parallel().tween_property(sprite, "scale:y", rest_scale.y * (1.0 - 0.22 * depth), 0.18)
		bend.parallel().tween_property(sprite, "rotation", rest_angle + 0.035 * reach.x * depth, 0.18)
	await bend.finished
	interact_button.disabled = false
	searching_dumpster = false


func add_interaction_target(target: Area2D) -> void:
	if target in interaction_targets:
		return
	interaction_targets.append(target)
	target.tree_exiting.connect(remove_interaction_target.bind(target), CONNECT_ONE_SHOT)
	interact_button.show()


func remove_interaction_target(target: Area2D) -> void:
	interaction_targets.erase(target)
	var on_target_exiting := remove_interaction_target.bind(target)
	if target.tree_exiting.is_connected(on_target_exiting):
		target.tree_exiting.disconnect(on_target_exiting)
	if is_instance_valid(interact_button):
		interact_button.visible = not interaction_targets.is_empty()


func _closest_target() -> Area2D:
	var closest: Area2D
	var closest_distance := INF
	for target in interaction_targets:
		var distance := player_collider.global_position.distance_squared_to(target.interaction_position())
		if distance < closest_distance:
			closest = target
			closest_distance = distance
	return closest

func _on_interact_pressed() -> void:
	if searching_dumpster or petting_pair.visible:
		return
	var closest := _closest_target()
	if closest:
		closest.interact()

func _physics_process(_delta):
	if searching_dumpster or petting_pair.visible:
		return
	var direction = Vector2.ZERO
	
	if joystick:
		direction = joystick.pos_vector
	
	if direction == Vector2.ZERO:
		direction = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction != Vector2.ZERO:
		velocity = direction * SPEED * (1.25 if GameState.errands.bike == "bike" else 1.0)
		choose_animation(direction)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, SPEED)
		if not String(animated_sprite.animation).begins_with("idle_"):
			play_idle_animation()

	if velocity != Vector2.ZERO:
		move_and_slide()
	if last_feet_y != player_collider.global_position.y:
		last_feet_y = player_collider.global_position.y
		_update_npc_depth()
	if not interaction_targets.is_empty():
		interact_button.text = _closest_target().interaction_prompt()

func _update_npc_depth() -> void:
	var feet_y := player_collider.global_position.y
	for npc: Sprite2D in get_tree().get_nodes_in_group("walking_npcs"):
		var npc_feet_y := npc.to_global(npc.get_rect().end).y
		npc.z_index = -1 if feet_y >= npc_feet_y else 1


func choose_animation(dir: Vector2):
	var was_flipped: bool = animated_sprite.flip_h
	if abs(dir.x) > abs(dir.y):
		animated_sprite.play("walk_side")
		
		animated_sprite.flip_h = dir.x < 0 
		
		last_direction = "side"
	else:
		animated_sprite.flip_h = false
		if dir.y > 0:
			animated_sprite.play("walk_down")
			last_direction = "down"
		else:
			animated_sprite.play("walk_up")
			last_direction = "up"
	if animated_sprite.flip_h != was_flipped:
		equipment_visual.queue_redraw()


func play_idle_animation():
	if last_direction == "side":
		animated_sprite.play("idle_side") 
	elif last_direction == "up":
		animated_sprite.play("idle_up")
	else:
		animated_sprite.play("idle_down")
