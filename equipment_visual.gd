extends Node2D
## A paper doll anchored to the torso and grip in the original sprite frames.

enum View { WORLD, PORTRAIT, BATTLE, PETTING }
enum Facing { FRONT, SIDE, BACK }

const ARMOR := preload("res://textures/Player/armor.svg")
const WEAPONS := preload("res://textures/Player/weapons.svg")

# Each battle pose has a chest, grip, torso angle and weapon angle.
# Coordinates refer to a 224 x 192 reference cell, before the board stretches it.
const BATTLE_POSES := [
	[Vector2(114, 110), Vector2(136, 133), 0.0, 0.30],
	[Vector2(116, 111), Vector2(141, 106), 0.04, 0.38],
	[Vector2(113, 118), Vector2(130, 102), 0.08, 0.46],
	[Vector2(118, 125), Vector2(175, 95), 0.17, 1.28],
	[Vector2(112, 123), Vector2(153, 99), 0.12, 1.12],
	[Vector2(99, 112), Vector2(111, 81), 0.50, 0.46],
	[Vector2(111, 139), Vector2(164, 107), 0.33, 0.80],
	[Vector2(108, 126), Vector2(155, 87), 0.24, 1.20],
	[Vector2(116, 119), Vector2(128, 69), 0.28, 0.65],
	[Vector2(120, 133), Vector2(97, 171), 0.67, -0.68],
	[Vector2(140, 151), Vector2(102, 177), 1.08, -1.12],
	[Vector2(129, 165), Vector2(86, 177), 1.52, -1.40],
]

var view: View

func _init(display: View = View.WORLD) -> void:
	view = display
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _ready() -> void:
	var host := get_parent()
	if host is AnimatedSprite2D:
		host.animation_changed.connect(queue_redraw)
		host.frame_changed.connect(queue_redraw)
	elif host is Sprite2D:
		host.frame_changed.connect(queue_redraw)
	elif host is Control:
		host.resized.connect(queue_redraw)
	GameState.equipment_changed.connect(queue_redraw)

func _draw() -> void:
	if GameState.equipped.is_empty():
		return
	match view:
		View.WORLD:
			var host := get_parent() as AnimatedSprite2D
			_world_pose(host.animation, host.frame, host.flip_h, Vector2.ZERO, Vector2.ONE)
		View.PORTRAIT:
			var portrait := get_parent() as TextureRect
			var fit := portrait.size / portrait.texture.get_size()
			_world_pose(&"idle_down", 0, false, portrait.size / 2, Vector2.ONE * minf(fit.x, fit.y))
		View.BATTLE:
			var sprite := get_parent() as Sprite2D
			var pose: Array = BATTLE_POSES[sprite.frame]
			var cell_scale := sprite.get_rect().size / Vector2(224, 192)
			_draw_gear(Vector2.ZERO, cell_scale, sprite.flip_h, Facing.FRONT,
				pose[0] - Vector2(112, 96), pose[1] - Vector2(112, 96),
				Vector2(0.94, 1.13), pose[2], pose[3])
		View.PETTING:
			var pair := get_parent() as Sprite2D
			var standing := pair.frame == 0
			var chest := Vector2(41, 79) if standing else Vector2(42, 87)
			var grip := Vector2(39, 87) if standing else Vector2(47, 94)
			_draw_gear(Vector2.ZERO, Vector2.ONE, pair.flip_h, Facing.SIDE,
				chest - Vector2(64, 64), grip - Vector2(64, 64), Vector2(0.60, 0.60),
				0.24, -0.65)

func _world_pose(animation: StringName, frame: int, flipped: bool, origin: Vector2, fit: Vector2) -> void:
	var facing := Facing.FRONT
	var chest := Vector2(37, 84)
	var hand := Vector2(60, 102)
	var angle := 0.40
	var step := mini(frame, 8 - frame)
	if animation.ends_with("side"):
		facing = Facing.SIDE
		chest = Vector2(39, 86)
		hand = Vector2(31, 108)
		angle = -0.56
		if animation == &"walk_side":
			hand.x = [51, 25, 30, 34, 36][step]
			hand.y = [101, 107, 107, 108, 108][step]
	elif animation.ends_with("up"):
		facing = Facing.BACK
		hand = Vector2(11, 99)
		angle = -0.44
	if animation == &"walk_down":
		hand.x = [62, 59, 60, 61, 58][step]
		hand.y = [103, 103, 106, 104, 104][step]
	if animation.begins_with("walk"):
		chest.y += [2, 1, 0, 1, 2][step]
	_draw_gear(origin, fit, flipped, facing, chest - Vector2(36, 72),
		hand - Vector2(36, 72), Vector2.ONE, 0.0, angle)

func _draw_gear(origin: Vector2, fit: Vector2, flipped: bool, facing: Facing,
		chest: Vector2, hand: Vector2, gear_scale: Vector2, torso_angle: float, weapon_angle: float) -> void:
	var mirror := Vector2(-1, 1) if flipped else Vector2.ONE
	var layout := Transform2D(0.0, fit * mirror, 0.0, origin)
	var armor := GameState.equipped_item("armor")
	if not armor.is_empty():
		draw_set_transform_matrix(layout * Transform2D(torso_angle, gear_scale, 0.0, chest))
		draw_texture_rect_region(ARMOR, Rect2(-18, -19, 36, 38),
			Rect2(facing * 36, int(armor.style) * 38, 36, 38), armor.color)
	var weapon := GameState.equipped_item("weapon")
	if not weapon.is_empty():
		draw_set_transform_matrix(layout * Transform2D(weapon_angle, gear_scale, 0.0, hand))
		draw_texture_rect_region(WEAPONS, Rect2(-12, -46, 24, 52),
			Rect2(int(weapon.sprite) * 24, 0, 24, 52))
