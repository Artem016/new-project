extends Control

const NOTICE_DISTANCE := 3.8
const SEARCH_DISTANCE := 2.1
const AIM_RADIUS := 0.20
const EDGE_MARGIN := 33.0
const OCCLUSION_MASK := 6
const BACKGROUND := Color(0.06, 0.07, 0.08, 0.92)

var focused_target: Node3D
var world_markers := PackedVector2Array()
var edge_markers: Array[Vector2] = []
var focus_position := Vector2.ZERO


func clear_targets() -> void:
	if focused_target == null and world_markers.is_empty() and edge_markers.is_empty():
		return
	focused_target = null
	world_markers.clear()
	edge_markers.clear()
	queue_redraw()


func update_targets(camera: Camera3D, player_position: Vector3, targets: Dictionary[Node3D, Vector3]) -> void:
	clear_targets()
	var center := size * 0.5
	var screen := Rect2(Vector2.ZERO, size).grow(-EDGE_MARGIN)
	if not screen.has_area():
		return
	var eye := player_position + Vector3.UP * 1.25
	var best_aim := pow(size.y * AIM_RADIUS, 2)
	for target in targets:
		var point := targets[target]
		var distance := (player_position + Vector3.UP * 0.6).distance_squared_to(point)
		if distance > NOTICE_DISTANCE * NOTICE_DISTANCE:
			continue
		var behind := camera.is_position_behind(point)
		var projected := camera.unproject_position(point) if not behind else Vector2.ZERO
		if behind or not screen.has_point(projected):
			var direction := projected - center
			if behind:
				var relative := camera.to_local(point)
				direction = Vector2(relative.x, -relative.y) if absf(relative.x) > 0.01 else Vector2.DOWN
			edge_markers.append(direction.normalized())
			continue
		var aim := center.distance_squared_to(projected)
		if distance <= SEARCH_DISTANCE * SEARCH_DISTANCE and aim < best_aim:
			var space := camera.get_world_3d().direct_space_state
			var query := PhysicsRayQueryParameters3D.create(eye, point, OCCLUSION_MASK)
			if space.intersect_ray(query).is_empty():
				if focused_target != null:
					world_markers.append(focus_position)
				focused_target = target
				focus_position = projected
				best_aim = aim
				continue
		world_markers.append(projected)
	if focused_target != null or not world_markers.is_empty() or not edge_markers.is_empty():
		queue_redraw()


func _draw() -> void:
	for point in world_markers:
		draw_circle(point, 8.0, BACKGROUND, true, -1.0, true)
		draw_arc(point, 5.0, 0.0, TAU, 20, Color.WHITE, 2.0, true)
	var half := size * 0.5 - Vector2.ONE * EDGE_MARGIN
	for direction in edge_markers:
		var scale_to_edge := maxf(absf(direction.x) / half.x, absf(direction.y) / half.y)
		var point := size * 0.5 + direction / scale_to_edge
		var side := direction.orthogonal()
		draw_circle(point, 12.0, BACKGROUND, true, -1.0, true)
		var arrow := PackedVector2Array([point + direction * 7.0, point - direction * 4.0 + side * 5.0, point - direction * 4.0 - side * 5.0])
		draw_colored_polygon(arrow, Color.WHITE)
	if focused_target == null:
		return
	var badge := Rect2(focus_position - Vector2(13, 13), Vector2(26, 26))
	draw_rect(badge, BACKGROUND)
	draw_rect(badge, Color.WHITE, false, 1.0)
	var font := get_theme_default_font()
	var baseline := focus_position + Vector2(-font.get_string_size("E", HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x * 0.5, 6)
	draw_string(font, baseline, "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
