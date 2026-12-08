extends Node3D

const MODEL_PATH := "res://assets/environment/stylized_nature_megakit/gltf/%s.gltf"
const CELL_SIZE := 36.0
const DETAIL_DISTANCE := 39.0
const ROCK_DISTANCE := 64.0
const RANGE_MARGIN := 4.0

const COMMON_TREES: Array[String] = [
	"CommonTree_1",
	"CommonTree_2",
	"CommonTree_3",
	"CommonTree_4",
	"CommonTree_5",
]
const DEAD_TREES: Array[String] = [
	"DeadTree_1",
	"DeadTree_2",
	"DeadTree_3",
	"DeadTree_4",
	"DeadTree_5",
]
const PINES: Array[String] = [
	"Pine_1",
	"Pine_2",
	"Pine_3",
	"Pine_4",
	"Pine_5",
]
const TWISTED_TREES: Array[String] = [
	"TwistedTree_1",
	"TwistedTree_2",
	"TwistedTree_3",
	"TwistedTree_4",
	"TwistedTree_5",
]
const GRASSES: Array[String] = [
	"Grass_Common_Short",
	"Grass_Common_Tall",
	"Grass_Wispy_Short",
	"Grass_Wispy_Tall",
]
const BUSHES: Array[String] = [
	"Bush_Common",
	"Bush_Common_Flowers",
	"Fern_1",
	"Plant_1_Big",
	"Plant_7_Big",
]
const FLOWERS: Array[String] = [
	"Flower_3_Group",
	"Flower_3_Single",
	"Flower_4_Group",
	"Flower_4_Single",
	"Petal_1",
	"Petal_2",
	"Petal_3",
	"Petal_4",
	"Petal_5",
]
const SMALL_PLANTS: Array[String] = [
	"Clover_1",
	"Clover_2",
	"Mushroom_Common",
	"Mushroom_Laetiporus",
	"Plant_1",
	"Plant_7",
]
const ROCKS: Array[String] = [
	"Rock_Medium_1",
	"Rock_Medium_2",
	"Rock_Medium_3",
]
const PEBBLES: Array[String] = [
	"Pebble_Round_1",
	"Pebble_Round_2",
	"Pebble_Round_3",
	"Pebble_Round_4",
	"Pebble_Round_5",
	"Pebble_Square_1",
	"Pebble_Square_2",
	"Pebble_Square_3",
	"Pebble_Square_4",
	"Pebble_Square_5",
	"Pebble_Square_6",
]
const PAVING: Array[String] = [
	"RockPath_Round_Small_1",
	"RockPath_Round_Small_2",
	"RockPath_Round_Small_3",
	"RockPath_Round_Thin",
	"RockPath_Round_Wide",
	"RockPath_Square_Small_1",
	"RockPath_Square_Small_2",
	"RockPath_Square_Small_3",
	"RockPath_Square_Thin",
	"RockPath_Square_Wide",
]

var batches: Dictionary[String, Dictionary] = {}
var ground_position: Callable


func place(variant: String, point: Vector2, height: float, yaw: float, shadows: bool = false) -> void:
	if not batches.has(variant):
		var scene := load(MODEL_PATH % variant) as PackedScene
		if scene == null:
			return
		var model := scene.instantiate() as Node3D
		var part := model.get_child(0) as MeshInstance3D
		var mesh := part.mesh
		var model_transform := model.transform * part.transform
		batches[variant] = {
			"mesh": mesh,
			"transform": model_transform,
			"height": (model_transform * mesh.get_aabb()).size.y,
			"cells": {},
			"shadows": shadows,
		}
		model.free()

	var batch := batches[variant]
	var scale_factor := height / float(batch.height)
	var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * scale_factor)
	var base: Vector3 = ground_position.call(Vector3(point.x, 0.0, point.y))
	var placement := Transform3D(basis, base + Vector3.UP * 0.026)
	var cell := Vector2i((point / CELL_SIZE + Vector2(0.5, 0.5)).floor())
	var cells: Dictionary = batch.cells
	if not cells.has(cell):
		cells[cell] = []
	var cell_origin := Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
	placement.origin -= cell_origin
	cells[cell].append(placement * batch.transform)


func build() -> void:
	for variant in batches:
		var batch := batches[variant]
		var cells: Dictionary = batch.cells
		for cell: Vector2i in cells:
			var placements: Array = cells[cell]
			var instances := MultiMesh.new()
			instances.transform_format = MultiMesh.TRANSFORM_3D
			instances.mesh = batch.mesh
			instances.instance_count = placements.size()
			var bounds: AABB = placements[0] * instances.mesh.get_aabb()
			for index in range(placements.size()):
				instances.set_instance_transform(index, placements[index])
				bounds = bounds.merge(placements[index] * instances.mesh.get_aabb())
			instances.custom_aabb = bounds

			var node := MultiMeshInstance3D.new()
			node.name = "%s_%d_%d" % [variant, cell.x, cell.y]
			node.position = Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)
			node.multimesh = instances
			node.lod_bias = 0.75
			if not batch.shadows:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var distance := ROCK_DISTANCE if variant in ROCKS else DETAIL_DISTANCE
				# Use the nearest possible instance distance when the cell is wide.
				node.visibility_range_end = distance + Vector2(bounds.size.x, bounds.size.z).length() * 0.5
				node.visibility_range_end_margin = RANGE_MARGIN
			add_child(node)
	batches.clear()
