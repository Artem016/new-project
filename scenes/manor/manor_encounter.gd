extends Node3D

signal seal_target_changed
signal finished(outcome: String)

const Monster = preload("res://characters/monster/monster.gd")
const BlueKnight = preload("res://characters/knights/blue_knight.gd")
const Seal = preload("res://scenes/manor/manor_seal.gd")
const ManorQuestState = preload("res://persistence/manor_quest_state.gd")
const CreatureScene = preload("res://characters/monster/manor_creature.tscn")

@onready var window: Timer = $SealWindow
@onready var hero_start: Marker3D = $HeroStart
@onready var creature_start: Marker3D = $CreatureStart
@onready var seals: Array[Seal] = [$SealWest, $SealEast, $SealNorth]

var hero: BlueKnight
var creature: Monster
var active := false
var seal_target: Seal
var activated_count := 0


func _ready() -> void:
	window.timeout.connect(clear_seal_target)


func start(player: BlueKnight, ground_position: Callable) -> void:
	hero = player
	active = true
	activated_count = 0
	for seal in seals:
		seal.set_state(Seal.State.DORMANT)

	creature = CreatureScene.instantiate() as Monster
	creature.position = creature_start.position
	creature.target = player
	creature.ground_position = ground_position
	creature.hit_landed.connect(_on_hit_landed)
	creature.defeated.connect(finish.bind(ManorQuestState.DEFEATED))
	add_child(creature)


func _on_hit_landed(damage: float, direction: Vector3, parried: bool) -> void:
	if not active or hero.health <= 0.0:
		return
	hero.take_monster_hit(damage, direction, parried)
	# The shared attack reports zero damage and STUNNED only on a landed perfect parry.
	if parried and is_zero_approx(damage) and creature.phase == Monster.Phase.STUNNED:
		open_seal_window()


func open_seal_window() -> void:
	var nearest: Seal
	var distance_squared := INF
	for seal in seals:
		if seal.state == Seal.State.ACTIVATED:
			continue
		var distance := hero.global_position.distance_squared_to(seal.global_position)
		if distance < distance_squared:
			nearest = seal
			distance_squared = distance
	if nearest == null:
		return
	clear_seal_target()
	seal_target = nearest
	seal_target.set_state(Seal.State.AVAILABLE)
	window.start()
	seal_target_changed.emit()


func clear_seal_target() -> void:
	if seal_target == null:
		return
	seal_target.set_state(Seal.State.DORMANT)
	seal_target = null
	seal_target_changed.emit()


func activate_seal() -> void:
	if not active or seal_target == null or window.is_stopped() or hero.health <= 0.0:
		return
	window.stop()
	seal_target.set_state(Seal.State.ACTIVATED)
	seal_target = null
	activated_count += 1
	if activated_count == seals.size():
		finish(ManorQuestState.RESCUED)
	else:
		seal_target_changed.emit()


func finish(outcome: String) -> void:
	if not active or hero.health <= 0.0:
		return
	active = false
	window.stop()
	seal_target = null
	for seal in seals:
		seal.set_state(seal.state, false)
	creature.stop_attacking()
	if outcome == ManorQuestState.RESCUED:
		creature.hide()
		creature.collision.set_deferred(&"disabled", true)
		creature.queue_free()
	finished.emit(outcome)
