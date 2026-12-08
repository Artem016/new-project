@tool
extends "res://scenes/environment/location.gd"

const NatureScatter = preload("res://scenes/environment/nature_scatter.gd")

var random := RandomNumberGenerator.new()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	super._ready()
	random.seed = 41973
	var nature := NatureScatter.new()
	nature.name = "Nature"
	nature.ground_position = ground_position
	add_child(nature)

	for column in range(18):
		var x := -70.0 + column * 8.2
		for row in range(15):
			var z := -57.0 + row * 8.15
			var point := Vector2(x, z) + Vector2(random.randf_range(-2.3, 2.3), random.randf_range(-2.3, 2.3))
			if absf(point.y - trail_z(point.x)) < 5.2 or is_near_house(point):
				continue
			var trees := NatureScatter.COMMON_TREES if (column + row) % 4 == 0 else NatureScatter.PINES
			var height := random.randf_range(3.9, 7.9)
			nature.place(trees[(column * 2 + row) % trees.size()], point, height, random.randf_range(0.0, TAU), true)

	plant(nature, NatureScatter.GRASSES, 155, 0.27, 0.77, 3.0, 13.0)
	plant(nature, NatureScatter.BUSHES, 56, 0.42, 0.98, 4.5, 34.0)
	plant(nature, NatureScatter.FLOWERS, 68, 0.18, 0.39, 2.8, 10.0)
	plant(nature, NatureScatter.SMALL_PLANTS, 61, 0.16, 0.38, 3.8, 24.0)
	plant(nature, NatureScatter.ROCKS, 38, 0.45, 1.3, 6.0, 48.0)
	plant(nature, NatureScatter.PEBBLES, 97, 0.09, 0.23, 1.4, 5.0)
	nature.build()


func plant(nature: NatureScatter, variants: Array[String], count: int, min_height: float, max_height: float, near_trail: float, far_trail: float) -> void:
	for index in range(count):
		var x := random.randf_range(-71.0, 71.0)
		var side := -1.0 if index % 2 == 0 else 1.0
		var z := trail_z(x) + side * random.randf_range(near_trail, far_trail)
		var point := Vector2(x, z)
		if not is_near_house(point):
			nature.place(variants[index % variants.size()], point, random.randf_range(min_height, max_height), random.randf_range(0.0, TAU))


func ungraded_relief(point: Vector2) -> float:
	var ridge := 6.8 * hill(point, Vector2(17, -25), Vector2(26, 13))
	ridge += 4.7 * hill(point, Vector2(-30, 21), Vector2(18, 19))
	ridge += 4.2 * hill(point, Vector2(38, 29), Vector2(16, 13))
	ridge += 5.3 * hill(point, Vector2(-60, -39), Vector2(14, 17))
	ridge += 5.8 * hill(point, Vector2(61, 43), Vector2(19, 16))
	var hollow := 2.5 * hill(point, Vector2(16, 15), Vector2(15, 11))
	hollow += 1.7 * hill(point, Vector2(-32, -25), Vector2(16, 15))
	var rolling := 0.65 * sin(point.x * 0.20 + point.y * 0.08) + 0.43 * cos(point.y * 0.27 - point.x * 0.11)
	var trail_height := 1.25 * sin((point.x + 54.0) * 0.053) + 0.6 * sin((point.x + 54.0) * 0.14)
	var from_trail := absf(point.y - trail_z(point.x))
	return lerpf(trail_height, ridge - hollow + rolling, smoothstep(2.0, 15.0, from_trail))
