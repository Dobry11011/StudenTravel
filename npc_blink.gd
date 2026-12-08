extends Node2D

# Eye bounds in each 40 x 64 frame of campus_npcs.png.
const CAMPUS_EYES := [
	[Rect2i(15, 28, 4, 4), Rect2i(23, 28, 4, 4)],
	[Rect2i(11, 25, 2, 4)],
	[Rect2i(16, 24, 4, 4), Rect2i(24, 24, 4, 4)],
	[Rect2i(15, 28, 4, 4), Rect2i(23, 28, 4, 4)],
	[Rect2i(16, 26, 2, 3), Rect2i(22, 26, 2, 3)],
	[Rect2i(17, 29, 2, 3), Rect2i(22, 29, 2, 3)],
]
const CAMPUS_SKIN := [
	Color("#433938"), Color("#403436"), Color("#483f40"),
	Color("#433938"), Color("#57362c"), Color("#5a3a2f"),
]

# For faces painted on a background, position this node at the face's origin.
@export var painted_frame := -1
@export var painted_eyes: Array[Rect2i] = []
@export var painted_lid := Color.WHITE

@onready var sprite := get_parent() as Sprite2D
var phase := 0
var remaining := 0.0

func _ready() -> void:
	remaining = randf_range(1.0, 5.0)

func _process(delta: float) -> void:
	remaining -= delta
	if remaining > 0.0:
		return
	phase = (phase + 1) % 4
	match phase:
		0: remaining = randf_range(2.4, 6.0)
		2: remaining = 0.085
		_: remaining = 0.035
	queue_redraw()

func _draw() -> void:
	if phase == 0:
		return
	if not painted_eyes.is_empty():
		for eye in painted_eyes:
			_draw_lid(eye, painted_lid)
		return

	var face := painted_frame
	if face < 0:
		face = int(sprite.region_rect.position.x / 40.0) if sprite.region_enabled else sprite.frame
		var bounds := sprite.get_rect()
		var origin := bounds.position
		if sprite.flip_h:
			origin.x = bounds.end.x
		draw_set_transform(origin, 0.0, Vector2(-1 if sprite.flip_h else 1, 1))
	if face >= CAMPUS_EYES.size():
		return
	for eye: Rect2i in CAMPUS_EYES[face]:
		_draw_lid(eye, CAMPUS_SKIN[face] * sprite.self_modulate)

func _draw_lid(eye: Rect2i, color: Color) -> void:
	var lid := Rect2(eye)
	if phase != 2:
		lid.size.y = ceilf(lid.size.y * 0.5)
	draw_rect(lid, color)
	draw_rect(Rect2(lid.position.x, lid.end.y - 1, lid.size.x, 1), color.darkened(0.52))
