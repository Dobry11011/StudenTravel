extends AcceptDialog

signal playback_started

const LIBRARY_SIZE := Vector2i(900, 480)
const MUSIC_ARCHIVE := preload("res://music_archive.gd")

var show_soundtrack := false
var soundtrack_playlist := ""

var _files := PackedStringArray()
var _tracks := ItemList.new()
var _status := Label.new()
var _play_button := Button.new()
var _picker: FileDialog
var _buttons := HBoxContainer.new()
var _importing := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	min_size = LIBRARY_SIZE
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
	_tracks.add_theme_font_override("font", ThemeDB.fallback_font)
	_tracks.add_theme_font_size_override("font_size", 21)
	_tracks.add_theme_constant_override("v_separation", 14)
	_tracks.item_activated.connect(_play_track)
	content.add_child(_tracks)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 700
	_status.add_theme_font_override("font", ThemeDB.fallback_font)
	_status.add_theme_font_size_override("font_size", 20)
	content.add_child(_status)

	_buttons.add_theme_constant_override("separation", 10)
	_buttons.custom_minimum_size.y = 48
	content.add_child(_buttons)
	if show_soundtrack and soundtrack_playlist.is_empty():
		_add_button("Скачать треки игры", download_soundtrack)
		_add_button("Выбрать файлы", _open_picker)
	elif not show_soundtrack:
		_add_button("Добавить файлы", _open_picker)
		_add_button("Добавить по ссылке", _open_link_dialog)
	_play_button.text = "Включить"
	_play_button.pressed.connect(_play_selected)
	_buttons.add_child(_play_button)
	_refresh_tracks()
	if show_soundtrack and soundtrack_playlist.is_empty():
		_status.text = "Для загрузки выберите StudenTravel-Music.zip или файлы треков игры."
	elif not show_soundtrack:
		_status.text = "Добавьте MP3, OGG Vorbis, WAV или ZIP с музыкой."


func _add_button(caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	_buttons.add_child(button)


func _set_importing(active: bool) -> void:
	_importing = active
	for button in _buttons.get_children():
		button.disabled = active
	if not active:
		_refresh_tracks()


func download_soundtrack() -> void:
	if _importing:
		return
	var archive := MusicPlayer.find_soundtrack_archive()
	if not archive.is_empty():
		await _import_tracks(PackedStringArray([archive]))
		return
	if MusicPlayer.pending_downloads(MusicPlayer.soundtrack_tracks()).is_empty():
		_open_picker()
		return
	_set_importing(true)
	MusicPlayer.soundtrack_download_progress.connect(_show_progress)
	var result := await MusicPlayer.download_soundtrack()
	MusicPlayer.soundtrack_download_progress.disconnect(_show_progress)
	_set_importing(false)
	_status.text = "Загрузка завершена." if result == OK else "Часть треков не загрузилась. Попробуйте ещё раз."


func _show_progress(completed: int, total: int) -> void:
	_status.text = "Загрузка… %d из %d" % [completed, total]


func _refresh_tracks() -> void:
	_tracks.clear()
	_files.clear()
	if show_soundtrack:
		var soundtrack: Dictionary[String, String] = MusicPlayer.soundtrack_tracks(soundtrack_playlist)
		for track_title in soundtrack:
			_add_track(track_title, soundtrack[track_title])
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
	_tracks.set_item_metadata(row, _files.size())
	_files.append(path)


func _open_picker() -> void:
	if _picker == null:
		_picker = FileDialog.new()
		_picker.access = FileDialog.ACCESS_FILESYSTEM
		_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILES
		_picker.mode_overrides_title = false
		_picker.title = "Выберите архив или аудиофайлы"
		_picker.use_native_dialog = true
		_picker.min_size = Vector2i(820, 460)
		var directories := [OS.SYSTEM_DIR_MUSIC, OS.SYSTEM_DIR_DOWNLOADS]
		if show_soundtrack:
			directories.reverse()
		for directory in directories:
			var path := OS.get_system_dir(directory)
			if not path.is_empty() and DirAccess.dir_exists_absolute(path):
				_picker.current_dir = path
				break
		_picker.add_filter("*.zip", "ZIP", "application/zip")
		_picker.add_filter("*.mp3", "MP3", "audio/mpeg")
		_picker.add_filter("*.ogg", "OGG Vorbis", "audio/ogg")
		_picker.add_filter("*.wav", "WAV", "audio/wav")
		_picker.files_selected.connect(_import_tracks)
		add_child(_picker)
	_picker.popup_centered(_picker.min_size)


func _import_tracks(paths: PackedStringArray) -> void:
	if _importing:
		return
	_set_importing(true)
	var processed := 0
	var failed := 0
	for index in paths.size():
		var path := paths[index]
		var filename := MusicPlayer.source_filename(path)
		_show_progress(index + 1, paths.size())
		await get_tree().process_frame
		if filename.get_extension().to_lower() != "zip":
			var result := MusicPlayer.import_audio_file(path, filename, show_soundtrack)
			if result in [OK, ERR_ALREADY_EXISTS]:
				processed += 1
			else:
				failed += 1
			continue
		var archive := MUSIC_ARCHIVE.new()
		if archive.open(path, MusicPlayer.MAX_TRACK_BYTES) != OK:
			failed += 1
			continue
		var entries := archive.reader.get_files()
		for position in entries.size():
			var entry := entries[position]
			if entry.get_extension().to_lower() not in MusicPlayer.AUDIO_EXTENSIONS or entry.get_file().begins_with("._"):
				continue
			_show_progress(position + 1, entries.size())
			await get_tree().process_frame
			var result := MusicPlayer.import_track_bytes(entry.get_file(), archive.reader.read_file(entry), show_soundtrack)
			if result in [OK, ERR_ALREADY_EXISTS]:
				processed += 1
			else:
				failed += 1
		archive.reader.close()
	_set_importing(false)
	_status.text = "Треков в плейлисте: %d" % _files.size()
	if processed == 0:
		_status.text = "Проверьте файлы. Лимит на трек — 64 МБ, на ZIP с распакованной музыкой — 512 МБ."
		if show_soundtrack:
			_status.text = "Проверьте архив StudenTravel-Music.zip. Свои треки добавляйте в «Моя музыка»."
	elif failed > 0:
		_status.text += " Пропущено: %d" % failed


func _open_link_dialog() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.min_size = Vector2i(700, 240)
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
	message.custom_minimum_size.x = 620
	message.text = "Вставьте прямую HTTPS-ссылку на MP3, OGG Vorbis или WAV."
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(message)
	dialog.confirmed.connect(_download_link.bind(dialog, address, message))
	add_child(dialog)
	dialog.register_text_enter(address)
	dialog.popup_centered(dialog.min_size)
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
	if _importing or _tracks.is_item_disabled(row):
		return
	var index: int = _tracks.get_item_metadata(row)
	if MusicPlayer.play_music_files(_files, index):
		hide()
		playback_started.emit()
		queue_free()
	else:
		_status.text = "Не удалось воспроизвести файлы из этого плейлиста."
