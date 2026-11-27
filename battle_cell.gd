extends Area2D


const ROADBLOCK_TEXTURE := preload("res://textures/BattleArena/roadblock.svg")

@export var grid_position := Vector2i.ZERO
@onready var tile: Polygon2D = $Tile
@onready var hitbox: CollisionShape2D = $CollisionShape2D

var normal_color := Color(1.0, 1.0, 1.0, 0.0)
var highlighted_color := Color(0.25, 0.75, 1.0, 0.35)

var obstacle := false:
	set(value):
		obstacle = value
		queue_redraw()
var entry := false:
	set(value):
		entry = value
		queue_redraw()

func _ready() -> void:
	$TouchScreenButton.hide()
	input_pickable = false
	# The arena hit-tests this rectangle in canvas space.
	hitbox.disabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tile.show_behind_parent = true
	tile.color = normal_color

func set_highlighted(value: bool) -> void:
	if obstacle:
		tile.color = normal_color
	elif entry:
		tile.color = Color("#d796303f")
	else:
		tile.color = highlighted_color if value else normal_color
	tile.visible = tile.color.a > 0.0

func _draw() -> void:
	if obstacle:
		draw_texture(ROADBLOCK_TEXTURE, -ROADBLOCK_TEXTURE.get_size() * 0.5)
	elif entry:
		draw_rect(Rect2(-27, -26, 54, 52), Color("#e8aa4b"), false, 2)
		var direction := 1 if grid_position.x == 0 else -1
		for x in [-7, 5]:
			draw_polyline(PackedVector2Array([
				Vector2(x, -9), Vector2(x + direction * 7, 0), Vector2(x, 9)
			]), Color("#ffd382"), 3)
