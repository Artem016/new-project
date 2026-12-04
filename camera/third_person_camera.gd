extends Camera3D

const MOUSE_SENSITIVITY := 0.003
const FOLLOW_DISTANCE := 4.0
const SHOULDER_OFFSET := 0.7
const FOCUS_HEIGHT := 1.5

@export var target: Node3D

var yaw: float
var pitch := 0.22


func _ready() -> void:
	yaw = target.rotation.y
	update_view()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	update_view()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
	elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event.is_action_pressed(&"attack"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		yaw = wrapf(yaw - event.screen_relative.x * MOUSE_SENSITIVITY, -PI, PI)
		pitch = clampf(pitch + event.screen_relative.y * MOUSE_SENSITIVITY, -0.12, 0.62)


func flat_forward() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func update_view() -> void:
	var forward := flat_forward()
	var right := forward.cross(Vector3.UP)
	var focus := target.global_position + Vector3.UP * FOCUS_HEIGHT + right * SHOULDER_OFFSET
	global_position = focus - forward * (FOLLOW_DISTANCE * cos(pitch)) + Vector3.UP * (FOLLOW_DISTANCE * sin(pitch))
	look_at(focus, Vector3.UP)
