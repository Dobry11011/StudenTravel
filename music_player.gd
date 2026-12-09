extends AudioStreamPlayer

signal soundtrack_download_progress(completed: int, total: int)

const PERSONAL_DIR := "user://personal_music"
const SOUNDTRACK_DIR := "user://soundtrack"
const AUDIO_EXTENSIONS := ["mp3", "ogg", "wav"]
const MAX_TRACK_BYTES := 64 * 1024 * 1024
const SOUNDTRACK_PLAYLISTS := preload("res://soundtrack_catalog.gd").PLAYLISTS

@export var playlists: Array[AudioStreamPlaylist] = []
# Map display titles to direct HTTPS audio URLs in playlist order.
@export var soundtrack_downloads: Dictionary[String, String] = {}

var current_music_file := ""
var _music_queue := PackedStringArray()
var _queue_index := 0
var _downloading := false


func _ready() -> void:
	finished.connect(_advance_music_queue)


func select_playlist(id: int) -> void:
	if id < 0 or id > playlists.size():
		return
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


func import_personal_track(source: String) -> Error:
	var filename := source.get_file()
	if source.begins_with("content://"):
		filename = _android_display_name(source)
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
	return _save_personal_track(filename, bytes)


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


func play_music_files(tracks: PackedStringArray, start_index := 0) -> bool:
	for offset in tracks.size():
		var index := posmod(start_index + offset, tracks.size())
		var path := tracks[index]
		var audio := _decode_track(FileAccess.get_file_as_bytes(path), path.get_extension())
		if audio == null:
			continue
		_music_queue = tracks.duplicate()
		_queue_index = index
		current_music_file = path
		stream = audio
		play()
		return true
	return false


func _advance_music_queue() -> void:
	if not _music_queue.is_empty() and not play_music_files(_music_queue, _queue_index + 1):
		select_playlist(0)


func soundtrack_tracks(playlist_name := "") -> Dictionary[String, String]:
	var tracks: Dictionary[String, String] = {}
	var titles: Array = soundtrack_downloads.keys() if playlist_name.is_empty() else SOUNDTRACK_PLAYLISTS.get(playlist_name, [])
	for title in titles:
		if not soundtrack_downloads.has(title):
			continue
		var path := _soundtrack_path(soundtrack_downloads[title])
		if FileAccess.file_exists(path):
			tracks[title] = path
	return tracks


func download_soundtrack() -> Error:
	if _downloading:
		return ERR_BUSY
	if soundtrack_downloads.is_empty():
		return ERR_DOES_NOT_EXIST
	_downloading = true
	var request := _create_audio_request()
	var result := OK
	var completed := 0
	for url in soundtrack_downloads.values():
		soundtrack_download_progress.emit(completed, soundtrack_downloads.size())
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
