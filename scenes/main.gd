extends Node3D

const BlueKnight = preload("res://characters/knights/blue_knight.gd")
const RedKnight = preload("res://characters/knights/red_knight.gd")
const RedKnightScene = preload("res://characters/knights/red_knight.tscn")
const Monster = preload("res://characters/monster/monster.gd")
const MonsterScene = preload("res://characters/monster/monster.tscn")
const ForestMonsterScene = preload("res://characters/monster/forest_monster.tscn")
const MonsterQuest = preload("res://ui/monster_quest.gd")
const Inventory = preload("res://ui/inventory.gd")
const LootMarkers = preload("res://ui/loot_markers.gd")
const LootChest = preload("res://scenes/environment/props/loot_chest.gd")
const PauseMenu = preload("res://ui/pause_menu.gd")
const Autosave = preload("res://persistence/autosave.gd")
const WorldLocation = preload("res://scenes/environment/location.gd")
const MaterialWarmup = preload("res://scenes/environment/material_warmup.gd")
const Minimap = preload("res://ui/minimap.gd")
const DialogueWheel = preload("res://ui/dialogue_wheel.gd")
const ElizabethDialogue = preload("res://dialogue/elizabeth_dialogue.gd")
const ElderDialogue = preload("res://dialogue/elder_dialogue.gd")
const TALK_DISTANCE := 1.75
const TRAIL_DISTANCE := 3.2
const MARSH := "marsh"
const WOODLAND := "woodland"
const LOCATIONS := {
	MARSH: {"scene": "res://scenes/swamp/marsh_village.tscn", "title": "Болотная деревня"},
	WOODLAND: {"scene": "res://scenes/woodland/pine_woodland.tscn", "title": "Сосновый бор"},
}

enum Stage { GRANDMOTHER, KNIGHTS, NOTICE, MONSTER, COMPLETE }

@onready var player: BlueKnight = $BlueKnight
@onready var story: Node3D = $VillageStory
@onready var grandmother: Node3D = $VillageStory/Grandmother
@onready var ambush: Node3D = $VillageStory/Ambush
@onready var notice_board: StaticBody3D = $VillageStory/NoticeBoard
@onready var location_holder: Node3D = $Location
@onready var ground: MeshInstance3D = $Ground
@onready var ground_collision: CollisionShape3D = $Ground/GroundBody/CollisionShape3D
@onready var marsh_ground_material: Material = ground.material_override
@onready var sky: Environment = $WorldEnvironment.environment
@onready var sun: DirectionalLight3D = $Sun
@onready var minimap: Minimap = $HUD/Minimap
@onready var location_name: Label = $HUD/LocationName
@onready var loading_screen: Control = $HUD/LocationLoading
@onready var loading_destination: Label = $HUD/LocationLoading/Center/Contents/Destination
@onready var loading_status: Label = $HUD/LocationLoading/Center/Contents/Status
@onready var talk_prompt: Label = $HUD/TalkPrompt
@onready var dialogue: Control = $HUD/Dialogue
@onready var dialogue_wheel: DialogueWheel = $HUD/DialogueWheel
@onready var monster_quest: MonsterQuest = $HUD/MonsterQuest
@onready var inventory: Inventory = $HUD/Inventory
@onready var loot_markers: LootMarkers = $HUD/LootMarkers
@onready var pause_menu: PauseMenu = $HUD/PauseMenu
@onready var monster_health: ProgressBar = $HUD/MonsterHealth
@onready var save_notice: Label = $HUD/SaveNotice
@onready var save_notice_timer: Timer = $HUD/SaveNoticeTimer

var checkpoint: Dictionary = {}
var test_session := false
var stage := Stage.GRANDMOTHER
var location: WorldLocation
var location_id := MARSH
var loading_location := false
var visited_locations: Dictionary[String, WorldLocation] = {}
var doll_marker := false
var doll_collected := false
var doll_returned := false
var village_monster: Monster
var forest_monster: Monster
var elder_monster: Monster
var forest_monster_defeated := false
var elder_monster_defeated := false
var opened_chests := PackedStringArray()
var visited_houses := PackedStringArray()
var active_dialogue_partner: Node3D
var ring_quest_started := false
var ring_found := false
var ring_returned := false
var ring_stone_removed := false


func _ready() -> void:
	monster_quest.accepted.connect(_on_quest_accepted)
	monster_quest.closed.connect(_on_quest_closed)
	monster_quest.instructions_read.connect(_on_instructions_read)
	inventory.toggle_requested.connect(_on_inventory_toggle)
	inventory.drink_requested.connect(_on_inventory_drink)
	inventory.ring_stone_removed.connect(_on_ring_stone_removed)
	pause_menu.resume_requested.connect(_on_pause_resume)
	pause_menu.graphics_changed.connect(apply_graphics_settings)
	dialogue_wheel.closed.connect(_on_dialogue_closed)
	dialogue_wheel.action_requested.connect(_on_dialogue_action)
	if not checkpoint.is_empty():
		restore_checkpoint()
	apply_graphics_settings()
	var saved_location := WOODLAND if checkpoint.get("location") == WOODLAND else MARSH
	load_location(saved_location)


func _exit_tree() -> void:
	for visited in visited_locations.values():
		if visited != location:
			visited.free()


func restore_checkpoint() -> void:
	doll_returned = checkpoint.get("doll_returned", false)
	doll_collected = doll_returned or checkpoint.get("doll_collected", false)
	doll_marker = doll_collected or checkpoint.get("doll_marker", false)
	forest_monster_defeated = checkpoint.get("forest_monster_defeated", false)
	elder_monster_defeated = checkpoint.get("elder_monster_defeated", false)
	player.position = checkpoint["position"]
	player.health = minf(checkpoint["health"], BlueKnight.MAX_HEALTH)
	player.health_potions = checkpoint.get("health_potions", 0)
	player.gold = checkpoint.get("gold", 0)
	var saved_chests: PackedStringArray = checkpoint.get("opened_chests", PackedStringArray())
	opened_chests = saved_chests.duplicate()
	var saved_houses: PackedStringArray = checkpoint.get("visited_houses", PackedStringArray())
	visited_houses = saved_houses.duplicate()
	ring_returned = checkpoint.get("ring_returned", false)
	ring_found = ring_returned or checkpoint.get("ring_found", false)
	ring_quest_started = ring_returned or checkpoint.get("ring_quest_started", false)
	ring_stone_removed = ring_found and checkpoint.get("ring_stone_removed", false)
	player.update_health_bar()
	player.follow_camera.yaw = checkpoint["camera_yaw"]
	player.follow_camera.pitch = checkpoint["camera_pitch"]
	player.rotation.y = player.follow_camera.yaw
	player.follow_camera.update_view()
	if checkpoint.get("ambush_defeated", true):
		remove_grandmother()
		show_notice_board()
		if checkpoint.get("monster_defeated", false):
			stage = Stage.COMPLETE
			restore_monster_corpse()
	if test_session:
		show_save_notice("Тестовый запуск · без автосохранения")


func _physics_process(_delta: float) -> void:
	update_loot_markers()
	var prompt := ""
	var door: WorldLocation.VillageHouse
	if is_instance_valid(location):
		location.update_interiors(player.global_position)
		door = location.nearby_door(player.global_position)
		var house := location.house_at(player.global_position)
		if player.health > 0 and house != null and not house.visited:
			house.visited = true
			visited_houses.append(house_visit_id(house))
			minimap.refresh_houses(not ring_found)
			save_exploration_progress("")
		if location_id == WOODLAND and is_instance_valid(forest_monster) and forest_monster.health > 0:
			forest_monster.set_pursuit_active(player.health > 0 and house == null)
		if location_id == MARSH and is_instance_valid(elder_monster) and elder_monster.health > 0:
			elder_monster.set_pursuit_active(player.health > 0 and house == null)
	if player.health > 0 and not player.in_dialogue and is_instance_valid(location):
		if near_trail_exit():
			prompt = "Переход откроется после боя"
			if can_travel():
				prompt = "E — в Сосновый бор" if location_id == MARSH else "E — в Болотную деревню"
		elif can_talk_to(location.dialogue_partner):
			prompt = "E — поговорить с девочкой"
		elif can_talk_to(location.elder):
			prompt = "E — поговорить со стариком"
		elif can_pick_up_doll():
			prompt = "E — взять куклу"
		elif loot_markers.focused_target != null:
			prompt = "Открыть сундук" if loot_markers.focused_target is LootChest else "Обыскать монстра"
		elif door != null:
			if door.is_open:
				prompt = "E — закрыть дверь" if door.can_close_door(player.global_position) else "Отойдите от двери"
			else:
				prompt = "E — открыть дверь"
		elif location_id == MARSH:
			match stage:
				Stage.GRANDMOTHER:
					if is_near(grandmother):
						prompt = "E — поговорить"
				Stage.NOTICE:
					if is_near(notice_board):
						prompt = "E — читать объявления"
	talk_prompt.text = prompt
	talk_prompt.visible = not prompt.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if player.health <= 0 or loading_location:
		return
	if stage == Stage.NOTICE and monster_quest.visible and event.is_action_pressed(&"ui_cancel"):
		_on_quest_closed()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"ui_cancel") and not player.in_dialogue:
		get_viewport().set_input_as_handled()
		set_modal_input(true)
		get_tree().paused = true
		pause_menu.open()
		return
	if not event.is_action_pressed(&"interact"):
		return
	if not player.in_dialogue and near_trail_exit():
		if can_travel():
			load_location(WOODLAND if location_id == MARSH else MARSH, true)
		get_viewport().set_input_as_handled()
		return
	if not player.in_dialogue and is_instance_valid(location):
		if can_talk_to(location.dialogue_partner):
			open_elizabeth_dialogue()
			get_viewport().set_input_as_handled()
			return
		if can_talk_to(location.elder):
			open_elder_dialogue()
			get_viewport().set_input_as_handled()
			return
		if can_pick_up_doll():
			pick_up_doll()
			get_viewport().set_input_as_handled()
			return
		if search_focused_loot():
			get_viewport().set_input_as_handled()
			return
		var door := location.nearby_door(player.global_position)
		if door != null:
			door.toggle_door(player.global_position)
			get_viewport().set_input_as_handled()
			return
	if location_id != MARSH:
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
	else:
		return
	get_viewport().set_input_as_handled()


func is_near(object: Node3D) -> bool:
	return player.global_position.distance_squared_to(object.global_position) <= TALK_DISTANCE * TALK_DISTANCE


func near_trail_exit() -> bool:
	return is_instance_valid(location) and player.global_position.distance_squared_to(location.trail_exit.global_position) <= TRAIL_DISTANCE * TRAIL_DISTANCE


func can_travel() -> bool:
	return stage != Stage.KNIGHTS and stage != Stage.MONSTER


func can_talk_to(partner: Node3D) -> bool:
	if not is_instance_valid(partner) or not can_travel():
		return false
	var house := partner.get_parent() as WorldLocation.VillageHouse
	return house.contains_interior(player.global_position) and is_near(partner)


func open_elizabeth_dialogue() -> void:
	var start := ElizabethDialogue.START
	var speaker := ElizabethDialogue.SPEAKER
	if doll_marker:
		start = &"found" if doll_collected else &"waiting"
		speaker = "Элизабет"
	if doll_returned:
		start = &"returned"
	open_villager_dialogue(location.dialogue_partner, ElizabethDialogue.LINES, start, speaker, 0.44)


func open_elder_dialogue() -> void:
	var start := &"request"
	if ring_returned:
		start = &"returned_without_stone" if ring_stone_removed else &"returned"
	elif ring_found:
		start = &"found_without_stone" if ring_stone_removed else &"found"
	elif ring_quest_started:
		start = &"waiting"
	open_villager_dialogue(location.elder, ElderDialogue.LINES, start, ElderDialogue.SPEAKER, 0.28)


func open_villager_dialogue(partner: Node3D, lines: Dictionary, start: StringName, speaker: String, look_below: float) -> void:
	active_dialogue_partner = partner
	var focus: Node3D = partner.get_node("Focus")
	set_modal_input(true)
	get_tree().paused = true
	var camera := player.follow_camera
	player.model.hide()
	camera.global_position = focus.global_position + partner.global_basis * Vector3(0.36, 0.25, 1.46)
	camera.look_at(focus.global_position - Vector3.UP * look_below, Vector3.UP)
	dialogue_wheel.open(lines, start, speaker)


func _on_dialogue_closed(completed: bool) -> void:
	var was_elizabeth := active_dialogue_partner == location.dialogue_partner
	active_dialogue_partner = null
	get_tree().paused = false
	player.model.show()
	player.follow_camera.update_view()
	set_modal_input(false)
	if not completed or not was_elizabeth:
		return
	if not doll_marker:
		doll_marker = true
		update_doll_markers()
		if can_save_exploration():
			save_progress("Дальний дом отмечен на карте.")


func _on_dialogue_action(action: StringName) -> void:
	match action:
		&"return_doll":
			if doll_collected and not doll_returned:
				doll_returned = true
				player.health_potions += 1
				update_doll_markers()
				save_doll_progress("Получено зелье здоровья.")
		&"accept_ring_quest":
			ring_quest_started = true
			update_elder_marker()
			save_exploration_progress("Найди кольцо в домах на болоте.")
		&"return_ring":
			if ring_found and not ring_returned:
				ring_quest_started = true
				ring_returned = true
				update_elder_marker()
				if ring_stone_removed:
					spawn_elder_monster()
					save_exploration_progress("Кольцо возвращено. У дома появился монстр.")
				else:
					player.health_potions += 1
					save_exploration_progress("Кольцо возвращено. Получено зелье здоровья.")


func update_elder_marker() -> void:
	var show_elder := not ring_returned and (not ring_quest_started or ring_found)
	minimap.set_elder_marker(location.elder if show_elder else null)


func update_doll_markers() -> void:
	var target: Node3D
	var show_doll := doll_marker and not doll_collected
	if show_doll:
		target = location.doll if location_id == WOODLAND else location.trail_exit
	if is_instance_valid(location.doll):
		location.doll.visible = show_doll
	minimap.set_doll_marker(target)
	minimap.set_elizabeth_marker(location.dialogue_partner if not show_doll and not doll_returned else null)
	minimap.refresh_houses(not ring_found)


func can_pick_up_doll() -> bool:
	if not doll_marker or doll_collected or location_id != WOODLAND or not is_instance_valid(location.doll):
		return false
	var house := location.doll.get_parent() as WorldLocation.VillageHouse
	return house.contains_interior(player.global_position) and is_near(location.doll)


func pick_up_doll() -> void:
	doll_collected = true
	update_doll_markers()
	save_doll_progress("Кукла найдена.")
	spawn_forest_monster()


func spawn_forest_monster() -> void:
	if not doll_collected or forest_monster_defeated or is_instance_valid(forest_monster):
		return
	forest_monster = ForestMonsterScene.instantiate() as Monster
	forest_monster.position = ground_position(location.forest_monster_spawn.global_position)
	forest_monster.ground_position = location.ground_position
	forest_monster.hit_landed.connect(player.take_monster_hit)
	forest_monster.health_changed.connect(_on_monster_health_changed.bind(forest_monster))
	forest_monster.defeated.connect(_on_forest_monster_defeated)
	location.add_child(forest_monster)
	forest_monster.target = player
	forest_monster.face_target(player.global_position - forest_monster.global_position)
	apply_graphics_settings()
	update_active_monsters()


func _on_forest_monster_defeated() -> void:
	forest_monster_defeated = true
	save_doll_progress("Монстр в бору побеждён.")


func spawn_elder_monster() -> void:
	if not ring_returned or not ring_stone_removed or elder_monster_defeated or is_instance_valid(elder_monster):
		return
	if not is_instance_valid(location.elder_monster_spawn):
		return
	elder_monster = MonsterScene.instantiate() as Monster
	elder_monster.position = location.to_local(ground_position(location.elder_monster_spawn.global_position))
	elder_monster.ground_position = location.ground_position
	elder_monster.hit_landed.connect(player.take_monster_hit)
	elder_monster.health_changed.connect(_on_monster_health_changed.bind(elder_monster))
	elder_monster.defeated.connect(_on_elder_monster_defeated)
	elder_monster.drops_loot = false
	location.add_child(elder_monster)
	elder_monster.target = player
	elder_monster.face_target(player.global_position - elder_monster.global_position)
	elder_monster.set_pursuit_active(location.house_at(player.global_position) == null)
	update_active_monsters()


func _on_elder_monster_defeated() -> void:
	elder_monster_defeated = true
	save_exploration_progress("Монстр у дома старика побеждён.")


func save_doll_progress(message: String) -> void:
	if can_save_exploration():
		save_progress(message)
		return
	# Record the doll without replacing the position or story progress of an older victory.
	var result := Autosave.save_doll_progress(forest_monster_defeated, doll_returned)
	show_save_notice(message + (" Игра сохранена." if result == OK else " Не удалось сохранить игру."))


func can_save_exploration() -> bool:
	return test_session or stage >= Stage.NOTICE or not Autosave.load_checkpoint().get("ambush_defeated", false)


func save_exploration_progress(message: String) -> void:
	if can_travel() and can_save_exploration():
		save_progress(message)
	elif not message.is_empty():
		show_save_notice(message)


func house_visit_id(house: WorldLocation.VillageHouse) -> String:
	return "%s/%s" % [location_id, house.name]


func load_location(destination: String, travelling: bool = false) -> void:
	loading_location = true
	set_modal_input(true)
	get_tree().paused = true
	var destination_title: String = LOCATIONS[destination].title
	var scene_path: String = LOCATIONS[destination].scene
	loading_destination.text = destination_title
	loading_status.text = "Загрузка локации…"
	loading_screen.show()

	var shown_at := Time.get_ticks_msec()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	await get_tree().process_frame
	var first_visit := not visited_locations.has(destination)
	var next_location := visited_locations.get(destination) as WorldLocation
	if first_visit:
		var scene := load(scene_path) as PackedScene
		if scene != null:
			next_location = scene.instantiate() as WorldLocation

	if next_location == null:
		loading_status.text = "Не удалось загрузить локацию"
		await get_tree().create_timer(1.5).timeout
		end_location_loading()
		if location == null:
			get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		return

	if location != null and location != next_location:
		if location_id == WOODLAND and is_instance_valid(forest_monster):
			forest_monster.set_pursuit_active(false)
		if location_id == MARSH and is_instance_valid(elder_monster):
			elder_monster.set_pursuit_active(false)
		location_holder.remove_child(location)
	location = next_location
	location_id = destination
	if location.get_parent() == null:
		if first_visit and not visited_locations.is_empty():
			var visited: WorldLocation = visited_locations.values()[0]
			location.house_models = visited.house_models
			location.house_floors = visited.house_floors
		location_holder.add_child(location)
		for house: WorldLocation.VillageHouse in location.houses.get_children():
			if house.loot_chest != null and not house.loot_chest.opened and house.loot_chest.loot_id in opened_chests:
				house.loot_chest.open_chest(true)
			var visit_id := house_visit_id(house)
			house.visited = visit_id in visited_houses
			var collected_doll_here := doll_collected and is_instance_valid(location.doll) and location.doll.get_parent() == house
			if not house.visited and (collected_doll_here or (house.loot_chest != null and house.loot_chest.opened)):
				house.visited = true
				visited_houses.append(visit_id)
	visited_locations[destination] = location
	var in_marsh := location_id == MARSH
	update_active_monsters()
	story.visible = in_marsh
	story.process_mode = Node.PROCESS_MODE_INHERIT if in_marsh else Node.PROCESS_MODE_DISABLED
	ground.mesh = location.terrain.mesh
	ground_collision.shape = location.terrain.collision
	player.ground_bounds = ground.global_transform * ground.get_aabb()
	ground.material_override = marsh_ground_material if in_marsh else location.terrain_material
	if in_marsh:
		if is_instance_valid(grandmother):
			grandmother.position = ground_position(grandmother.position)
		notice_board.position = ground_position(notice_board.position)
		if is_instance_valid(village_monster):
			var corpse_ground := ground_position(village_monster.position)
			village_monster.position = location.accessible_spawn(corpse_ground)
	sky.fog_density = 0.018 if in_marsh else 0.011
	sky.fog_height_density = 0.075 if in_marsh else 0.038
	sky.ambient_light_energy = 0.53 if in_marsh else 0.64
	minimap.set_location(location)
	update_doll_markers()
	update_elder_marker()
	location_name.text = destination_title

	if travelling:
		var facing := -1.0 if in_marsh else 1.0
		player.global_position = location.trail_exit.global_position + Vector3(facing * 4.1, 0.0, 0.0)
		player.velocity = Vector3.ZERO
		player.burst_time_left = 0.0
		player.follow_camera.yaw = facing * PI / 2.0
		player.rotation.y = player.follow_camera.yaw
	var landing := ground_position(player.global_position)
	player.global_position = location.accessible_spawn(landing) + Vector3.UP * 0.06
	if in_marsh:
		spawn_elder_monster()
	else:
		spawn_forest_monster()
	location.update_interiors(player.global_position)
	apply_graphics_settings()
	player.follow_camera.update_view()
	if first_visit and DisplayServer.get_name() != "headless":
		await warm_location_materials()
	var remaining := (120 - (Time.get_ticks_msec() - shown_at)) / 1000.0
	if remaining > 0.0:
		await get_tree().create_timer(remaining).timeout
	await get_tree().process_frame
	end_location_loading()
	# An early trip in a new game must preserve an existing victory checkpoint.
	if travelling and can_save_exploration():
		save_progress("Переход завершён.")


func warm_location_materials() -> void:
	var warmup := MaterialWarmup.new()
	add_child(warmup)
	var sources: Array[Node] = [location]
	var opponents := Node3D.new()
	if visited_locations.size() == 1:
		opponents.add_child(RedKnightScene.instantiate())
		for scene: PackedScene in [MonsterScene, ForestMonsterScene]:
			var monster := scene.instantiate() as Monster
			opponents.add_child(monster.instantiate_appearance())
			monster.free()
		var track := MeshInstance3D.new()
		track.mesh = PlaneMesh.new()
		track.material_override = Monster.create_dash_track_material()
		opponents.add_child(track)
		sources.append(opponents)
		sources.append(story)
	warmup.prepare(sources, sun, sky)
	opponents.free()
	await RenderingServer.frame_post_draw
	warmup.queue_free()


func end_location_loading() -> void:
	loading_screen.hide()
	loading_location = false
	set_modal_input(false)
	get_tree().paused = false


func ground_position(point: Vector3) -> Vector3:
	return location.ground_position(point) if is_instance_valid(location) else point


func update_loot_markers() -> void:
	if player.in_dialogue or player.health <= 0 or loading_location or not is_instance_valid(location):
		loot_markers.clear_targets()
		return
	var targets: Dictionary[Node3D, Vector3] = {}
	for house: WorldLocation.VillageHouse in location.houses.get_children():
		var chest := house.loot_chest
		if chest != null and chest.has_loot(not ring_found) and house.contains_interior(player.global_position):
			targets[chest] = chest.marker_position()
	if location_id == MARSH and stage == Stage.COMPLETE and is_instance_valid(village_monster) and village_monster.can_be_looted():
		targets[village_monster] = village_monster.loot_position() + Vector3.UP * 0.6
	loot_markers.update_targets(player.follow_camera, player.global_position, targets)


func search_focused_loot() -> bool:
	var target := loot_markers.focused_target
	if target is LootChest and target.has_loot(not ring_found):
		var chest := target as LootChest
		var rewards := PackedStringArray()
		if not chest.opened:
			chest.open_chest()
			opened_chests.append(chest.loot_id)
			player.gold += chest.gold
			player.health_potions += chest.health_potions
			if chest.gold > 0:
				rewards.append("Золото +%d" % chest.gold)
			if chest.health_potions > 0:
				rewards.append("Зелье здоровья +%d" % chest.health_potions)
		if chest.has_ring and not ring_found:
			ring_found = true
			rewards.append("Кольцо старика")
			update_elder_marker()
		minimap.refresh_houses(not ring_found)
		save_exploration_progress(" · ".join(rewards))
	elif target == village_monster and is_instance_valid(village_monster) and village_monster.can_be_looted():
		village_monster.collect_loot()
		player.health_potions += 1
		save_progress("Найдено зелье здоровья.")
	else:
		return false
	loot_markers.clear_targets()
	talk_prompt.hide()
	return true


func finish_dialogue() -> void:
	stage = Stage.KNIGHTS
	remove_grandmother()
	for marker: Marker3D in ambush.get_children():
		var enemy := RedKnightScene.instantiate() as RedKnight
		enemy.transform = marker.transform
		enemy.position = ground_position(enemy.position) + Vector3.UP * 0.04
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


func set_modal_input(open: bool) -> void:
	player.in_dialogue = open
	player.follow_camera.set_process_input(not open)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	talk_prompt.hide()
	loot_markers.clear_targets()


func _on_pause_resume() -> void:
	pause_menu.hide()
	set_modal_input(false)
	get_tree().paused = false


func apply_graphics_settings() -> void:
	var lights_enabled := pause_menu.lights_enabled
	sun.shadow_enabled = pause_menu.shadows_enabled and lights_enabled
	for light: Node3D in get_tree().get_nodes_in_group(&"world_lights"):
		light.visible = lights_enabled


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


func spawn_monster(world_position: Vector3, defeated: bool = false, yaw: float = 0.0, looted: bool = false) -> Monster:
	var monster := MonsterScene.instantiate() as Monster
	monster.position = to_local(ground_position(world_position))
	monster.ground_position = ground_position
	monster.rotation.y = yaw
	monster.target = player
	if defeated:
		monster.health = 0
		monster.looted = looted
	monster.hit_landed.connect(player.take_monster_hit)
	monster.health_changed.connect(_on_monster_health_changed.bind(monster))
	monster.defeated.connect(_on_monster_defeated)
	village_monster = monster
	story.add_child(monster)
	apply_graphics_settings()
	update_active_monsters()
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
	spawn_monster(corpse_position, true, corpse_yaw, checkpoint.get("monster_looted", false))


func _on_instructions_read() -> void:
	monster_quest.hide()
	set_modal_input(false)
	get_tree().paused = false


func update_active_monsters() -> void:
	player.monsters.clear()
	if location_id == MARSH:
		if is_instance_valid(village_monster):
			player.monsters.append(village_monster)
		if is_instance_valid(elder_monster):
			player.monsters.append(elder_monster)
	elif is_instance_valid(forest_monster):
		player.monsters.append(forest_monster)
	refresh_monster_health()


func _on_monster_health_changed(health: int, monster: Monster) -> void:
	refresh_monster_health(monster if health > 0 else null)


func refresh_monster_health(focused: Monster = null) -> void:
	if not is_instance_valid(focused):
		for monster in player.monsters:
			if is_instance_valid(monster) and monster.health > 0:
				focused = monster
				break
	monster_health.max_value = Monster.MAX_HEALTH
	monster_health.value = focused.health if is_instance_valid(focused) else 0
	monster_health.visible = is_instance_valid(focused)


func _on_monster_defeated() -> void:
	stage = Stage.COMPLETE
	save_progress("Победа!")


func _on_inventory_toggle() -> void:
	if inventory.visible:
		inventory.hide()
		set_modal_input(false)
		get_tree().paused = false
	elif not get_tree().paused and not player.in_dialogue and player.health > 0:
		set_modal_input(true)
		inventory.open(player.health, BlueKnight.MAX_HEALTH, player.health_potions, player.gold, ring_found and not ring_returned, ring_stone_removed)
		get_tree().paused = true


func _on_inventory_drink() -> void:
	if inventory.visible and player.drink_health_potion():
		inventory.refresh(player.health, BlueKnight.MAX_HEALTH, player.health_potions, player.gold, ring_found and not ring_returned, ring_stone_removed)
		if can_save_exploration():
			save_progress("Здоровье восстановлено.")
		else:
			show_save_notice("Здоровье восстановлено.")


func _on_ring_stone_removed() -> void:
	if not ring_found or ring_returned or ring_stone_removed:
		return
	ring_stone_removed = true
	inventory.refresh(player.health, BlueKnight.MAX_HEALTH, player.health_potions, player.gold, true, true)
	save_exploration_progress("Камень снят с кольца.")


func save_progress(message: String) -> void:
	if test_session:
		if not message.is_empty():
			show_save_notice(message)
		return
	var camera := player.follow_camera
	var progress := {
		"position": player.position,
		"health": player.health,
		"camera_yaw": camera.yaw,
		"camera_pitch": camera.pitch,
		"location": location_id,
		"ambush_defeated": stage >= Stage.NOTICE,
		"monster_defeated": stage == Stage.COMPLETE,
		"health_potions": player.health_potions,
		"gold": player.gold,
		"opened_chests": opened_chests,
		"visited_houses": visited_houses,
		"ring_quest_started": ring_quest_started,
		"ring_found": ring_found,
		"ring_returned": ring_returned,
		"ring_stone_removed": ring_stone_removed,
		"elder_monster_defeated": elder_monster_defeated,
		"doll_marker": doll_marker,
		"doll_collected": doll_collected,
		"doll_returned": doll_returned,
		"forest_monster_defeated": forest_monster_defeated,
	}
	if stage == Stage.COMPLETE and is_instance_valid(village_monster):
		progress["monster_position"] = village_monster.global_position
		progress["monster_yaw"] = village_monster.rotation.y
		progress["monster_looted"] = village_monster.looted
	var result := Autosave.save_checkpoint(progress)
	if not message.is_empty() or result != OK:
		var status := "Игра сохранена." if result == OK else "Не удалось сохранить игру."
		show_save_notice(status if message.is_empty() else message + " " + status)


func show_save_notice(message: String) -> void:
	save_notice.text = message
	save_notice.show()
	save_notice_timer.start()
