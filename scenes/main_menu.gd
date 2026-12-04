extends Node3D

const GAME_SCENE := "res://scenes/main.tscn"
const Game = preload("res://scenes/main.gd")
const Autosave = preload("res://persistence/autosave.gd")

@onready var start_button: Button = $HUD/Actions/StartButton
@onready var load_button: Button = $HUD/Actions/LoadButton


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	load_button.disabled = Autosave.load_checkpoint().is_empty()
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


func start_game(checkpoint: Dictionary) -> void:
	var scene := load(GAME_SCENE) as PackedScene
	if scene == null:
		return

	var game := scene.instantiate() as Game
	game.checkpoint = checkpoint
	if get_tree().change_scene_to_node(game) != OK:
		game.free()
