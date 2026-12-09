extends AcceptDialog

signal playback_started

var show_soundtrack := false
var soundtrack_playlist := ""
var play_button_text := "Включить"

var _files := PackedStringArray()
var _tracks := ItemList.new()
var _status := Label.new()
var _play_button := Button.new()
var _picker: FileDialog


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	title = "Музыка игры" if show_soundtrack else "Моя музыка"
	if not soundtrack_playlist.is_empty():
		title = soundtrack_playlist
	ok_button_text = "Закрыть"
	confirmed.connect(queue_free)
	canceled.connect(queue_free)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	add_child(content)
	_tracks.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tracks.custom_minimum_size.y = 96
	_tracks.item_activated.connect(_play_track)
	content.add_child(_tracks)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_status)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	content.add_child(buttons)
	if not show_soundtrack:
		var add_files := Button.new()
		add_files.text = "Добавить файлы"
		add_files.pressed.connect(_open_picker)
		buttons.add_child(add_files)
		var add_link := Button.new()
		add_link.text = "Добавить по ссылке"
		add_link.pressed.connect(_open_link_dialog)
		buttons.add_child(add_link)
	_play_button.text = play_button_text
	_play_button.pressed.connect(_play_selected)
	buttons.add_child(_play_button)
	_refresh_tracks()
	if _files.is_empty():
		if show_soundtrack:
			_status.text = "Треки этого плейлиста пока недоступны на устройстве."
		else:
			_status.text = "Выберите файлы MP3, OGG Vorbis или WAV с устройства."


func _refresh_tracks() -> void:
	_tracks.clear()
	_files.clear()
	if show_soundtrack:
		var soundtrack: Dictionary[String, String] = MusicPlayer.soundtrack_tracks(soundtrack_playlist)
		var titles: Array = MusicPlayer.SOUNDTRACK_PLAYLISTS.get(soundtrack_playlist, soundtrack.keys())
		for track_title in titles:
			_add_track(track_title, soundtrack.get(track_title, ""))
	else:
		for path in MusicPlayer.personal_tracks():
			_add_track(path.get_file().get_basename(), path)
	_play_button.disabled = _files.is_empty()
	if not _files.is_empty():
		var preferred_index := maxi(0, _files.find(MusicPlayer.current_music_file))
		for row in _tracks.item_count:
			if _tracks.get_item_metadata(row) == preferred_index:
				_tracks.select(row)
				break


func _add_track(track_title: String, path: String) -> void:
	var row := _tracks.add_item(track_title)
	if path.is_empty():
		_tracks.set_item_disabled(row, true)
		return
	_tracks.set_item_metadata(row, _files.size())
	_files.append(path)


func _open_picker() -> void:
	if _picker == null:
		_picker = FileDialog.new()
		_picker.access = FileDialog.ACCESS_FILESYSTEM
		_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILES
		_picker.mode_overrides_title = false
		_picker.title = "Выберите аудиофайлы"
		_picker.use_native_dialog = true
		for directory in [OS.SYSTEM_DIR_MUSIC, OS.SYSTEM_DIR_DOWNLOADS]:
			var path := OS.get_system_dir(directory)
			if not path.is_empty() and DirAccess.dir_exists_absolute(path):
				_picker.current_dir = path
				break
		_picker.add_filter("*.mp3", "MP3", "audio/mpeg")
		_picker.add_filter("*.ogg", "OGG Vorbis", "audio/ogg")
		_picker.add_filter("*.wav", "WAV", "audio/wav")
		_picker.files_selected.connect(_import_tracks)
		add_child(_picker)
	_picker.popup_centered_clamped(Vector2i(760, 500))


func _import_tracks(paths: PackedStringArray) -> void:
	var failed := 0
	for path in paths:
		if MusicPlayer.import_personal_track(path) != OK:
			failed += 1
	_refresh_tracks()
	_status.text = ""
	if failed > 0:
		_status.text = "Не удалось добавить файлов: %d. Поддерживаются MP3, OGG Vorbis и WAV до 64 МБ." % failed


func _open_link_dialog() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Добавить музыку по ссылке"
	dialog.ok_button_text = "Скачать"
	dialog.cancel_button_text = "Отмена"
	dialog.dialog_hide_on_ok = false
	dialog.canceled.connect(dialog.queue_free)
	var content := VBoxContainer.new()
	dialog.add_child(content)
	var address := LineEdit.new()
	address.placeholder_text = "https://…"
	content.add_child(address)
	var message := Label.new()
	message.text = "Вставьте прямую HTTPS-ссылку на MP3, OGG Vorbis или WAV."
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(message)
	dialog.confirmed.connect(_download_link.bind(dialog, address, message))
	add_child(dialog)
	dialog.register_text_enter(address)
	dialog.popup_centered_clamped(Vector2i(610, 190))
	address.grab_focus()


func _download_link(dialog: ConfirmationDialog, address: LineEdit, message: Label) -> void:
	if not address.editable:
		return
	address.editable = false
	dialog.get_ok_button().disabled = true
	dialog.cancel_button_text = "Закрыть"
	message.text = "Скачивание…"
	var result: Error = await MusicPlayer.download_personal_track(address.text.strip_edges())
	if result == OK:
		_refresh_tracks()
		_status.text = "Трек добавлен."
	if not is_instance_valid(dialog) or dialog.is_queued_for_deletion():
		return
	if result == OK:
		dialog.hide()
		dialog.queue_free()
		return
	message.text = "Не удалось скачать файл. Проверьте ссылку и размер файла (до 64 МБ)."
	if result == ERR_INVALID_PARAMETER:
		message.text = "Нужна прямая HTTPS-ссылка на MP3, OGG Vorbis или WAV."
	dialog.get_ok_button().disabled = false
	dialog.cancel_button_text = "Отмена"
	address.editable = true


func _play_selected() -> void:
	var selection := _tracks.get_selected_items()
	if not selection.is_empty():
		_play_track(selection[0])


func _play_track(row: int) -> void:
	if _tracks.is_item_disabled(row):
		return
	var index: int = _tracks.get_item_metadata(row)
	if MusicPlayer.play_music_files(_files, index):
		hide()
		playback_started.emit()
		queue_free()
	else:
		_status.text = "Не удалось воспроизвести файлы из этого плейлиста."
