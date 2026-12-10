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
const WoodlandLocation = preload("res://scenes/woodland/pine_woodland.gd")
const ManorLocation = preload("res://scenes/manor/manor.gd")
const ManorTrail = preload("res://scenes/manor/manor_trail.gd")
const MaterialWarmup = preload("res://scenes/environment/material_warmup.gd")
const Minimap = preload("res://ui/minimap.gd")
const DialogueWheel = preload("res://ui/dialogue_wheel.gd")
const ElizabethDialogue = preload("res://dialogue/elizabeth_dialogue.gd")
const ElderDialogue = preload("res://dialogue/elder_dialogue.gd")
const ManorStewardDialogue = preload("res://dialogue/manor_steward_dialogue.gd")
const ManorLordDialogue = preload("res://dialogue/manor_lord_dialogue.gd")
const ManorInvestigationDialogue = preload("res://dialogue/manor_investigation_dialogue.gd")
const ManorNightDialogue = preload("res://dialogue/manor_night_dialogue.gd")
const ManorQuestState = preload("res://persistence/manor_quest_state.gd")
const GoranScene = preload("res://characters/villagers/goran.tscn")
const RadomirScene = preload("res://characters/villagers/radomir.tscn")
const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const MANOR_CHAPTER_ENABLED := false
const TALK_DISTANCE := 1.75
const TRAIL_DISTANCE := 3.2
const MAX_STACK_COUNT := 0x7fffffffffffffff
const MARSH := "marsh"
const WOODLAND := "woodland"
const MANOR := "manor"
const LOCATIONS := {
	MARSH: {"scene": "res://scenes/swamp/marsh_village.tscn", "title": "Болотная деревня", "travel_name": "Болотную деревню"},
	WOODLAND: {"scene": "res://scenes/woodland/pine_woodland.tscn", "title": "Сосновый бор", "travel_name": "Сосновый бор"},
	MANOR: {"scene": "res://scenes/manor/old_manor.tscn", "title": "Старое поместье", "travel_name": "Старое поместье"},
}
const MANOR_ENTRY_NOTICE := "Осмотрите зал. Улики отмечены на мини-карте."
const CHAPEL_READY_NOTICE := "Часовня отмечена. Осмотрите дверь, когда будете готовы."

enum Stage { GRANDMOTHER, KNIGHTS, NOTICE, MONSTER, COMPLETE }

@onready var player: BlueKnight = $BlueKnight
@onready var story: Node3D = $VillageStory
@onready var grandmother: Node3D = $VillageStory/Grandmother
@onready var ambush: Node3D = $VillageStory/Ambush
@onready var notice_board: StaticBody3D = $VillageStory/NoticeBoard
@onready var manor_notice: Label3D = $VillageStory/NoticeBoard/ManorNotice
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
@onready var seal_status: Label = $HUD/SealStatus
@onready var manor_game_over_menu: Button = $HUD/GameOver/ManorReturn
@onready var save_notice: Label = $HUD/SaveNotice
@onready var save_notice_timer: Timer = $HUD/SaveNoticeTimer
@onready var daylight_energy := sun.light_energy
@onready var daylight_color := sun.light_color
@onready var day_fog_color := sky.fog_light_color
@onready var day_sky_energy := sky.background_energy_multiplier

var checkpoint: Dictionary = {}
var test_session := false
var manor_test_session := false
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
var manor_quest := ManorQuestState.restore({}, false)
var goran: StaticBody3D
var radomir: StaticBody3D
var manor_light_tween: Tween
var manor_result_save_pending := false


func _ready() -> void:
	monster_quest.accepted.connect(_on_quest_accepted)
	monster_quest.closed.connect(_on_quest_closed)
	monster_quest.instructions_read.connect(_on_instructions_read)
	inventory.toggle_requested.connect(_on_inventory_toggle)
	inventory.drink_requested.connect(_on_inventory_drink)
	inventory.ring_stone_removed.connect(_on_ring_stone_removed)
	pause_menu.resume_requested.connect(_on_pause_resume)
	pause_menu.return_to_menu_requested.connect(_on_return_to_menu_requested)
	manor_game_over_menu.pressed.connect(_on_return_to_menu_requested)
	player.game_over.visibility_changed.connect(_on_game_over_visibility_changed)
	pause_menu.graphics_changed.connect(apply_graphics_settings)
	dialogue_wheel.closed.connect(_on_dialogue_closed)
	dialogue_wheel.action_requested.connect(_on_dialogue_action)
	if not checkpoint.is_empty():
		restore_checkpoint()
	apply_graphics_settings()
	var saved_location: String = checkpoint.get("location") if checkpoint.get("location") in LOCATIONS else MARSH
	if saved_location == MANOR and not manor_access_granted():
		saved_location = WOODLAND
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
	manor_quest = ManorQuestState.restore(checkpoint.get("manor_quest"), manor_prerequisites_met())
	if test_session:
		show_save_notice("Тестовый запуск · обычный сейв защищён" if manor_test_session else "Тестовый запуск · без автосохранения")


func _physics_process(_delta: float) -> void:
	update_loot_markers()
	update_seal_status()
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
		var trail := nearby_trail()
		if trail != null:
			prompt = trail_prompt(trail)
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
		elif can_talk_to_radomir():
			prompt = "E — поговорить с Радомиром"
		elif location is ManorLocation:
			match manor_feature_in_reach(location as ManorLocation):
				&"diary":
					prompt = "E — прочитать дневник"
				&"inscription":
					prompt = "E — осмотреть надпись"
				&"saveliy":
					prompt = "E — поговорить с Савелием"
				&"chapel":
					prompt = "E — осмотреть дверь часовни"
				&"seal":
					prompt = "E — активировать печать"
				&"mira":
					prompt = "E — поговорить с Мирой"
		elif location_id == MARSH:
			match stage:
				Stage.GRANDMOTHER:
					if is_near(grandmother):
						prompt = "E — поговорить"
				Stage.NOTICE:
					if is_near(notice_board):
						prompt = "E — читать объявления"
				Stage.COMPLETE:
					var target := nearby_manor_interaction()
					if target == notice_board:
						prompt = "E — читать объявление о поместье"
					elif target != null:
						prompt = "E — поговорить с Гораном"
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
		pause_menu.open((test_session and manor_test_session) or manor_encounter_active())
		return
	if not event.is_action_pressed(&"interact"):
		return
	if not player.in_dialogue and is_instance_valid(location):
		var trail := nearby_trail()
		if trail != null:
			var destination := trail_destination(trail)
			if can_travel() and (destination != MANOR or manor_access_granted()):
				load_location(destination, true)
			get_viewport().set_input_as_handled()
			return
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
		if can_talk_to_radomir():
			open_villager_dialogue(radomir, ManorLordDialogue.LINES, ManorLordDialogue.entry(manor_quest), ManorLordDialogue.SPEAKER, 0.28)
			get_viewport().set_input_as_handled()
			return
		if location is ManorLocation and interact_with_manor(location as ManorLocation):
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
	elif stage == Stage.COMPLETE and not player.in_dialogue:
		var target := nearby_manor_interaction()
		if target == notice_board:
			open_manor_text(ManorStewardDialogue.LINES, &"board", "Объявление о поместье")
		elif target != null:
			open_villager_dialogue(goran, ManorStewardDialogue.LINES, ManorStewardDialogue.entry(manor_quest), ManorStewardDialogue.SPEAKER, 0.28)
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()


func is_near(object: Node3D) -> bool:
	return player.global_position.distance_squared_to(object.global_position) <= TALK_DISTANCE * TALK_DISTANCE


func manor_prerequisites_met() -> bool:
	return stage == Stage.COMPLETE and is_instance_valid(village_monster) and village_monster.looted


func manor_chapter_active() -> bool:
	return (MANOR_CHAPTER_ENABLED or (test_session and manor_test_session)) and manor_prerequisites_met()


func manor_access_granted() -> bool:
	return manor_chapter_active() and ManorQuestState.has_permission(manor_quest.stage)


func update_manor_scene() -> void:
	if not manor_chapter_active():
		return
	manor_notice.visible = manor_quest.stage == ManorQuestState.AVAILABLE
	if not is_instance_valid(goran):
		goran = GoranScene.instantiate() as StaticBody3D
		goran.position = ground_position(notice_board.position + Vector3(0, 0, 2.35))
		goran.rotation.y = -PI / 2.0
		story.add_child(goran)
	if manor_quest.stage != ManorQuestState.AVAILABLE and not is_instance_valid(radomir):
		var house := location.houses.get_node("WestCroft") as WorldLocation.VillageHouse
		radomir = RadomirScene.instantiate() as StaticBody3D
		radomir.position = Vector3(0.06, 0.025, -1.65)
		house.add_child(radomir)


func nearby_manor_interaction() -> StaticBody3D:
	if not is_instance_valid(goran):
		return null
	var closest: StaticBody3D
	var closest_distance := INF
	for target: StaticBody3D in [notice_board, goran]:
		if (target == notice_board and not manor_notice.visible) or not is_near(target):
			continue
		var point := target.global_position + Vector3.UP * 1.45
		var distance := player.global_position.distance_squared_to(target.global_position)
		if distance < closest_distance and manor_point_visible(point):
			closest = target
			closest_distance = distance
	return closest


func manor_point_visible(point: Vector3) -> bool:
	var camera := player.follow_camera
	if not camera.is_position_in_frustum(point):
		return false
	var eye := player.global_position + Vector3.UP * 1.25
	var ray := PhysicsRayQueryParameters3D.create(eye, point, LootMarkers.OCCLUSION_MASK)
	return camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func nearby_trail() -> Node3D:
	var distance_squared := TRAIL_DISTANCE * TRAIL_DISTANCE
	if player.global_position.distance_squared_to(location.trail_exit.global_position) <= distance_squared:
		return location.trail_exit
	if location is WoodlandLocation:
		var trail := (location as WoodlandLocation).manor_trail
		if is_instance_valid(trail) and player.global_position.distance_squared_to(trail.global_position) <= distance_squared and manor_point_visible(trail.approach.global_position):
			return trail
	return null


func trail_destination(trail: Node3D) -> String:
	if location_id == WOODLAND:
		return MANOR if trail is ManorTrail else MARSH
	return WOODLAND


func trail_prompt(trail: Node3D) -> String:
	if not can_travel():
		return "Переход откроется после боя"
	var destination := trail_destination(trail)
	if destination == MANOR and not manor_access_granted():
		return "Тропа закрыта. Нужно разрешение Радомира."
	return "E — в " + LOCATIONS[destination].travel_name


func manor_feature_in_reach(manor: ManorLocation) -> StringName:
	if manor.encounter.active:
		var seal := manor.encounter.seal_target
		return &"seal" if is_instance_valid(seal) and manor_marker_in_reach(seal, 0.28) else &""
	if is_instance_valid(manor.mira) and is_near(manor.mira) and manor_point_visible(manor.mira.global_position + Vector3.UP * 1.53):
		return &"mira"
	if is_instance_valid(manor.saveliy) and is_near(manor.saveliy) and manor_point_visible(manor.saveliy.global_position + Vector3.UP * 1.53):
		return &"saveliy"
	if manor_quest.stage in [ManorQuestState.INVESTIGATING, ManorQuestState.OFFER_PENDING, ManorQuestState.READY]:
		if manor_marker_in_reach(manor.diary):
			return &"diary"
		if manor_marker_in_reach(manor.inscription):
			return &"inscription"
	if manor_quest.stage != ManorQuestState.REPORT and manor_marker_in_reach(manor.chapel_entry):
		return &"chapel"
	return &""


func manor_marker_in_reach(marker: Marker3D, aim_height: float = 0.0) -> bool:
	var offset := marker.global_position - player.global_position
	return Vector2(offset.x, offset.z).length_squared() <= TALK_DISTANCE * TALK_DISTANCE and manor_point_visible(marker.global_position + Vector3.UP * aim_height)


func interact_with_manor(manor: ManorLocation) -> bool:
	match manor_feature_in_reach(manor):
		&"diary":
			open_manor_text(ManorInvestigationDialogue.LINES, &"diary", "Дневник Миры")
		&"inscription":
			open_manor_text(ManorInvestigationDialogue.LINES, &"inscription", "Каменная надпись")
		&"saveliy":
			var start := &"rival_intro"
			if manor_quest.outcome == ManorQuestState.BRIBED:
				start = &"rival_after"
			elif manor_quest.offer == "rejected":
				start = &"rival_refused"
			open_villager_dialogue(manor.saveliy, ManorInvestigationDialogue.LINES, start, ManorInvestigationDialogue.SPEAKER, 0.28)
		&"chapel":
			if manor_quest.stage in [ManorQuestState.READY, ManorQuestState.ENCOUNTER_READY]:
				open_manor_text(ManorNightDialogue.LINES, &"chapel_entry", "Часовня")
			else:
				show_save_notice("Часовня заперта.")
		&"seal":
			manor.encounter.activate_seal()
		&"mira":
			var start := &"heir_repeat" if manor_quest.heir_spoken == true else &"heir_intro"
			open_villager_dialogue(manor.mira, ManorNightDialogue.LINES, start, "Мира", 0.28)
		_:
			return false
	return true


func open_manor_text(lines: Dictionary, start: StringName, title: String) -> void:
	set_modal_input(true)
	get_tree().paused = true
	dialogue_wheel.open(lines, start, title)


func can_travel() -> bool:
	return stage != Stage.KNIGHTS and stage != Stage.MONSTER and not manor_encounter_active()


func can_talk_to(partner: Node3D) -> bool:
	if not is_instance_valid(partner) or not can_travel():
		return false
	var house := partner.get_parent() as WorldLocation.VillageHouse
	return house.contains_interior(player.global_position) and is_near(partner)


func can_talk_to_radomir() -> bool:
	if location_id != MARSH or not can_talk_to(radomir):
		return false
	var focus := radomir.get_node(^"Focus") as Marker3D
	return manor_point_visible(focus.global_position)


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
	var was_elizabeth := is_instance_valid(active_dialogue_partner) and active_dialogue_partner == location.dialogue_partner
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
		&"accept_manor_quest":
			if is_instance_valid(goran) and active_dialogue_partner == goran and manor_quest.stage == ManorQuestState.AVAILABLE:
				advance_manor_stage(ManorQuestState.ACCEPTED, ManorStewardDialogue.CONTINUATION_NOTICE)
		&"authorize_manor":
			if is_instance_valid(radomir) and active_dialogue_partner == radomir and manor_quest.stage == ManorQuestState.ACCEPTED:
				advance_manor_stage(ManorQuestState.AUTHORIZED, "Радомир открыл тропу к поместью. Следуйте по метке.")
		&"read_diary":
			record_manor_clue(ManorQuestState.DIARY)
		&"read_inscription":
			record_manor_clue(ManorQuestState.INSCRIPTION)
		&"accept_manor_bribe":
			resolve_manor_offer(true)
		&"reject_manor_bribe":
			resolve_manor_offer(false)
		&"start_manor_encounter":
			start_manor_encounter()
		&"speak_to_mira":
			record_mira_conversation()
		&"claim_rescue_reward":
			claim_manor_reward(ManorQuestState.RESCUED)
		&"claim_defeat_reward":
			claim_manor_reward(ManorQuestState.DEFEATED)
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


func advance_manor_stage(next_stage: String, message: String) -> void:
	var next_state := manor_quest.duplicate(true)
	next_state.stage = next_stage
	if commit_manor_update(next_state, message) != OK:
		show_save_notice("Не удалось сохранить решение. Повторите разговор.")


func record_manor_clue(clue: String) -> void:
	if location_id != MANOR or manor_quest.stage != ManorQuestState.INVESTIGATING or clue in manor_quest.clues:
		return
	var next_state := manor_quest.duplicate(true)
	next_state.clues.append(clue)
	var message := "Улика изучена. На мини-карте отмечена вторая находка."
	if next_state.clues.size() == ManorQuestState.CLUES.size():
		next_state.stage = ManorQuestState.OFFER_PENDING
		message = "Обе улики изучены. Во дворе ждёт Савелий."
	if commit_manor_update(next_state, message) != OK:
		show_save_notice("Не удалось записать улику. Осмотрите её ещё раз.")


func resolve_manor_offer(accepted: bool) -> void:
	var manor := location as ManorLocation
	if manor == null or not is_instance_valid(manor.saveliy) or active_dialogue_partner != manor.saveliy:
		return
	if manor_quest.stage != ManorQuestState.OFFER_PENDING or manor_quest.reward_claimed:
		return

	var next_state := manor_quest.duplicate(true)
	if accepted:
		next_state.offer = "accepted"
		next_state.outcome = ManorQuestState.BRIBED
		finish_manor_reward(next_state, ManorQuestState.BRIBE_GOLD)
	else:
		next_state.stage = ManorQuestState.READY
		next_state.offer = "rejected"
		if commit_manor_update(next_state, CHAPEL_READY_NOTICE) != OK:
			show_save_notice("Не удалось сохранить решение. Поговорите с Савелием ещё раз.")


func claim_manor_reward(outcome: String) -> void:
	if not is_instance_valid(radomir) or active_dialogue_partner != radomir:
		return
	if manor_quest.stage != ManorQuestState.REPORT or manor_quest.outcome != outcome or manor_quest.reward_claimed:
		return

	var next_state := manor_quest.duplicate(true)
	if outcome == ManorQuestState.RESCUED and manor_quest.heir_spoken:
		finish_manor_reward(next_state, ManorQuestState.RESCUE_GOLD, ManorQuestState.RESCUE_POTIONS)
	elif outcome == ManorQuestState.DEFEATED:
		finish_manor_reward(next_state, ManorQuestState.DEFEAT_GOLD)


func finish_manor_reward(next_state: Dictionary, gold: int, potions: int = 0) -> void:
	next_state.stage = ManorQuestState.COMPLETED
	next_state.reward_claimed = true
	next_state.reward_pending = false
	var message := "Золото +%d" % gold
	if potions > 0:
		message += " · Зелье здоровья +%d" % potions
	var result := commit_manor_update(next_state, message, gold, potions)
	if result == ERR_PARAMETER_RANGE_ERROR:
		var pending_state := manor_quest.duplicate(true)
		pending_state.reward_pending = true
		result = OK if manor_quest.reward_pending else commit_manor_update(pending_state, "")
		dialogue_wheel.show_line(&"reward_no_space" if result == OK else &"reward_save_error")
	elif result != OK:
		dialogue_wheel.show_line(&"reward_save_error")


func update_manor_investigation_scene() -> void:
	var manor := location as ManorLocation
	if manor != null and (manor_quest.stage in [ManorQuestState.OFFER_PENDING, ManorQuestState.READY, ManorQuestState.ENCOUNTER_READY] or manor_quest.outcome == ManorQuestState.BRIBED):
		manor.spawn_saveliy()


func manor_encounter_active() -> bool:
	var manor := location as ManorLocation
	return manor != null and manor.encounter.active


func start_manor_encounter() -> void:
	var manor := location as ManorLocation
	if manor == null or manor.encounter.active or manor_quest.outcome != "none":
		return
	if manor_quest.stage not in [ManorQuestState.READY, ManorQuestState.ENCOUNTER_READY]:
		return

	var next_state := manor_quest.duplicate(true)
	next_state.stage = ManorQuestState.ENCOUNTER_READY
	var snapshot := build_progress_snapshot()
	snapshot["manor_quest"] = next_state
	snapshot["position"] = manor.night_checkpoint.global_position
	snapshot["camera_yaw"] = manor.night_checkpoint.global_rotation.y
	if write_progress_snapshot(snapshot, true) != OK:
		show_save_notice("Не удалось записать чекпоинт. Попробуйте войти в часовню ещё раз.")
		return

	manor_quest = next_state
	player.cancel_combo()
	player.velocity = Vector3.ZERO
	player.burst_time_left = 0.0
	player.jump_buffer_left = 0.0
	player.global_position = manor.encounter.hero_start.global_position
	player.follow_camera.yaw = manor.encounter.hero_start.global_rotation.y
	player.rotation.y = player.follow_camera.yaw
	manor.encounter.start(player, ground_position)
	var creature := manor.encounter.creature
	creature.health_changed.connect(_on_monster_health_changed.bind(creature))
	apply_manor_light(true)
	update_active_monsters()
	update_manor_marker()
	update_seal_status()


func _on_manor_encounter_finished(outcome: String) -> void:
	var manor := location as ManorLocation
	if manor == null or manor_quest.outcome != "none" or player.health <= 0.0:
		return
	manor_quest.outcome = outcome
	manor_quest.stage = ManorQuestState.REPORT
	var creature := manor.encounter.creature
	manor.project_night_result(outcome, creature.global_position, creature.global_rotation.y)
	update_active_monsters()
	update_manor_marker()
	update_seal_status()
	apply_manor_light(false, true)
	persist_manor_result()
	var message := "Мира спасена. Поговорите с ней." if outcome == ManorQuestState.RESCUED else "Чудовище побеждено. Доложите Радомиру."
	if manor_result_save_pending:
		message += " Не удалось записать исход. Игра повторит запись при выходе."
	show_save_notice(message)


func persist_manor_result() -> void:
	var snapshot := build_progress_snapshot()
	var manor := location as ManorLocation
	if manor != null:
		snapshot["position"] = manor.night_checkpoint.global_position
		snapshot["camera_yaw"] = manor.night_checkpoint.global_rotation.y
	manor_result_save_pending = write_progress_snapshot(snapshot, true) != OK


func record_mira_conversation() -> void:
	var manor := location as ManorLocation
	if manor == null or not is_instance_valid(manor.mira) or active_dialogue_partner != manor.mira:
		return
	if manor_quest.outcome != ManorQuestState.RESCUED or manor_quest.heir_spoken:
		return
	var next_state := manor_quest.duplicate(true)
	next_state.heir_spoken = true
	if commit_manor_update(next_state, "Расскажите Радомиру, что Мира спасена.") != OK:
		show_save_notice("Не удалось сохранить разговор. Поговорите с Мирой ещё раз.")


func update_seal_status() -> void:
	var manor := location as ManorLocation
	seal_status.visible = manor != null and manor.encounter.active and player.health > 0.0
	if not seal_status.visible:
		return
	var encounter := manor.encounter
	var text := "Печати: %d/%d" % [encounter.activated_count, encounter.seals.size()]
	if is_instance_valid(encounter.seal_target):
		text += " · %d с" % ceili(encounter.window.time_left)
	seal_status.text = text


func update_manor_marker() -> void:
	var targets: Array[Node3D] = []
	if manor_chapter_active():
		var manor := location as ManorLocation
		match manor_quest.stage:
			ManorQuestState.ACCEPTED:
				targets.append(radomir if location_id == MARSH else location.trail_exit)
			ManorQuestState.AUTHORIZED, ManorQuestState.INVESTIGATING, ManorQuestState.OFFER_PENDING, ManorQuestState.READY, ManorQuestState.ENCOUNTER_READY:
				if manor == null:
					if location is WoodlandLocation:
						targets.append((location as WoodlandLocation).manor_trail)
					elif location_id == MARSH:
						targets.append(location.trail_exit)
				elif manor_quest.stage == ManorQuestState.INVESTIGATING:
					if ManorQuestState.DIARY not in manor_quest.clues:
						targets.append(manor.diary)
					if ManorQuestState.INSCRIPTION not in manor_quest.clues:
						targets.append(manor.inscription)
				elif manor_quest.stage == ManorQuestState.OFFER_PENDING:
					targets.append(manor.saveliy)
				elif manor_quest.stage == ManorQuestState.READY:
					targets.append(manor.chapel_entry)
				elif manor.encounter.active:
					if is_instance_valid(manor.encounter.seal_target):
						targets.append(manor.encounter.seal_target)
				else:
					targets.append(manor.chapel_entry)
			ManorQuestState.REPORT:
				if manor_quest.outcome == ManorQuestState.RESCUED and not manor_quest.heir_spoken:
					if manor != null and is_instance_valid(manor.mira):
						targets.append(manor.mira)
					elif location is WoodlandLocation:
						targets.append((location as WoodlandLocation).manor_trail)
					else:
						targets.append(location.trail_exit)
				else:
					targets.append(radomir if location_id == MARSH else location.trail_exit)
	minimap.set_manor_markers(targets)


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
	if travelling and not can_travel():
		return
	if destination == MANOR and not manor_access_granted():
		return
	if manor_result_save_pending:
		persist_manor_result()
	var previous_location := location_id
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
			get_tree().change_scene_to_file(MAIN_MENU_SCENE)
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
		if location is WoodlandLocation:
			(location as WoodlandLocation).show_manor_trail = manor_chapter_active()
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
	var woodland := location as WoodlandLocation
	var manor := location as ManorLocation
	if manor != null:
		if not manor.encounter.finished.is_connected(_on_manor_encounter_finished):
			manor.encounter.finished.connect(_on_manor_encounter_finished)
			manor.encounter.seal_target_changed.connect(update_manor_marker)
		manor.project_night_result(manor_quest.outcome)
	if woodland != null and is_instance_valid(woodland.manor_trail):
		woodland.manor_trail.set_open(manor_access_granted())
	var investigation_started: bool = location_id == MANOR and manor_quest.stage == ManorQuestState.AUTHORIZED
	if investigation_started:
		manor_quest.stage = ManorQuestState.INVESTIGATING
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
		update_manor_scene()
	sky.fog_density = 0.018 if in_marsh else 0.011
	sky.fog_height_density = 0.075 if in_marsh else 0.038
	apply_manor_light(false)
	minimap.set_location(location)
	update_doll_markers()
	update_elder_marker()
	update_manor_investigation_scene()
	update_manor_marker()
	location_name.text = destination_title

	if travelling:
		var facing := -1.0 if in_marsh else 1.0
		player.global_position = location.trail_exit.global_position + Vector3(facing * 4.1, 0.0, 0.0)
		var yaw := facing * PI / 2.0
		if previous_location == MANOR and woodland != null and is_instance_valid(woodland.manor_trail):
			player.global_position = woodland.manor_trail.global_position + Vector3(0, 0, 4.2)
			yaw = 0.0
		player.velocity = Vector3.ZERO
		player.burst_time_left = 0.0
		player.follow_camera.yaw = yaw
		player.rotation.y = player.follow_camera.yaw
	var landing := ground_position(player.global_position)
	player.global_position = location.accessible_spawn(landing) + Vector3.UP * 0.06
	if in_marsh:
		spawn_elder_monster()
	elif location_id == WOODLAND:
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
	if (travelling or investigation_started) and can_save_exploration():
		save_progress(MANOR_ENTRY_NOTICE if investigation_started else "Переход завершён.", investigation_started)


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
		if manor_quest.stage == ManorQuestState.LOCKED:
			manor_quest.stage = ManorQuestState.AVAILABLE
			update_manor_scene()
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


func _on_return_to_menu_requested() -> void:
	if (test_session and manor_test_session) or manor_encounter_active():
		if manor_result_save_pending:
			persist_manor_result()
		var tree := get_tree()
		if tree.change_scene_to_file(MAIN_MENU_SCENE) == OK:
			tree.paused = false


func _on_game_over_visibility_changed() -> void:
	manor_game_over_menu.visible = player.game_over.visible and manor_encounter_active()
	if manor_game_over_menu.visible:
		seal_status.hide()
		manor_game_over_menu.grab_focus()


func apply_manor_light(night: bool, animate: bool = false) -> void:
	if is_instance_valid(manor_light_tween):
		manor_light_tween.kill()
	var ambient := 0.39 if night else (0.53 if location_id == MARSH else 0.64)
	var sun_energy := 0.42 if night else daylight_energy
	var sun_color := Color(0.65, 0.75, 1.0) if night else daylight_color
	var fog := Color(0.20, 0.27, 0.42) if night else day_fog_color
	var sky_energy := 0.28 if night else day_sky_energy
	if animate:
		manor_light_tween = create_tween().set_parallel(true)
		manor_light_tween.tween_property(sky, ^"ambient_light_energy", ambient, 1.5)
		manor_light_tween.tween_property(sun, ^"light_energy", sun_energy, 1.5)
		manor_light_tween.tween_property(sun, ^"light_color", sun_color, 1.5)
		manor_light_tween.tween_property(sky, ^"fog_light_color", fog, 1.5)
		manor_light_tween.tween_property(sky, ^"background_energy_multiplier", sky_energy, 1.5)
	else:
		sky.ambient_light_energy = ambient
		sun.light_energy = sun_energy
		sun.light_color = sun_color
		sky.fog_light_color = fog
		sky.background_energy_multiplier = sky_energy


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
	elif location_id == WOODLAND and is_instance_valid(forest_monster):
		player.monsters.append(forest_monster)
	elif manor_encounter_active():
		player.monsters.append((location as ManorLocation).encounter.creature)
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


func save_progress(message: String, persist_manor_test: bool = false) -> void:
	if manor_encounter_active():
		if not message.is_empty():
			show_save_notice(message)
		return
	var result := write_progress_snapshot(build_progress_snapshot(), persist_manor_test)
	show_progress_save_notice(message, result)


func commit_manor_update(next_state: Dictionary, message: String, gold_reward: int = 0, potion_reward: int = 0) -> Error:
	if player.gold > MAX_STACK_COUNT - gold_reward or player.health_potions > MAX_STACK_COUNT - potion_reward:
		return ERR_PARAMETER_RANGE_ERROR
	var next_gold := player.gold + gold_reward
	var next_potions := player.health_potions + potion_reward
	var snapshot := build_progress_snapshot()
	snapshot["manor_quest"] = next_state
	snapshot["gold"] = next_gold
	snapshot["health_potions"] = next_potions
	var result := write_progress_snapshot(snapshot, true)
	if result != OK:
		return result

	manor_quest = next_state
	player.gold = next_gold
	player.health_potions = next_potions
	manor_result_save_pending = false
	if location_id == MARSH:
		update_manor_scene()
	update_manor_investigation_scene()
	update_manor_marker()
	show_progress_save_notice(message, OK)
	return OK


func build_progress_snapshot() -> Dictionary:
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
		"manor_quest": manor_quest,
	}
	if stage == Stage.COMPLETE and is_instance_valid(village_monster):
		progress["monster_position"] = village_monster.global_position
		progress["monster_yaw"] = village_monster.rotation.y
		progress["monster_looted"] = village_monster.looted
	return progress


func write_progress_snapshot(snapshot: Dictionary, persist_manor_test: bool = false) -> Error:
	if test_session:
		if persist_manor_test and manor_test_session:
			return Autosave.save_checkpoint(snapshot, Autosave.MANOR_TEST_SAVE_PATH)
		return OK
	return Autosave.save_checkpoint(snapshot)


func show_progress_save_notice(message: String, result: Error) -> void:
	if test_session and result == OK:
		if not message.is_empty():
			show_save_notice(message)
		return
	if not message.is_empty() or result != OK:
		var status := "Игра сохранена." if result == OK else "Не удалось сохранить игру."
		show_save_notice(status if message.is_empty() else message + " " + status)


func show_save_notice(message: String) -> void:
	save_notice.text = message
	save_notice.show()
	save_notice_timer.start()
