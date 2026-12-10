extends ColorRect

signal resume_requested
signal return_to_menu_requested
signal graphics_changed

const SETTINGS_PATH := "user://graphics.cfg"
const SECTION := "graphics"

@onready var title: Label = %Title
@onready var actions: VBoxContainer = %Actions
@onready var graphics: VBoxContainer = %Graphics
@onready var resume_button: Button = %Resume
@onready var settings_button: Button = %Settings
@onready var return_to_menu_button: Button = %ReturnToMenu
@onready var shadows_toggle: CheckButton = %Shadows
@onready var lights_toggle: CheckButton = %Lights
@onready var save_error: Label = %SaveError

var shadows_enabled: bool:
	get:
		return shadows_toggle.button_pressed

var lights_enabled: bool:
	get:
		return lights_toggle.button_pressed


func _ready() -> void:
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		shadows_toggle.set_pressed_no_signal(settings.get_value(SECTION, "shadows", true) == true)
		lights_toggle.set_pressed_no_signal(settings.get_value(SECTION, "lights", true) == true)


func _input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if graphics.visible:
		_on_back_pressed()
	else:
		_on_resume_pressed()


func open(allow_return_to_menu: bool = false) -> void:
	return_to_menu_button.visible = allow_return_to_menu
	show()
	show_settings(false)
	resume_button.grab_focus()


func show_settings(active: bool) -> void:
	title.text = "Настройки графики" if active else "Пауза"
	actions.visible = not active
	graphics.visible = active


func _on_resume_pressed() -> void:
	resume_requested.emit()


func _on_return_to_menu_pressed() -> void:
	return_to_menu_requested.emit()


func _on_settings_pressed() -> void:
	show_settings(true)
	shadows_toggle.grab_focus()


func _on_back_pressed() -> void:
	show_settings(false)
	settings_button.grab_focus()


func _on_graphics_toggled(_enabled: bool) -> void:
	graphics_changed.emit()
	var settings := ConfigFile.new()
	settings.set_value(SECTION, "shadows", shadows_enabled)
	settings.set_value(SECTION, "lights", lights_enabled)
	save_error.visible = settings.save(SETTINGS_PATH) != OK
