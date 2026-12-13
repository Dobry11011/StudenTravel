extends SceneTree

# Executed externally against the exported pack, with a temporary APPDATA.
func _initialize() -> void:
	_run.call_deferred()

func _tap(button: BaseButton) -> void:
	var tap := InputEventScreenTouch.new()
	tap.position = root.get_final_transform() * button.get_global_rect().get_center()
	tap.pressed = true
	Input.parse_input_event(tap)
	await process_frame
	var release := tap.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame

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
	library.canceled.emit()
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
	print("Aurora PCK smoke passed")
	quit(0)
