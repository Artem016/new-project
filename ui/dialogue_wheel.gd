extends Control

signal closed(completed: bool)
signal action_requested(action: StringName)

const DIRECTIONS := {
	&"left": Vector2.LEFT,
	&"upper_right": Vector2(0.866, -0.5),
	&"lower_right": Vector2(0.866, 0.5),
}
const LABEL_COLOR := Color(0.94, 0.89, 0.76)
const SELECTED_COLOR := Color(1.0, 0.80, 0.42)
const REPEATED_COLOR := Color(0.57, 0.59, 0.60)
const RING := Color(0.51, 0.40, 0.24)

@onready var speaker: Label = $Transcript/Margin/Lines/Speaker
@onready var line: Label = $Transcript/Margin/Lines/Line
@onready var hint: Label = $Hint

var lines: Dictionary = {}
var choices: Array = []
var choice_labels: Dictionary[StringName, Label] = {}
var asked_questions: Dictionary = {}
var current: Dictionary
var default_speaker := ""
var selected := -1


func _ready() -> void:
	for slot: StringName in DIRECTIONS:
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if slot == &"left" else HORIZONTAL_ALIGNMENT_LEFT
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override(&"font_size", 20)
		label.add_theme_color_override(&"font_outline_color", Color(0.018, 0.022, 0.024))
		label.add_theme_constant_override(&"outline_size", 6)
		add_child(label)
		choice_labels[slot] = label
	resized.connect(layout_choices)
	set_process_input(false)


func open(dialogue_lines: Dictionary, start: StringName, display_name: String) -> void:
	lines = dialogue_lines
	default_speaker = display_name
	asked_questions.clear()
	show()
	set_process_input(true)
	show_line(start)


func show_line(id: StringName) -> void:
	current = lines[id]
	default_speaker = current.get("speaker", default_speaker)
	speaker.text = default_speaker
	line.text = current.text
	var available: Dictionary = lines[current.show_choices] if current.has("show_choices") else current
	choices = available.get("choices", [])
	hint.text = ("ЛКМ или E — продолжить" if current.has("next") else "ЛКМ или E — завершить разговор") if choices.is_empty() else "Наведи мышь в сторону ответа и нажми ЛКМ"
	selected = -1
	layout_choices()
	if not choices.is_empty():
		get_viewport().warp_mouse(get_global_transform_with_canvas() * wheel_center())


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close(false)
	elif event is InputEventMouseMotion:
		select_direction(get_global_transform_with_canvas().affine_inverse() * event.position - wheel_center())
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		get_viewport().set_input_as_handled()
		select_direction(get_global_transform_with_canvas().affine_inverse() * event.position - wheel_center())
		confirm()
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		if choices.is_empty():
			confirm()


func select_direction(offset: Vector2) -> void:
	var best := -1
	if offset.length_squared() > pow(wheel_radius() * 0.39, 2):
		var direction := offset.normalized()
		var best_alignment := 0.64
		for index in range(choices.size()):
			var alignment := direction.dot(DIRECTIONS[choices[index].slot])
			if alignment > best_alignment:
				best = index
				best_alignment = alignment
	if selected != best:
		selected = best
		refresh_choice_colors()
		queue_redraw()


func confirm() -> void:
	if choices.is_empty():
		if current.has("next"):
			show_line(current.next)
		else:
			close(current.get("complete", false))
	elif selected >= 0:
		var choice: Dictionary = choices[selected]
		if choice.has("remember"):
			asked_questions[choice.remember] = true
		var next: StringName = choice.get("next", &"")
		if not next.is_empty():
			show_line(next)
		if choice.has("action"):
			action_requested.emit(choice.action)
		if next.is_empty():
			close(false)


func close(completed: bool) -> void:
	hide()
	set_process_input(false)
	closed.emit(completed)


func wheel_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.74)


func wheel_radius() -> float:
	return clampf(size.y * 0.125, 38.0, 76.0)


func layout_choices() -> void:
	var center := wheel_center()
	var radius := wheel_radius()
	for label in choice_labels.values():
		label.hide()
	for choice: Dictionary in choices:
		var label: Label = choice_labels[choice.slot]
		var direction: Vector2 = DIRECTIONS[choice.slot]
		var left := direction.x < 0
		var boundary := center.x + (radius + 18.0) * (-1.0 if left else 1.0)
		var width := minf(270.0, size.x * 0.5 - radius - 30.0)
		label.text = choice.text
		label.size = Vector2(maxf(width, 10.0), radius * 0.88)
		label.position = Vector2(boundary - (width if left else 0.0), center.y + direction.y * radius - label.size.y * 0.5)
		label.show()
	refresh_choice_colors()
	queue_redraw()


func refresh_choice_colors() -> void:
	for index in range(choices.size()):
		var choice: Dictionary = choices[index]
		var repeated := asked_questions.has(choice.get("remember"))
		var color := REPEATED_COLOR if repeated else (SELECTED_COLOR if selected == index else LABEL_COLOR)
		choice_labels[choice.slot].add_theme_color_override(&"font_color", color)


func _draw() -> void:
	if choices.is_empty():
		return
	var center := wheel_center()
	var radius := wheel_radius()
	draw_circle(center, radius, Color(0.04, 0.054, 0.052, 0.94), true, -1.0, true)
	draw_arc(center, radius, 0, TAU, 64, RING, 1.5, true)
	draw_arc(center, radius * 0.68, 0, TAU, 48, RING.darkened(0.45), 1.0, true)
	draw_circle(center, 3.5, RING, true, -1.0, true)
	for index in range(choices.size()):
		var choice: Dictionary = choices[index]
		var direction: Vector2 = DIRECTIONS[choice.slot]
		var angle := direction.angle()
		var repeated := asked_questions.has(choice.get("remember"))
		var color := REPEATED_COLOR if repeated else LABEL_COLOR
		if selected == index:
			draw_arc(center, radius, angle - 0.40, angle + 0.40, 20, SELECTED_COLOR, 3.2, true)
		draw_line(center + direction * radius * 0.76, center + direction * (radius + 8.0), color, 1.5, true)
