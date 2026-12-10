extends StaticBody3D

const SkeletalAnimations = preload("res://characters/skeletal_animations.gd")
const MotionSource = preload("res://assets/characters/universal_animation_library/UAL1_Standard.glb")
const Face = preload("res://assets/characters/universal_base_characters/RangerFace.gltf")
const IDLE: Array[StringName] = [&"Idle"]

@export var clothing_tint := Color.WHITE

@onready var skeleton: Skeleton3D = $Ranger/Armature/Skeleton3D
@onready var motion: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	if clothing_tint != Color.WHITE:
		tint_clothing()
	var bone := skeleton.find_bone(&"Head")
	var head := BoneAttachment3D.new()
	head.bone_idx = bone
	skeleton.add_child(head)
	var face := Face.instantiate() as Node3D
	face.transform = skeleton.get_bone_global_rest(bone).affine_inverse()
	head.add_child(face)

	var library := AnimationLibrary.new()
	SkeletalAnimations.add_clips(library, MotionSource, IDLE, skeleton, get_path_to(skeleton))
	motion.add_animation_library(&"", library)
	motion.play(&"Idle")


func tint_clothing() -> void:
	var cloth: StandardMaterial3D
	for part: MeshInstance3D in skeleton.get_children():
		for index in range(part.mesh.get_surface_count()):
			var source := part.mesh.surface_get_material(index) as StandardMaterial3D
			if source == null or source.resource_name != "MI_Ranger":
				continue
			if cloth == null:
				cloth = source.duplicate() as StandardMaterial3D
				cloth.albedo_color *= clothing_tint
			part.set_surface_override_material(index, cloth)
