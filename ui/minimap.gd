extends Control

const BlueKnight = preload("res://characters/knights/blue_knight.gd")
const WorldLocation = preload("res://scenes/environment/location.gd")
const MinimapTerrain = preload("res://ui/minimap_terrain.gd")
const VIEW_WIDTH := 28.0
const UPDATE_INTERVAL := 0.05
const INSET := 7.0
const FRAME_COLOR := Color(0.53, 0.45, 0.32)
const MARKER_OUTLINE := Color(0.06, 0.08, 0.10)

@export var player: BlueKnight
@export var ground: MeshInstance3D
@export var grandmother: Node3D
@export var notice_board: Node3D

@onready var terrain: MinimapTerrain = $MapView/Terrain

var location: WorldLocation
var doll_target: Node3D
var elizabeth_target: Node3D
var elder_target: Node3D
var manor_targets: Array[Node3D] = []
var update_left := 0.0
var camera_yaw := 0.0
var world_to_map := Transform2D.IDENTITY


func _ready() -> void:
	resized.connect(update_map)


func set_location(next_location: WorldLocation) -> void:
	location = next_location
	terrain.set_terrain(location, ground.global_transform * ground.get_aabb())
	update_map()


func set_doll_marker(target: Node3D) -> void:
	doll_target = target
	queue_redraw()


func set_elizabeth_marker(target: Node3D) -> void:
	elizabeth_target = target
	queue_redraw()


func set_elder_marker(target: Node3D) -> void:
	elder_target = target
	queue_redraw()


func set_manor_markers(targets: Array[Node3D]) -> void:
	manor_targets = targets
	queue_redraw()


func refresh_houses(ring_available: bool) -> void:
	terrain.ring_available = ring_available
	terrain.queue_redraw()


func _process(delta: float) -> void:
	update_left -= delta
	if update_left <= 0.0 or camera_yaw != player.follow_camera.yaw:
		update_left = UPDATE_INTERVAL
		update_map()


func update_map() -> void:
	camera_yaw = player.follow_camera.yaw
	var player_position := player.global_position
	# At zero yaw the camera faces +Z, which projects down on the map.
	var centered := Transform2D(camera_yaw + PI, Vector2.ONE * map_scale(), 0.0, size * 0.5)
	world_to_map = centered.translated_local(-Vector2(player_position.x, player_position.z))
	terrain.transform = world_to_map.translated(-Vector2.ONE * INSET)
	queue_redraw()


func _draw() -> void:
	var frame := Rect2(Vector2.ZERO, size)
	var view := frame.grow(-INSET)
	draw_rect(frame, FRAME_COLOR, false, 1.0)
	draw_rect(view, Color(0.33, 0.36, 0.31), false, 1.0)

	var marker_area := view.grow(-6.0)
	if is_instance_valid(grandmother) and grandmother.is_visible_in_tree():
		draw_marker(grandmother.global_position, Color(1.0, 0.79, 0.37), marker_area)
	if notice_board.is_visible_in_tree():
		draw_marker(notice_board.global_position, Color(1.0, 0.79, 0.37), marker_area)
	for opponent in player.opponents:
		if opponent.is_visible_in_tree() and opponent.health > 0:
			draw_marker(opponent.global_position, Color(0.97, 0.34, 0.30), marker_area)
	for monster in player.monsters:
		if not is_instance_valid(monster) or not monster.is_visible_in_tree():
			continue
		if monster.health > 0:
			draw_marker(monster.global_position, Color(0.97, 0.34, 0.30), marker_area)
		elif monster.can_be_looted():
			draw_marker(monster.loot_position(), Color(1.0, 0.79, 0.37), marker_area)
	if is_instance_valid(location) and location.trail_exit != doll_target and location.trail_exit not in manor_targets:
		draw_direction_marker(location.trail_exit.global_position, marker_area, Color(0.58, 0.90, 0.73), 5.0)
	for target in manor_targets:
		if is_instance_valid(target) and target != doll_target:
			draw_direction_marker(target.global_position, marker_area, Color(0.82, 0.72, 1.0), 6.0)
	if is_instance_valid(doll_target):
		draw_direction_marker(doll_target.global_position, marker_area, Color(1.0, 0.76, 0.29), 6.0)
	if is_instance_valid(elizabeth_target):
		draw_quest_marker(elizabeth_target.global_position, marker_area)
	if is_instance_valid(elder_target):
		draw_quest_marker(elder_target.global_position, marker_area)
	draw_player()


func map_position(world_position: Vector3) -> Vector2:
	return world_to_map * Vector2(world_position.x, world_position.z)


func map_scale() -> float:
	return (minf(size.x, size.y) - INSET * 2.0) / VIEW_WIDTH


func draw_marker(world_position: Vector3, color: Color, area: Rect2) -> void:
	var point := map_position(world_position)
	if area.has_point(point):
		draw_circle(point, 5.5, MARKER_OUTLINE, true, -1.0, true)
		draw_circle(point, 4.0, color, true, -1.0, true)


func draw_direction_marker(world_position: Vector3, area: Rect2, color: Color, radius: float) -> void:
	var point := direction_marker_position(world_position, area)
	var marker := PackedVector2Array([point + Vector2.UP * radius, point + Vector2.RIGHT * radius, point + Vector2.DOWN * radius, point + Vector2.LEFT * radius])
	draw_colored_polygon(marker, color)
	marker.append(marker[0])
	draw_polyline(marker, MARKER_OUTLINE, 1.5, true)


func direction_marker_position(world_position: Vector3, area: Rect2) -> Vector2:
	var center := area.get_center()
	var offset := map_position(world_position) - center
	var distance := maxf(absf(offset.x) / (area.size.x * 0.5), absf(offset.y) / (area.size.y * 0.5))
	return center + offset / maxf(distance, 1.0)


func draw_quest_marker(world_position: Vector3, area: Rect2) -> void:
	var point := direction_marker_position(world_position, area.grow(-3.0))
	var font := get_theme_default_font()
	var baseline := point + Vector2(-5.0, 6.0)
	draw_string_outline(font, baseline, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 5, MARKER_OUTLINE)
	draw_string(font, baseline, "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1.0, 0.83, 0.24))


func draw_player() -> void:
	var center := size * 0.5
	var world_forward := player.global_basis.z
	var forward := world_to_map.basis_xform(Vector2(world_forward.x, world_forward.z)).normalized()
	var side := forward.orthogonal()
	var arrow := PackedVector2Array([
		center + forward * 9.0,
		center - forward * 5.0 + side * 6.0,
		center - forward * 5.0 - side * 6.0,
	])
	draw_colored_polygon(arrow, Color(0.40, 0.75, 1.0))
	arrow.append(arrow[0])
	draw_polyline(arrow, MARKER_OUTLINE, 1.5, true)
