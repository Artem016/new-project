extends ColorRect

signal accepted
signal closed
signal instructions_read

@onready var notice: VBoxContainer = $Center/Panel/Margin/Notice
@onready var controls: VBoxContainer = $Center/Panel/Margin/Controls
@onready var accept_button: Button = $Center/Panel/Margin/Notice/Actions/Accept
@onready var fight_button: Button = $Center/Panel/Margin/Controls/Fight


func open_notice() -> void:
	notice.show()
	controls.hide()
	show()
	accept_button.grab_focus()


func open_instructions() -> void:
	notice.hide()
	controls.show()
	show()
	fight_button.grab_focus()


func _on_accept_pressed() -> void:
	accepted.emit()


func _on_close_pressed() -> void:
	closed.emit()


func _on_fight_pressed() -> void:
	instructions_read.emit()
