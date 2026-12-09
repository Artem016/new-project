extends ColorRect

signal toggle_requested
signal drink_requested

@onready var health_bar: ProgressBar = $Center/Panel/Margin/Contents/Health
@onready var empty_label: Label = $Center/Panel/Margin/Contents/Empty
@onready var potion: VBoxContainer = $Center/Panel/Margin/Contents/Potion
@onready var potion_label: Label = $Center/Panel/Margin/Contents/Potion/Name
@onready var drink_button: Button = $Center/Panel/Margin/Contents/Potion/Drink
@onready var close_button: Button = $Center/Panel/Margin/Contents/Close


func _input(event: InputEvent) -> void:
	if not visible and get_tree().paused:
		return
	if event.is_action_pressed(&"inventory") or (visible and event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		toggle_requested.emit()


func open(health: int, max_health: int, potions: int) -> void:
	show()
	refresh(health, max_health, potions)
	if not drink_button.disabled:
		drink_button.grab_focus()


func refresh(health: int, max_health: int, potions: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = health
	empty_label.visible = potions == 0
	potion.visible = potions > 0
	potion_label.text = "Зелье здоровья ×%d" % potions
	drink_button.disabled = potions == 0 or health >= max_health
	if drink_button.disabled:
		close_button.grab_focus()


func _on_drink_pressed() -> void:
	drink_requested.emit()


func _on_close_pressed() -> void:
	toggle_requested.emit()
