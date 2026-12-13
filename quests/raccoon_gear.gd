extends RefCounted

# Accessories use the native walk-frame pixel grid. Each combat prop is
# rasterized at battle scale so its outline stays crisp.
const CAMERA := """
<g stroke="#100f1c" stroke-linejoin="round" stroke-width="2.5">
<path d="M8 3L4 17L10 22M42 3L46 17L40 22" fill="none" stroke-width="6"/>
<path d="M8 2L4 17L10 22M42 2L46 17L40 22" fill="none" stroke="#bc5833" stroke-width="3.5"/>
<path d="M8 2L5 12M42 2L45 12" stroke="#ffb05b" stroke-width="2"/>
<path d="M7 17V13H14V17M36 17V13H43V17" fill="#ec6c39"/>
<path d="M4 20Q4 16 8 16H16L19 11H31L34 16H42Q46 16 46 20V40Q46 44 42 44H8Q4 44 4 40Z" fill="#8f929d"/>
<path d="M5 22H45V40H5Z" fill="#292638" stroke-width="1.5"/>
<rect x="3" y="22" width="10" height="19" rx="3" fill="#633529"/>
</g>
<path d="M6 19H17L20 13H29L32 19H44" fill="none" stroke="#ffedd0" stroke-width="3"/>
<path d="M6 25V35M9 25V30" stroke="#d27a47" stroke-width="2"/>
<path d="M21 15H29M36 20H42" stroke="#272635" stroke-width="3"/>
<path d="M38 26H42" stroke="#ff6934" stroke-width="3"/>
<circle cx="25" cy="31" r="13" fill="#111021" stroke="#10101b" stroke-width="2"/>
<circle cx="25" cy="30" r="11.5" fill="#635d71" stroke="#ddd3bc" stroke-width="2"/>
<path d="M15 33Q24 47 35 33" stroke="#817b8a" stroke-width="2" fill="none"/>
<circle cx="25" cy="30" r="9.5" fill="#14142a"/>
<circle cx="25" cy="30" r="7" fill="#245492"/>
<path d="M19 30Q23 36 31 27Q33 33 26 37Q19 37 19 30" fill="#4dddeb"/>
<circle cx="25" cy="30" r="4" fill="#231c44"/>
<circle cx="22" cy="27" r="2.6" fill="#f2ffff"/>
<circle cx="29" cy="33" r="1.4" fill="#c6ffff"/>
"""

const CAMERA_SIDE := """
<g stroke="#110f1b" stroke-width="2.5" stroke-linejoin="round">
<path d="M3 2L13 14L21 18" stroke-width="6" fill="none"/>
<path d="M3 2L13 14L21 18" stroke="#ed914d" stroke-width="3" fill="none"/>
<path d="M11 13L16 11V8H24V11H29V34H11Z" fill="#e1d3bb"/>
<rect x="10" y="17" width="18" height="15" rx="2" fill="#343040"/>
<rect x="23" y="15" width="17" height="16" rx="2" fill="#565367"/>
<rect x="29" y="13" width="9" height="20" rx="2" fill="#a9a4a0"/>
<ellipse cx="39" cy="23" rx="5" ry="10" fill="#16366d"/>
</g>
<path d="M13 14H19M30 16H35" stroke="#fff1d9" stroke-width="2"/>
<path d="M13 20H17" stroke="#ff7440" stroke-width="3"/>
<path d="M39 17V26" stroke="#75e8ff" stroke-width="3"/>
<path d="M38 17V20" stroke="white" stroke-width="2"/>
"""

const STRAP := """
<path d="M3 2Q25 12 47 2" stroke="#110f1a" fill="none" stroke-width="7"/>
<path d="M3 2Q25 12 47 2" stroke="#b65c39" fill="none" stroke-width="4"/>
<rect x="17" y="4" width="16" height="7" rx="2" stroke="#130f17" stroke-width="2" fill="#ed934b"/>
<path d="M21 7H29" stroke="#ffe0a2" stroke-width="2"/>
"""

const SHELL := """
<path d="M3 32C6 13 16 3 35 2H45C64 3 74 13 77 32L72 37H8Z" stroke="#140f20" stroke-width="3" fill="#bd431f"/>
<path d="M6 27Q12 4 36 4H46Q65 5 72 24L59 31H18Z" fill="#ff891e"/>
<path d="M10 22Q20 4 37 4H45Q61 5 66 16L53 22L37 19L15 25Z" fill="#ffd245"/>
<path d="M33 4H46L52 22H28Z" fill="#fff1af"/>
<path d="M38 4H42L44 20H36Z" fill="#ffac27"/>
<g fill="#282333" stroke="#6b3122" stroke-width="1.5">
<path d="M24 13L31 8L26 21L19 23Z"/>
<path d="M56 13L49 8L54 21L61 23Z"/>
<path d="M12 21L18 17L14 25L9 26Z"/>
<path d="M68 21L62 17L66 25L71 26Z"/>
</g>
<path d="M20 12L27 8M29 7L32 6" stroke="#fffadf" stroke-width="3"/>
"""
const VISOR := """
<path d="M4 31Q40 15 76 31L71 37Q40 29 9 37Z" stroke="#171421" stroke-width="3" fill="#41394b"/>
<path d="M11 29Q40 19 69 29" stroke="#fff5c3" stroke-width="3" fill="none"/>
<path d="M17 33Q40 28 62 33" stroke="#71687a" stroke-width="2" fill="none"/>
<path d="M7 32L12 31M67 31L72 32" stroke="#fd972e" stroke-width="3"/>
"""
const TAIL_LIGHT := """
<path d="M4 30Q40 40 76 30L71 39Q40 48 9 39Z" stroke="#181320" stroke-width="3" fill="#373547"/>
<path d="M9 29L25 32M55 32L71 29" stroke="#ffefbb" stroke-width="3"/>
<rect x="27" y="28" width="26" height="13" rx="5" fill="#a62630" stroke="#211425" stroke-width="3"/>
<path d="M31 33H49" stroke="#ff6850" stroke-width="5"/>
<path d="M33 32H42" stroke="#ffe0a6" stroke-width="2"/>
"""
const PROFILE := """
<path d="M3 30Q6 10 28 4Q51 -2 68 14L78 25L67 30L12 46L5 41Z" stroke="#130f20" stroke-width="3" stroke-linejoin="round" fill="#c14a20"/>
<path d="M5 30Q8 10 30 5Q58 0 73 23L13 39Z" fill="#ff8d1e"/>
<path d="M10 22Q18 7 39 5Q54 4 65 15L46 13L15 29Z" fill="#ffcc3b"/>
<path d="M33 6L46 5L61 12L69 22L60 23L47 10Z" fill="#ffeeba"/>
<path d="M8 26L26 14L20 23L8 30ZM27 20L40 10L47 11L37 18ZM49 13L58 17L62 22L54 22Z" fill="#242132"/>
<path d="M18 14L27 9M30 8L34 7" fill="none" stroke="#fffae4" stroke-width="3"/>
<path d="M4 37Q29 28 58 21Q73 17 81 24L65 29L13 46H8Z" stroke="#181321" stroke-width="3" fill="#3c354a" stroke-linejoin="round"/>
<path d="M12 37L43 27L62 23" stroke="#ffebae" fill="none" stroke-width="3"/>
<path d="M5 31L12 29" stroke="#ff593c" stroke-width="5"/>
<circle cx="23" cy="37" r="4" fill="#ff9d25" stroke="#221827" stroke-width="2"/>
<path d="M16 33Q11 20 15 11Q18 7 24 11L36 22L30 29Z" fill="#262330" stroke="#100f1a" stroke-width="3"/>
<path d="M19 30Q15 20 19 14Q23 14 31 23L26 26Z" fill="#f3dbe0"/>
<path d="M22 29L21 19L28 25Z" fill="#9d7887"/>
"""

enum { FRONT, RIGHT, LEFT, BACK, REST }

# Top-left anchors for the helmet and camera, relative to each animation cell.
# Chest and head move separately during a stride.
const WALK := [
	[BACK, 37, 4, 52, 65], [BACK, 31, 4, 46, 65],
	[BACK, 32, 2, 47, 63], [BACK, 32, 4, 47, 65],
	[RIGHT, 47, 20, 70, 85], [RIGHT, 47, 21, 70, 84],
	[RIGHT, 47, 20, 70, 85], [RIGHT, 47, 20, 70, 84],
	[LEFT, 14, 21, 30, 85], [LEFT, 14, 21, 30, 84],
	[LEFT, 14, 21, 30, 85], [LEFT, 14, 21, 30, 84],
	[FRONT, 32, 4, 47, 78], [FRONT, 32, 5, 47, 79],
	[FRONT, 32, 4, 47, 78], [FRONT, 32, 5, 47, 79],
]
const COMBAT := [
	[FRONT, 40, 4, 59, 99], [FRONT, 40, 5, 59, 100],
	[FRONT, 40, 4, 59, 99], [RIGHT, 60, 29, 94, 112],
	[RIGHT, 59, 29, 93, 112], [RIGHT, 59, 30, 94, 112],
	[RIGHT, 59, 29, 93, 112], [RIGHT, 60, 30, 94, 112],
	[FRONT, 40, 4, 59, 99], [RIGHT, 59, 30, 94, 112],
	[REST, 3, 80, 84, 132], [REST, 3, 80, 84, 132],
]

static func _prop(helmet: bool, facing: int, walk: bool, tilt: int) -> Image:
	var source: String
	var size: Vector2i
	if helmet:
		match facing:
			RIGHT, LEFT:
				source = PROFILE
				size = Vector2i(84, 49)
			BACK:
				source = SHELL + TAIL_LIGHT
				size = Vector2i(80, 47)
			_:
				source = SHELL + VISOR
				size = Vector2i(80, 40)
	else:
		match facing:
			RIGHT, LEFT, REST:
				source = '<g transform="translate(2 2) scale(0.9) rotate(%d 3 2)">%s</g>' % [tilt, CAMERA_SIDE]
				size = Vector2i(46, 40)
			BACK:
				source = STRAP
				size = Vector2i(50, 14)
			_:
				source = CAMERA
				size = Vector2i(50, 47)
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">%s</svg>' % [size.x, size.y, source]
	var prop := Image.new()
	prop.load_svg_from_string(svg, 1.0 if walk else 1.25)
	if facing in [LEFT, REST]:
		prop.flip_x()
	return prop

static func render(id: String, sheet: String) -> Texture2D:
	var walk := sheet == "walk"
	var base: Texture2D = preload("res://textures/raccoon/tracksuit/walk.png") if walk else preload("res://textures/raccoon/tracksuit/combat.png")
	var image := base.get_image().duplicate() as Image
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var cell := Vector2i(144, 136) if walk else Vector2i(181, 181)
	var poses := WALK if walk else COMBAT
	var helmet := id == "cyclist"
	var props := {}
	for i in poses.size():
		var pose: Array = poses[i]
		var facing: int = pose[0]
		# The camera swings on the shoulder strap as the forepaws alternate.
		var tilt := 0
		if not helmet and facing in [LEFT, RIGHT]:
			tilt = 6 if i % 2 == 0 else -5
		var key := Vector2i(facing, tilt)
		if not props.has(key):
			props[key] = _prop(helmet, facing, walk, tilt)
		var prop: Image = props[key]
		var anchor := Vector2i(pose[1], pose[2]) if helmet else Vector2i(pose[3], pose[4])
		var origin := Vector2i(i % 4, i / 4) * cell
		image.blend_rect(prop, Rect2i(Vector2i.ZERO, prop.get_size()), origin + anchor)
	return ImageTexture.create_from_image(image)
