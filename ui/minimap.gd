extends Control

const BlueKnight = preload("res://characters/knights/blue_knight.gd")
const VIEW_WIDTH := 14.0
const GRID_SPACING := 2.0
const INSET := 7.0
const FRAME_COLOR := Color(0.53, 0.45, 0.32)
const GRID_COLOR := Color(0.44, 0.48, 0.41, 0.22)
const MARKER_OUTLINE := Color(0.06, 0.08, 0.10)

@export var player: BlueKnight
@export var ground: MeshInstance3D
@export var grandmother: Node3D


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var frame := Rect2(Vector2.ZERO, size)
	var view := frame.grow(-INSET)
	draw_rect(frame, Color(0.06, 0.075, 0.084, 0.94))
	draw_rect(frame, FRAME_COLOR, false, 1.0)

	var ground_bounds := ground.global_transform * ground.get_aabb()
	var ground_start := map_position(ground_bounds.position)
	var ground_end := map_position(ground_bounds.end)
	var visible_ground := view.intersection(Rect2(ground_start, ground_end - ground_start))
	if visible_ground.has_area():
		draw_rect(visible_ground, Color(0.18, 0.22, 0.20))
		draw_grid(visible_ground)
	draw_rect(view, Color(0.33, 0.36, 0.31), false, 1.0)

	var marker_area := view.grow(-6.0)
	if is_instance_valid(grandmother) and grandmother.is_visible_in_tree():
		draw_marker(grandmother.global_position, Color(1.0, 0.79, 0.37), marker_area)
	for opponent in player.opponents:
		if opponent.health > 0:
			draw_marker(opponent.global_position, Color(0.97, 0.34, 0.30), marker_area)
	draw_player()


func map_position(world_position: Vector3) -> Vector2:
	var offset := world_position - player.global_position
	return size * 0.5 + Vector2(offset.x, offset.z) * map_scale()


func map_scale() -> float:
	return (minf(size.x, size.y) - INSET * 2.0) / VIEW_WIDTH


func draw_grid(area: Rect2) -> void:
	var origin := map_position(Vector3.ZERO)
	var spacing := GRID_SPACING * map_scale()
	var x := area.position.x + fposmod(origin.x - area.position.x, spacing)
	while x < area.end.x:
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), GRID_COLOR, 1.0)
		x += spacing
	var y := area.position.y + fposmod(origin.y - area.position.y, spacing)
	while y < area.end.y:
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), GRID_COLOR, 1.0)
		y += spacing


func draw_marker(world_position: Vector3, color: Color, area: Rect2) -> void:
	var point := map_position(world_position)
	if area.has_point(point):
		draw_circle(point, 5.5, MARKER_OUTLINE, true, -1.0, true)
		draw_circle(point, 4.0, color, true, -1.0, true)


func draw_player() -> void:
	var center := size * 0.5
	var world_forward := player.global_basis.z
	var forward := Vector2(world_forward.x, world_forward.z).normalized()
	var side := forward.orthogonal()
	var arrow := PackedVector2Array([
		center + forward * 9.0,
		center - forward * 5.0 + side * 6.0,
		center - forward * 5.0 - side * 6.0,
	])
	draw_colored_polygon(arrow, Color(0.40, 0.75, 1.0))
	arrow.append(arrow[0])
	draw_polyline(arrow, MARKER_OUTLINE, 1.5, true)
