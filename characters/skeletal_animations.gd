extends RefCounted


static func add_clips(library: AnimationLibrary, scene: PackedScene, clips: Array[StringName], skeleton: Skeleton3D, rig_path: NodePath, scale_pelvis: bool = false) -> void:
	var source := scene.instantiate()
	var source_skeleton := source.get_node("Armature/Skeleton3D") as Skeleton3D
	var source_player := source.get_node("AnimationPlayer") as AnimationPlayer
	var motion_scale := 1.0
	if scale_pelvis:
		var source_height := source_skeleton.get_bone_global_rest(source_skeleton.find_bone(&"pelvis")).origin.length()
		var target_height := skeleton.get_bone_global_rest(skeleton.find_bone(&"pelvis")).origin.length()
		motion_scale = target_height / source_height
	for clip in clips:
		var animation := retarget(source_player.get_animation(clip), source_skeleton, skeleton, rig_path, motion_scale)
		library.add_animation(clip, animation)
	source.free()


static func retarget(original: Animation, source_skeleton: Skeleton3D, skeleton: Skeleton3D, rig_path: NodePath, motion_scale: float) -> Animation:
	var animation := Animation.new()
	animation.length = original.length
	animation.loop_mode = original.loop_mode
	for track in range(original.get_track_count()):
		var kind := original.track_get_type(track)
		var bone_name := original.track_get_path(track).get_concatenated_subnames()
		if kind != Animation.TYPE_ROTATION_3D and (kind != Animation.TYPE_POSITION_3D or bone_name != &"pelvis"):
			continue
		var source_bone := source_skeleton.find_bone(bone_name)
		var target_bone := skeleton.find_bone(bone_name)
		if source_bone < 0 or target_bone < 0:
			continue
		var source_rest := source_skeleton.get_bone_rest(source_bone)
		var target_rest := skeleton.get_bone_rest(target_bone)
		var target_track := animation.add_track(kind)
		animation.track_set_path(target_track, NodePath("%s:%s" % [rig_path, bone_name]))
		var rest_rotation := target_rest.basis.get_rotation_quaternion() * source_rest.basis.get_rotation_quaternion().inverse()
		for key in range(original.track_get_key_count(track)):
			var time := original.track_get_key_time(track, key)
			if kind == Animation.TYPE_ROTATION_3D:
				var rotation_key: Quaternion = original.track_get_key_value(track, key)
				animation.rotation_track_insert_key(target_track, time, (rest_rotation * rotation_key).normalized())
			else:
				var position_key: Vector3 = original.track_get_key_value(track, key)
				animation.position_track_insert_key(target_track, time, target_rest.origin + (position_key - source_rest.origin) * motion_scale)
	return animation
