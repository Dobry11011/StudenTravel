extends Node2D
## Replaces the hero's clothing on the base sprite and draws held gear at the grip.

enum View { WORLD, PORTRAIT, BATTLE, PETTING }

const SHEET := preload("res://textures/Player/campus_equipment.png")
const TILE := 96
const WALK_MAP := preload("res://textures/Player/outfit_walk_uv.png")
const COMBAT_MAP := preload("res://textures/Player/outfit_combat_uv.png")
const PETTING_MAP := preload("res://textures/Player/outfit_petting_uv.png")
# Unique world frames are packed left to right in seven columns.
const WORLD_FRAMES := {
	&"idle_down": [0, 1, 2, 3, 2, 1], &"idle_side": [4], &"idle_up": [5],
	&"walk_down": [6, 7, 8, 9, 10, 9, 8, 7], &"walk_side": [11, 12, 13, 14, 15, 14, 13, 12],
	&"walk_up": [16, 17, 18, 19, 20, 19, 18, 17],
}
# Icons occupy the first two rows, followed by three garment views and the helmet.
static func item_icon(slot: String, index: int) -> Texture2D:
	if slot == "armor" and index >= 10:
		return GameState.ErrandArt.uniform(index, true)
	if slot == "armor" and index == 9:
		return GameState.QuestArt.jacket()
	var icon := AtlasTexture.new()
	icon.atlas = SHEET
	icon.region = Rect2(index * TILE, (0 if slot == "armor" else 1) * TILE, TILE, TILE)
	icon.filter_clip = true
	return icon

const BATTLE_HELMET := [
	Vector2(111, 21), Vector2(117, 28), Vector2(119, 32), Vector2(130, 41),
	Vector2(114, 38), Vector2(80, 46), Vector2(106, 71), Vector2(96, 43),
	Vector2(98, 46), Vector2(88, 70), Vector2(82, 115), Vector2(79, 141),
]
# Display size and grip within each square tile, in the same order as the sheet.
const HELD_SIZES := [48, 25, 30, 30, 24, 34, 41, 25, 42, 33]
const GRIPS := [
	Vector2(0.52, 0.19), Vector2(0.34, 0.65), Vector2(0.20, 0.64),
	Vector2(0.22, 0.68), Vector2(0.18, 0.60), Vector2(0.18, 0.66),
	Vector2(0.20, 0.80), Vector2(0.18, 0.65), Vector2(0.32, 0.75),
	Vector2(0.20, 0.68),
]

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
var outfit_material: ShaderMaterial

func _init(display: View = View.WORLD) -> void:
	view = display
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _create_outfit_material() -> void:
	outfit_material = ShaderMaterial.new()
	outfit_material.shader = preload("res://outfit.gdshader")
	var pose_map := WALK_MAP
	if view == View.BATTLE:
		pose_map = COMBAT_MAP
	elif view == View.PETTING:
		pose_map = PETTING_MAP
	else:
		outfit_material.set_shader_parameter("map_scale", Vector2(1.0 / 7, 1.0 / 3))
	outfit_material.set_shader_parameter("pose_map", pose_map)

func _ready() -> void:
	var host := get_parent()
	if host is AnimatedSprite2D:
		host.animation_changed.connect(_world_frame_changed)
		host.frame_changed.connect(_world_frame_changed)
	elif host is Sprite2D:
		host.frame_changed.connect(queue_redraw)
	elif host is Control:
		host.resized.connect(queue_redraw)
	GameState.equipment_changed.connect(_refresh_outfit)
	_refresh_outfit()

func _world_frame_changed() -> void:
	if not visible:
		return
	var host := get_parent() as AnimatedSprite2D
	if host.material == outfit_material and outfit_material != null:
		var sequence: Array = WORLD_FRAMES[host.animation]
		var cell: int = sequence[host.frame]
		outfit_material.set_shader_parameter("map_offset", Vector2(cell % 7 / 7.0, floorf(cell / 7.0) / 3.0))
	queue_redraw()

func _refresh_outfit() -> void:
	visible = not GameState.equipped.is_empty()
	var armor := GameState.equipped_item("armor")
	var host := get_parent() as CanvasItem
	if armor.is_empty():
		host.material = null
	else:
		if outfit_material == null:
			_create_outfit_material()
		var fabric := GameState.QuestArt.fabric() if armor.sprite == 9 else preload("res://textures/Player/outfit_fabric.png")
		if armor.sprite >= 10:
			fabric = GameState.ErrandArt.uniform(armor.sprite, false)
		outfit_material.set_shader_parameter("fabric", fabric)
		outfit_material.set_shader_parameter("outfit", mini(9, int(armor.sprite)))
		host.material = outfit_material
		if host is AnimatedSprite2D:
			_world_frame_changed()
			return
	queue_redraw()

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
			_draw_gear(Vector2.ZERO, cell_scale, sprite.flip_h,
				pose[0] - Vector2(112, 96), pose[1] - Vector2(112, 96),
				Vector2(0.94, 1.13), pose[2], pose[3])
		View.PETTING:
			var pair := get_parent() as Sprite2D
			var standing := pair.frame == 0
			var chest := Vector2(41, 79) if standing else Vector2(42, 87)
			var grip := Vector2(39, 87) if standing else Vector2(47, 94)
			_draw_gear(Vector2.ZERO, Vector2.ONE, pair.flip_h,
				chest - Vector2(64, 64), grip - Vector2(64, 64), Vector2(0.60, 0.60),
				0.24, -0.65)

func _world_pose(animation: StringName, frame: int, flipped: bool, origin: Vector2, fit: Vector2) -> void:
	var chest := Vector2(37, 84)
	var hand := Vector2(60, 102)
	var angle := 0.40
	var step := mini(frame, 8 - frame)
	if animation.ends_with("side"):
		chest = Vector2(39, 86)
		hand = Vector2(31, 108)
		angle = -0.56
		if animation == &"walk_side":
			hand.x = [51, 25, 30, 34, 36][step]
			hand.y = [101, 107, 107, 108, 108][step]
	elif animation.ends_with("up"):
		hand = Vector2(11, 99)
		angle = -0.44
	if animation == &"walk_down":
		hand.x = [62, 59, 60, 61, 58][step]
		hand.y = [103, 103, 106, 104, 104][step]
	if animation.begins_with("walk"):
		chest.y += [2, 1, 0, 1, 2][step]
	_draw_gear(origin, fit, flipped, chest - Vector2(36, 72),
		hand - Vector2(36, 72), Vector2.ONE, 0.0, angle)

func _draw_gear(origin: Vector2, fit: Vector2, flipped: bool,
		chest: Vector2, hand: Vector2, gear_scale: Vector2, torso_angle: float, weapon_angle: float) -> void:
	var mirror := Vector2(-1, 1) if flipped else Vector2.ONE
	var layout := Transform2D(0.0, fit * mirror, 0.0, origin)
	var armor := GameState.equipped_item("armor")
	if armor.get("sprite", -1) == 0:
		var head := chest + Vector2(0, -62) * gear_scale
		if view == View.BATTLE:
			head = BATTLE_HELMET[(get_parent() as Sprite2D).frame] - Vector2(112, 92)
		elif view == View.PETTING:
			head = chest + Vector2(6, -40)
		draw_set_transform_matrix(layout * Transform2D(torso_angle, gear_scale, 0.0, head))
		draw_texture_rect_region(SHEET, Rect2(-39, -39, 78, 78),
			Rect2(0, 5 * TILE, TILE, TILE))
	var weapon := GameState.equipped_item("weapon")
	if not weapon.is_empty():
		var index := int(weapon.sprite)
		var extent := Vector2.ONE * float(HELD_SIZES[index])
		draw_set_transform_matrix(layout * Transform2D(weapon_angle * 0.45, gear_scale, 0.0, hand))
		draw_texture_rect_region(SHEET, Rect2(-GRIPS[index] * extent, extent),
			Rect2(index * TILE, TILE, TILE, TILE))
