extends CharacterBody3D

signal hit_landed(damage: float, direction: Vector3, parried: bool)
signal health_changed(health: int)
signal defeated

enum Phase { INACTIVE, WAITING, WINDUP, STUNNED, RETREATING }
enum Defense { NONE, EARLY_PARRY, PERFECT_PARRY, DODGE }

const MonsterModel = preload("res://characters/monster/monster_model.gd")
const DashTrackShader = preload("res://characters/monster/dash_track.gdshader")
const MAX_HEALTH := 200
const DAMAGE := 15.0
const MIN_ATTACK_INTERVAL := 1.0
const MAX_ATTACK_INTERVAL := 4.0
const WINDUP_TIME := 1.0
const PERFECT_BLOCK_TIME := 0.5
const PARRY_STRIKE_TIME := 0.10
const STUN_TIME := 2.5
const DODGE_RETRY_TIME := 1.0
const DODGES_TO_END_COMBO := 3
const RETREAT_TIME := 0.38
const RETREAT_DISTANCE := 1.8
const RETREAT_HEIGHT := 0.42
const STRIKE_DISTANCE := 2.6
const CLOSE_DISTANCE := 1.7
const STRIKE_INNER_RADIUS := 1.45
const ATTACK_START_RANGE := 8.0
const ATTACK_TURN_SPEED := TAU
const DASH_DISTANCE := 4.8
const DASH_TIME := 0.30
const FOLLOW_THROUGH := 0.38
const WALK_SPEED := 1.45
const SCENERY_LAYER := 4
const MIN_TRACK_DISTANCE := 0.25
const MAX_TRACKS := 12
const WINDUP_COLOR := Color(0.68, 0.70, 0.74)
const PERFECT_BLOCK_COLOR := Color(1.0, 0.23, 0.18)
const STUN_COLOR := Color(1.0, 0.83, 0.40)

@export_file("*.glb") var appearance_path: String
@export var model_scale := 2.0
@export var body_height := 3.3
@export var body_radius := 0.9
@export var drops_loot := true

var target: CharacterBody3D
var ground_position: Callable
var health: int = MAX_HEALTH
var looted := false
var phase := Phase.INACTIVE
var defense := Defense.NONE
var phase_time_left := 0.0
var follow_through_left := 0.0
var dodge_origin := Vector3.ZERO
var consecutive_dodges := 0
var dash_origin := Vector3.ZERO
var dash_started := false
var dash_distance_left := 0.0
var dash_tracks: Array[MeshInstance3D] = []

@onready var model: MonsterModel = $Model
@onready var collision: CollisionShape3D = $CollisionShape3D
@onready var status_sign: Label3D = $StatusSign


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = body_radius
	shape.height = body_height
	collision.shape = shape
	collision.position.y = body_height * 0.5
	status_sign.position.y = body_height + 0.45
	model.setup(instantiate_appearance())
	health_changed.emit(health)
	if health == 0:
		collision.set_deferred(&"disabled", true)
		if drops_loot and not looted:
			model.fall(true)
		else:
			model.disappear(true)
	elif is_instance_valid(target):
		face_target(horizontal_offset(target.global_position))
		set_pursuit_active(true)


func instantiate_appearance() -> Node3D:
	var appearance := MonsterModel.MotionSource
	var appearance_scale := body_height / 1.8
	if ResourceLoader.exists(appearance_path, "PackedScene"):
		appearance = load(appearance_path) as PackedScene
		appearance_scale = model_scale
	var rig := appearance.instantiate() as Node3D
	rig.scale *= appearance_scale
	return rig


func _physics_process(delta: float) -> void:
	if phase == Phase.INACTIVE or not is_instance_valid(target):
		return
	var previous_time_left := phase_time_left
	phase_time_left = maxf(phase_time_left - delta, 0.0)
	match phase:
		Phase.WAITING:
			approach_or_attack(delta)
		Phase.WINDUP:
			advance_attack(previous_time_left, delta)
		Phase.STUNNED:
			if phase_time_left == 0.0:
				schedule_attack(randf_range(MIN_ATTACK_INTERVAL, MAX_ATTACK_INTERVAL))
				model.locomotion(false)
		Phase.RETREATING:
			retreat(previous_time_left)


func set_pursuit_active(active: bool) -> void:
	if health == 0 or active == (phase != Phase.INACTIVE):
		return
	if active:
		schedule_attack(randf_range(MIN_ATTACK_INTERVAL, MAX_ATTACK_INTERVAL))
	else:
		stop_attacking()


func schedule_attack(interval: float) -> void:
	phase = Phase.WAITING
	phase_time_left = maxf(interval - WINDUP_TIME, 0.0)
	status_sign.hide()


func approach_or_attack(delta: float) -> void:
	var offset := horizontal_offset(target.global_position)
	var distance := offset.length()
	if phase_time_left == 0.0 and distance <= ATTACK_START_RANGE and has_clear_path(target.global_position):
		start_attack()
		return
	if follow_through_left > 0.0:
		follow_through_left = maxf(follow_through_left - delta, 0.0)
		return
	if distance <= CLOSE_DISTANCE:
		model.locomotion(false)
		return
	var before := global_position
	face_target(offset)
	move_over_ground(offset / distance * minf(WALK_SPEED * delta, distance - CLOSE_DISTANCE))
	model.locomotion(horizontal_offset(before).length_squared() > 0.000001)


func start_attack() -> void:
	phase = Phase.WINDUP
	phase_time_left = WINDUP_TIME
	defense = Defense.NONE
	dash_started = false
	dash_distance_left = DASH_DISTANCE
	face_target(horizontal_offset(target.global_position))
	show_sign("!", WINDUP_COLOR)
	model.start_swing(WINDUP_TIME)


func advance_attack(previous_time_left: float, delta: float) -> void:
	# A successful pirouette makes the monster keep aiming at the old position.
	var aim_point := dodge_origin if defense == Defense.DODGE else target.global_position
	var offset := horizontal_offset(aim_point)
	face_target(offset, ATTACK_TURN_SPEED * delta)
	var parried := defense == Defense.EARLY_PARRY or defense == Defense.PERFECT_PARRY
	if not parried and previous_time_left > PERFECT_BLOCK_TIME and phase_time_left <= PERFECT_BLOCK_TIME:
		show_sign("!", PERFECT_BLOCK_COLOR)
	var dash_time := PARRY_STRIKE_TIME if parried else DASH_TIME
	if phase_time_left > dash_time:
		return
	if not dash_started:
		dash_started = true
		dash_origin = global_position
	var distance := offset.length()
	if distance > CLOSE_DISTANCE and global_basis.z.dot(offset) > 0.0:
		var dash_delta := minf(previous_time_left, dash_time) - phase_time_left
		var step := minf(dash_distance_left, minf(DASH_DISTANCE / dash_time * dash_delta, distance - CLOSE_DISTANCE))
		if step > 0.0:
			dash_distance_left -= step
			move_over_ground(global_basis.z * step)
	if phase_time_left == 0.0:
		resolve_attack()


func resolve_attack() -> void:
	leave_dash_track(dash_origin, global_position)
	model.finish_swing(FOLLOW_THROUGH)
	follow_through_left = FOLLOW_THROUGH
	if defense == Defense.DODGE:
		consecutive_dodges += 1
		if consecutive_dodges >= DODGES_TO_END_COMBO:
			consecutive_dodges = 0
			phase = Phase.RETREATING
			phase_time_left = RETREAT_TIME
			follow_through_left = 0.0
			status_sign.hide()
		else:
			schedule_attack(DODGE_RETRY_TIME)
		return
	consecutive_dodges = 0
	var outcome := defense
	schedule_attack(randf_range(MIN_ATTACK_INTERVAL, MAX_ATTACK_INTERVAL))
	if not strike_reaches_target():
		return
	if outcome == Defense.PERFECT_PARRY:
		phase = Phase.STUNNED
		phase_time_left = STUN_TIME
		follow_through_left = 0.0
		show_sign("★", STUN_COLOR)
		model.stagger()
	var damage := DAMAGE
	if outcome == Defense.PERFECT_PARRY:
		damage = 0.0
	elif outcome == Defense.EARLY_PARRY:
		damage *= 0.5
	var direction := horizontal_offset(target.global_position).normalized()
	hit_landed.emit(damage, global_basis.z if direction.is_zero_approx() else direction, outcome != Defense.NONE)


func retreat(previous_time_left: float) -> void:
	var progress := 1.0 - phase_time_left / RETREAT_TIME
	var movement := (previous_time_left - phase_time_left) / RETREAT_TIME * RETREAT_DISTANCE
	move_over_ground(-global_basis.z * movement)
	model.position.y = sin(progress * PI) * RETREAT_HEIGHT
	if phase_time_left == 0.0:
		model.position.y = 0.0
		model.locomotion(false)
		schedule_attack(randf_range(MIN_ATTACK_INTERVAL, MAX_ATTACK_INTERVAL))


func try_parry() -> bool:
	if phase != Phase.WINDUP or defense != Defense.NONE:
		return false
	defense = Defense.PERFECT_PARRY if phase_time_left <= PERFECT_BLOCK_TIME else Defense.EARLY_PARRY
	var offset := horizontal_offset(target.global_position)
	face_target(offset)
	var approach_time := PARRY_STRIKE_TIME if offset.length_squared() > STRIKE_DISTANCE * STRIKE_DISTANCE else 0.0
	phase_time_left = minf(phase_time_left, approach_time)
	status_sign.hide()
	model.hasten_swing(phase_time_left)
	return true


func try_dodge(escape_origin: Vector3) -> bool:
	if phase != Phase.WINDUP or defense != Defense.NONE:
		return false
	defense = Defense.DODGE
	dodge_origin = escape_origin
	return true


func strike_reaches_target() -> bool:
	var point := target.global_position
	var offset := horizontal_offset(point)
	var distance := offset.length_squared()
	if absf(point.y - global_position.y) > 2.0 or distance > STRIKE_DISTANCE * STRIKE_DISTANCE:
		return false
	if distance > STRIKE_INNER_RADIUS * STRIKE_INNER_RADIUS and global_basis.z.dot(offset) < 0.0:
		return false
	return has_clear_path(point)


func has_clear_path(point: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, point + Vector3.UP, SCENERY_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func horizontal_offset(point: Vector3) -> Vector3:
	var offset := point - global_position
	offset.y = 0.0
	return offset


func move_over_ground(step: Vector3) -> void:
	var destination := global_position + step
	if ground_position.is_valid():
		destination = ground_position.call(destination)
	move_and_collide(destination - global_position)


func can_be_hit_from(point: Vector3, reach: float) -> bool:
	var distance := reach + body_radius
	return health > 0 and phase != Phase.INACTIVE and horizontal_offset(point).length_squared() <= distance * distance and has_clear_path(point)


func can_be_looted() -> bool:
	return health == 0 and drops_loot and not looted and not model.is_falling()


func collect_loot() -> void:
	looted = true
	model.disappear()


func loot_position() -> Vector3:
	return global_position - global_basis.z * 1.1


func face_target(direction: Vector3, max_turn: float = PI) -> void:
	if not direction.is_zero_approx():
		rotation.y = rotate_toward(rotation.y, atan2(direction.x, direction.z), max_turn)


func show_sign(mark: String, color: Color) -> void:
	status_sign.text = mark
	status_sign.modulate = color
	status_sign.show()


func stop_attacking() -> void:
	phase = Phase.INACTIVE
	phase_time_left = 0.0
	follow_through_left = 0.0
	consecutive_dodges = 0
	model.position.y = 0.0
	status_sign.hide()
	if health > 0:
		model.locomotion(false)


func take_hit(damage: int) -> void:
	if health == 0:
		return
	health = maxi(health - damage, 0)
	health_changed.emit(health)
	if health == 0:
		stop_attacking()
		collision.set_deferred(&"disabled", true)
		model.fall(false)
		if not drops_loot or looted:
			model.motion.animation_finished.connect(_on_death_animation_finished, CONNECT_ONE_SHOT)
		defeated.emit()
	else:
		model.recoil(phase != Phase.WAITING or follow_through_left > 0.0)


func _on_death_animation_finished(_animation: StringName) -> void:
	model.disappear()


func leave_dash_track(origin: Vector3, destination: Vector3) -> void:
	var offset := destination - origin
	var distance := Vector2(offset.x, offset.z).length()
	if distance < MIN_TRACK_DISTANCE:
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
