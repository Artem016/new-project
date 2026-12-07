extends Node3D

@onready var right_arm: Node3D = $RightArm
@onready var left_arm: Node3D = $LeftArm
@onready var right_leg: Node3D = $RightLeg
@onready var left_leg: Node3D = $LeftLeg
@onready var resting_right_arm := right_arm.rotation
@onready var resting_left_arm := left_arm.rotation
@onready var resting_right_leg := right_leg.position
@onready var resting_left_leg := left_leg.position
@onready var resting_yaw := rotation.y

var animation: Tween
var walk_phase := 0.0


func is_animating() -> bool:
	return animation != null and animation.is_running()


func update_walk(local_motion: Vector3, delta: float, sprinting: bool = false) -> void:
	var travel := Vector2(local_motion.x, local_motion.z)
	var distance := travel.length()
	var speed := distance / delta
	var running := sprinting and speed > 0.1
	var cycle_length := 2.05 if running else 1.25
	walk_phase = fposmod(walk_phase + TAU * distance / cycle_length, TAU)
	var strength := minf(speed / 1.65, 1.0)
	var stride := sin(walk_phase)
	var swing := stride * (0.72 if running else 0.41) * strength
	var direction := travel.normalized()
	var leg_pose := Vector3(-direction.y * swing, 0.0, direction.x * swing)
	var blend := 1.0 - exp(-22.0 * delta)
	right_leg.rotation = right_leg.rotation.lerp(leg_pose, blend)
	left_leg.rotation = left_leg.rotation.lerp(-leg_pose, blend)
	var lift := 0.16 * strength if running else 0.0
	right_leg.position.y = lerpf(right_leg.position.y, resting_right_leg.y + maxf(stride, 0.0) * lift, blend)
	left_leg.position.y = lerpf(left_leg.position.y, resting_left_leg.y + maxf(-stride, 0.0) * lift, blend)

	if not is_animating():
		right_arm.rotation = right_arm.rotation.lerp(resting_right_arm - leg_pose * (0.82 if running else 0.45), blend)
		left_arm.rotation = left_arm.rotation.lerp(resting_left_arm + leg_pose * (0.44 if running else 0.25), blend)
		position.y = lerpf(position.y, absf(cos(walk_phase)) * strength * (0.08 if running else 0.035), blend)
		var lean := direction * 0.22 * strength if running else Vector2.ZERO
		rotation.x = lerpf(rotation.x, lean.y, blend)
		rotation.z = lerpf(rotation.z, -lean.x, blend)


func combo_strike(step: int, duration: float, impact: Callable, finishing: bool = false) -> Tween:
	reset_pose()
	var side := 1.0 if step == 1 else -1.0
	var windup_arm := Vector3(-1.22, -side * 0.93, -side * 0.19)
	var strike_arm := Vector3(-1.46, side * 0.98, side * 0.23)
	var windup_yaw := resting_yaw - side * 0.46
	var strike_yaw := resting_yaw + side * 0.53
	if finishing:
		windup_arm = Vector3(-2.76, -0.44, -0.35)
		strike_arm = Vector3(-0.93, 0.94, 0.50)
		windup_yaw = resting_yaw - 0.58
		strike_yaw = resting_yaw + 0.73
	elif step == 3:
		windup_arm = Vector3(0.47, 0.18, -0.29)
		strike_arm = Vector3(-2.66, 0.12, 0.24)
		windup_yaw = resting_yaw - 0.26
		strike_yaw = resting_yaw + 0.13

	var windup_time := duration * (0.34 if finishing else 0.24)
	var swing_time := duration * (0.20 if finishing else 0.30)
	var return_time := duration - windup_time - swing_time
	animation = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	animation.tween_property(right_arm, "rotation", windup_arm, windup_time)
	animation.tween_property(self, "rotation:y", windup_yaw, windup_time)
	animation.tween_property(self, "rotation:x", 0.22 if step == 3 else 0.06, windup_time)
	animation.chain().tween_property(right_arm, "rotation", strike_arm, swing_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.tween_property(self, "rotation:y", strike_yaw, swing_time)
	var strike_lean := 0.26 if finishing else (-0.22 if step == 3 else 0.13)
	animation.tween_property(self, "rotation:x", strike_lean, swing_time)
	animation.tween_property(self, "position:z", 0.42 if finishing else 0.28, swing_time)
	animation.chain().tween_callback(impact)
	animation.chain().tween_property(right_arm, "rotation", resting_right_arm, return_time)
	animation.tween_property(self, "rotation:y", resting_yaw, return_time)
	animation.tween_property(self, "rotation:x", 0.0, return_time)
	animation.tween_property(self, "position:z", 0.0, return_time)
	return animation


func dodge(duration: float) -> void:
	reset_pose()
	animation = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	animation.tween_property(self, "rotation:y", resting_yaw - TAU, duration)


func strike() -> void:
	reset_pose()
	animation = create_tween().set_parallel()
	animation.tween_property(self, "position:z", 0.32, 0.09)
	animation.tween_property(right_arm, "rotation", Vector3(-1.48, 0.0, 0.14), 0.09)
	animation.chain().tween_property(self, "position:z", 0.0, 0.17)
	animation.tween_property(right_arm, "rotation", resting_right_arm, 0.17)


func block() -> void:
	reset_pose()
	animation = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.tween_property(left_arm, "rotation", Vector3(-1.18, -0.44, -1.02), 0.11)
	animation.tween_property(right_arm, "rotation", Vector3(0.24, 0.23, -0.37), 0.11)
	animation.tween_property(self, "rotation:y", resting_yaw + 0.40, 0.11)
	animation.tween_property(self, "rotation:x", -0.14, 0.11)
	animation.tween_property(self, "position:z", -0.12, 0.11)
	animation.chain().tween_interval(0.12)
	animation.chain().tween_property(left_arm, "rotation", resting_left_arm, 0.19)
	animation.tween_property(right_arm, "rotation", resting_right_arm, 0.19)
	animation.tween_property(self, "rotation:y", resting_yaw, 0.19)
	animation.tween_property(self, "rotation:x", 0.0, 0.19)
	animation.tween_property(self, "position:z", 0.0, 0.19)


func recoil() -> void:
	reset_pose()
	animation = create_tween()
	animation.tween_property(self, "rotation:x", -0.15, 0.07)
	animation.tween_property(self, "rotation:x", 0.0, 0.16)


func fall() -> Tween:
	reset_pose()
	animation = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	animation.tween_property(self, "rotation:x", -PI / 2.0, 0.38)
	animation.tween_property(self, "position:y", 0.28, 0.38)
	return animation


func reset_pose() -> void:
	if animation != null:
		animation.kill()
	position.y = 0.0
	position.z = 0.0
	rotation.x = 0.0
	rotation.y = resting_yaw
	rotation.z = 0.0
	right_arm.rotation = resting_right_arm
	left_arm.rotation = resting_left_arm
	right_leg.rotation = Vector3.ZERO
	left_leg.rotation = Vector3.ZERO
	right_leg.position = resting_right_leg
	left_leg.position = resting_left_leg
