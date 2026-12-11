extends Control

const DEVELOPER_URL := "https://taplink.cc/dobrygyga"
const MUSIC_LIBRARY_DIALOG := preload("res://music_library_dialog.gd")

var chooser: ColorRect
var chooser_content: VBoxContainer
var selected_slot := 1

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if OS.has_feature("auroraos") and OS.has_feature("x86_64"):
		$ColorRect/Rain.hide()
	$ColorRect.resized.connect(_resize_rain)
	_resize_rain()
	_build_chooser()

func _resize_rain() -> void:
	$ColorRect/Rain.scale = $ColorRect.size

func _build_chooser() -> void:
	chooser = ColorRect.new()
	chooser.color = Color(0.015, 0.02, 0.035, 0.94)
	chooser.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chooser.visible = false
	add_child(chooser)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chooser.add_child(center)
	chooser_content = VBoxContainer.new()
	chooser_content.custom_minimum_size.x = 520
	chooser_content.add_theme_constant_override("separation", 14)
	center.add_child(chooser_content)

func _show_slots() -> void:
	_clear_content()
	_add_title("Выберите сохранение")
	var last_slot := GameState.CREATOR_SLOT if GameSettings.creator_unlocked else 3
	for slot in range(1, last_slot + 1):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		chooser_content.add_child(row)
		var select_button := Button.new()
		select_button.custom_minimum_size = Vector2(370, 68)
		select_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var has_save: bool = GameState.slot_exists(slot)
		if has_save:
			select_button.text = "Ячейка %d  ·  Продолжить" % slot
		else:
			select_button.text = "Ячейка %d  ·  Новая игра" % slot
		if slot == GameState.CREATOR_SLOT:
			select_button.text = "Ячейка 4  ·  Режим создателя"
		select_button.pressed.connect(_on_slot_selected.bind(slot))
		row.add_child(select_button)
		if has_save:
			var delete_button := Button.new()
			delete_button.text = "Удалить"
			delete_button.custom_minimum_size = Vector2(130, 68)
			delete_button.pressed.connect(_confirm_slot_deletion.bind(slot))
			row.add_child(delete_button)
	_add_back_button(false)
	chooser.show()

func _confirm_slot_deletion(slot: int) -> void:
	_clear_content()
	_add_title("Удалить сохранение из ячейки %d?" % slot)
	var confirm := Button.new()
	confirm.text = "Удалить сохранение"
	confirm.custom_minimum_size.y = 62
	confirm.pressed.connect(_delete_slot.bind(slot))
	chooser_content.add_child(confirm)
	var cancel := Button.new()
	cancel.text = "Отмена"
	cancel.pressed.connect(_show_slots)
	chooser_content.add_child(cancel)

func _delete_slot(slot: int) -> void:
	if GameState.delete_slot(slot):
		_show_slots()

func _on_slot_selected(slot: int) -> void:
	selected_slot = slot
	if slot == GameState.CREATOR_SLOT and not GameState.slot_exists(slot):
		_show_music_choice(_start_game.bind(slot, 1, "res://Global_Map.tscn"), _show_slots)
		return
	if GameState.slot_exists(slot):
		_show_music_choice(_resume_game.bind(slot), _show_slots)
		return
	_clear_content()
	_add_title("Выберите сложность")
	var names := ["Под пивом  ·  Лёгкая", "На подумать  ·  Средняя", "Отчисление  ·  Сложная"]
	for index in range(names.size()):
		var button := Button.new()
		button.text = names[index]
		button.custom_minimum_size.y = 62
		button.pressed.connect(_on_difficulty_selected.bind(index))
		chooser_content.add_child(button)
	_add_back_button(true)

func _on_difficulty_selected(value: int) -> void:
	var enter_game := _start_game.bind(selected_slot, value, "res://Level 0.tscn")
	_show_music_choice(enter_game, _on_slot_selected.bind(selected_slot))


func _start_game(slot: int, difficulty: int, scene_path: String) -> void:
	GameState.start_new_game(slot, difficulty)
	get_tree().change_scene_to_file(scene_path)


func _resume_game(slot: int) -> void:
	GameState.load_slot(slot)
	if not GameState.has_saved_progress:
		_clear_content()
		_add_title("Не удалось загрузить ячейку %d" % slot)
		_add_back_button(true)
		chooser_content.get_child(-1).grab_focus()
		return
	get_tree().change_scene_to_file(GameState.resume_scene)


func _show_music_choice(enter_game: Callable, go_back: Callable) -> void:
	_clear_content()
	_add_title("Какую музыку включить?")
	var soundtrack := Button.new()
	var downloaded: Dictionary[String, String] = MusicPlayer.soundtrack_tracks()
	var track_count: int = MusicPlayer.soundtrack_downloads.size()
	soundtrack.text = "Скачать музыку игры"
	if track_count > 0 and downloaded.size() == track_count:
		soundtrack.text = "Включить музыку игры"
	soundtrack.disabled = track_count == 0
	soundtrack.custom_minimum_size.y = 56
	chooser_content.add_child(soundtrack)

	var personal := Button.new()
	personal.text = "Слушать свою музыку"
	personal.custom_minimum_size.y = 56
	personal.pressed.connect(_open_personal_music.bind(enter_game))
	chooser_content.add_child(personal)

	var silent := Button.new()
	silent.text = "Войти без музыки"
	silent.custom_minimum_size.y = 56
	silent.pressed.connect(func() -> void:
		MusicPlayer.select_playlist(0)
		enter_game.call()
	)
	chooser_content.add_child(silent)

	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size.y = 52
	back.pressed.connect(go_back)
	chooser_content.add_child(back)

	var status := Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if track_count == 0:
		status.text = "Музыка игры пока недоступна."
	chooser_content.add_child(status)
	var buttons: Array[Button] = [soundtrack, personal, silent, back]
	soundtrack.pressed.connect(_start_with_soundtrack.bind(enter_game, status, buttons))
	personal.grab_focus()


func _open_personal_music(enter_game: Callable) -> void:
	var library := MUSIC_LIBRARY_DIALOG.new()
	library.play_button_text = "Войти с музыкой"
	library.playback_started.connect(enter_game, CONNECT_ONE_SHOT)
	add_child(library)
	library.popup_centered_clamped(Vector2i(650, 400))


func _start_with_soundtrack(enter_game: Callable, status: Label, buttons: Array[Button]) -> void:
	for button in buttons:
		button.disabled = true
	var update_status := func(completed: int, total: int) -> void:
		status.text = "Скачивание музыки… %d из %d" % [completed, total]
	MusicPlayer.soundtrack_download_progress.connect(update_status)
	var result: Error = await MusicPlayer.download_soundtrack()
	MusicPlayer.soundtrack_download_progress.disconnect(update_status)
	if result == OK:
		var tracks := PackedStringArray(MusicPlayer.soundtrack_tracks().values())
		if MusicPlayer.play_music_files(tracks):
			enter_game.call()
			return
	status.text = "Не удалось загрузить музыку игры. Попробуйте ещё раз."
	for button in buttons:
		button.disabled = false

func _clear_content() -> void:
	for child in chooser_content.get_children():
		child.queue_free()

func _add_title(value: String) -> void:
	var title := Label.new()
	title.text = value
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	chooser_content.add_child(title)

func _add_back_button(back_to_slots: bool) -> void:
	var back := Button.new()
	back.text = "Назад"
	back.pressed.connect(_show_slots if back_to_slots else _hide_chooser)
	chooser_content.add_child(back)

func _hide_chooser() -> void:
	chooser.hide()

func _on_start_pressed() -> void:
	_show_slots()

func _on_settings_pressed() -> void:
	add_child(preload("res://settings.tscn").instantiate())

func _on_info_pressed() -> void:
	_show_developer_info()
	var result := OS.shell_open(DEVELOPER_URL)
	if result != OK:
		push_warning("Не удалось открыть ссылку разработчика: %s" % error_string(result))

func _show_developer_info() -> void:
	_clear_content()
	_add_title("О разработчиках")
	var credit := Label.new()
	credit.text = "В разработке участвовал Исаев Артем"
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chooser_content.add_child(credit)
	_add_back_button(false)
	chooser.show()
	chooser_content.get_child(-1).grab_focus()
