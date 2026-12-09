extends CharacterBody3D

signal hit_landed(damage: int, direction: Vector3)
signal health_changed(health: int)
signal defeated

enum Attack { BLOCK, DODGE }
enum Outcome { HIT, BLOCKED, EVADED }

const DashTrackShader = preload("res://characters/monster/dash_track.gdshader")
const MAX_HEALTH := 200
const DAMAGE := 15
const MIN_ATTACK_INTERVAL := 5.0
const MAX_ATTACK_INTERVAL := 7.0
const STRIKE_DISTANCE := 1.65
const STRIKE_TIME := 0.13
const DASH_TIME := 0.21
const MIN_DASH_DISTANCE := 0.25
const MAX_TRACKS := 12
const BLOCK_PUSH := 0.7
const BLOCK_COLOR := Color(1.0, 0.16, 0.10)
const DODGE_COLOR := Color(0.14, 0.52, 1.0)
const UPPER_CORPSE_POSITION := Vector3(0.67, 0.79, -0.94)
const UPPER_CORPSE_ROTATION := Vector3(-PI / 2.0, -0.23, -0.13)
const LOWER_CORPSE_POSITION := Vector3(-0.41, 0.41, 0.36)
const LOWER_CORPSE_ROTATION := Vector3(0.86, 0.17, 0.21)

var target: CharacterBody3D
var ground_position: Callable
var health: int = MAX_HEALTH
var looted := false
var next_attack := Attack.BLOCK
var strike_motion: Tween
var hurt_motion: Tween
var split_motion: Tween
var dash_tracks: Array[MeshInstance3D] = []
var mace_glow := create_mace_glow()

@onready var model: Node3D = $Model
@onready var upper_body: Node3D = $Model/UpperBody
@onready var lower_body: Node3D = $Model/LowerBody
@onready var right_arm: Node3D = $Model/UpperBody/RightArm
@onready var left_arm: Node3D = $Model/UpperBody/LeftArm
@onready var mace: Node3D = $Model/UpperBody/RightArm/Mace
@onready var mace_head: MeshInstance3D = $Model/UpperBody/RightArm/Mace/Head
@onready var mace_light: OmniLight3D = $Model/UpperBody/RightArm/Mace/Head/Light/Glow
@onready var resting_mace := mace.rotation
@onready var resting_right_arm := right_arm.rotation
@onready var resting_left_arm := left_arm.rotation
@onready var collision: CollisionShape3D = $CollisionShape3D
@onready var windup: Timer = $Windup
@onready var recovery: Timer = $Recovery
@onready var split_flash: MeshInstance3D = $SplitFlash


func _ready() -> void:
	health_changed.emit(health)
	if health == 0:
		collision.set_deferred(&"disabled", true)
		upper_body.position = UPPER_CORPSE_POSITION
		upper_body.rotation = UPPER_CORPSE_ROTATION
		lower_body.position = LOWER_CORPSE_POSITION
		lower_body.rotation = LOWER_CORPSE_ROTATION
		return
	if is_instance_valid(target):
		face_target(target.global_position - global_position)
		schedule_attack()


func try_block() -> bool:
	if windup.is_stopped() or next_attack != Attack.BLOCK:
		return false
	strike(target.global_position, Outcome.BLOCKED)
	return true


func try_dodge(escape_origin: Vector3) -> bool:
	if windup.is_stopped() or next_attack != Attack.DODGE:
		return false
	strike(escape_origin, Outcome.EVADED)
	return true


func can_be_hit_from(point: Vector3, reach: float) -> bool:
	var radius := (collision.shape as CapsuleShape3D).radius
	var offset := point - global_position
	return health > 0 and Vector2(offset.x, offset.z).length_squared() <= (reach + radius) * (reach + radius)


func can_be_looted() -> bool:
	return health == 0 and not looted and (split_motion == null or not split_motion.is_running())


func loot_position() -> Vector3:
	return global_position - global_basis.z * 1.45


func _on_recovery_timeout() -> void:
	face_target(target.global_position - global_position)
	var blocking_attack := next_attack == Attack.BLOCK
	var windup_arm := Vector3(-0.74, -0.75, -0.65) if blocking_attack else Vector3(-1.91, -0.35, -0.43)
	var windup_mace := Vector3(1.83, 0.10, 0.25) if blocking_attack else Vector3(0.61, -0.24, 0.44)
	strike_motion = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	strike_motion.tween_property(right_arm, "rotation", windup_arm, 0.33)
	strike_motion.tween_property(mace, "rotation", windup_mace, 0.33)
	strike_motion.tween_property(left_arm, "rotation", Vector3(-0.56, 0.14, 0.46), 0.33)
	strike_motion.tween_property(model, "rotation:x", -0.18, 0.33)
	strike_motion.tween_property(model, "rotation:y", -0.34 if blocking_attack else -0.15, 0.33)
	strike_motion.tween_property(model, "position:y", -0.17, 0.33)
	windup.start()
	set_mace_glow(BLOCK_COLOR if blocking_attack else DODGE_COLOR)


func _on_windup_timeout() -> void:
	strike(target.global_position, Outcome.HIT)


func strike(aim_point: Vector3, outcome: Outcome) -> void:
	windup.stop()
	set_mace_glow()
	if strike_motion != null:
		strike_motion.kill()
	var blocking_attack := next_attack == Attack.BLOCK
	var strike_arm := Vector3(-0.95, 0.54, 0.53) if blocking_attack else Vector3(-0.67, 0.36, 0.56)
	var strike_mace := Vector3(2.77, -0.10, -0.21) if blocking_attack else Vector3(3.12, 0.15, 0.02)
	next_attack = Attack.DODGE if blocking_attack else Attack.BLOCK

	# Lock the strike to the target's position at the moment the warning ends.
	var offset := aim_point - global_position
	offset.y = 0.0
	var direction := offset.normalized() if not offset.is_zero_approx() else global_basis.z
	face_target(direction)
	var origin := global_position
	var travel := maxf(offset.length() - STRIKE_DISTANCE, 0.0)
	var destination := origin + direction * travel
	var dashing := travel >= MIN_DASH_DISTANCE
	var attack_time := DASH_TIME if dashing else STRIKE_TIME

	strike_motion = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	strike_motion.tween_method(follow_ground.bind(origin, destination), 0.0, 1.0, attack_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	strike_motion.tween_property(right_arm, "rotation", strike_arm, attack_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	strike_motion.tween_property(mace, "rotation", strike_mace, attack_time)
	strike_motion.tween_property(model, "rotation:x", 0.38 if dashing else 0.22, attack_time)
	strike_motion.tween_property(model, "rotation:y", 0.36 if blocking_attack else 0.10, attack_time)
	strike_motion.tween_property(model, "position:y", -0.25 if dashing else -0.05, attack_time)
	strike_motion.chain().tween_callback(resolve_hit.bind(outcome, direction, origin))
	if outcome == Outcome.EVADED:
		strike_motion.chain().tween_property(model, "rotation:x", 0.54, 0.19)
		strike_motion.tween_property(model, "rotation:y", 0.42, 0.19)
		strike_motion.tween_property(model, "position:y", -0.31, 0.19)
		strike_motion.tween_property(right_arm, "rotation", Vector3(-0.42, 0.53, 0.58), 0.19)
		strike_motion.tween_property(mace, "rotation", Vector3(3.23, 0.19, 0.08), 0.19)
	strike_motion.chain().tween_property(right_arm, "rotation", resting_right_arm, 0.23)
	strike_motion.tween_property(left_arm, "rotation", resting_left_arm, 0.23)
	strike_motion.tween_property(mace, "rotation", resting_mace, 0.23)
	strike_motion.tween_property(model, "rotation:x", 0.0, 0.23)
	strike_motion.tween_property(model, "rotation:y", 0.0, 0.23)
	strike_motion.tween_property(model, "position:y", 0.0, 0.23)
	if outcome == Outcome.BLOCKED:
		strike_motion.tween_method(follow_ground.bind(destination, destination - direction * BLOCK_PUSH), 0.0, 1.0, 0.19)
	schedule_attack()


func follow_ground(weight: float, start: Vector3, end: Vector3) -> void:
	var point := start.lerp(end, weight)
	global_position = ground_position.call(point) if ground_position.is_valid() else point


func schedule_attack() -> void:
	recovery.start(randf_range(MIN_ATTACK_INTERVAL, MAX_ATTACK_INTERVAL) - windup.wait_time)


func resolve_hit(outcome: Outcome, direction: Vector3, origin: Vector3) -> void:
	leave_dash_track(origin, global_position)
	if outcome == Outcome.HIT:
		hit_landed.emit(DAMAGE, direction)


func leave_dash_track(origin: Vector3, destination: Vector3) -> void:
	var offset := destination - origin
	var distance := Vector2(offset.x, offset.z).length()
	if distance < MIN_DASH_DISTANCE:
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.75, distance)
	plane.subdivide_width = 4
	plane.subdivide_depth = ceili(distance * 2.0)
	var center := (origin + destination) * 0.5
	center.y = 0.0
	var yaw := atan2(offset.x, offset.z)
	var rotation_basis := Basis(Vector3.UP, yaw)
	var arrays := plane.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for index in range(vertices.size()):
		var point := center + rotation_basis * vertices[index]
		if ground_position.is_valid():
			point = ground_position.call(point)
		vertices[index].y = point.y + 0.025
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var track_mesh := ArrayMesh.new()
	track_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var track := MeshInstance3D.new()
	track.name = "MonsterDashTrack"
	track.mesh = track_mesh
	track.material_override = create_dash_track_material()
	track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(track, true)
	track.global_position = center
	track.rotation.y = yaw
	dash_tracks.append(track)
	if dash_tracks.size() > MAX_TRACKS:
		dash_tracks.pop_front().queue_free()


static func create_dash_track_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = DashTrackShader
	return material


static func create_mace_glow() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission_energy_multiplier = 0.45
	return material


func face_target(direction: Vector3) -> void:
	rotation.y = atan2(direction.x, direction.z)


func set_mace_glow(color: Color = Color.TRANSPARENT) -> void:
	var active := color.a > 0.0
	if active:
		mace_glow.albedo_color = color
		mace_glow.emission = color
		mace_light.light_color = color
	mace_head.material_override = mace_glow if active else null
	mace_light.visible = active


func stop_attacking() -> void:
	windup.stop()
	recovery.stop()
	set_mace_glow()
	if strike_motion != null:
		strike_motion.kill()


func take_hit(damage: int) -> void:
	if health == 0:
		return
	health = maxi(health - damage, 0)
	health_changed.emit(health)
	if hurt_motion != null:
		hurt_motion.kill()
	if health == 0:
		stop_attacking()
		collision.set_deferred(&"disabled", true)
		play_split()
		defeated.emit()
	else:
		play_recoil()


func play_split() -> void:
	split_flash.scale = Vector3(0.35, 1.0, 1.0)
	split_flash.show()
	split_motion = create_tween().set_parallel()
	split_motion.tween_property(model, "scale", Vector3.ONE, 0.16)
	split_motion.tween_property(model, "rotation", Vector3.ZERO, 0.16)
	split_motion.tween_property(model, "position", Vector3.ZERO, 0.16)
	split_motion.tween_property(right_arm, "rotation", resting_right_arm, 0.20)
	split_motion.tween_property(left_arm, "rotation", resting_left_arm, 0.20)
	split_motion.tween_property(mace, "rotation", resting_mace, 0.20)
	split_motion.tween_property(upper_body, "position", Vector3(0.42, 1.68, -0.43), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	split_motion.tween_property(upper_body, "rotation", Vector3(-0.54, -0.10, -0.32), 0.20)
	split_motion.tween_property(split_flash, "scale", Vector3(1.22, 1.05, 0.9), 0.12)
	split_motion.chain().tween_property(upper_body, "position", UPPER_CORPSE_POSITION, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	split_motion.tween_property(upper_body, "rotation", UPPER_CORPSE_ROTATION, 0.34)
	split_motion.tween_property(lower_body, "position", LOWER_CORPSE_POSITION, 0.31)
	split_motion.tween_property(lower_body, "rotation", LOWER_CORPSE_ROTATION, 0.31)
	split_motion.tween_property(split_flash, "scale", Vector3(1.31, 0.01, 0.05), 0.08)
	split_motion.chain().tween_callback(split_flash.hide)


func play_recoil() -> void:
	hurt_motion = create_tween().set_parallel()
	hurt_motion.tween_property(model, "scale", Vector3(1.06, 0.94, 1.06), 0.08)
	hurt_motion.tween_property(model, "rotation:z", 0.14, 0.08)
	hurt_motion.chain().tween_property(model, "scale", Vector3.ONE, 0.19)
	hurt_motion.tween_property(model, "rotation:z", 0.0, 0.19)
