extends Node3D

@onready var right_arm: Node3D = $RightArm
@onready var left_arm: Node3D = $LeftArm
@onready var resting_right_arm := right_arm.rotation
@onready var resting_left_arm := left_arm.rotation

var animation: Tween


func is_animating() -> bool:
	return animation != null and animation.is_running()


func strike() -> void:
	reset_pose()
	animation = create_tween().set_parallel()
	animation.tween_property(self, "position:z", 0.32, 0.09)
	animation.tween_property(right_arm, "rotation", Vector3(-1.48, 0.0, 0.14), 0.09)
	animation.chain().tween_property(self, "position:z", 0.0, 0.17)
	animation.tween_property(right_arm, "rotation", resting_right_arm, 0.17)


func block() -> void:
	reset_pose()
	animation = create_tween()
	animation.tween_property(left_arm, "rotation", Vector3(-0.98, 0.0, -0.72), 0.05)
	animation.tween_interval(0.13)
	animation.tween_property(left_arm, "rotation", resting_left_arm, 0.16)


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
	position.z = 0.0
	rotation.x = 0.0
	right_arm.rotation = resting_right_arm
	left_arm.rotation = resting_left_arm
