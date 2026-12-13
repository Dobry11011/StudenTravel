extends RefCounted

const MAX_ENTRIES := 2048
const MAX_BYTES := 512 * 1024 * 1024

var reader := ZIPReader.new()


func open(path: String, track_limit: int) -> Error:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	if not _within_limits(file, track_limit):
		return ERR_FILE_CORRUPT
	file.close()
	return reader.open(path)


func _within_limits(file: FileAccess, track_limit: int) -> bool:
	var length := file.get_length()
	if length < 22 or length > MAX_BYTES:
		return false
	var tail_size := mini(length, 22 + 65535)
	file.seek_end(-tail_size)
	var tail := file.get_buffer(tail_size)
	for offset in range(tail.size() - 22, -1, -1):
		if tail.decode_u32(offset) != 0x06054b50 or offset + 22 + tail.decode_u16(offset + 20) != tail.size():
			continue
		var count := tail.decode_u16(offset + 10)
		var start := tail.decode_u32(offset + 16)
		var end := length - tail_size + offset
		if count > MAX_ENTRIES or start + tail.decode_u32(offset + 12) != end:
			return false
		file.seek(start)
		var total := 0
		for entry in count:
			var header := file.get_buffer(46)
			if header.size() != 46 or header.decode_u32(0) != 0x02014b50:
				return false
			var size := header.decode_u32(24)
			total += size
			if size > track_limit or total > MAX_BYTES:
				return false
			var extra := header.decode_u16(28) + header.decode_u16(30) + header.decode_u16(32)
			if file.get_position() + extra > end:
				return false
			file.seek(file.get_position() + extra)
		return file.get_position() == end
	return false
