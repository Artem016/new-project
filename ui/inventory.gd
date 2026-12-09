extends ColorRect

signal toggle_requested
signal drink_requested
signal ring_stone_removed

const Slot = preload("res://ui/inventory_slot.gd")
const RingInspection = preload("res://ui/ring_inspection.gd")
const SLOT_COUNT := 12

@onready var panel: CenterContainer = $Center
@onready var health_bar: ProgressBar = $Center/Panel/Margin/Contents/Health
@onready var grid: GridContainer = $Center/Panel/Margin/Contents/Grid
@onready var close_button: Button = $Center/Panel/Margin/Contents/Close
@onready var ring_inspection: RingInspection = $RingInspection

var slots: Array[Slot] = []
var ring_slot: Slot
var ring_has_stone := true


func _ready() -> void:
	ring_inspection.closed.connect(_on_inspection_closed)
	ring_inspection.stone_removed.connect(func() -> void: ring_stone_removed.emit())
	for _index in SLOT_COUNT:
		var slot := Slot.new()
		slot.custom_minimum_size = Vector2(76, 76)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.pressed.connect(_on_slot_pressed.bind(slot))
		grid.add_child(slot)
		slots.append(slot)


func _input(event: InputEvent) -> void:
	if not visible and get_tree().paused:
		return
	if event.is_action_pressed(&"inventory") or (visible and event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		if ring_inspection.visible:
			ring_inspection.back()
		else:
			toggle_requested.emit()


func open(health: float, max_health: int, potions: int, gold: int, has_ring: bool, stone_removed: bool) -> void:
	show()
	refresh(health, max_health, potions, gold, has_ring, stone_removed)
	if potions > 0 and health < max_health:
		slots[0].grab_focus()


func refresh(health: float, max_health: int, potions: int, gold: int, has_ring: bool, stone_removed: bool) -> void:
	health_bar.max_value = max_health
	health_bar.value = health
	ring_has_stone = not stone_removed
	ring_slot = null
	var index := 0
	if potions > 0:
		slots[index].set_stack(Slot.Item.HEALTH_POTION, potions, health < max_health)
		index += 1
	if gold > 0:
		slots[index].set_stack(Slot.Item.GOLD, gold)
		index += 1
	if has_ring:
		ring_slot = slots[index]
		ring_slot.set_stack(Slot.Item.RING if ring_has_stone else Slot.Item.RING_WITHOUT_STONE, 1, true)
		index += 1
	if stone_removed:
		slots[index].set_stack(Slot.Item.GEM, 1)
		index += 1
	for empty in range(index, slots.size()):
		slots[empty].set_stack(Slot.Item.EMPTY, 0)
	if panel.visible and (potions == 0 or health >= max_health):
		close_button.grab_focus()


func _on_slot_pressed(slot: Slot) -> void:
	match slot.item:
		Slot.Item.HEALTH_POTION:
			drink_requested.emit()
		Slot.Item.RING, Slot.Item.RING_WITHOUT_STONE:
			panel.hide()
			ring_inspection.open(ring_has_stone)


func _on_inspection_closed() -> void:
	panel.show()
	if ring_slot != null:
		ring_slot.grab_focus()
	else:
		close_button.grab_focus()


func _on_close_pressed() -> void:
	toggle_requested.emit()
