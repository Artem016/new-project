extends CharacterBody3D

const RedKnight = preload("res://characters/knights/red_knight.gd")
const KnightModel = preload("res://characters/knights/knight_model.gd")
const ThirdPersonCamera = preload("res://camera/third_person_camera.gd")
const MAX_HEALTH := 100
const MOVE_SPEED := 2.8
const MOVEMENT_BOUNDS := 14.0
const ATTACK_REACH := 1.4
const ATTACK_DAMAGE := 20

@export var follow_camera: ThirdPersonCamera
@export var health_label: Label
@export var game_over: Control

@onready var model: KnightModel = $Model

var opponents: Array[RedKnight] = []
var health: int = MAX_HEALTH
var in_dialogue := false


func _ready() -> void:
	update_health_label()


func _physics_process(_delta: float) -> void:
	if in_dialogue:
		return

	var movement := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var forward := follow_camera.flat_forward()
	var right := forward.cross(Vector3.UP)
	velocity = (right * movement.x - forward * movement.y) * MOVE_SPEED
	if not model.is_animating():
		rotation.y = follow_camera.yaw
	move_and_slide()
	position.x = clampf(position.x, -MOVEMENT_BOUNDS, MOVEMENT_BOUNDS)
	position.z = clampf(position.z, -MOVEMENT_BOUNDS, MOVEMENT_BOUNDS)


func _unhandled_input(event: InputEvent) -> void:
	if in_dialogue:
		return

	if event.is_action_pressed(&"attack"):
		attack()
	elif event.is_action_pressed(&"block"):
		block()


func attack() -> void:
	var target: RedKnight
	var best_distance := ATTACK_REACH * ATTACK_REACH
	for opponent in opponents:
		var distance := global_position.distance_squared_to(opponent.global_position)
		if opponent.health > 0 and distance <= best_distance:
			target = opponent
			best_distance = distance
	if target != null:
		face_opponent(target)
		target.take_hit(ATTACK_DAMAGE)
	model.strike()


func block() -> void:
	var first_attacker: RedKnight
	for opponent in opponents:
		if opponent.try_block() and first_attacker == null:
			first_attacker = opponent
	if first_attacker != null:
		face_opponent(first_attacker)
		model.block()


func face_opponent(opponent: RedKnight) -> void:
	var to_opponent := opponent.global_position - global_position
	rotation.y = atan2(to_opponent.x, to_opponent.z)


func take_hit(damage: int) -> void:
	if health == 0:
		return

	health = maxi(health - damage, 0)
	update_health_label()
	if health > 0:
		model.recoil()
		return

	set_physics_process(false)
	set_process_unhandled_input(false)
	for opponent in opponents:
		opponent.stop_attacking()
	await model.fall().finished
	game_over.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func update_health_label() -> void:
	health_label.text = "%d / %d HP" % [health, MAX_HEALTH]
