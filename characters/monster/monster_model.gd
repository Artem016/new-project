extends Node3D

const MotionSource = preload("res://assets/characters/universal_animation_library/UAL1_Standard.glb")
const CombatSource = preload("res://assets/characters/universal_animation_library_2/UAL2_SwordAndShield.glb")
const SkeletalAnimations = preload("res://characters/skeletal_animations.gd")
const ATTACK_CLIPS: Array[StringName] = [&"Sword_Regular_A", &"Sword_Regular_B", &"Sword_Regular_C"]
const ATTACK_CONTACTS := [8.0 / 30.0, 8.0 / 30.0, 20.0 / 30.0]
const DEATH := &"Death01"
const HIT := &"Hit_Chest"
const STAGGER := &"Hit_Head"
const CLIPS: Array[StringName] = [&"Idle", &"Walk", HIT, STAGGER, DEATH]
const DISAPPEAR_TIME := 2.5

@onready var motion: AnimationPlayer = $AnimationPlayer

var flinch: Tween
var attack_index := -1


func setup(rig: Node3D) -> void:
	add_child(rig)
	var skeleton := rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var rig_path := get_path_to(skeleton)
	var library := AnimationLibrary.new()
	SkeletalAnimations.add_clips(library, MotionSource, CLIPS, skeleton, rig_path, true)
	SkeletalAnimations.add_clips(library, CombatSource, ATTACK_CLIPS, skeleton, rig_path, true)
	motion.add_animation_library(&"", library)
	locomotion(false)
	motion.advance(0.0)


func locomotion(moving: bool) -> void:
	if motion.current_animation == HIT:
		return
	var clip := &"Walk" if moving else &"Idle"
	if motion.current_animation != clip:
		motion.speed_scale = 0.70 if moving else 1.0
		motion.play(clip, 0.15)


func start_swing(windup: float) -> void:
	attack_index = (attack_index + 1) % ATTACK_CLIPS.size()
	motion.speed_scale = ATTACK_CONTACTS[attack_index] / windup
	motion.play(ATTACK_CLIPS[attack_index], 0.12)


func finish_swing(duration: float) -> void:
	var contact: float = ATTACK_CONTACTS[attack_index]
	motion.seek(contact, true)
	var remaining := motion.get_animation(ATTACK_CLIPS[attack_index]).length - contact
	motion.speed_scale = remaining / duration


func hasten_swing(time_to_hit: float) -> void:
	if time_to_hit <= 0.0:
		motion.seek(ATTACK_CONTACTS[attack_index], true)
		return
	var remaining: float = ATTACK_CONTACTS[attack_index] - motion.current_animation_position
	motion.speed_scale = maxf(remaining, 0.0) / time_to_hit


func stagger() -> void:
	motion.speed_scale = 1.0
	motion.play(STAGGER, 0.08)


func recoil(keep_pose: bool) -> void:
	if keep_pose:
		if flinch != null:
			flinch.kill()
		rotation.z = 0.08
		flinch = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		flinch.tween_property(self, "rotation:z", 0.0, 0.18)
		return
	if motion.current_animation == HIT:
		motion.stop(true)
	motion.speed_scale = 1.5
	motion.play(HIT, 0.06)


func fall(restored: bool) -> void:
	if flinch != null:
		flinch.kill()
	rotation.z = 0.0
	motion.speed_scale = 1.0
	motion.play(DEATH, 0.0 if restored else 0.10)
	if restored:
		motion.seek(motion.get_animation(DEATH).length, true)
		motion.pause()


func is_falling() -> bool:
	return motion.current_animation == DEATH and motion.is_playing()


func disappear(restored: bool = false) -> void:
	if restored:
		hide()
		return
	# Scale the corpse into the ground in the Compatibility renderer.
	var sinking := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sinking.tween_property(self, "scale", Vector3.ONE * 0.02, DISAPPEAR_TIME)
	sinking.tween_property(self, "position:y", -0.10, DISAPPEAR_TIME)
	sinking.chain().tween_callback(hide)
