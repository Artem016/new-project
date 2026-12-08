extends Node2D

const WorldLocation = preload("res://scenes/environment/location.gd")
const GRID_SPACING := 4
const GRID_COLOR := Color(0.44, 0.48, 0.41, 0.22)

var location: WorldLocation
var bounds: Rect2


func set_terrain(next_location: WorldLocation, ground: AABB) -> void:
	location = next_location
	bounds = Rect2(ground.position.x, ground.position.z, ground.size.x, ground.size.z)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(location):
		return
	draw_rect(bounds, Color(0.23, 0.25, 0.17))
	for outline in location.water_outlines:
		draw_colored_polygon(outline, Color(0.13, 0.26, 0.24))
	for outline in location.house_outlines:
		draw_colored_polygon(outline, Color(0.51, 0.38, 0.23))
	for x in range(ceili(bounds.position.x / GRID_SPACING) * GRID_SPACING, ceili(bounds.end.x), GRID_SPACING):
		draw_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y), GRID_COLOR, 0.12)
	for z in range(ceili(bounds.position.y / GRID_SPACING) * GRID_SPACING, ceili(bounds.end.y), GRID_SPACING):
		draw_line(Vector2(bounds.position.x, z), Vector2(bounds.end.x, z), GRID_COLOR, 0.12)
