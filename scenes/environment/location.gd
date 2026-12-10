@tool
extends Node3D

const TerrainData = preload("res://scenes/environment/terrain_data.gd")
const VillageHouse = preload("res://scenes/environment/buildings/village_house.gd")
const HALF_WIDTH := 76
const HALF_DEPTH := 64
const HOUSE_PAD_RADIUS := 5.2
const HOUSE_PAD_EDGE := 8.0
const HOUSE_CLEARANCE := 5.1

@export var terrain_material: Material
@export var terrain: TerrainData
@export var half_width := HALF_WIDTH
@export var half_depth := HALF_DEPTH
@export var dialogue_partner: Node3D
@export var elder: Node3D
@export var elder_monster_spawn: Marker3D
@export var doll: Node3D
@export var forest_monster_spawn: Marker3D
@onready var trail_exit: Node3D = $TrailExit
@onready var houses: Node3D = $Houses

var water_outlines: Array[PackedVector2Array] = []
var structure_outlines: Array[PackedVector2Array] = []
var house_outlines: Dictionary[VillageHouse, PackedVector2Array] = {}
var house_pads: Array[Vector3] = []
var house_models: Dictionary[String, PackedScene] = {}
var house_floors: Dictionary[String, MultiMesh] = {}


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if terrain == null:
		terrain = bake_terrain()
	trail_exit.position = ground_position(trail_exit.position)
	for house: VillageHouse in houses.get_children():
		house.position = ground_position(house.position)
		house.build(house_models, house_floors)
		var outline := PackedVector2Array()
		for corner: Vector3 in VillageHouse.FOOTPRINT:
			var point := house.to_global(corner)
			outline.append(Vector2(point.x, point.z))
		house_outlines[house] = outline


func bake_terrain() -> TerrainData:
	prepare_relief()
	var data := TerrainData.new()
	data.mesh = build_ground(data)
	data.collision = data.mesh.create_trimesh_shape()
	return data


func prepare_relief() -> void:
	house_pads.clear()
	for house: VillageHouse in get_node("Houses").get_children():
		var point := Vector2(house.position.x, house.position.z)
		house_pads.append(Vector3(point.x, ungraded_relief(point), point.y))


func ungraded_relief(_point: Vector2) -> float:
	return 0.0


func relief(point: Vector2) -> float:
	var raw_height := ungraded_relief(point)
	var distance_squared := HOUSE_PAD_EDGE * HOUSE_PAD_EDGE
	var pad_height := raw_height
	for pad in house_pads:
		var distance := point.distance_squared_to(Vector2(pad.x, pad.z))
		if distance < distance_squared:
			distance_squared = distance
			pad_height = pad.y
	return lerpf(pad_height, raw_height, smoothstep(HOUSE_PAD_RADIUS, HOUSE_PAD_EDGE, sqrt(distance_squared)))


func is_near_house(point: Vector2) -> bool:
	for house: VillageHouse in houses.get_children():
		if point.distance_squared_to(Vector2(house.position.x, house.position.z)) < HOUSE_CLEARANCE * HOUSE_CLEARANCE:
			return true
	return false


func nearby_door(player_position: Vector3) -> VillageHouse:
	var nearest: VillageHouse
	var distance := VillageHouse.DOOR_REACH * VillageHouse.DOOR_REACH
	for house: VillageHouse in houses.get_children():
		var candidate := house.door_distance_squared(player_position)
		if candidate < distance:
			nearest = house
			distance = candidate
	return nearest


func update_interiors(player_position: Vector3) -> void:
	for house: VillageHouse in houses.get_children():
		var distance := player_position.distance_squared_to(house.global_position)
		house.interior.visible = distance < 18.0 * 18.0


func house_at(player_position: Vector3) -> VillageHouse:
	for house: VillageHouse in houses.get_children():
		if house.contains_interior(player_position):
			return house
	return null


func accessible_spawn(point: Vector3) -> Vector3:
	for house: VillageHouse in houses.get_children():
		if point.distance_squared_to(house.global_position) > 5.0 * 5.0:
			continue
		if house.blocks_spawn(point):
			# An older checkpoint may occupy a wall or a piece of new furniture.
			var entrance := house.to_global(Vector3(0, 0, VillageHouse.HALF_SIZE + 1.3))
			return ground_position(entrance)
	return point


func trail_z(x: float) -> float:
	return 1.55 * sin(x * 0.12) + 1.10 * sin(x * 0.039)


func hill(point: Vector2, center: Vector2, radius: Vector2) -> float:
	return exp(-((point - center) / radius).length_squared())


func ground_position(point: Vector3) -> Vector3:
	var x := clampf(point.x + half_width, 0.0, half_width * 2.0)
	var z := clampf(point.z + half_depth, 0.0, half_depth * 2.0)
	var column := mini(floori(x), half_width * 2 - 1)
	var row := mini(floori(z), half_depth * 2 - 1)
	var u := x - column
	var v := z - row
	var stride := half_width * 2 + 1
	var index := row * stride + column
	var heights := terrain.heights
	# Match the diagonal used by the collision mesh.
	if u + v <= 1.0:
		point.y = heights[index] * (1.0 - u - v) + heights[index + 1] * u + heights[index + stride] * v
	else:
		point.y = heights[index + stride + 1] * (u + v - 1.0) + heights[index + 1] * (1.0 - v) + heights[index + stride] * (1.0 - u)
	return point


func build_ground(data: TerrainData) -> ArrayMesh:
	var stride := half_width * 2 + 1
	var rows := half_depth * 2 + 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var heights := PackedFloat32Array()
	vertices.resize(stride * rows)
	normals.resize(vertices.size())
	heights.resize(vertices.size())
	indices.resize((stride - 1) * (rows - 1) * 6)
	var triangle_index := 0
	for row in range(rows):
		for column in range(stride):
			var point := Vector2(column - half_width, row - half_depth)
			var index := row * stride + column
			heights[index] = relief(point)
			vertices[index] = Vector3(point.x, heights[index], point.y)
			if row < rows - 1 and column < stride - 1:
				indices[triangle_index] = index
				indices[triangle_index + 1] = index + 1
				indices[triangle_index + 2] = index + stride
				indices[triangle_index + 3] = index + 1
				indices[triangle_index + 4] = index + stride + 1
				indices[triangle_index + 5] = index + stride
				triangle_index += 6
	for row in range(rows):
		for column in range(stride):
			var side := vertices[row * stride + mini(column + 1, stride - 1)] - vertices[row * stride + maxi(column - 1, 0)]
			var forward := vertices[mini(row + 1, rows - 1) * stride + column] - vertices[maxi(row - 1, 0) * stride + column]
			normals[row * stride + column] = forward.cross(side).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	data.heights = heights
	return mesh
