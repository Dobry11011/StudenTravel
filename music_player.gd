extends AudioStreamPlayer

signal soundtrack_download_progress(completed: int, total: int)

const PERSONAL_DIR := "user://personal_music"
const SOUNDTRACK_DIR := "user://soundtrack"
const AUDIO_EXTENSIONS := ["mp3", "ogg", "wav"]
const MAX_TRACK_BYTES := 64 * 1024 * 1024
const CATALOG := preload("res://soundtrack_catalog.gd")
const SOUNDTRACK_PLAYLISTS := CATALOG.PLAYLISTS
const MUSIC_FOLDER := "StudenTravel - музыка"
const SOUNDTRACK_ARCHIVE := "StudenTravel-Music.zip"
const INSTALLED_DIR := SOUNDTRACK_DIR + "/tracks"
const DYNASTY_PATH := "res://dynasty.mp3"

@export var playlists: Array[AudioStreamPlaylist] = []
# Map display titles to direct HTTPS audio URLs in playlist order.
@export var soundtrack_downloads: Dictionary[String, String] = {}

var startup_choice_made := false
var current_music_file := ""
var _music_queue := PackedStringArray()
var _queue_index := 0
var _downloading := false
var _music_disabled := false
var _paused_by_aurora := false
var _firefighter_active := false
var _previous_stream: AudioStream
var _previous_file := ""
var _previous_position := 0.0


func _ready() -> void:
	finished.connect(_advance_music_queue)
	GameState.equipment_changed.connect(_update_firefighter_music)
	GameState.raccoon_skin_changed.connect(_update_firefighter_music)


func _notification(what: int) -> void:
	# This player normally keeps playing through in-game menus.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("aurora_phone"):
		if playing and not stream_paused:
			_paused_by_aurora = true
			stream_paused = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and _paused_by_aurora:
		_paused_by_aurora = false
		stream_paused = false


func _update_firefighter_music() -> void:
	var complete := (
		GameState.active_equipment_set() == 1
		and GameState.has_raccoon_companion()
		and GameState.raccoon_skin == "firefighter"
	)
	if _music_disabled or complete == _firefighter_active:
		return
	_firefighter_active = complete
	if complete:
		if current_music_file == DYNASTY_PATH:
			return
		_previous_stream = stream
		_previous_file = current_music_file
		_previous_position = get_playback_position() if playing else 0.0
		current_music_file = DYNASTY_PATH
		stream = load(DYNASTY_PATH)
		play()
	elif _previous_stream != null:
		current_music_file = _previous_file
		stream = _previous_stream
		_previous_stream = null
		play(_previous_position)
	elif current_music_file == DYNASTY_PATH and _music_queue.is_empty():
		stop()
		stream = null
		current_music_file = ""


func select_playlist(id: int) -> void:
	if id < 0 or id > playlists.size():
		return
	_previous_stream = null
	_music_disabled = id == 0
	_firefighter_active = false
	_music_queue.clear()
	current_music_file = ""
	if id == 0:
		stop()
		stream = null
	elif playlists[id - 1] != null and (stream != playlists[id - 1] or not playing):
		stream = playlists[id - 1]
		play()


func personal_tracks() -> PackedStringArray:
	var tracks := PackedStringArray()
	if DirAccess.dir_exists_absolute(PERSONAL_DIR):
		for filename in DirAccess.get_files_at(PERSONAL_DIR):
			if filename.get_extension().to_lower() in AUDIO_EXTENSIONS:
				tracks.append(PERSONAL_DIR.path_join(filename))
	return tracks


func find_soundtrack_archive() -> String:
	var folders := [OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), OS.get_system_dir(OS.SYSTEM_DIR_MUSIC), OS.get_executable_path().get_base_dir()]
	for folder in folders:
		if not folder.is_empty() and FileAccess.file_exists(folder.path_join(SOUNDTRACK_ARCHIVE)):
			return folder.path_join(SOUNDTRACK_ARCHIVE)
	return ""


func source_filename(source: String) -> String:
	return _android_display_name(source) if source.begins_with("content://") else source.get_file()


func import_personal_track(source: String) -> Error:
	return import_audio_file(source, source_filename(source), false)


func import_audio_file(source: String, filename: String, soundtrack: bool) -> Error:
	var extension := filename.get_extension().to_lower()
	if extension not in AUDIO_EXTENSIONS:
		return ERR_FILE_UNRECOGNIZED
	var input_file := FileAccess.open(source, FileAccess.READ)
	if input_file == null:
		return ERR_FILE_CANT_READ
	var length := input_file.get_length()
	if length <= 0:
		return ERR_FILE_CORRUPT
	if length > MAX_TRACK_BYTES:
		return ERR_OUT_OF_MEMORY
	var bytes := input_file.get_buffer(length)
	input_file.close()
	if bytes.size() != length:
		return ERR_FILE_CORRUPT
	return import_track_bytes(filename, bytes, soundtrack)


func import_track_bytes(filename: String, bytes: PackedByteArray, soundtrack: bool) -> Error:
	filename = filename.get_file()
	if bytes.is_empty() or bytes.size() > MAX_TRACK_BYTES:
		return ERR_FILE_CORRUPT
	if not soundtrack:
		return _save_personal_track(filename, bytes)
	var extension := filename.get_extension().to_lower()
	var basename := filename.get_basename().validate_filename()
	for titles in SOUNDTRACK_PLAYLISTS.values():
		for title in titles:
			if _track_basename(title) != basename:
				continue
			if title == CATALOG.DYNASTY:
				return ERR_ALREADY_EXISTS
			var destination := INSTALLED_DIR.path_join(basename + "." + extension)
			if FileAccess.file_exists(destination) and FileAccess.get_file_as_bytes(destination) == bytes:
				return ERR_ALREADY_EXISTS
			if _decode_track(bytes, extension) == null:
				return ERR_FILE_CORRUPT
			return _save_track(destination, bytes)
	return ERR_FILE_UNRECOGNIZED


func _track_basename(title: String) -> String:
	return title.replace("/", "").validate_filename()


func download_personal_track(url: String) -> Error:
	var filename := _url_filename(url).uri_decode().get_file()
	if not url.begins_with("https://") or filename.get_extension().to_lower() not in AUDIO_EXTENSIONS:
		return ERR_INVALID_PARAMETER
	var request := _create_audio_request()
	var bytes := await _fetch_audio(request, url)
	request.queue_free()
	if bytes.is_empty():
		return ERR_CANT_CONNECT
	return _save_personal_track(filename, bytes)


func _save_personal_track(filename: String, bytes: PackedByteArray) -> Error:
	var extension := filename.get_extension().to_lower()
	if _decode_track(bytes, extension) == null:
		return ERR_FILE_CORRUPT
	var basename := filename.get_basename().validate_filename().strip_edges().left(160)
	if basename.is_empty():
		basename = "Трек"
	var destination := PERSONAL_DIR.path_join(basename + "." + extension)
	var copy_number := 2
	while FileAccess.file_exists(destination):
		if FileAccess.get_file_as_bytes(destination) == bytes:
			return OK
		destination = PERSONAL_DIR.path_join("%s (%d).%s" % [basename, copy_number, extension])
		copy_number += 1
	return _save_track(destination, bytes)


func _android_display_name(source: String) -> String:
	if not Engine.has_singleton("AndroidRuntime"):
		return ""
	var runtime = Engine.get_singleton("AndroidRuntime")
	var uri_class = Engine.get_singleton("JavaClassWrapper").wrap("android.net.Uri")
	var resolver = runtime.getApplicationContext().getContentResolver()
	var cursor = resolver.query(uri_class.parse(source), PackedStringArray(["_display_name"]), null, null, null)
	if cursor == null:
		return source.uri_decode().get_file()
	var filename: String = cursor.getString(0) if cursor.moveToFirst() else ""
	cursor.close()
	return filename


func _load_track(path: String) -> AudioStream:
	if path == DYNASTY_PATH:
		return load(DYNASTY_PATH)
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_TRACK_BYTES:
		return null
	return _decode_track(file.get_buffer(file.get_length()), path.get_extension().to_lower())


func play_music_files(tracks: PackedStringArray, start_index := 0) -> bool:
	for offset in tracks.size():
		var index := posmod(start_index + offset, tracks.size())
		var path := tracks[index]
		var audio := _load_track(path)
		if audio == null:
			continue
		_previous_stream = null
		_music_disabled = false
		_music_queue = tracks.duplicate()
		_queue_index = index
		current_music_file = path
		stream = audio
		play()
		return true
	return false


func _advance_music_queue() -> void:
	if _firefighter_active and current_music_file == DYNASTY_PATH:
		play()
		return
	if not _music_queue.is_empty() and not play_music_files(_music_queue, _queue_index + 1):
		select_playlist(0)


func _local_music_files() -> Dictionary[String, String]:
	var folders := PackedStringArray([PERSONAL_DIR])
	for location in [OS.SYSTEM_DIR_MUSIC, OS.SYSTEM_DIR_DOWNLOADS]:
		var directory := OS.get_system_dir(location)
		if not directory.is_empty():
			folders.append(directory.path_join(MUSIC_FOLDER))
	folders.append(INSTALLED_DIR)
	var files: Dictionary[String, String] = {}
	for folder in folders:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for filename in DirAccess.get_files_at(folder):
			if filename.get_extension().to_lower() in AUDIO_EXTENSIONS:
				files[filename.get_basename()] = folder.path_join(filename)
	return files


func soundtrack_tracks(playlist_name := "") -> Dictionary[String, String]:
	var files := _local_music_files()
	var tracks: Dictionary[String, String] = {}
	for genre in SOUNDTRACK_PLAYLISTS:
		if not playlist_name.is_empty() and genre != playlist_name:
			continue
		for title in SOUNDTRACK_PLAYLISTS[genre]:
			var basename := _track_basename(title)
			if title == CATALOG.DYNASTY:
				tracks[title] = DYNASTY_PATH
			elif files.has(basename):
				tracks[title] = files[basename]
	for title in soundtrack_downloads:
		if tracks.has(title) or (not playlist_name.is_empty() and title not in SOUNDTRACK_PLAYLISTS.get(playlist_name, [])):
			continue
		var path := _soundtrack_path(soundtrack_downloads[title])
		if FileAccess.file_exists(path):
			tracks[title] = path
	return tracks


func pending_downloads(available: Dictionary[String, String]) -> PackedStringArray:
	var urls := PackedStringArray()
	for title in soundtrack_downloads:
		if not available.has(title):
			urls.append(soundtrack_downloads[title])
	return urls


func download_soundtrack() -> Error:
	if _downloading:
		return ERR_BUSY
	if soundtrack_downloads.is_empty():
		return OK
	var urls := pending_downloads(soundtrack_tracks())
	if urls.is_empty():
		return OK
	_downloading = true
	var request := _create_audio_request()
	var result := OK
	var completed := 0
	for url in urls:
		soundtrack_download_progress.emit(completed, urls.size())
		result = await _download_track(request, url)
		if result != OK:
			break
		completed += 1
	request.queue_free()
	_downloading = false
	return result


func _download_track(request: HTTPRequest, url: String) -> Error:
	var path := _soundtrack_path(url)
	var extension := path.get_extension()
	if not url.begins_with("https://") or extension not in AUDIO_EXTENSIONS:
		return ERR_INVALID_PARAMETER
	if FileAccess.file_exists(path) and _decode_track(FileAccess.get_file_as_bytes(path), extension) != null:
		return OK
	var bytes := await _fetch_audio(request, url)
	if bytes.is_empty():
		return ERR_CANT_CONNECT
	if _decode_track(bytes, extension) == null:
		return ERR_FILE_CORRUPT
	return _save_track(path, bytes)


func _create_audio_request() -> HTTPRequest:
	var request := HTTPRequest.new()
	request.timeout = 45.0
	request.use_threads = true
	request.body_size_limit = MAX_TRACK_BYTES
	request.max_redirects = 0
	add_child(request)
	return request


func _fetch_audio(request: HTTPRequest, url: String) -> PackedByteArray:
	if request.request(url) != OK:
		return PackedByteArray()
	var response: Array = await request.request_completed
	if response[0] != HTTPRequest.RESULT_SUCCESS or response[1] != HTTPClient.RESPONSE_OK:
		return PackedByteArray()
	return response[3]


func _soundtrack_path(url: String) -> String:
	var extension := _url_filename(url).get_extension().to_lower()
	return SOUNDTRACK_DIR.path_join(url.sha256_text() + "." + extension)


func _url_filename(url: String) -> String:
	return url.get_slice("?", 0).get_slice("#", 0).get_file()


func _decode_track(bytes: PackedByteArray, extension: String) -> AudioStream:
	if bytes.is_empty():
		return null
	match extension:
		"mp3":
			return AudioStreamMP3.load_from_buffer(bytes)
		"ogg":
			return AudioStreamOggVorbis.load_from_buffer(bytes)
		"wav":
			return AudioStreamWAV.load_from_buffer(bytes)
	return null


func _save_track(path: String, bytes: PackedByteArray) -> Error:
	var result := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if result != OK:
		return result
	var temporary := path + ".part"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	if not file.store_buffer(bytes):
		result = file.get_error()
	file.close()
	if result == OK:
		result = DirAccess.rename_absolute(temporary, path)
	if result != OK:
		DirAccess.remove_absolute(temporary)
	return result
