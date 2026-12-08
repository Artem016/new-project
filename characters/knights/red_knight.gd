extends CharacterBody3D

signal attack_landed(damage: int)
signal defeated

const KnightModel = preload("res://characters/knights/knight_model.gd")
const HealthBar3D = preload("res://ui/health_bar_3d.gd")
const MAX_HEALTH := 100
const MOVE_SPEED := 1.65
const GRAVITY := 18.0
const ATTACK_REACH := 1.4
const ATTACK_DAMAGE := 20
const ATTACK_RECOVERY := 0.85
const KNOCKBACK_DISTANCE := 0.65
const KNOCKBACK_SPEED := 3.6

@export var target: Node3D

var health: int = MAX_HEALTH
var recovery_left := 0.0
var knockback_direction := Vector3.ZERO
var knockback_left := 0.0

@onready var model: KnightModel = $Model
@onready var health_bar: HealthBar3D = $HealthBar
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var attack_warning: Label3D = $AttackWarning
@onready var attack_windup: Timer = $AttackWindup


func _ready() -> void:
	health_bar.set_health(health, MAX_HEALTH)


func _physics_process(delta: float) -> void:
	recovery_left = maxf(recovery_left - delta, 0.0)
	var horizontal := Vector3.ZERO
	var knocked_back := knockback_left > 0.0
	if knocked_back:
		var step := minf(KNOCKBACK_SPEED * delta, knockback_left)
		horizontal = knockback_direction * (step / delta)
		knockback_left -= step
	elif recovery_left <= 0.0 and attack_windup.is_stopped():
		face_target()
		if target_is_in_reach():
			attack_warning.show()
			attack_windup.start()
		else:
			var to_target := target.global_position - global_position
			to_target.y = 0.0
			horizontal = to_target.normalized() * MOVE_SPEED
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y -= GRAVITY * delta
	move_and_slide()
	var travel := get_position_delta() if is_on_floor() and not knocked_back else Vector3.ZERO
	travel.y = 0.0
	model.update_walk(global_basis.inverse() * travel, delta)


func try_block() -> bool:
	if attack_windup.is_stopped():
		return false

	strike(true)
	var away_from_target := global_position - target.global_position
	away_from_target.y = 0.0
	knockback_direction = away_from_target.normalized()
	knockback_left = KNOCKBACK_DISTANCE
	return true


func stop_attacking() -> void:
	set_physics_process(false)
	attack_windup.stop()
	attack_warning.hide()


func _on_attack_windup_timeout() -> void:
	strike(false)


func strike(blocked: bool) -> void:
	attack_windup.stop()
	attack_warning.hide()
	recovery_left = ATTACK_RECOVERY
	face_target()
	model.strike()
	if not blocked and target_is_in_reach():
		attack_landed.emit(ATTACK_DAMAGE)


func face_target() -> void:
	var to_target := target.global_position - global_position
	rotation.y = atan2(to_target.x, to_target.z)


func target_is_in_reach() -> bool:
	return global_position.distance_squared_to(target.global_position) <= ATTACK_REACH * ATTACK_REACH


func take_hit(damage: int) -> void:
	if health == 0:
		return

	health = maxi(health - damage, 0)
	health_bar.set_health(health, MAX_HEALTH)
	if health > 0:
		model.recoil()
		return

	stop_attacking()
	collision_shape.set_deferred(&"disabled", true)
	defeated.emit()
	await model.fall().finished
	health_bar.hide()
