extends "res://characters/monster/monster.gd"

const PURSUIT_SPEED := 2.45
const ATTACK_RANGE := 5.0
const SCENERY_LAYER := 4

var pursuing := false
var gait := 0.0
@onready var feet: Array[Node3D] = [$Model/LowerBody/LeftFoot, $Model/LowerBody/RightFoot]
@onready var foot_heights: Array[float] = [feet[0].position.y, feet[1].position.y]


func set_pursuit_active(active: bool) -> void:
	if pursuing == active or health <= 0:
		return
	pursuing = active
	if pursuing:
		schedule_attack()
	else:
		stop_attacking()
		right_arm.rotation = resting_right_arm
		left_arm.rotation = resting_left_arm
		mace.rotation = resting_mace
		model.rotation = Vector3.ZERO
		model.position.y = 0.0


func _physics_process(delta: float) -> void:
	if health <= 0:
		return
	var moved := 0.0
	if pursuing and is_instance_valid(target) and windup.is_stopped() and (strike_motion == null or not strike_motion.is_running()):
		var offset := target.global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance > STRIKE_DISTANCE + 0.4:
			face_target(offset)
			var previous := global_position
			move_and_collide(offset.normalized() * minf(PURSUIT_SPEED * delta, distance - STRIKE_DISTANCE))
			global_position = ground_position.call(global_position)
			moved = previous.distance_to(global_position)
	gait = fposmod(gait + moved * 4.0, TAU)
	var stride := sin(gait) * 0.19 * clampf(moved / (PURSUIT_SPEED * delta), 0.0, 1.0)
	for index in range(feet.size()):
		var lift := stride if index == 0 else -stride
		feet[index].position.y = lerpf(feet[index].position.y, foot_heights[index] + maxf(lift, 0.0), minf(delta * 14.0, 1.0))


func can_attack_target() -> bool:
	if not pursuing or not is_instance_valid(target):
		return false
	if global_position.distance_squared_to(target.global_position) > ATTACK_RANGE * ATTACK_RANGE:
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, target.global_position + Vector3.UP, SCENERY_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _on_recovery_timeout() -> void:
	if can_attack_target():
		super._on_recovery_timeout()
	elif pursuing:
		recovery.start(0.35)


func _on_windup_timeout() -> void:
	if can_attack_target():
		super._on_windup_timeout()
	else:
		set_pursuit_active(false)


func follow_ground(weight: float, start: Vector3, end: Vector3) -> void:
	var point: Vector3 = ground_position.call(start.lerp(end, weight))
	move_and_collide(point - global_position)


func resolve_hit(outcome: Outcome, direction: Vector3, origin: Vector3) -> void:
	if outcome != Outcome.HIT or can_attack_target():
		super.resolve_hit(outcome, direction, origin)


func can_be_hit_from(point: Vector3, reach: float) -> bool:
	return pursuing and super.can_be_hit_from(point, reach)
