extends Sprite2D

const FOLLOW_DISTANCE := 38.0
const STRIDE := 6.0
const UP := 0
const RIGHT := 1
const LEFT := 2
const DOWN := 3

@onready var player := get_parent() as CharacterBody2D
@onready var feet := player.get_node("CollisionShape2D") as CollisionShape2D

# World-space waypoints run from the raccoon's paws to the player's feet.
var trail: Array[Vector2] = []
var trail_length := 0.0
var walked := 0.0
var facing := DOWN


func _ready() -> void:
	set_physics_process(GameState.has_raccoon_companion())


func _physics_process(_delta: float) -> void:
	var target := feet.global_position
	if trail.is_empty() or trail[-1].distance_to(target) > FOLLOW_DISTANCE * 2.0:
		_reset_trail(target)

	var step := trail[-1].distance_to(target)
	if step >= 0.25:
		trail.append(target)
		trail_length += step

	var previous := trail[0]
	var advance := maxf(0.0, trail_length - FOLLOW_DISTANCE)
	trail_length -= advance
	while advance > 0.0 and trail.size() > 1:
		var segment := trail[0].distance_to(trail[1])
		if advance < segment:
			trail[0] = trail[0].move_toward(trail[1], advance)
			break
		advance -= segment
		trail.pop_front()

	global_position = trail[0]
	show_behind_parent = global_position.y < target.y
	var motion := trail[0] - previous
	if motion.length_squared() > 0.0001:
		if absf(motion.x) > absf(motion.y):
			facing = RIGHT if motion.x > 0.0 else LEFT
		else:
			facing = DOWN if motion.y > 0.0 else UP
		walked = fmod(walked + motion.length(), STRIDE * hframes)
	else:
		walked = 0.0
	frame_coords = Vector2i(int(walked / STRIDE), facing)


func _reset_trail(target: Vector2) -> void:
	trail.clear()
	trail_length = 0.0
	for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var offset_from_player := direction * FOLLOW_DISTANCE
		if not player.test_move(player.global_transform, offset_from_player):
			trail.append(target + offset_from_player)
			trail_length = FOLLOW_DISTANCE
			break
	trail.append(target)
	show()
