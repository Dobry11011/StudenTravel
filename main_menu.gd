extends Control

const DEVELOPER_URL := "https://taplink.cc/dobrygyga"
const MUSIC_LIBRARY_DIALOG := preload("res://music_library_dialog.gd")

var chooser: ColorRect
var chooser_content: VBoxContainer

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if OS.has_feature("auroraos") and OS.has_feature("x86_64"):
		$ColorRect/Rain.hide()
	$ColorRect.resized.connect(_resize_rain)
	_resize_rain()
	_build_chooser()
	if not MusicPlayer.startup_choice_made:
		_show_music_choice()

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
	if slot == GameState.CREATOR_SLOT and not GameState.slot_exists(slot):
		_start_game(slot, 1, "res://Global_Map.tscn")
		return
	if GameState.slot_exists(slot):
		_resume_game(slot)
		return
	_clear_content()
	_add_title("Выберите сложность")
	var names := ["Под пивом  ·  Лёгкая", "На подумать  ·  Средняя", "Отчисление  ·  Сложная"]
	for index in range(names.size()):
		var button := Button.new()
		button.text = names[index]
		button.custom_minimum_size.y = 62
		button.pressed.connect(_start_game.bind(slot, index, "res://Level 0.tscn"))
		chooser_content.add_child(button)
	_add_back_button(true)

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


func _show_music_choice() -> void:
	$Start.hide()
	$Settings.hide()
	$Info.hide()
	chooser.show()
	_add_title("Какую музыку включить?")
	var soundtrack := Button.new()
	soundtrack.text = "Музыка игры"
	soundtrack.pressed.connect(_open_music_library.bind(true))
	soundtrack.custom_minimum_size.y = 56
	chooser_content.add_child(soundtrack)

	var personal := Button.new()
	personal.text = "Слушать свою музыку"
	personal.custom_minimum_size.y = 56
	personal.pressed.connect(_open_music_library.bind(false))
	chooser_content.add_child(personal)

	var silent := Button.new()
	silent.text = "Войти без музыки"
	silent.custom_minimum_size.y = 56
	silent.pressed.connect(func() -> void:
		MusicPlayer.select_playlist(0)
		_finish_music_choice()
	)
	chooser_content.add_child(silent)

	var download := Button.new()
	download.text = "Скачать треки игры"
	download.custom_minimum_size.y = 52
	download.pressed.connect(_open_music_library.bind(true, true))
	chooser_content.add_child(download)

	var help := Label.new()
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_override("font", ThemeDB.fallback_font)
	help.add_theme_font_size_override("font_size", 23)
	help.add_theme_constant_override("line_spacing", 4)
	help.text = "Выключить музыку в игре\nМеню → Плейлисты → Без музыки\nИзменить общую громкость\nНастройки → Громкость звука"
	chooser_content.add_child(help)

	var settings := Button.new()
	settings.text = "Настройки"
	settings.custom_minimum_size.y = 52
	settings.pressed.connect(_on_settings_pressed)
	chooser_content.add_child(settings)
	soundtrack.grab_focus()


func _finish_music_choice() -> void:
	MusicPlayer.startup_choice_made = true
	chooser.hide()
	_clear_content()
	$Start.show()
	$Settings.show()
	$Info.show()
	$Start.grab_focus()


func _open_music_library(soundtrack: bool, download := false) -> void:
	var library := MUSIC_LIBRARY_DIALOG.new()
	library.show_soundtrack = soundtrack
	library.playback_started.connect(_finish_music_choice, CONNECT_ONE_SHOT)
	add_child(library)
	library.popup_centered(MUSIC_LIBRARY_DIALOG.LIBRARY_SIZE)
	if download:
		library.download_soundtrack.call_deferred()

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
	var overlay := preload("res://settings.tscn").instantiate()
	if chooser.visible:
		chooser.hide()
		overlay.tree_exited.connect(chooser.show)
	add_child(overlay)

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
