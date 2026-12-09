extends CharacterBody3D

const RedKnight = preload("res://characters/knights/red_knight.gd")
const RangerModel = preload("res://characters/knights/ranger/ranger_model.gd")
const Monster = preload("res://characters/monster/monster.gd")
const ThirdPersonCamera = preload("res://camera/third_person_camera.gd")
const MAX_HEALTH := 100
const MOVE_SPEED := 2.8
const GUARD_WALK_SPEED := 1.4
const SPRINT_SPEED := 4.8
const GRAVITY := 18.0
const JUMP_SPEED := 5.2
const JUMP_BUFFER := 0.12
const DODGE_SPEED := 8.0
const DODGE_DURATION := 0.20
const HIT_PUSH_SPEED := 7.0
const HIT_PUSH_DURATION := 0.20
const BLOCK_DURATION := 0.42
const GROUND_EDGE_MARGIN := 1.0
const ATTACK_REACH := 1.4
const ATTACK_DAMAGE := 10
const COMBO_LENGTH := 3

@export var follow_camera: ThirdPersonCamera
@export var ground: MeshInstance3D
@export var health_bar: ProgressBar
@export var game_over: Control
@export var combo_hint: Label

@onready var model: RangerModel = $Model
@onready var ground_bounds := ground.global_transform * ground.get_aabb()
@onready var combo_lockout: Timer = $ComboLockout
@onready var defense_cooldown: Timer = $DefenseCooldown

var opponents: Array[RedKnight] = []
var monsters: Array[Monster] = []
var health: float = MAX_HEALTH
var health_potions := 0
var gold := 0
var in_dialogue := false
var jump_buffer_left := 0.0
var burst_time_left := 0.0
var burst_velocity := Vector3.ZERO
var combo_step := 0
var swing_active := false
var combo_input_open := false
var next_strike_queued := false


func _ready() -> void:
	health_bar.max_value = MAX_HEALTH
	update_health_bar()
	combo_lockout.timeout.connect(combo_hint.hide)


func _physics_process(delta: float) -> void:
	var horizontal_velocity := Vector3.ZERO
	var sprinting := false
	var guarding := is_holding_block()
	if in_dialogue:
		burst_time_left = 0.0
	if health > 0 and not in_dialogue and not model.is_attacking():
		sprinting = not guarding and Input.is_action_pressed(&"sprint")
		var speed := SPRINT_SPEED if sprinting else MOVE_SPEED
		if guarding:
			speed = GUARD_WALK_SPEED
		horizontal_velocity = movement_input() * speed
		if not model.is_animating() and burst_time_left <= 0.0:
			rotation.y = follow_camera.yaw
		if Input.is_action_just_pressed(&"jump"):
			jump_buffer_left = JUMP_BUFFER
	else:
		jump_buffer_left = 0.0

	var bursting := burst_time_left > 0.0
	if bursting:
		horizontal_velocity = burst_velocity * minf(burst_time_left / delta, 1.0)
		burst_time_left = maxf(burst_time_left - delta, 0.0)
	elif swing_active and combo_step > 0 and is_on_floor() and not in_dialogue:
		horizontal_velocity = global_basis.z * model.strike_step_speed(combo_step, delta)
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	velocity.y -= GRAVITY * delta
	if jump_buffer_left > 0.0 and is_on_floor() and not bursting:
		velocity.y = JUMP_SPEED
		jump_buffer_left = 0.0
	jump_buffer_left = maxf(jump_buffer_left - delta, 0.0)

	var previous_position := global_position
	move_and_slide()
	global_position.x = clampf(global_position.x, ground_bounds.position.x + GROUND_EDGE_MARGIN, ground_bounds.end.x - GROUND_EDGE_MARGIN)
	global_position.z = clampf(global_position.z, ground_bounds.position.z + GROUND_EDGE_MARGIN, ground_bounds.end.z - GROUND_EDGE_MARGIN)
	if health > 0:
		var travel := global_position - previous_position if is_on_floor() and not bursting else Vector3.ZERO
		model.update_movement(global_basis.inverse() * travel, delta, sprinting, is_on_floor(), velocity.y, guarding)


func movement_input() -> Vector3:
	var movement := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var forward := follow_camera.flat_forward()
	var right := forward.cross(Vector3.UP)
	return right * movement.x - forward * movement.y


func _unhandled_input(event: InputEvent) -> void:
	if in_dialogue:
		return

	if event.is_action_pressed(&"attack"):
		attack()
	elif event.is_action_pressed(&"block"):
		block()
	elif event.is_action_pressed(&"dodge"):
		dodge()


func attack() -> void:
	if not combo_lockout.is_stopped() or burst_time_left > 0.0 or is_holding_block():
		return
	if swing_active:
		if combo_step > 0 and combo_step < COMBO_LENGTH:
			if combo_input_open:
				next_strike_queued = true
				combo_hint.hide()
			else:
				break_combo()
		return
	if combo_step == 0 and model.is_animating():
		return
	start_swing()


func start_swing() -> void:
	combo_hint.hide()
	combo_input_open = false
	next_strike_queued = false
	combo_step += 1
	swing_active = true
	var target := find_attack_target()
	if target != null:
		face_position(target.global_position)
	var swing := model.combo_strike(combo_step, hit_combo_target)
	swing.finished.connect(_on_swing_finished.bind(combo_step), CONNECT_ONE_SHOT)


func find_attack_target() -> Node3D:
	var target: Node3D
	var best_distance := ATTACK_REACH * ATTACK_REACH
	for opponent in opponents:
		var offset := opponent.global_position - global_position
		var distance := Vector2(offset.x, offset.z).length_squared()
		if opponent.health > 0 and distance <= best_distance:
			target = opponent
			best_distance = distance
	if target != null:
		return target
	best_distance = INF
	for monster in monsters:
		if is_instance_valid(monster) and monster.can_be_hit_from(global_position, ATTACK_REACH):
			var distance := global_position.distance_squared_to(monster.global_position)
			if distance < best_distance:
				best_distance = distance
				target = monster
	return target


func hit_combo_target() -> void:
	var target := find_attack_target()
	if target is RedKnight:
		(target as RedKnight).take_hit(ATTACK_DAMAGE)
	elif target is Monster:
		var boss := target as Monster
		boss.take_hit(ATTACK_DAMAGE)
		if boss.health == 0:
			combo_step = 0
	if combo_step > 0 and combo_step < COMBO_LENGTH:
		combo_input_open = true
		combo_hint.text = "ЛКМ — продолжить комбо"
		combo_hint.show()


func _on_swing_finished(step: int) -> void:
	swing_active = false
	if step == COMBO_LENGTH:
		combo_step = 0
		return
	if next_strike_queued:
		start_swing()
		return
	var recovery := model.combo_recovery(step)
	if combo_step > 0:
		recovery.finished.connect(break_combo, CONNECT_ONE_SHOT)


func cancel_combo() -> void:
	if swing_active or combo_step > 0:
		model.reset_pose()
	combo_step = 0
	swing_active = false
	combo_input_open = false
	next_strike_queued = false
	if combo_lockout.is_stopped():
		combo_hint.hide()


func break_combo() -> void:
	cancel_combo()
	combo_hint.text = "Комбо прервано"
	combo_hint.show()
	combo_lockout.start()


func block() -> void:
	var first_attacker: Node3D
	if defense_cooldown.is_stopped():
		for opponent in opponents:
			if opponent.try_block() and first_attacker == null:
				first_attacker = opponent
	for monster in monsters:
		if is_instance_valid(monster) and monster.try_parry():
			if first_attacker == null:
				first_attacker = monster
	cancel_combo()
	if first_attacker != null:
		face_position(first_attacker.global_position)
		defense_cooldown.start()
		model.block(BLOCK_DURATION)


func is_holding_block() -> bool:
	return health > 0 and not in_dialogue and Input.is_action_pressed(&"block")


func dodge() -> void:
	if burst_time_left > 0.0 or not defense_cooldown.is_stopped():
		return
	var countered := false
	for monster in monsters:
		if is_instance_valid(monster) and monster.try_dodge(global_position):
			countered = true
	if not countered and not is_on_floor():
		return
	cancel_combo()
	var direction := movement_input().normalized()
	var backwards := direction.is_zero_approx()
	if backwards:
		direction = -global_basis.z
	else:
		face_position(global_position + direction)
	burst_velocity = direction * DODGE_SPEED
	burst_time_left = DODGE_DURATION
	model.dodge(DODGE_DURATION, backwards)
	defense_cooldown.start()


func face_position(point: Vector3) -> void:
	var offset := point - global_position
	rotation.y = atan2(offset.x, offset.z)


func take_monster_hit(damage: float, direction: Vector3, parried: bool) -> void:
	if health == 0:
		return
	if parried:
		take_hit(damage, false)
		return
	if is_holding_block():
		take_hit(damage * 0.5, false)
		return
	burst_velocity = direction * HIT_PUSH_SPEED
	burst_time_left = HIT_PUSH_DURATION
	take_hit(damage)


func take_hit(damage: float, recoil: bool = true) -> void:
	if health == 0 or damage <= 0.0:
		return

	health = maxf(health - damage, 0.0)
	cancel_combo()
	update_health_bar()
	if health > 0:
		if recoil:
			model.recoil()
		return

	set_process_unhandled_input(false)
	for opponent in opponents:
		opponent.stop_attacking()
	for monster in monsters:
		if is_instance_valid(monster):
			monster.stop_attacking()
	await model.fall().finished
	while not is_on_floor():
		await get_tree().physics_frame
	set_physics_process(false)
	game_over.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func update_health_bar() -> void:
	health_bar.value = health


func drink_health_potion() -> bool:
	if health_potions <= 0 or health <= 0 or health >= MAX_HEALTH:
		return false
	health_potions -= 1
	health = MAX_HEALTH
	update_health_bar()
	return true
