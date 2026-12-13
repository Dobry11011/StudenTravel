extends RefCounted

# Keep the existing animation masks and shading, with a matching neon palette
# for the inventory icon and the fabric sampled by the outfit shader.
static var _jacket: Texture2D
static var _fabric: Texture2D
static var _disco: Dictionary = {}

static func _pixels(texture: Texture2D) -> Image:
	var pixels := texture.get_image().duplicate() as Image
	if pixels.is_compressed():
		pixels.decompress()
	pixels.convert(Image.FORMAT_RGBA8)
	return pixels

static func _stripe(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a == 0:
				continue
			var band := float(y % image.get_width()) / image.get_width()
			var hue := Color("#803af1")
			if band > 0.31 and band < 0.43:
				hue = Color("#21e5db")
			elif band > 0.46 and band < 0.54:
				hue = Color("#ff599e")
			var ink := hue * clampf(c.v * 4.3, 0.0, 1.0)
			ink = ink.lerp(Color.WHITE, smoothstep(0.35, 0.96, c.v))
			ink.a = c.a
			image.set_pixel(x, y, ink)

static func jacket() -> Texture2D:
	if _jacket == null:
		var tile := _pixels(preload("res://textures/Player/campus_equipment.png")).get_region(Rect2i(96, 0, 96, 96))
		_stripe(tile)
		_jacket = ImageTexture.create_from_image(tile)
	return _jacket

static func fabric() -> Texture2D:
	if _fabric == null:
		var atlas := _pixels(preload("res://textures/Player/outfit_fabric.png"))
		var strip := atlas.get_region(Rect2i(64, 0, 64, 192))
		_stripe(strip)
		atlas.blit_rect(strip, Rect2i(0, 0, 64, 192), Vector2i(576, 0))
		_fabric = ImageTexture.create_from_image(atlas)
	return _fabric

static func disco(source: Texture2D) -> Texture2D:
	if not _disco.has(source):
		var image := _pixels(source)
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a > 0:
					var hue := lerpf(0.51, 0.94, smoothstep(0.12, 0.65, c.v))
					image.set_pixel(x, y, Color.from_hsv(hue, 0.87 * (1.0 - smoothstep(0.65, 1.0, c.v)), minf(c.v * 1.48, 1.0), c.a))
		_disco[source] = ImageTexture.create_from_image(image)
	return _disco[source]

static func disco_portrait() -> Texture2D:
	var portrait := AtlasTexture.new()
	portrait.atlas = disco(preload("res://textures/raccoon/tracksuit/walk.png"))
	portrait.region = Rect2(0, 408, 144, 136)
	return portrait

static func notebook() -> Texture2D:
	var page := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	page.fill_rect(Rect2i(4, 2, 24, 28), Color("#483688"))
	page.fill_rect(Rect2i(5, 3, 22, 25), Color("#b498ff"))
	page.fill_rect(Rect2i(9, 6, 15, 18), Color("#fff5db"))
	for y in range(9, 23, 4):
		page.fill_rect(Rect2i(11, y, 10, 1), Color("#6777a0"))
	for y in range(5, 27, 4):
		page.fill_rect(Rect2i(3, y, 4, 2), Color("#ffca66"))
	for i in 7:
		page.fill_rect(Rect2i(17 + i, 19 - absi(i - 2), 2, 2), Color("#e34370"))
	return ImageTexture.create_from_image(page)
