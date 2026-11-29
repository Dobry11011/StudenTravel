extends Control
## A shot stores the lens and animation time. The board redraws the exact same composition.
const GARDEN := preload("res://textures/level 4/public garden.jpg")
const DANCERS := preload("res://textures/campus_npcs.png")
const RACCOON := preload("res://textures/raccoon/walk.png")
const STAGE := Vector2(640, 192)
const RACCOON_X := 490.0

var center := 0.5
var zoom := 1.0
var beat := 0.0
var live := false

static func framed(shot: Dictionary, x: float, margin := 0.0) -> bool:
	var width := STAGE.x / float(shot.zoom)
	var left := (STAGE.x - width) * float(shot.center)
	return x >= left + margin and x <= left + width - margin

static func caption(shot: Dictionary) -> String:
	if framed(shot, RACCOON_X, 15):
		if framed(shot, 242, 15):
			return "Буфет под наблюдением"
		return "Ответственный за питание"
	if framed(shot, 200, 12) or framed(shot, 276, 12):
		return "Работа с первокурсниками"
	return "Зелёный кампус"

func set_shot(shot: Dictionary) -> void:
	center = shot.center
	zoom = shot.zoom
	beat = shot.beat
	queue_redraw()

func snapshot() -> Dictionary:
	return {"center": center, "zoom": zoom, "beat": beat}

func _process(delta: float) -> void:
	if live:
		beat = fposmod(beat + delta, 4.0)
		queue_redraw()

func _draw() -> void:
	var ratio := size / STAGE * zoom
	var left := (STAGE.x - STAGE.x / zoom) * center
	var top := (STAGE.y - STAGE.y / zoom) * lerpf(0.36, 0.66, center)
	draw_set_transform(-Vector2(left, top) * ratio, 0, ratio)
	draw_texture_rect_region(GARDEN, Rect2(Vector2.ZERO, STAGE), Rect2(185, 93, 810, 243))
	for i in 2:
		var pulse := sin(beat * TAU + i * 0.65)
		var feet := Vector2(200 + i * 76 + pulse * 9, 152 - maxf(0, pulse) * 9)
		draw_set_transform((feet - Vector2(left, top)) * ratio, pulse * 0.10, ratio)
		draw_texture_rect_region(DANCERS, Rect2(-30, -92, 60, 96), Rect2(i * 40, 0, 40, 64), Color(1.24, 1.15, 1.06))
	draw_set_transform(-Vector2(left, top) * ratio, 0, ratio)
	# Backpack, loop and zipper, drawn in the same pixel scale as the props.
	draw_rect(Rect2(437, 102, 14, 9), Color("#382d38"), false, 4)
	draw_rect(Rect2(425, 108, 35, 39), Color("#392f38"))
	draw_rect(Rect2(428, 111, 29, 33), Color("#ab603c"))
	draw_rect(Rect2(431, 127, 23, 11), Color("#713f36"))
	draw_line(Vector2(430, 118), Vector2(454, 118), Color("#e8b877"), 2)
	draw_rect(Rect2(420, 117, 6, 23), Color("#4b3833"), false, 2)
	draw_rect(Rect2(449, 118, 2, 5), Color("#edc373"))
	var portrait := framed(snapshot(), RACCOON_X, 15) and not framed(snapshot(), 276)
	var progress := (1 - cos(beat * TAU / 4.0)) / 2
	if portrait:
		progress = 1
	var paw := Vector2(RACCOON_X - 25 * (1 - progress), 143)
	var row := 3 if portrait else 2
	var frame := 0 if portrait else int(beat * 4) % 4
	draw_texture_rect_region(RACCOON, Rect2(paw - Vector2(37, 62), Vector2(74, 70)), Rect2(frame * 144, row * 136, 144, 136))
	var bun := Vector2(453 + progress * 25, 118 + progress * 11)
	draw_rect(Rect2(bun, Vector2(19, 8)), Color("#92522f"))
	draw_rect(Rect2(bun + Vector2(1, 1), Vector2(17, 5)), Color("#df9a55"))
	draw_rect(Rect2(bun + Vector2(3,-2), Vector2(13, 7)), Color("#edbb71"))
	draw_line(bun + Vector2(6,-1), bun + Vector2(4,3), Color("#fff1b2"), 2)
	draw_line(bun + Vector2(12,-1), bun + Vector2(10,3), Color("#fff1b2"), 2)
