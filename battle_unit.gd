extends Area2D

enum Pose { IDLE, READY, GUARD, PUNCH, JAB, KICK, CROUCH, SWEEP, HIT, KNEEL, FALL, DOWN }
enum EnemyStyle { STANDARD, SWEEPER, DRUMMER }
const FALL_DURATION := 0.5
const ENEMY_FRAME_SIZE := Vector2i(96, 144)
@onready var sprite: Sprite2D = $Sprite2D
var pose_tween: Tween
var hero_equipment: Node2D

@export_enum("player", "enemy") var team := "player"
@export var dialogue_name := ""
@export var cell := Vector2i.ZERO
@export var max_hp := 100
@export var attack := 10
var defense := 0
var crit_percent := 0
var crit_multiplier := 1.0
@export var reinforcement := false
@export var enemy_style := EnemyStyle.STANDARD
var threatened_cells: Array[Vector2i] = []
var drumroll_next := true
var hp: int:
	set(value):
		hp = value
		queue_redraw()
var actions_left := 1:
	set(value):
		actions_left = value
		queue_redraw()
var stepped := false
var used_adrenaline := false
var strength_turns := 0
var stunned_turns := 0
var marked := false:
	set(value):
		marked = value
		queue_redraw()
var guarding := false:
	set(value):
		guarding = value
		if is_node_ready() and hp > 0:
			rest_pose()
		queue_redraw()

@onready var selected_marker: Polygon2D = $SelectedMarker
@onready var stats_label: RichTextLabel = $StatsLabel
@onready var attack_marker: Polygon2D = $AttackMarker
@onready var damage_label: Label = $DamageLabel
var damage_tween: Tween

func _ready() -> void:
	sprite.flip_h = team == "enemy"
	input_pickable = false
	$CollisionShape2D.disabled = true
	stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_label.offset_left = -68
	stats_label.offset_right = 68
	stats_label.add_theme_color_override("font_outline_color", Color("#171820"))
	stats_label.add_theme_constant_override("outline_size", 3)
	selected_marker.visible = false
	stats_label.visible = false
	stats_label.add_theme_font_size_override("normal_font_size", 10)
	attack_marker.visible = false
	hp = max_hp
	update_stats_label()

func set_enemy_appearance(sheet: Texture2D, index: int) -> void:
	var portrait := AtlasTexture.new()
	portrait.atlas = sheet
	portrait.region = Rect2i(Vector2i(index * ENEMY_FRAME_SIZE.x, 0), ENEMY_FRAME_SIZE)
	sprite.hframes = 1
	sprite.vframes = 1
	sprite.texture = portrait
	# The board stretches horizontally. Compensate so the figures keep their proportions.
	sprite.scale = Vector2(0.22, 0.39)

func set_pose(pose: Pose) -> void:
	if team != "enemy":
		sprite.frame = pose
		return
	var direction := -1.0 if sprite.flip_h else 1.0
	match pose:
		Pose.GUARD, Pose.CROUCH: sprite.rotation = -0.08 * direction
		Pose.PUNCH, Pose.JAB, Pose.KICK, Pose.SWEEP: sprite.rotation = 0.20 * direction
		Pose.HIT: sprite.rotation = -0.23 * direction
		Pose.KNEEL, Pose.FALL, Pose.DOWN:
			var stage := pose - Pose.KNEEL + 1
			sprite.rotation = -0.5 * stage * direction
			sprite.position.y = 5.0 * stage
		_: sprite.rotation = 0.0

func use_raccoon_appearance() -> void:
	sprite.self_modulate = GameState.raccoon_tint()
	sprite.texture = GameState.raccoon_texture("combat")
	var fit := GameState.raccoon_size_factor(4)
	sprite.scale = Vector2(0.24, 0.42) * fit
	# Align paws to the same baseline relative to the centre of a 181 px cell.
	sprite.offset.y = 0.0 if fit == 1.0 else 63.5 / fit - 83.5
	rest_pose()

func show_hero_equipment() -> void:
	var gear := preload("res://equipment_visual.gd")
	hero_equipment = gear.new(gear.View.BATTLE)
	sprite.add_child(hero_equipment)

func face_unit(other: Area2D) -> void:
	if other.position.x != position.x:
		sprite.flip_h = other.position.x < position.x
		if hero_equipment:
			hero_equipment.queue_redraw()

func reset_pose_tween() -> void:
	if pose_tween:
		pose_tween.kill()
	sprite.position = Vector2.ZERO
	pose_tween = create_tween()

func play_strike(target: Area2D, move: String) -> void:
	reset_pose_tween()
	face_unit(target)
	set_pose(Pose.CROUCH if move in ["push", "finisher"] else Pose.GUARD)
	var reach := (target.position - position).limit_length(32.0)
	pose_tween.tween_property(sprite, "position", -reach * 0.12, 0.08)
	pose_tween.tween_property(sprite, "position", reach, 0.09)
	await pose_tween.finished
	match move:
		"push": set_pose(Pose.KICK)
		"finisher": set_pose(Pose.SWEEP)
		"withdraw": set_pose(Pose.JAB)
		_: set_pose(Pose.PUNCH)
	pose_tween = create_tween()
	pose_tween.tween_interval(0.13)
	pose_tween.tween_property(sprite, "position", Vector2.ZERO, 0.11)
	pose_tween.tween_callback(rest_pose)

func rest_pose() -> void:
	if not threatened_cells.is_empty():
		set_pose(Pose.CROUCH)
	else:
		set_pose(Pose.GUARD if guarding else Pose.READY)

func ability_name() -> String:
	if enemy_style == EnemyStyle.DRUMMER and drumroll_next:
		return "Дробь"
	return "Размах"

func play_hit() -> void:
	reset_pose_tween()
	set_pose(Pose.HIT)
	if hp > 0:
		pose_tween.tween_interval(0.19)
		pose_tween.tween_callback(rest_pose)
	else:
		for pose in [Pose.KNEEL, Pose.FALL, Pose.DOWN]:
			pose_tween.tween_interval(0.10)
			pose_tween.tween_callback(set_pose.bind(pose))
		pose_tween.tween_interval(FALL_DURATION - 0.30)
		pose_tween.tween_callback(hide)

func _draw() -> void:
	var bar := Rect2(-20, -30, 40, 5)
	var tint := Color("#ee786b")
	if team == "player":
		tint = Color("#f4c961") if name == &"Player1" else Color("#63cced")
	if team == "player" and actions_left == 0:
		tint = tint.darkened(0.45)
	draw_rect(bar.grow(1), Color("#222237"))
	bar.size.x *= clampf(float(hp) / max_hp, 0.0, 1.0)
	draw_rect(bar, tint)
	if enemy_style == EnemyStyle.DRUMMER:
		var crown := PackedVector2Array([
			Vector2(-9, -42), Vector2(-4, -38), Vector2(0, -45), Vector2(4, -38),
			Vector2(9, -42), Vector2(7, -34), Vector2(-7, -34),
		])
		draw_colored_polygon(crown, Color("#ffcf56"))
	if not threatened_cells.is_empty():
		draw_circle(Vector2(-25, -28), 5, Color("#ff633f"))
	if guarding or marked:
		draw_circle(Vector2(25, -28), 4, Color("#84ecca") if guarding else Color("#ffce5c"))

func set_selected(value: bool) -> void:
	selected_marker.visible = value

func set_attackable(value: bool) -> void:
	attack_marker.visible = value

func set_stats_visible(value: bool) -> void:
	stats_label.visible = value

func take_damage(damage: int) -> void:
	if team == "player" and hp > 0 and damage > 0:
		GameSettings.vibrate()
	hp = maxi(hp - damage, 0)
	update_stats_label()
	play_hit()

func show_damage(damage: int, critical := false) -> void:
	if damage_tween != null and damage_tween.is_valid():
		damage_tween.kill()

	damage_label.text = "Крит! −%d" % damage if critical else "-%d" % damage
	damage_label.position = Vector2(-30, -58)
	damage_label.modulate = Color.GOLD if critical else Color(1.0, 0.1, 0.1, 1.0)
	damage_label.visible = true

	damage_tween = create_tween()
	damage_tween.set_parallel()
	damage_tween.tween_property(
		damage_label,
		"position",
		Vector2(-30, -95),
		0.7
	)
	damage_tween.tween_property(
		damage_label,
		"modulate:a",
		0.0,
		0.7
	)
	damage_tween.chain().tween_callback(_hide_damage_label)

func show_effect(value: int, effect_type: String) -> void:
	if damage_tween != null and damage_tween.is_valid():
		damage_tween.kill()

	if effect_type == "heal":
		damage_label.text = "+%d HP" % value
		damage_label.modulate = Color(0.15, 1.0, 0.15, 1.0)
	elif effect_type == "attack":
		damage_label.text = "+%d ATK" % value
		damage_label.modulate = Color(1.0, 0.9, 0.15, 1.0)
	else:
		damage_label.text = "+%d" % value
		damage_label.modulate = Color(1.0, 1.0, 1.0, 1.0)

	damage_label.position = Vector2(-40, -58)
	damage_label.visible = true

	damage_tween = create_tween()
	damage_tween.set_parallel()
	damage_tween.tween_property(damage_label, "position", Vector2(-40, -95), 0.7)
	damage_tween.tween_property(damage_label, "modulate:a", 0.0, 0.7)
	damage_tween.chain().tween_callback(_hide_damage_label)

func _hide_damage_label() -> void:
	damage_label.visible = false
	damage_label.modulate.a = 1.0
	damage_label.position = Vector2(-30, -58)

func update_stats_label() -> void:
	stats_label.text = "[color=#44DD44]HP: %d/%d[/color]\n[color=#FF4444]ATK: %d[/color]" % [hp, max_hp, attack]
