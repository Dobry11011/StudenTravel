extends AudioStreamPlayer

@export var playlists: Array[AudioStreamPlaylist] = []

func select_playlist(id: int) -> void:
	if id == 0:
		stop()
		stream = null
	elif stream != playlists[id - 1] or not playing:
		stream = playlists[id - 1]
		play()
