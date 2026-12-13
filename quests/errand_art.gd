extends RefCounted

const SHAPES := {
	"wheel": '<circle cx="48" cy="48" r="44" fill="#192233" stroke="#ffd361" stroke-width="5"/><circle cx="48" cy="48" r="33" fill="#374b62" stroke="#fff1d2" stroke-width="3"/><path d="M48 15V81M15 48H81M25 25L71 71M25 71L71 25" stroke="#e1eced" stroke-width="3"/><circle cx="48" cy="48" r="8" fill="#ffaa37"/>',
	"bike": '<g fill="none" stroke="#6de6d1" stroke-width="5"><circle cx="21" cy="64" r="18"/><circle cx="75" cy="64" r="18"/></g><path d="M21 64L34 36H66L45 64H21M45 64L30 26M75 64L60 18H74M20 26H38" stroke="#ffbf51" stroke-width="6" fill="none"/>',
	"pump": '<path d="M22 84V63Q22 50 44 58V79" stroke="#152439" stroke-width="10" fill="none"/><path d="M48 14V45" stroke="#d4e4ff" stroke-width="9"/><path d="M30 12H66M30 85H66" stroke="#182137" stroke-width="12"/><rect x="39" y="34" width="18" height="46" fill="#ffb135"/><rect x="41" y="35" width="4" height="41" fill="#fff1c1"/>',
	"poster": '<rect x="11" y="4" width="74" height="88" fill="#fff3cf" stroke="#372f46" stroke-width="5"/><path d="M20 20H76" stroke="#ac3442" stroke-width="10"/><path d="M20 33H76M49 44H76M49 55H76M20 68H76M20 78H76" stroke="#3b4550" stroke-width="5"/><rect x="20" y="40" width="23" height="20" fill="#357284"/>',
	"bell": '<path d="M16 60V49A32 32 0 0 1 80 49V60Z" fill="#ffc650" stroke="#503528" stroke-width="5"/><path d="M11 65H85M40 77H56M74 38L87 25" stroke="#bce9ee" stroke-width="8"/><path d="M26 44Q28 29 44 28" stroke="white" fill="none" stroke-width="6"/>',
}

static var cache := {}

static func symbol(key: String) -> Texture2D:
	if not cache.has(key):
		var im := Image.new()
		im.load_svg_from_string('<svg width="96" height="96" xmlns="http://www.w3.org/2000/svg">' + SHAPES[key] + '</svg>')
		cache[key] = ImageTexture.create_from_image(im)
	return cache[key]

static func costume(id: String, sheet: String) -> Texture2D:
	var key := id + sheet
	if cache.has(key): return cache[key]
	cache[key] = preload("res://quests/raccoon_gear.gd").render(id, sheet)
	return cache[key]

static func pet_icon(id: String) -> Texture2D:
	var icon := AtlasTexture.new()
	icon.atlas = costume(id, "walk")
	icon.region = Rect2(0, 408, 144, 136)
	return icon

static func uniform(index: int, icon: bool) -> Texture2D:
	var key := str(index) + str(icon)
	if cache.has(key): return cache[key]
	var atlas := preload("res://textures/Player/campus_equipment.png").get_image() if icon else preload("res://textures/Player/outfit_fabric.png").get_image()
	atlas = atlas.duplicate() as Image
	if atlas.is_compressed(): atlas.decompress()
	atlas.convert(Image.FORMAT_RGBA8)
	var w := 96 if icon else 64
	var tile := atlas.get_region(Rect2i((7 if index == 10 else 4) * w, 0, w, 96 if icon else 192))
	for y in tile.get_height():
		for x in w:
			var c := tile.get_pixel(x, y)
			if c.a == 0: continue
			var band := float(y % w) / w
			var ink := Color("#ecad37") if index == 10 else Color("#38899e")
			if band > 0.35 and band < 0.43:
				ink = Color("#fff9d6") if index == 10 else Color("#ff803c")
			var shade := ink * clampf(c.v * 2.7, 0.0, 1.0)
			shade.a = c.a
			tile.set_pixel(x, y, shade)
	if not icon:
		atlas.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), Vector2i(576, 0))
	cache[key] = ImageTexture.create_from_image(tile if icon else atlas)
	return cache[key]

