extends Node3D

const LootChest = preload("res://scenes/environment/props/loot_chest.gd")
const BUILDING_PATH := "res://assets/environment/medieval_village_megakit/gltf/%s.gltf"
const FURNITURE_PATH := "res://assets/environment/fantasy_props_megakit/gltf/%s.gltf"
const HALF_SIZE := 3.0
const FLOOR_HEIGHT := 0.025
const DOOR_WIDTH := 1.28
const DOOR_HEIGHT := 2.16
const DOOR_REACH := 2.0
const SCENERY_LAYER := 4
const PLAYER_RADIUS := 0.38
const FOOTPRINT := [
	Vector3(-HALF_SIZE, 0, -HALF_SIZE), Vector3(HALF_SIZE, 0, -HALF_SIZE),
	Vector3(HALF_SIZE, 0, HALF_SIZE), Vector3(-HALF_SIZE, 0, HALF_SIZE),
]

enum Interior { COTTAGE, LODGE, STOREHOUSE }

@export var interior_type: Interior
@export var chest_loot_id: String
@export var chest_gold := 0
@export var chest_health_potions := 0
@export var chest_has_ring := false

var interior: Node3D
var loot_chest: LootChest
var visited := false
var hinge: Node3D
var door_collision: CollisionShape3D
var blocking_shapes: Array[CollisionShape3D] = []
var door_animation: Tween
var is_open := false
var models: Dictionary[String, PackedScene]
var floor_tiles: Dictionary[String, MultiMesh]


func build(shared_models: Dictionary[String, PackedScene], shared_floors: Dictionary[String, MultiMesh]) -> void:
	models = shared_models
	floor_tiles = shared_floors
	interior = Node3D.new()
	interior.name = "Interior"
	add_child(interior)
	build_shell()
	furnish()
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.42, -0.5)
	light.light_color = Color(1.0, 0.73, 0.45)
	light.light_energy = 1.52
	light.omni_range = 5.2
	light.distance_fade_enabled = true
	light.distance_fade_begin = 9.0
	light.distance_fade_length = 4.0
	light.add_to_group(&"world_lights")
	interior.add_child(light)
	interior.hide()


func build_shell() -> void:
	var brick := interior_type == Interior.STOREHOUSE
	var wall := "Wall_UnevenBrick_" if brick else "Wall_Plaster_"
	var floor_tile := "Floor_UnevenBrick" if brick else ("Floor_WoodLight" if interior_type == Interior.LODGE else "Floor_WoodDark")
	add_floor(floor_tile)
	for x in [-2.0, 0.0, 2.0]:
		add_model(BUILDING_PATH, wall + ("Door_Flat" if x == 0.0 else "Straight"), Vector3(x, 0, HALF_SIZE))
		add_model(BUILDING_PATH, wall + ("Window_Wide_Flat" if x == 0.0 else "Straight"), Vector3(x, 0, -HALF_SIZE), PI)
		for side in [-1.0, 1.0]:
			add_model(BUILDING_PATH, wall + ("Window_Wide_Flat" if x == 0.0 else "Straight"), Vector3(side * HALF_SIZE, 0, x), side * PI * 0.5)
	for z in [-HALF_SIZE, HALF_SIZE]:
		for x in [-HALF_SIZE, HALF_SIZE]:
			add_model(BUILDING_PATH, "Corner_Exterior_Brick" if brick else "Corner_Exterior_Wood", Vector3(x, 0, z))
	for side in [-1.0, 1.0]:
		var yaw: float = side * PI * 0.5
		add_model(BUILDING_PATH, "Window_Wide_Flat1", Vector3(side * HALF_SIZE, 0, 0), yaw)
		if not brick:
			add_model(BUILDING_PATH, "WindowShutters_Wide_Flat_Open", Vector3(side * HALF_SIZE, 0, 0), yaw)
	add_model(BUILDING_PATH, "Window_Wide_Flat1", Vector3(0, 0, -HALF_SIZE), PI)
	add_model(BUILDING_PATH, "Roof_RoundTiles_6x6", Vector3(0, 3.03, 0), 0, null, Vector3(0.94, 0.60, 0.94))
	for side in [-1.0, 1.0]:
		add_model(BUILDING_PATH, "Roof_Front_Brick6", Vector3(0, 3.03, side * HALF_SIZE), 0.0 if side > 0 else PI, null, Vector3(0.99, 0.62, 1))
	add_model(BUILDING_PATH, "Prop_Chimney2" if brick else "Prop_Chimney", Vector3(1.72, 4.13, -1.6), 0, null, Vector3.ONE * 0.65)

	var walls := StaticBody3D.new()
	walls.name = "Walls"
	walls.collision_layer = SCENERY_LAYER
	walls.collision_mask = 0
	add_child(walls)
	for side in [-1.0, 1.0]:
		add_box(walls, Vector3(side * HALF_SIZE, 1.5, 0), Vector3(0.32, 3, 6.25))
		var front_width := HALF_SIZE - DOOR_WIDTH * 0.5
		add_box(walls, Vector3(side * (DOOR_WIDTH * 0.5 + front_width * 0.5), 1.5, HALF_SIZE), Vector3(front_width, 3, 0.32))
	add_box(walls, Vector3(0, 1.5, -HALF_SIZE), Vector3(6, 3, 0.32))
	add_box(walls, Vector3(0, (DOOR_HEIGHT + 3.0) * 0.5, HALF_SIZE), Vector3(DOOR_WIDTH, 3.0 - DOOR_HEIGHT, 0.30))
	add_box(walls, Vector3(0, 3.18, 0), Vector3(6.10, 0.24, 6.10))

	hinge = Node3D.new()
	hinge.name = "Door"
	hinge.position = Vector3(-0.61, 0, HALF_SIZE)
	add_child(hinge)
	add_model(BUILDING_PATH, "Door_2_Flat" if brick else "Door_1_Flat", Vector3.ZERO, 0, hinge, Vector3(1.17, 1, 1))
	var door_body := StaticBody3D.new()
	door_body.name = "DoorCollision"
	door_body.collision_layer = SCENERY_LAYER
	door_body.collision_mask = 0
	add_child(door_body)
	door_collision = add_box(door_body, Vector3(0, DOOR_HEIGHT * 0.5, HALF_SIZE), Vector3(DOOR_WIDTH, DOOR_HEIGHT, 0.18))


func add_floor(tile_name: String) -> void:
	if not floor_tiles.has(tile_name):
		var model := find_model(BUILDING_PATH % tile_name).instantiate() as Node3D
		var piece := model.get_child(0) as MeshInstance3D
		var tiles := MultiMesh.new()
		tiles.transform_format = MultiMesh.TRANSFORM_3D
		tiles.mesh = piece.mesh
		tiles.instance_count = 9
		for row in range(3):
			for column in range(3):
				var point := Vector3(column * 2.0 - 2.0, FLOOR_HEIGHT, row * 2.0 - 2.0)
				var tile := Transform3D(Basis.IDENTITY, point) * model.transform * piece.transform
				tiles.set_instance_transform(row * 3 + column, tile)
		floor_tiles[tile_name] = tiles
		model.free()
	var floor_mesh := MultiMeshInstance3D.new()
	floor_mesh.name = "Floor"
	floor_mesh.multimesh = floor_tiles[tile_name]
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	interior.add_child(floor_mesh)


func furnish() -> void:
	var lodge := interior_type == Interior.LODGE
	var store := interior_type == Interior.STOREHOUSE
	var furniture := StaticBody3D.new()
	furniture.name = "FurnitureCollision"
	furniture.collision_layer = SCENERY_LAYER
	furniture.collision_mask = 0
	add_child(furniture)

	var table := Vector3(1.82, FLOOR_HEIGHT, -0.78)
	place_furniture("Workbench" if lodge else "Table_Large", table, PI * 0.5, furniture, 0.8 if not lodge else 1.0)
	table.y += 0.89 if lodge else 0.65
	add_model(FURNITURE_PATH, "Book_Stack_1" if lodge else "Table_Plate", table + Vector3(0.11, 0, -0.39), 0.2, interior)
	add_model(FURNITURE_PATH, "CandleStick" if lodge else "Mug", table + Vector3(-0.11, 0, 0.05), -0.45, interior)
	add_model(FURNITURE_PATH, "Scroll_1" if lodge else "Bottle_1", table + Vector3(0.05, 0, 0.43), 0.45, interior)
	place_furniture("Stool" if lodge else "Chair_1", Vector3(1.74, FLOOR_HEIGHT, 0.69), PI * 0.1, furniture)
	place_furniture("Bookcase_2" if lodge else "Cabinet", Vector3(1.62, FLOOR_HEIGHT, -2.54), PI, furniture, 0.84)
	add_model(FURNITURE_PATH, "Shelf_Simple", Vector3(1.4, 1.56, -2.78), 0, interior)
	add_model(FURNITURE_PATH, "SmallBottles_1", Vector3(1.32, 1.69, -2.59), 0, interior)
	add_model(FURNITURE_PATH, "Book_Simplified_Single", Vector3(1.77, 1.69, -2.59), -0.2, interior)
	add_model(FURNITURE_PATH, "Vase_2", Vector3(2.40, FLOOR_HEIGHT, 2.06), 0.24, interior, Vector3.ONE * 0.7)
	add_model(FURNITURE_PATH, "Peg_Rack", Vector3(-1.61, 1.64, -2.78), 0, interior)
	add_model(FURNITURE_PATH, "Lantern_Wall", Vector3(-2.78, 1.32, 0.1), PI * 0.5, interior, Vector3.ONE * 0.42)

	if store:
		var chest := place_furniture("Chest_Wood", Vector3(-2.07, FLOOR_HEIGHT, -1.74), 0.0, furniture)
		if not chest_loot_id.is_empty():
			loot_chest = LootChest.new()
			loot_chest.loot_id = chest_loot_id
			loot_chest.gold = chest_gold
			loot_chest.health_potions = chest_health_potions
			loot_chest.has_ring = chest_has_ring
			chest.add_child(loot_chest)
		place_furniture("Barrel_Apples", Vector3(-2.1, FLOOR_HEIGHT, -0.4), 0, furniture)
		place_furniture("Barrel", Vector3(-2.2, FLOOR_HEIGHT, 0.62), 0, furniture)
		place_furniture("Crate_Wooden", Vector3(-2.13, FLOOR_HEIGHT, 1.66), 0.10, furniture, 0.78)
		add_model(FURNITURE_PATH, "FarmCrate_Carrot", Vector3(-2.12, 0.86, 1.67), 0.1, interior)
		add_model(FURNITURE_PATH, "FarmCrate_Apple", Vector3(-2.20, 0.92, 0.62), -0.2, interior, Vector3.ONE * 0.82)
		add_model(BUILDING_PATH, "Prop_Crate", Vector3(-2.39, FLOOR_HEIGHT, -2.54), 0, interior, Vector3.ONE * 0.53)
	else:
		place_furniture("Bed_Twin2" if lodge else "Bed_Twin1", Vector3(-1.77, FLOOR_HEIGHT, -1.24), 0.0, furniture, 0.83)
		place_furniture("Nightstand_Shelf", Vector3(-2.37, FLOOR_HEIGHT, 0.19), PI * 0.5, furniture, 0.75)
		add_model(FURNITURE_PATH, "Potion_2" if lodge else "Candle_1", Vector3(-2.35, 0.95, 0.16), -0.25, interior)
		place_furniture("Whetstone" if lodge else "Bench", Vector3(-2.15, FLOOR_HEIGHT, 1.94), PI * 0.5, furniture, 0.68)
		add_model(FURNITURE_PATH, "Bag" if lodge else "Bucket_Wooden_1", Vector3(-1.36, FLOOR_HEIGHT, 2.22), 0.25, interior)
		add_model(FURNITURE_PATH, "Pot_1", Vector3(2.12, FLOOR_HEIGHT, -2.06), 0, interior)


func add_model(path: String, model_name: String, point: Vector3, yaw: float = 0.0, parent: Node3D = null, size: Vector3 = Vector3.ONE) -> Node3D:
	var model := find_model(path % model_name).instantiate() as Node3D
	model.position = point
	model.rotation.y = yaw
	model.scale = size
	(parent if parent != null else self).add_child(model, true)
	return model


func find_model(path: String) -> PackedScene:
	if not models.has(path):
		models[path] = load(path) as PackedScene
	return models[path]


func place_furniture(model_name: String, point: Vector3, yaw: float, body: StaticBody3D, size: float = 1.0) -> Node3D:
	var model := add_model(FURNITURE_PATH, model_name, point, yaw, interior, Vector3.ONE * size)
	var bounds := AABB()
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part_bounds := model.global_transform.affine_inverse() * part.global_transform * part.get_aabb()
		bounds = part_bounds if not bounds.has_volume() else bounds.merge(part_bounds)
	if bounds.has_volume():
		var dimensions := bounds.size * size
		add_box(body, model.transform * bounds.get_center(), dimensions, yaw)
	return model


func add_box(body: StaticBody3D, point: Vector3, size: Vector3, yaw: float = 0.0) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	collider.position = point
	collider.rotation.y = yaw
	body.add_child(collider)
	blocking_shapes.append(collider)
	return collider


func door_distance_squared(world_point: Vector3) -> float:
	var point := to_local(world_point)
	return (point - Vector3(0, 0, HALF_SIZE)).length_squared()


func contains_interior(world_point: Vector3) -> bool:
	var point := to_local(world_point)
	return absf(point.x) < HALF_SIZE and absf(point.z) < HALF_SIZE + 0.18 and point.y < 3.0


func can_close_door(world_point: Vector3) -> bool:
	var point := to_local(world_point)
	return absf(point.x) > 1.10 or point.z > HALF_SIZE + 0.6 or point.z < HALF_SIZE - 1.52 or point.y > DOOR_HEIGHT


func toggle_door(world_point: Vector3) -> void:
	if door_animation != null and door_animation.is_running():
		return
	if is_open and not can_close_door(world_point):
		return
	is_open = not is_open
	door_collision.set_deferred(&"disabled", is_open)
	door_animation = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	door_animation.tween_property(hinge, "rotation:y", PI * 0.55 if is_open else 0.0, 0.3)


func blocks_spawn(world_point: Vector3) -> bool:
	for collider in blocking_shapes:
		if collider.disabled:
			continue
		var point := collider.to_local(world_point)
		var half := (collider.shape as BoxShape3D).size * 0.5
		if absf(point.x) <= half.x + PLAYER_RADIUS and absf(point.z) <= half.z + PLAYER_RADIUS and point.y + 1.96 > -half.y and point.y < half.y:
			return true
	return false
