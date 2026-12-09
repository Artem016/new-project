extends ColorRect

signal closed
signal stone_removed

const ROTATION_SPEED := 0.012
const GEM_FACING_LIMIT := 0.72

@onready var preview: Control = %Preview
@onready var ring: Node3D = %Ring
@onready var gem: MeshInstance3D = %Gem
@onready var camera: Camera3D = %Camera
@onready var interaction: Button = %RemoveStone
@onready var confirmation: Control = %Confirmation
@onready var cancel_button: Button = %CancelRemoval
@onready var back_button: Button = %Back


func _ready() -> void:
	# The exported scene instance can lose its root anchors.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func open(has_stone: bool) -> void:
	ring.rotation = Vector3(-0.45, 1.45, -0.23)
	gem.visible = has_stone
	confirmation.hide()
	show()
	preview.grab_focus()
	refresh_prompt()


func back() -> void:
	if confirmation.visible:
		cancel_removal()
		return
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and interaction.visible and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		ask_to_remove()


func rotate_preview(event: InputEvent) -> void:
	if confirmation.visible:
		return
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		rotate_ring(event.relative)
		preview.accept_event()
	elif event.is_action_pressed(&"ui_left"):
		rotate_ring(Vector2(-14, 0))
		preview.accept_event()
	elif event.is_action_pressed(&"ui_right"):
		rotate_ring(Vector2(14, 0))
		preview.accept_event()
	elif event.is_action_pressed(&"ui_up"):
		rotate_ring(Vector2(0, -14))
		preview.accept_event()
	elif event.is_action_pressed(&"ui_down"):
		rotate_ring(Vector2(0, 14))
		preview.accept_event()


func rotate_ring(offset: Vector2) -> void:
	ring.rotate_y(offset.x * ROTATION_SPEED)
	ring.rotate_x(offset.y * ROTATION_SPEED)
	refresh_prompt()


func refresh_prompt() -> void:
	if not is_node_ready():
		return
	var to_camera := (camera.global_position - gem.global_position).normalized()
	interaction.visible = is_visible_in_tree() and gem.visible and not confirmation.visible and gem.global_basis.y.normalized().dot(to_camera) >= GEM_FACING_LIMIT
	if interaction.visible:
		var point := camera.unproject_position(gem.global_position)
		interaction.position = preview.position + point - Vector2(interaction.size.x * 0.5, interaction.size.y + 10.0)


func ask_to_remove() -> void:
	if not interaction.visible:
		return
	confirmation.show()
	interaction.hide()
	cancel_button.grab_focus()


func cancel_removal() -> void:
	confirmation.hide()
	preview.grab_focus()
	refresh_prompt()


func remove_stone() -> void:
	if not confirmation.visible or not gem.visible:
		return
	gem.hide()
	confirmation.hide()
	interaction.hide()
	back_button.grab_focus()
	stone_removed.emit()
