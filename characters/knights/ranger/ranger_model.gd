extends Node3D

const MotionSource = preload("res://assets/characters/universal_animation_library/UAL1_Standard.glb")
const CombatSource = preload("res://assets/characters/universal_animation_library_2/UAL2_SwordAndShield.glb")
const SkeletalAnimations = preload("res://characters/skeletal_animations.gd")
const Sword = preload("res://characters/knights/sword.tscn")
const Shield = preload("res://characters/knights/ranger/ranger_shield.tscn")
const Face = preload("res://assets/characters/universal_base_characters/RangerFace.gltf")
const Clothing = preload("res://characters/knights/ranger/ranger_clothing.gdshader")
const CLIPS: Array[StringName] = [
	&"Idle", &"Walk", &"Sprint", &"Jump", &"Jump_Land",
	&"Roll", &"Hit_Chest", &"Death01",
]
const COMBO_CLIPS: Array[StringName] = [&"Sword_Regular_A", &"Sword_Regular_B", &"Sword_Regular_C"]
const COMBO_RECOVERIES: Array[StringName] = [&"Sword_Regular_A_Rec", &"Sword_Regular_B_Rec"]
const COMBO_HIT_FRAMES := [8.0, 8.0, 20.0]
const STRIKE_STEP_START_FRAMES := [1.0, 4.0, 5.0]
const STRIKE_STEP_DISTANCES := [0.32, 0.16, 0.42]
const COMBAT_CLIP_FPS := 30.0
const BLOCK_CLIP := &"Shield_OneShot"
const BLOCK_POSE_TIME := 0.30
const GUARD_WALK_CLIP := &"Guard_Walk"

@onready var body: Node3D = $Ranger
@onready var skeleton: Skeleton3D = $Ranger/Armature/Skeleton3D
@onready var motion: AnimationPlayer = $AnimationPlayer

var action: Tween
var airborne := false
var landing_time := 0.0
var locomotion: StringName
var holding_guard_pose := false


func _ready() -> void:
	motion.add_animation_library(&"", ranger_animations())
	apply_blue_clothing()
	attach_to_bone("hand_r", Sword, Vector3(-0.080, -0.023, 0), Vector3(PI / 2.0, 0, 0))
	attach_to_bone("lowerarm_l", Shield, Vector3(0.13, 0.074, 0.0), Vector3(-PI / 2.0, 0, 0))
	attach_to_bone("Head", Face)
	play_locomotion(&"Idle")
	motion.advance(0.0)


func ranger_animations() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	var rig_path := get_path_to(skeleton)
	SkeletalAnimations.add_clips(library, MotionSource, CLIPS, skeleton, rig_path)
	var combat_clips: Array[StringName] = [BLOCK_CLIP]
	combat_clips.append_array(COMBO_CLIPS)
	combat_clips.append_array(COMBO_RECOVERIES)
	SkeletalAnimations.add_clips(library, CombatSource, combat_clips, skeleton, rig_path)
	library.add_animation(GUARD_WALK_CLIP, build_guard_walk(library, rig_path))
	return library


func build_guard_walk(library: AnimationLibrary, rig_path: NodePath) -> Animation:
	var walk := library.get_animation(&"Walk").duplicate() as Animation
	var guard := library.get_animation(BLOCK_CLIP)
	var spine := skeleton.find_bone(&"spine_01")
	if spine == -1:
		return walk
	# Keep the walking pelvis and legs while holding the upper body in guard.
	var upper_body := PackedInt32Array([spine])
	while not upper_body.is_empty():
		var bone := upper_body[-1]
		upper_body.resize(upper_body.size() - 1)
		upper_body.append_array(skeleton.get_bone_children(bone))
		var path := NodePath("%s:%s" % [rig_path, skeleton.get_bone_name(bone)])
		var guard_track := guard.find_track(path, Animation.TYPE_ROTATION_3D)
		var walk_track := walk.find_track(path, Animation.TYPE_ROTATION_3D)
		if guard_track < 0 and walk_track < 0:
			continue
		if walk_track >= 0:
			walk.remove_track(walk_track)
		var pose := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		if guard_track >= 0:
			pose = guard.rotation_track_interpolate(guard_track, BLOCK_POSE_TIME)
		var track := walk.add_track(Animation.TYPE_ROTATION_3D)
		walk.track_set_path(track, path)
		walk.rotation_track_insert_key(track, 0.0, pose)
	return walk


func apply_blue_clothing() -> void:
	var fabric := ShaderMaterial.new()
	fabric.shader = Clothing
	for part: MeshInstance3D in skeleton.get_children():
		for index in range(part.mesh.get_surface_count()):
			var material := part.mesh.surface_get_material(index) as StandardMaterial3D
			if material == null or material.resource_name != "MI_Ranger":
				continue
			fabric.set_shader_parameter(&"fabric_color", material.albedo_texture)
			fabric.set_shader_parameter(&"fabric_normal", material.normal_texture)
			fabric.set_shader_parameter(&"fabric_orm", material.roughness_texture)
			part.set_surface_override_material(index, fabric)


func attach_to_bone(bone_name: String, scene: PackedScene, offset: Vector3 = Vector3.ZERO, angles: Vector3 = Vector3.ZERO) -> void:
	var bone := skeleton.find_bone(bone_name)
	var rest := skeleton.get_bone_global_rest(bone)
	var mount := BoneAttachment3D.new()
	mount.bone_name = bone_name
	skeleton.add_child(mount)
	var item := scene.instantiate() as Node3D
	item.transform = rest.affine_inverse() * Transform3D(Basis.from_euler(angles), rest.origin + offset)
	mount.add_child(item)


func is_animating() -> bool:
	return action != null and action.is_running()


func is_attacking() -> bool:
	if not is_animating():
		return false
	var clip := motion.assigned_animation
	return clip in COMBO_CLIPS or clip in COMBO_RECOVERIES


func update_movement(local_motion: Vector3, delta: float, sprinting: bool, grounded: bool, vertical_speed: float, guarding: bool) -> void:
	if is_animating():
		airborne = airborne or not grounded
		return
	var movement := Vector2(local_motion.x, local_motion.z)
	var speed := movement.length() / delta
	var facing := atan2(movement.x, movement.y) if speed > 0.12 else 0.0
	body.rotation.y = lerp_angle(body.rotation.y, facing, 1.0 - exp(-18.0 * delta))
	if not grounded:
		if absf(vertical_speed) > 0.9 or airborne:
			airborne = true
			play_locomotion(&"Jump", 1.15)
		return
	if airborne:
		airborne = false
		landing_time = 0.20
		play_locomotion(&"Jump_Land", motion.get_animation(&"Jump_Land").length / landing_time)
	if landing_time > 0.0:
		landing_time -= delta
	elif speed < 0.12:
		if guarding:
			hold_guard_pose()
		else:
			play_locomotion(&"Idle")
	elif sprinting:
		play_locomotion(&"Sprint", clampf(speed / 4.8, 0.5, 1.25))
	else:
		var clip := GUARD_WALK_CLIP if guarding else &"Walk"
		play_locomotion(clip, clampf(speed / 2.05, 0.45, 1.5))


func play_locomotion(clip: StringName, speed: float = 1.0) -> void:
	holding_guard_pose = false
	if locomotion != clip:
		locomotion = clip
		motion.play(clip, 0.12)
	motion.speed_scale = speed


func begin_action(clip: StringName, duration: float, backwards: bool = false) -> Tween:
	if action != null:
		action.kill()
	holding_guard_pose = false
	body.rotation = Vector3.ZERO
	locomotion = &""
	landing_time = 0.0
	motion.speed_scale = 1.0
	if motion.current_animation == clip:
		motion.stop(true)
	var speed := motion.get_animation(clip).length / duration
	motion.play(clip, 0.07, -speed if backwards else speed, backwards)
	action = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	return action


func combo_strike(step: int, impact: Callable) -> Tween:
	var clip := COMBO_CLIPS[step - 1]
	var duration := motion.get_animation(clip).length
	var contact := combo_contact_time(step)
	var strike := begin_action(clip, duration)
	strike.tween_interval(contact)
	strike.tween_callback(impact)
	strike.tween_interval(duration - contact)
	return strike


func combo_contact_time(step: int) -> float:
	return COMBO_HIT_FRAMES[step - 1] / COMBAT_CLIP_FPS


func strike_step_speed(step: int, delta: float) -> float:
	var start: float = STRIKE_STEP_START_FRAMES[step - 1] / COMBAT_CLIP_FPS
	var contact := combo_contact_time(step)
	var elapsed := action.get_total_elapsed_time()
	var progress := smoothstep(start, contact, elapsed)
	var next_progress := smoothstep(start, contact, elapsed + delta)
	return (next_progress - progress) * STRIKE_STEP_DISTANCES[step - 1] / delta


func combo_recovery(step: int) -> Tween:
	var clip := COMBO_RECOVERIES[step - 1]
	var duration := motion.get_animation(clip).length
	var recovery := begin_action(clip, duration)
	recovery.tween_interval(duration)
	return recovery


func block(duration: float) -> void:
	begin_action(BLOCK_CLIP, duration).tween_interval(duration)


func hold_guard_pose() -> void:
	if holding_guard_pose:
		return
	holding_guard_pose = true
	locomotion = &""
	motion.play(BLOCK_CLIP)
	motion.seek(BLOCK_POSE_TIME, true)
	motion.pause()


func dodge(duration: float, backwards: bool) -> void:
	begin_action(&"Roll", duration, backwards).tween_interval(duration)


func recoil() -> void:
	begin_action(&"Hit_Chest", 0.23).tween_interval(0.23)


func fall() -> Tween:
	var death := begin_action(&"Death01", 1.0)
	death.tween_interval(1.0)
	return death


func reset_pose() -> void:
	if action != null:
		action.kill()
	body.rotation = Vector3.ZERO
	locomotion = &""
	play_locomotion(&"Idle")
