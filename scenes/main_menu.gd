extends Node3D

const GAME_SCENE := "res://scenes/main.tscn"
const Game = preload("res://scenes/main.gd")
const Autosave = preload("res://persistence/autosave.gd")
const AFTER_KNIGHTS := {
	"position": Vector3(-0.85, 0, 0.85),
	"health": 100,
	"camera_yaw": PI / 2.0,
	"camera_pitch": 0.22,
}
const AFTER_MONSTER_LOOT := {
	"location": Game.MARSH,
	"position": Vector3(7.5, 0, -0.5),
	"health": 100,
	"camera_yaw": PI / 2.0,
	"camera_pitch": 0.22,
	"ambush_defeated": true,
	"monster_defeated": true,
	"monster_position": Vector3(6.0, 0, -0.5),
	"monster_yaw": -PI / 2.0,
	"monster_looted": true,
	"health_potions": 1,
}

@onready var actions: HBoxContainer = $HUD/Actions
@onready var start_button: Button = $HUD/Actions/StartButton
@onready var load_button: Button = $HUD/Actions/LoadButton
@onready var developer_actions: VBoxContainer = $HUD/DeveloperActions
@onready var after_knights_button: Button = $HUD/DeveloperActions/AfterKnights


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	load_button.disabled = Autosave.load_checkpoint().is_empty()
	focus_main_action()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not OS.is_debug_build() or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_F9:
		set_developer_menu_open(not developer_actions.visible)
	elif key.physical_keycode == KEY_ESCAPE and developer_actions.visible:
		set_developer_menu_open(false)
	else:
		return
	get_viewport().set_input_as_handled()


func set_developer_menu_open(open: bool) -> void:
	developer_actions.visible = open
	actions.visible = not open
	if open:
		after_knights_button.grab_focus()
	else:
		focus_main_action()


func focus_main_action() -> void:
	if load_button.disabled:
		start_button.grab_focus()
	else:
		load_button.grab_focus()


func _on_start_button_pressed() -> void:
	start_game({})


func _on_load_button_pressed() -> void:
	var checkpoint := Autosave.load_checkpoint()
	if checkpoint.is_empty():
		load_button.disabled = true
		start_button.grab_focus()
		return
	start_game(checkpoint)


func _on_after_knights_pressed() -> void:
	if OS.is_debug_build():
		start_game(AFTER_KNIGHTS, true)


func _on_after_monster_loot_pressed() -> void:
	if OS.is_debug_build():
		start_game(AFTER_MONSTER_LOOT, true)


func _on_developer_back_pressed() -> void:
	set_developer_menu_open(false)


func start_game(checkpoint: Dictionary, test_session: bool = false) -> void:
	var scene := load(GAME_SCENE) as PackedScene
	if scene == null:
		return

	var game := scene.instantiate() as Game
	game.checkpoint = checkpoint
	game.test_session = test_session
	if get_tree().change_scene_to_node(game) != OK:
		game.free()
