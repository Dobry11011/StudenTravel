extends Area2D


const OBSTACLE_TINT := Color(0.76, 0.76, 0.76, 1.0)
const OBSTACLE_TEXTURES: Array[Texture2D] = [
	preload("res://textures/BattleArena/obstacles/striped_barrier.png"),
	preload("res://textures/BattleArena/obstacles/sandbags.png"),
	preload("res://textures/BattleArena/obstacles/concrete_block.png"),
	preload("res://textures/BattleArena/obstacles/crate.png"),
]

@export var grid_position := Vector2i.ZERO
@onready var tile: Polygon2D = $Tile
@onready var hitbox: CollisionShape2D = $CollisionShape2D

var normal_color := Color(1.0, 1.0, 1.0, 0.0)
var highlighted_color := Color(0.25, 0.75, 1.0, 0.35)

var obstacle := false:
	set(value):
		obstacle = value
		queue_redraw()
var entry := false

func _ready() -> void:
	$TouchScreenButton.hide()
	input_pickable = false
	# The arena hit-tests this rectangle in canvas space.
	hitbox.disabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tile.show_behind_parent = true
	tile.color = normal_color

func set_highlighted(value: bool) -> void:
	if obstacle or entry:
		tile.color = normal_color
	else:
		tile.color = highlighted_color if value else normal_color
	tile.visible = tile.color.a > 0.0

func _draw() -> void:
	if obstacle:
		var sprite := OBSTACLE_TEXTURES[hash(grid_position) % OBSTACLE_TEXTURES.size()]
		draw_texture(sprite, (-sprite.get_size() * 0.5).round(), OBSTACLE_TINT)
