extends Node3D

const BlueKnight = preload("res://characters/knights/blue_knight.gd")
const RedKnight = preload("res://characters/knights/red_knight.gd")
const RedKnightScene = preload("res://characters/knights/red_knight.tscn")
const Monster = preload("res://characters/monster/monster.gd")
const MonsterScene = preload("res://characters/monster/monster.tscn")
const MonsterQuest = preload("res://ui/monster_quest.gd")
const Inventory = preload("res://ui/inventory.gd")
const Autosave = preload("res://persistence/autosave.gd")
const TALK_DISTANCE := 1.75
const LOOT_DISTANCE := 2.1

enum Stage { GRANDMOTHER, KNIGHTS, NOTICE, MONSTER, COMPLETE }

@onready var player: BlueKnight = $BlueKnight
@onready var grandmother: Node3D = $Grandmother
@onready var ambush: Node3D = $Ambush
@onready var notice_board: StaticBody3D = $NoticeBoard
@onready var talk_prompt: Label = $HUD/TalkPrompt
@onready var dialogue: Control = $HUD/Dialogue
@onready var monster_quest: MonsterQuest = $HUD/MonsterQuest
@onready var inventory: Inventory = $HUD/Inventory
@onready var monster_health: ProgressBar = $HUD/MonsterHealth
@onready var save_notice: Label = $HUD/SaveNotice
@onready var save_notice_timer: Timer = $HUD/SaveNoticeTimer

var checkpoint: Dictionary = {}
var test_session := false
var stage := Stage.GRANDMOTHER


func _ready() -> void:
	monster_quest.accepted.connect(_on_quest_accepted)
	monster_quest.closed.connect(_on_quest_closed)
	monster_quest.instructions_read.connect(_on_instructions_read)
	inventory.toggle_requested.connect(_on_inventory_toggle)
	inventory.drink_requested.connect(_on_inventory_drink)
	if checkpoint.is_empty():
		return

	remove_grandmother()
	player.position = checkpoint["position"]
	player.health = mini(checkpoint["health"], BlueKnight.MAX_HEALTH)
	player.health_potions = checkpoint.get("health_potions", 0)
	player.update_health_bar()
	player.follow_camera.yaw = checkpoint["camera_yaw"]
	player.follow_camera.pitch = checkpoint["camera_pitch"]
	player.rotation.y = player.follow_camera.yaw
	player.follow_camera.update_view()
	show_notice_board()
	if checkpoint.get("monster_defeated", false):
		stage = Stage.COMPLETE
		restore_monster_corpse()
	if test_session:
		show_save_notice("Тестовый запуск · без автосохранения")


func _physics_process(_delta: float) -> void:
	var near_interaction := false
	match stage:
		Stage.GRANDMOTHER:
			near_interaction = is_near(grandmother)
		Stage.NOTICE:
			near_interaction = is_near(notice_board)
		Stage.COMPLETE:
			near_interaction = can_search_monster()
	talk_prompt.visible = near_interaction and not player.in_dialogue


func _unhandled_input(event: InputEvent) -> void:
	if stage == Stage.NOTICE and monster_quest.visible and event.is_action_pressed(&"ui_cancel"):
		_on_quest_closed()
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed(&"interact"):
		return

	if stage == Stage.GRANDMOTHER:
		if dialogue.visible:
			finish_dialogue()
		elif is_near(grandmother):
			player.in_dialogue = true
			dialogue.show()
			talk_prompt.hide()
		else:
			return
	elif stage == Stage.NOTICE and not monster_quest.visible and is_near(notice_board):
		set_modal_input(true)
		monster_quest.open_notice()
	elif stage == Stage.COMPLETE and can_search_monster():
		player.monster.looted = true
		player.health_potions += 1
		talk_prompt.hide()
		save_progress("Найдено зелье здоровья.")
	else:
		return
	get_viewport().set_input_as_handled()


func is_near(object: Node3D) -> bool:
	return player.global_position.distance_squared_to(object.global_position) <= TALK_DISTANCE * TALK_DISTANCE


func can_search_monster() -> bool:
	var monster := player.monster
	return is_instance_valid(monster) and monster.can_be_looted() and player.global_position.distance_squared_to(monster.loot_position()) <= LOOT_DISTANCE * LOOT_DISTANCE


func finish_dialogue() -> void:
	stage = Stage.KNIGHTS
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
	talk_prompt.hide()
	dialogue.hide()
	grandmother.hide()
	grandmother.queue_free()


func _on_enemy_defeated() -> void:
	for opponent in player.opponents:
		if opponent.health > 0:
			return
	show_notice_board()
	save_progress("Победа!")


func show_notice_board() -> void:
	stage = Stage.NOTICE
	notice_board.process_mode = Node.PROCESS_MODE_INHERIT
	notice_board.show()
	talk_prompt.text = "E — читать объявления"


func set_modal_input(open: bool) -> void:
	player.in_dialogue = open
	player.follow_camera.set_process_input(not open)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	talk_prompt.hide()


func _on_quest_closed() -> void:
	monster_quest.hide()
	set_modal_input(false)


func _on_quest_accepted() -> void:
	if stage != Stage.NOTICE:
		return
	stage = Stage.MONSTER
	var approach := notice_board.global_position - player.global_position
	approach.y = 0.0
	var direction := approach.normalized() if not approach.is_zero_approx() else player.follow_camera.flat_forward()
	var spawn_position := notice_board.global_position + direction * 4.1 + direction.cross(Vector3.UP) * 2.2
	var monster := spawn_monster(spawn_position)

	player.face_position(monster.global_position)
	player.follow_camera.yaw = player.rotation.y
	player.follow_camera.update_view()
	monster_quest.open_instructions()
	get_tree().paused = true


func spawn_monster(world_position: Vector3, defeated: bool = false, yaw: float = 0.0) -> Monster:
	var monster := MonsterScene.instantiate() as Monster
	monster.position = to_local(world_position)
	monster.rotation.y = yaw
	monster.target = player
	if defeated:
		monster.health = 0
	monster.hit_landed.connect(player.take_monster_hit)
	monster.health_changed.connect(_on_monster_health_changed)
	monster.defeated.connect(_on_monster_defeated)
	player.monster = monster
	add_child(monster)
	return monster


func restore_monster_corpse() -> void:
	var corpse_position: Vector3 = checkpoint.get("monster_position", Vector3.INF)
	var corpse_yaw: float = checkpoint.get("monster_yaw", 0.0)
	if not corpse_position.is_finite():
		# Older victories stored only the player's position. Place the corpse nearby.
		corpse_position = player.global_position + player.follow_camera.flat_forward() * 3.0
		corpse_position = corpse_position.clamp(Vector3(-11, 0, -11), Vector3(11, 0, 11))
		var toward_player := player.global_position - corpse_position
		corpse_yaw = atan2(toward_player.x, toward_player.z)
	var corpse := spawn_monster(corpse_position, true, corpse_yaw)
	corpse.looted = checkpoint.get("monster_looted", false)
	talk_prompt.text = "E — обыскать монстра"


func _on_instructions_read() -> void:
	monster_quest.hide()
	set_modal_input(false)
	get_tree().paused = false


func _on_monster_health_changed(health: int) -> void:
	monster_health.max_value = Monster.MAX_HEALTH
	monster_health.value = health
	monster_health.visible = health > 0


func _on_monster_defeated() -> void:
	stage = Stage.COMPLETE
	talk_prompt.text = "E — обыскать монстра"
	save_progress("Победа!")


func _on_inventory_toggle() -> void:
	if inventory.visible:
		inventory.hide()
		set_modal_input(false)
		get_tree().paused = false
	elif not get_tree().paused and not player.in_dialogue and player.health > 0:
		set_modal_input(true)
		inventory.open(player.health, BlueKnight.MAX_HEALTH, player.health_potions)
		get_tree().paused = true


func _on_inventory_drink() -> void:
	if inventory.visible and player.drink_health_potion():
		inventory.refresh(player.health, BlueKnight.MAX_HEALTH, player.health_potions)
		save_progress("Здоровье восстановлено.")


func save_progress(message: String) -> void:
	if test_session:
		show_save_notice(message)
		return
	var camera := player.follow_camera
	var progress := {
		"position": player.position,
		"health": player.health,
		"camera_yaw": camera.yaw,
		"camera_pitch": camera.pitch,
		"monster_defeated": stage == Stage.COMPLETE,
		"health_potions": player.health_potions,
	}
	if stage == Stage.COMPLETE and is_instance_valid(player.monster):
		progress["monster_position"] = player.monster.global_position
		progress["monster_yaw"] = player.monster.rotation.y
		progress["monster_looted"] = player.monster.looted
	var result := Autosave.save_checkpoint(progress)
	show_save_notice(message + (" Игра сохранена." if result == OK else " Не удалось сохранить игру."))


func show_save_notice(message: String) -> void:
	save_notice.text = message
	save_notice.show()
	save_notice_timer.start()
