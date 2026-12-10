extends "res://scenes/environment/location.gd"

const Wall = preload("res://assets/environment/ultimate_modular_ruins/Wall.obj")
const BrokenWall = preload("res://assets/environment/ultimate_modular_ruins/Wall_Broken.obj")
const Floor = preload("res://assets/environment/ultimate_modular_ruins/Floor_Standard.obj")
const HallArch = preload("res://assets/environment/ultimate_modular_ruins/Wall_ArchRound.obj")
const ChapelArch = preload("res://assets/environment/ultimate_modular_ruins/Wall_ArchGothic.obj")
const Column = preload("res://assets/environment/ultimate_modular_ruins/Column_Round.obj")
const Rubble = preload("res://assets/environment/ultimate_modular_ruins/Bricks.obj")
const Banner = preload("res://assets/environment/ultimate_modular_ruins/Flag_Wall.obj")
const Candles = preload("res://assets/environment/ultimate_modular_ruins/Candles_1.obj")
const Table = preload("res://assets/environment/fantasy_props_megakit/gltf/Table_Large.gltf")
const Bench = preload("res://assets/environment/fantasy_props_megakit/gltf/Bench.gltf")
const SaveliyScene = preload("res://characters/villagers/saveliy.tscn")
const MiraScene = preload("res://characters/villagers/mira.tscn")
const ManorEncounter = preload("res://scenes/manor/manor_encounter.gd")
const ManorQuestState = preload("res://persistence/manor_quest_state.gd")

@onready var masonry: StaticBody3D = $Masonry
@onready var diary: Marker3D = $Diary
@onready var inscription: Marker3D = $Inscription
@onready var chapel_entry: Marker3D = $ChapelEntry
@onready var saveliy_spawn: Marker3D = $SaveliySpawn
@onready var mira_spawn: Marker3D = $MiraSpawn
@onready var chapel_gate: StaticBody3D = $ChapelDoor
@onready var night_checkpoint: Marker3D = $NightCheckpoint
@onready var encounter: ManorEncounter = $Encounter

var saveliy: StaticBody3D
var mira: StaticBody3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	super._ready()
	# The road runs west to east through the courtyard and into the hall.
	wall_run(Vector3(-6, 0, -7), 8, 0, 0.9, BrokenWall)
	wall_run(Vector3(-6, 0, 7), 8, 0, 0.9, BrokenWall)
	add_arch(HallArch, Vector3(2, 0, 0), PI * 0.5)
	for side in [-1.0, 1.0]:
		wall_run(Vector3(2, 0, side * 4.0), 2, PI * 0.5, 1.75)
	wall_run(Vector3(9, 0, 6), 7, 0, 1.75)
	wall_run(Vector3(16, 0, 0), 6, PI * 0.5, 1.75)
	wall_run(Vector3(4, 0, -6), 2, 0, 1.75)
	wall_run(Vector3(13, 0, -6), 3, 0, 1.75)
	add_floor(Vector3(-13, 0.015, -2), 8, 3)
	add_floor(Vector3(3, 0.015, -5), 7, 6)

	add_arch(ChapelArch, Vector3(8, 0, -6), 0.0)
	wall_run(Vector3(1.5, 0, -6), 1, 0, 1.85)
	wall_run(Vector3(1, 0, -11), 5, PI * 0.5, 1.85)
	wall_run(Vector3(15, 0, -11), 5, PI * 0.5, 1.85)
	wall_run(Vector3(8, 0, -16), 7, 0, 1.85)
	add_floor(Vector3(2, 0.015, -15), 7, 5)

	for point in [Vector3(-11, 0, -4.8), Vector3(-11, 0, 4.8), Vector3(5, 0, -3.4), Vector3(5, 0, 3.4)]:
		add_mesh(Column, point)
		add_barrier(point + Vector3.UP * 1.98, Vector3(0.65, 3.96, 0.65))
	add_mesh(Rubble, Vector3(-5, 0, -5.0), 0.44)
	add_mesh(Rubble, Vector3(-1.0, 0, 5.2), -0.75)
	add_mesh(Banner, Vector3(15.70, 1.58, 0), -PI * 0.5)
	add_mesh(Candles, Vector3(6.36, 0, -5.25), 0.25, Vector3.ONE * 0.65)
	add_mesh(Candles, Vector3(9.68, 0, -5.22), -0.2, Vector3.ONE * 0.65)
	add_furniture(Table, Vector3(12.1, 0.025, 2.9), Vector3(1.33, 0.74, 0.76))
	add_furniture(Bench, Vector3(12.1, 0.025, 4.1), Vector3(1.38, 0.48, 0.5))

	for area: Rect2 in [Rect2(-14, -7, 16, 14), Rect2(2, -6, 14, 12), Rect2(1, -16, 14, 10)]:
		structure_outlines.append(PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]))


func spawn_saveliy() -> void:
	if not is_instance_valid(saveliy):
		saveliy = SaveliyScene.instantiate() as StaticBody3D
		saveliy.transform = saveliy_spawn.transform
		add_child(saveliy)


func project_night_result(outcome: String, creature_position: Vector3 = Vector3.INF, facing: float = 0.0) -> void:
	if outcome != ManorQuestState.RESCUED and outcome != ManorQuestState.DEFEATED:
		return
	chapel_gate.get_node(^"Door").hide()
	chapel_gate.set_deferred(&"collision_layer", 0)
	if outcome == ManorQuestState.RESCUED and not is_instance_valid(mira):
		mira = MiraScene.instantiate() as StaticBody3D
		mira.transform = mira_spawn.transform
		if creature_position.is_finite():
			mira.position = to_local(creature_position)
			mira.rotation.y = facing
		add_child(mira)


func wall_run(center: Vector3, count: int, yaw: float, height_scale: float, piece: Mesh = Wall) -> void:
	var axis := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	for index in range(count):
		var offset := 2.0 * index - float(count - 1)
		add_mesh(piece, center + axis * offset, yaw, Vector3(1.0, height_scale, 1.0))
	var height := height_scale if piece == BrokenWall else height_scale * 2.0
	add_barrier(center + Vector3.UP * height * 0.5, Vector3(count * 2.0, height, 0.47), yaw)


func add_arch(mesh: Mesh, point: Vector3, yaw: float) -> void:
	add_mesh(mesh, point, yaw)
	for side in [-1.0, 1.0]:
		var offset := Vector3(side * 1.61, 1.55, 0.0).rotated(Vector3.UP, yaw)
		add_barrier(point + offset, Vector3(0.82, 3.10, 0.49), yaw)
	add_barrier(point + Vector3.UP * 3.53, Vector3(4.0, 0.94, 0.49), yaw)


func add_mesh(mesh: Mesh, point: Vector3, yaw: float = 0.0, size: Vector3 = Vector3.ONE) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = point
	piece.rotation.y = yaw
	piece.scale = size
	add_child(piece)


func add_barrier(point: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var blocker := CollisionShape3D.new()
	blocker.shape = box
	blocker.position = point
	blocker.rotation.y = yaw
	masonry.add_child(blocker)


func add_floor(origin: Vector3, columns: int, rows: int) -> void:
	var tiles := MultiMesh.new()
	tiles.transform_format = MultiMesh.TRANSFORM_3D
	tiles.mesh = Floor
	tiles.instance_count = columns * rows
	for row in range(rows):
		for column in range(columns):
			var point := origin + Vector3(column * 2.0, 0, row * 2.0)
			tiles.set_instance_transform(row * columns + column, Transform3D(Basis.IDENTITY, point))
	var floor_mesh := MultiMeshInstance3D.new()
	floor_mesh.multimesh = tiles
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)


func add_furniture(scene: PackedScene, point: Vector3, size: Vector3) -> void:
	var furniture := scene.instantiate() as Node3D
	furniture.position = point
	add_child(furniture)
	add_barrier(point + Vector3.UP * size.y * 0.5, size)
