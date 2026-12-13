extends SceneTree

# Executed externally against the exported pack, with a temporary APPDATA.
func _initialize() -> void:
	_run.call_deferred()

func _tap(button: BaseButton) -> void:
	await _tap_at(button.get_global_rect().get_center())

func _tap_at(position: Vector2) -> void:
	var tap := InputEventScreenTouch.new()
	tap.position = root.get_final_transform() * position
	tap.pressed = true
	Input.parse_input_event(tap)
	await process_frame
	var release := tap.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame

func _check_bridge() -> bool:
	change_scene_to_file("res://level 6 (bridge).tscn")
	await scene_changed
	await process_frame
	var player := current_scene.get_node("Player") as CharacterBody2D
	var down := current_scene.get_node("DodgeControls/Arrows/Down") as Button
	var up := current_scene.get_node("DodgeControls/Arrows/Up") as Button
	var finger := InputEventScreenTouch.new()
	finger.position = root.get_final_transform() * down.get_global_rect().get_center()
	finger.pressed = true
	var release := finger.duplicate()
	release.pressed = false
	# Both events arrive before the next physics tick.
	await physics_frame
	var y := player.position.y
	Input.parse_input_event(finger.duplicate())
	Input.parse_input_event(release.duplicate())
	await physics_frame
	if player.position.y <= y:
		push_error("Bridge missed a quick down tap")
		return false
	y = player.position.y
	await physics_frame
	if player.position.y != y:
		push_error("Bridge kept moving down after release")
		return false

	var start := finger.duplicate()
	start.position = root.get_final_transform() * up.get_global_rect().get_center()
	Input.parse_input_event(start)
	await physics_frame
	if player.position.y >= y:
		push_error("Bridge up button did not move the player")
		return false
	var slide := InputEventScreenDrag.new()
	slide.position = finger.position
	Input.parse_input_event(slide)
	for tick in range(3):
		if tick == 1:
			# A thumb can drift past the bottom edge while holding down.
			var drift := slide.duplicate()
			drift.position = root.get_final_transform() * (down.get_global_rect().end + Vector2(0, 8))
			Input.parse_input_event(drift)
		y = player.position.y
		await physics_frame
		if player.position.y <= y:
			push_error("Bridge lost the held down direction after sliding from up")
			return false
	y = player.position.y
	paused = true
	paused = false
	await physics_frame
	Input.parse_input_event(release)
	if player.position.y != y:
		push_error("Bridge kept moving down after pause")
		return false
	return true

func _run() -> void:
	# Test letterboxing and device coordinates on a wide landscape display.
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1600, 720)
	Input.use_accumulated_input = false
	await process_frame
	var expected := OS.get_environment("APPDATA").path_join("org.studentravel/StudenTravel")
	if OS.get_user_data_dir().replace("\\", "/") != expected.replace("\\", "/") or FileAccess.file_exists("user://savegame_slot_1.json"):
		push_error("Expected an isolated, empty Aurora save directory")
		quit(1)
		return
	if not OS.has_feature("aurora_phone") or OS.has_feature("aurora_emulator") or not OS.has_feature("mobile"):
		quit(1)
		return
	var count := 0
	for folder in ["res://", "res://dialogues", "res://quests", "res://ending"]:
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".tscn"):
				if not load(folder.path_join(file)) is PackedScene:
					quit(1)
					return
				count += 1
	print("Loaded %d scenes" % count)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var menu := current_scene
	await process_frame
	if not menu.chooser.visible or menu.get_node("Start").visible:
		quit(1)
		return
	await _tap(menu.chooser_content.get_child(1))
	var library := menu.get_child(-1)
	var music := root.get_node("MusicPlayer")
	if not library is AcceptDialog or not library.visible or not library.show_soundtrack or library._tracks.item_count < 1 or music.playing:
		quit(1)
		return
	library.get_ok_button().pressed.emit()
	await process_frame
	await process_frame
	await _tap(menu.chooser_content.get_child(3))
	if menu.chooser.visible or not menu.get_node("Start").visible or music.playing:
		quit(1)
		return
	await _tap(menu.get_node("Start"))
	await _tap(menu.chooser_content.get_child(1).get_child(0))
	_tap(menu.chooser_content.get_child(1))
	await scene_changed
	var state := root.get_node("GameState")
	state.load_slot(1)
	if not state.has_saved_progress or state.difficulty != 0 or state.resume_scene != "res://Level 0.tscn":
		quit(1)
		return
	var stick := current_scene.get_node("Player/CanvasLayer/Joystick")
	var finger := InputEventScreenTouch.new()
	finger.index = 1
	finger.pressed = true
	finger.position = root.get_final_transform() * stick.get_global_rect().get_center()
	Input.parse_input_event(finger)
	var drag := InputEventScreenDrag.new()
	drag.index = finger.index
	drag.position = finger.position + Vector2(48, 0)
	Input.parse_input_event(drag)
	if stick.pos_vector.x <= 0:
		quit(1)
		return
	var release := finger.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	if stick.pos_vector != Vector2.ZERO:
		quit(1)
		return
	# A focus switch must persist progress and respect an existing menu pause.
	if not music.play_music_files(PackedStringArray(["res://dynasty.mp3"])):
		push_error("Bundled soundtrack could not start")
		quit(1)
		return
	state.money = 37
	Input.parse_input_event(finger.duplicate())
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if not paused or not music.stream_paused or stick.touch_id != -1:
		push_error("Focus loss did not suspend the game")
		quit(1)
		return
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	state.load_slot(1)
	if paused or music.stream_paused or state.money != 37:
		push_error("Focus restore or autosave failed")
		quit(1)
		return
	paused = true
	music.stream_paused = true
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	if not paused or not music.stream_paused:
		push_error("Returning to the app dismissed an existing pause")
		quit(1)
		return
	paused = false
	music.stream_paused = false
	music.select_playlist(0)
	# Allow the audio thread to release the stopped stream before teardown.
	await create_timer(0.15).timeout
	change_scene_to_file("res://level_3.tscn")
	await scene_changed
	var arena := current_scene.get_node("BattleArena")
	await _tap_at(arena.striker.get_global_transform_with_canvas().origin)
	if arena.selected_unit != arena.striker or arena.highlighted_cells.is_empty():
		push_error("Touch did not select the player on the battle grid")
		quit(1)
		return
	var destination: Area2D = arena.highlighted_cells[0]
	await _tap_at(destination.get_global_transform_with_canvas().origin)
	if arena.striker.cell != destination.grid_position:
		push_error("Touch did not move the player to the selected cell")
		quit(1)
		return
	if not await _check_bridge():
		quit(1)
		return
	print("Aurora PCK smoke passed")
	quit(0)
