extends Node3D

const GAME_SCENE := "res://scenes/main.tscn"
const Game = preload("res://scenes/main.gd")
const Autosave = preload("res://persistence/autosave.gd")
const ManorQuestState = preload("res://persistence/manor_quest_state.gd")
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
@onready var developer_actions: ScrollContainer = $HUD/DeveloperActions
@onready var after_knights_button: Button = $HUD/DeveloperActions/Buttons/AfterKnights
@onready var continue_manor_button: Button = $HUD/DeveloperActions/Buttons/ContinueManorTest

var manor_test_checkpoint: Dictionary = {}


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	load_button.disabled = Autosave.load_checkpoint().is_empty()
	var saved_test := Autosave.load_checkpoint(Autosave.MANOR_TEST_SAVE_PATH)
	var quest: Variant = saved_test.get("manor_quest")
	var saved_stage: Variant = quest.get("stage") if quest is Dictionary else null
	if saved_stage in ManorQuestState.STAGES and saved_stage not in [ManorQuestState.LOCKED, ManorQuestState.AVAILABLE]:
		manor_test_checkpoint = saved_test
	continue_manor_button.visible = not manor_test_checkpoint.is_empty()
	focus_main_action()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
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
		developer_actions.scroll_vertical = 0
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
	start_game(AFTER_KNIGHTS, true)


func _on_after_monster_loot_pressed() -> void:
	start_game(AFTER_MONSTER_LOOT, true)


func _on_manor_start_pressed() -> void:
	var manor_checkpoint := AFTER_MONSTER_LOOT.duplicate()
	manor_checkpoint["position"] = Vector3(-0.95, 0, 1.1)
	start_game(manor_checkpoint, true, true)


func _on_manor_investigation_pressed() -> void:
	start_manor_checkpoint({"stage": ManorQuestState.INVESTIGATING}, Vector3(-14.9, 0, 0), PI / 2.0)


func _on_manor_before_night_pressed() -> void:
	start_manor_checkpoint({
		"stage": ManorQuestState.READY,
		"clues": ManorQuestState.CLUES,
		"offer": "rejected",
	}, Vector3(8, 0, -4.08), PI)


func _on_manor_report_rescued_pressed() -> void:
	start_manor_report(ManorQuestState.RESCUED, Vector3(8, 0, -4.08), Game.MANOR)


func _on_manor_report_defeated_pressed() -> void:
	start_manor_report(ManorQuestState.DEFEATED, Vector3(-27.46, 0, -3.62), Game.MARSH)


func start_manor_report(outcome: String, position: Vector3, destination: String) -> void:
	start_manor_checkpoint({
		"stage": ManorQuestState.REPORT,
		"outcome": outcome,
		"clues": ManorQuestState.CLUES,
		"offer": "rejected",
	}, position, PI, destination)


func start_manor_checkpoint(quest: Dictionary, position: Vector3, yaw: float, destination: String = Game.MANOR) -> void:
	var manor_checkpoint := AFTER_MONSTER_LOOT.duplicate()
	manor_checkpoint["location"] = destination
	manor_checkpoint["position"] = position
	manor_checkpoint["camera_yaw"] = yaw
	manor_checkpoint["manor_quest"] = quest
	start_game(manor_checkpoint, true, true)


func _on_continue_manor_test_pressed() -> void:
	if not manor_test_checkpoint.is_empty():
		start_game(manor_test_checkpoint, true, true)


func _on_developer_back_pressed() -> void:
	set_developer_menu_open(false)


func start_game(checkpoint: Dictionary, test_session: bool = false, manor_test_session: bool = false) -> void:
	var scene := load(GAME_SCENE) as PackedScene
	if scene == null:
		return

	var game := scene.instantiate() as Game
	game.checkpoint = checkpoint
	game.test_session = test_session
	game.manor_test_session = manor_test_session
	if get_tree().change_scene_to_node(game) != OK:
		game.free()
