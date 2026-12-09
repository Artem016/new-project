extends ColorRect

signal toggle_requested
signal drink_requested

const Slot = preload("res://ui/inventory_slot.gd")
const SLOT_COUNT := 12

@onready var health_bar: ProgressBar = $Center/Panel/Margin/Contents/Health
@onready var grid: GridContainer = $Center/Panel/Margin/Contents/Grid
@onready var close_button: Button = $Center/Panel/Margin/Contents/Close

var slots: Array[Slot] = []


func _ready() -> void:
	for _index in SLOT_COUNT:
		var slot := Slot.new()
		slot.custom_minimum_size = Vector2(76, 76)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.pressed.connect(_on_drink_pressed)
		grid.add_child(slot)
		slots.append(slot)


func _input(event: InputEvent) -> void:
	if not visible and get_tree().paused:
		return
	if event.is_action_pressed(&"inventory") or (visible and event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		toggle_requested.emit()


func open(health: int, max_health: int, potions: int, gold: int) -> void:
	show()
	refresh(health, max_health, potions, gold)
	if potions > 0 and health < max_health:
		slots[0].grab_focus()


func refresh(health: int, max_health: int, potions: int, gold: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = health
	var index := 0
	if potions > 0:
		slots[index].set_stack(Slot.Item.HEALTH_POTION, potions, health < max_health)
		index += 1
	if gold > 0:
		slots[index].set_stack(Slot.Item.GOLD, gold)
		index += 1
	for empty in range(index, slots.size()):
		slots[empty].set_stack(Slot.Item.EMPTY, 0)
	if potions == 0 or health >= max_health:
		close_button.grab_focus()


func _on_drink_pressed() -> void:
	drink_requested.emit()


func _on_close_pressed() -> void:
	toggle_requested.emit()
