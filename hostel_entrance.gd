extends "res://battle_arena.gd"

const MEETING_CELLS := [Vector2i(7, 4), Vector2i(8, 4)]
const STAIRS := [Vector2i(7, 0), Vector2i(8, 0)]
const WAKE_THRESHOLD := 3
const ENEMY_SCENE := preload("res://battle_unit.tscn")
const SIDE_DOORS := [Vector2i(0, 2), Vector2i(15, 2)]
const INTERCEPT_STEPS := 2

var noise := 0
var heroes_met := false
var reached_stairs := false
var stair_posts: Dictionary[Area2D, Vector2i] = {}
var door_pulse: Tween
@onready var objective: Label = $Objective
@onready var noise_label: Label = $Objective/NoiseLabel
@onready var segments: HBoxContainer = $Objective/Segments
@onready var door_light: Polygon2D = $Lobby/DoorLight
@onready var briefing: ColorRect = $BriefingLayer/Briefing
@onready var begin_button: Button = $BriefingLayer/Briefing/Center/Panel/Content/Begin

func _ready() -> void:
	super._ready()
	wall_impact.connect(add_noise.bind(1))
	item_used.connect(_on_item_used)
	for i in WAKE_THRESHOLD:
		var segment := ColorRect.new()
		segment.custom_minimum_size = Vector2(47, 14)
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segments.add_child(segment)
	begin_button.pressed.connect(_begin_encounter)
	menu_layer.hide()
	begin_button.grab_focus()
	update_noise_display()
	update_objective()

func _begin_encounter() -> void:
	briefing.hide()
	menu_layer.show()

func board_open() -> bool:
	return not briefing.visible and super.board_open()

func _on_item_used(item_id: String) -> void:
	match item_id:
		"brick": add_noise(1)
		"bomb": add_noise(2)

func add_noise(amount: int) -> void:
	if reserves.is_empty():
		return
	noise = mini(noise + amount, WAKE_THRESHOLD)
	if noise == WAKE_THRESHOLD:
		deploy_reserves()
		queue_redraw()
	update_noise_display()
	update_objective()

func update_noise_display() -> void:
	noise_label.text = "ШУМ  %d/%d" % [noise, WAKE_THRESHOLD]
	var lit := Color("#ffc45a") if noise < WAKE_THRESHOLD else Color("#ff806d")
	for segment: ColorRect in segments.get_children():
		segment.color = lit if segment.get_index() < noise else Color("#556171")
	if noise == WAKE_THRESHOLD - 1:
		door_light.show()
		door_light.modulate.a = 0.25
		door_pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		door_pulse.tween_property(door_light, "modulate:a", 1.0, 0.55)
		door_pulse.tween_property(door_light, "modulate:a", 0.25, 0.55)
	elif door_pulse:
		door_pulse.kill()
		door_pulse = null
		door_light.hide()

func heroes_at(targets: Array) -> int:
	return int(defender.cell in targets) + int(striker.cell in targets)

func end_player_turn() -> void:
	await super.end_player_turn()
	if battle_finished:
		return
	for enemy: Area2D in stair_posts.keys():
		if enemy.hp <= 0 and not enemy.visible:
			stair_posts.erase(enemy)
			units.erase(enemy)
			enemy.queue_free()
	if not heroes_met and living_enemies() > 0:
		return
	var spawned := spawn_reinforcement_wave()
	update_objective()
	if spawned > 0:
		instruction_label.text += "\nИз боковых дверей вышло подкрепление · +%d" % spawned

func spawn_reinforcement_wave() -> int:
	var spawned := 0
	for side in SIDE_DOORS.size():
		var door: Vector2i = SIDE_DOORS[side]
		var closest_cell: Area2D
		var closest_distance := INF
		for cell in cells:
			var pos: Vector2i = cell.grid_position
			if (pos.x < STAIRS[1].x) != (side == 0) or cell.obstacle or cell.entry or unit_at(pos):
				continue
			var distance := pos.distance_squared_to(door)
			if distance < closest_distance:
				closest_cell = cell
				closest_distance = distance
		if closest_cell:
			spawn_reinforcement(closest_cell.grid_position, STAIRS[side])
			spawned += 1
	return spawned

func spawn_reinforcement(pos: Vector2i, post: Vector2i) -> void:
	var enemy: Area2D = ENEMY_SCENE.instantiate()
	enemy.team = "enemy"
	enemy.dialogue_name = "Подкрепление"
	enemy.cell = pos
	enemy.max_hp = 48
	enemy.attack = 10
	$Units.add_child(enemy)
	var appearance := randi_range(0, enemy_sheet.get_width() / BattleUnit.ENEMY_FRAME_SIZE.x - 1)
	prepare_unit(enemy, appearance)
	units.append(enemy)
	stair_posts[enemy] = post

func run_enemy_turn(enemy: Area2D) -> void:
	if not heroes_met or enemy not in stair_posts or enemy.stunned_turns > 0:
		await super.run_enemy_turn(enemy)
		return

	var post := stair_posts[enemy]
	var moved := false
	for step in INTERCEPT_STEPS:
		var next_cell := find_next_move(enemy, post, unit_at(post) != null)
		if next_cell == null:
			break
		instruction_label.text = "Подкрепление спешит к лестнице!"
		enemy.cell = next_cell.grid_position
		var movement := create_tween()
		movement.tween_property(enemy, "global_position", next_cell.global_position, 0.18)
		await movement.finished
		moved = true
	if not moved:
		var target := choose_adjacent_player(enemy)
		if target != null:
			await attack_player(enemy, target)

func update_objective() -> void:
	if heroes_met:
		objective.text = "Герои у ступеней · %d/2" % heroes_at(STAIRS)
	else:
		objective.text = "Займите обе голубые клетки в центре · %d/2" % heroes_at(MEETING_CELLS)
	if noise == WAKE_THRESHOLD:
		objective.text += "\nСосед проснулся!"
	elif noise == WAKE_THRESHOLD - 1:
		objective.text += "\nЕщё 1 очко шума — и сосед проснётся!"
	elif stair_posts.keys().any(func(enemy: Area2D) -> bool: return enemy.hp > 0):
		objective.text += "\nПодкрепление перекрывает лестницу!" if heroes_met else "\nПодкрепление в зале!"

func check_battle_result() -> void:
	if battle_finished:
		return
	if defender.hp <= 0 or striker.hp <= 0:
		show_defeat()
		result_title.text = "Прорыв сорван"
		result_back_button.hide()
		return
	if not heroes_met and heroes_at(MEETING_CELLS) == MEETING_CELLS.size():
		heroes_met = true
		spawn_reinforcement_wave()
		queue_redraw()
	update_objective()
	if heroes_met and heroes_at(STAIRS) == STAIRS.size():
		reached_stairs = true
		show_victory()
		result_title.text = "Оба у лестницы!"
		result_title.add_theme_font_size_override("font_size", 22)
		result_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		result_title.offset_top = 65
		map_button.text = "Подняться на этаж"

func _on_map_pressed() -> void:
	if reached_stairs:
		get_tree().change_scene_to_file(GameState.ENDING_SCENE)
	else:
		super._on_map_pressed()

func _draw() -> void:
	if cells_by_position.is_empty():
		return
	var size_on_board := cell_visual_size * grid_scale
	var targets := STAIRS if heroes_met else MEETING_CELLS
	var outline := Color("#82f7cd") if heroes_met else Color("#81e2ff")
	for pos: Vector2i in targets:
		var center := to_local(get_cell_by_position(pos).global_position)
		var tile := Rect2(center - size_on_board / 2, size_on_board)
		draw_rect(tile, Color("#43b79555") if heroes_met else Color("#169fdc77"))
		draw_rect(tile.grow(-1), outline, false, 2)
		var direction := Vector2.UP
		if not heroes_met:
			direction = Vector2.RIGHT if pos == MEETING_CELLS[0] else Vector2.LEFT
		var wing := direction.orthogonal() * 7
		for offset: float in [1.0, 8.0]:
			var tip := center + direction * offset
			var base := tip - direction * 6
			draw_polyline(PackedVector2Array([base - wing, tip, base + wing]), Color.WHITE, 2)
	for neighbor in reserves:
		var center := to_local(get_cell_by_position(neighbor.cell).global_position)
		draw_rect(Rect2(center - size_on_board / 2, size_on_board).grow(-2), Color("#ffd079"), false, 2)
