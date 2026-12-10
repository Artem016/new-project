extends StaticBody3D

const SkeletalAnimations = preload("res://characters/skeletal_animations.gd")
const MotionSource = preload("res://assets/characters/universal_animation_library/UAL1_Standard.glb")
const FaceSource = preload("res://characters/villagers/elizabeth.tscn")
const HEAD_PARTS := ["Face", "Hair", "Fringe", "Nose", "Mouth", "LeftEye", "RightEye", "LeftEar", "RightEar", "BraidTop", "BraidMid", "BraidTie", "BraidTip"]
const IDLE: Array[StringName] = [&"Idle"]

@onready var skeleton: Skeleton3D = $Peasant/Armature/Skeleton3D
@onready var motion: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	var head_index := skeleton.find_bone(&"Head")
	var head := BoneAttachment3D.new()
	head.bone_idx = head_index
	skeleton.add_child(head)
	var face := Node3D.new()
	face.transform = skeleton.get_bone_global_rest(head_index).affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0, 0.63, 0))
	head.add_child(face)
	var source := FaceSource.instantiate()
	for part_name: String in HEAD_PARTS:
		var part := source.get_node(part_name) as MeshInstance3D
		source.remove_child(part)
		face.add_child(part)
	source.free()

	var library := AnimationLibrary.new()
	SkeletalAnimations.add_clips(library, MotionSource, IDLE, skeleton, get_path_to(skeleton), true)
	motion.add_animation_library(&"", library)
	motion.play(&"Idle")
