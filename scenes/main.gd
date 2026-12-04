extends Node3D

const BlueKnight = preload("res://characters/knights/blue_knight.gd")
const RedKnight = preload("res://characters/knights/red_knight.gd")
const RedKnightScene = preload("res://characters/knights/red_knight.tscn")
const Autosave = preload("res://persistence/autosave.gd")
const TALK_DISTANCE := 1.75

@onready var player: BlueKnight = $BlueKnight
@onready var grandmother: Node3D = $Grandmother
@onready var ambush: Node3D = $Ambush
@onready var talk_prompt: Control = $HUD/TalkPrompt
@onready var dialogue: Control = $HUD/Dialogue
@onready var save_notice: Label = $HUD/SaveNotice

var checkpoint: Dictionary = {}


func _ready() -> void:
	if checkpoint.is_empty():
		return

	remove_grandmother()
	player.position = checkpoint["position"]
	player.health = mini(checkpoint["health"], BlueKnight.MAX_HEALTH)
	player.update_health_label()
	player.follow_camera.yaw = checkpoint["camera_yaw"]
	player.follow_camera.pitch = checkpoint["camera_pitch"]
	player.rotation.y = player.follow_camera.yaw
	player.follow_camera.update_view()


func _physics_process(_delta: float) -> void:
	talk_prompt.visible = not dialogue.visible and can_talk()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"interact"):
		return

	if dialogue.visible:
		finish_dialogue()
	elif can_talk():
		player.in_dialogue = true
		dialogue.show()
		talk_prompt.hide()
	else:
		return
	get_viewport().set_input_as_handled()


func can_talk() -> bool:
	return player.global_position.distance_squared_to(grandmother.global_position) <= TALK_DISTANCE * TALK_DISTANCE


func finish_dialogue() -> void:
	remove_grandmother()
	for marker: Marker3D in ambush.get_children():
		var enemy := RedKnightScene.instantiate() as RedKnight
		enemy.transform = marker.transform
		enemy.target = player
		enemy.attack_landed.connect(player.take_hit)
		enemy.defeated.connect(_on_enemy_defeated)
		ambush.add_child(enemy, true)
		player.opponents.append(enemy)
	player.in_dialogue = false


func remove_grandmother() -> void:
	set_physics_process(false)
	set_process_unhandled_input(false)
	talk_prompt.hide()
	dialogue.hide()
	grandmother.hide()
	grandmother.queue_free()


func _on_enemy_defeated() -> void:
	for opponent in player.opponents:
		if opponent.health > 0:
			return

	var camera := player.follow_camera
	var result := Autosave.save_checkpoint(player.position, player.health, camera.yaw, camera.pitch)
	save_notice.text = "Победа! Игра сохранена." if result == OK else "Победа! Не удалось сохранить игру."
	save_notice.show()
	await get_tree().create_timer(4.0).timeout
	save_notice.hide()
