extends Node2D

const WorldLocation = preload("res://scenes/environment/location.gd")
const GRID_SPACING := 4
const GRID_COLOR := Color(0.44, 0.48, 0.41, 0.22)
const HOUSE_UNVISITED := Color(0.48, 0.50, 0.52)
const HOUSE_WITH_LOOT := Color(0.72, 0.25, 0.22)
const HOUSE_EMPTY := Color(0.27, 0.59, 0.76)

var location: WorldLocation
var bounds: Rect2
var ring_available := true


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
	for x in range(ceili(bounds.position.x / GRID_SPACING) * GRID_SPACING, ceili(bounds.end.x), GRID_SPACING):
		draw_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y), GRID_COLOR, 0.12)
	for z in range(ceili(bounds.position.y / GRID_SPACING) * GRID_SPACING, ceili(bounds.end.y), GRID_SPACING):
		draw_line(Vector2(bounds.position.x, z), Vector2(bounds.end.x, z), GRID_COLOR, 0.12)
	for house in location.house_outlines:
		draw_colored_polygon(location.house_outlines[house], house_color(house))
	for outline in location.structure_outlines:
		draw_colored_polygon(outline, Color(0.35, 0.35, 0.34))
		var boundary := outline.duplicate()
		boundary.append(boundary[0])
		draw_polyline(boundary, Color(0.49, 0.47, 0.40), 0.12)


func house_color(house: WorldLocation.VillageHouse) -> Color:
	if not house.visited:
		return HOUSE_UNVISITED
	if house.loot_chest != null and house.loot_chest.has_loot(ring_available):
		return HOUSE_WITH_LOOT
	if is_instance_valid(location.doll) and location.doll.get_parent() == house and location.doll.visible:
		return HOUSE_WITH_LOOT
	return HOUSE_EMPTY
