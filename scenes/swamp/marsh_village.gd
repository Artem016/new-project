@tool
extends "res://scenes/environment/location.gd"

const NatureScatter = preload("res://scenes/environment/nature_scatter.gd")
const WaterShader = preload("res://scenes/swamp/swamp_water.gdshader")
const WOOD_DARK := Color(0.19, 0.134, 0.090)
const WOOD_LIGHT := Color(0.43, 0.34, 0.23)
const VILLAGE_MODEL := "res://assets/environment/medieval_village_megakit/gltf/%s.gltf"
const WALKWAY_STARTS := [Vector2(15.8, 8.1), Vector2(22.7, -10.0), Vector2(8.3, -5.0)]
const WALKWAY_ENDS := [Vector2(20.1, 26.4), Vector2(26.8, -29.8), Vector2(9.4, -10.6)]
const WALKWAY_WIDTHS := [2.12, 1.85, 1.72]
const WATER_LEVEL := -0.17

var random := RandomNumberGenerator.new()
var boards: Array[Transform3D] = []
var board_colors: Array[Color] = []
var shores: Array[Vector4] = []


func _init() -> void:
	water_outlines = [
		PackedVector2Array([
			Vector2(-76, -64), Vector2(76, -64), Vector2(76, -17), Vector2(65, -12), Vector2(54, -12), Vector2(47, -16),
			Vector2(40, -13.6), Vector2(34, -17.5), Vector2(29, -15.0), Vector2(22, -11.9),
			Vector2(18, -15.7), Vector2(11, -13.5), Vector2(4, -15.9), Vector2(-3, -13.7),
			Vector2(-10, -17), Vector2(-21, -19), Vector2(-31, -15), Vector2(-41, -18), Vector2(-54, -15.4), Vector2(-65, -20.5), Vector2(-76, -17),
		]),
		PackedVector2Array([
			Vector2(-76, 15), Vector2(-65, 18), Vector2(-54, 15), Vector2(-44, 13.4), Vector2(-36, 16.3), Vector2(-28, 12.1),
			Vector2(-20, 14.5), Vector2(-12, 12.3), Vector2(-3, 10.1), Vector2(4, 12.9),
			Vector2(10, 10.5), Vector2(16, 13.6), Vector2(17, 27), Vector2(18.9, 35),
			Vector2(24, 35.5), Vector2(27.5, 27), Vector2(28.5, 14), Vector2(36, 16.4),
			Vector2(45, 12), Vector2(54, 15.7), Vector2(64, 18), Vector2(76, 14), Vector2(76, 64), Vector2(-76, 64),
		]),
		PackedVector2Array([
			Vector2(5.3, -6.3), Vector2(8.7, -5.9), Vector2(12.1, -8.2), Vector2(11.9, -10.4),
			Vector2(9.8, -11.6), Vector2(6.1, -10.5), Vector2(4.5, -8.1),
		]),
		PackedVector2Array([
			Vector2(36.7, 7.1), Vector2(40.9, 5.1), Vector2(46, 6.7), Vector2(50.6, 8.6),
			Vector2(46.2, 11.1), Vector2(39.1, 10.7), Vector2(35.9, 9.0),
		]),
	]


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	random.seed = 61227
	super._ready()
	var water := ShaderMaterial.new()
	water.shader = WaterShader
	for outline in water_outlines:
		add_water(outline, water)
	for index in range(WALKWAY_STARTS.size()):
		add_walkway(WALKWAY_STARTS[index], WALKWAY_ENDS[index], WALKWAY_WIDTHS[index])
	add_fence(Vector2(14.9, -6.5), Vector2(13.2, -11.1))
	add_fence(Vector2(19.2, -1.75), Vector2(27.9, -2.42))
	add_fence(Vector2(24.4, 5.23), Vector2(28.9, 5.05))
	add_fence(Vector2(34.55, -1.2), Vector2(38.45, -1.66))
	add_lantern(Vector2(12.8, 4.82))
	add_lantern(Vector2(17.2, -1.15))
	add_lantern(Vector2(26.5, 2.62))
	add_lantern(Vector2(-16.2, 3.5))
	plant_swamp()
	add_yard_prop("Prop_Wagon", Vector3(-42, 0, 3.8), 0.3)
	add_yard_prop("Prop_Crate", Vector3(-43.8, 0, 5.2), -0.3)
	add_yard_prop("Prop_Crate", Vector3(57.0, 0, -6.8), -0.1)
	add_instances("WeatheredWood", BoxMesh.new(), boards, board_colors)


func prepare_relief() -> void:
	cache_shores()
	super.prepare_relief()


func cache_shores() -> void:
	shores.clear()
	for outline in water_outlines:
		for index in range(outline.size()):
			var start := outline[index]
			var end := outline[(index + 1) % outline.size()]
			if (start.x == end.x and absf(start.x) == HALF_WIDTH) or (start.y == end.y and absf(start.y) == HALF_DEPTH):
				continue
			shores.append(Vector4(start.x, start.y, end.x, end.y))


func marsh_height(point: Vector2) -> float:
	var distance_squared := INF
	for segment in shores:
		var nearest := Geometry2D.get_closest_point_to_segment(point, Vector2(segment.x, segment.y), Vector2(segment.z, segment.w))
		distance_squared = minf(distance_squared, point.distance_squared_to(nearest))
	var shore_distance := sqrt(distance_squared)
	for outline in water_outlines:
		if Geometry2D.is_point_in_polygon(point, outline):
			shore_distance = -shore_distance
			break

	var basin := lerpf(-0.88, 0.18, smoothstep(-3.0, 1.7, shore_distance))
	var banks := 2.5 * hill(point, Vector2(-33, -10), Vector2(16, 8))
	banks += 2.9 * hill(point, Vector2(33, -8), Vector2(14, 8))
	banks += 1.8 * hill(point, Vector2(-18, 8), Vector2(11, 6))
	banks += 1.25 * hill(point, Vector2(24, 21), Vector2(6, 12))
	banks += 2.0 * hill(point, Vector2(-64, 9.5), Vector2(12, 8))
	banks += 1.6 * hill(point, Vector2(61, -9), Vector2(12, 8))
	banks += 0.40 * sin(point.x * 0.23 + point.y * 0.36) + 0.35
	var road := smoothstep(2.2, 6.5, absf(point.y - trail_z(point.x)))
	var clearing := smoothstep(8.0, 14.0, point.length())
	var dry_ground := smoothstep(1.0, 4.0, shore_distance)
	return basin - (1.0 - clearing) * 0.18 * dry_ground + banks * dry_ground * clearing * lerpf(0.22, 1.0, road)


func ungraded_relief(point: Vector2) -> float:
	var height := marsh_height(point)
	for index in range(WALKWAY_STARTS.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(point, WALKWAY_STARTS[index], WALKWAY_ENDS[index])
		var edge := 1.0 - smoothstep(WALKWAY_WIDTHS[index] * 0.5, WALKWAY_WIDTHS[index] * 0.5 + 2.0, point.distance_to(nearest))
		height = lerpf(height, maxf(height, 0.03), edge)
	var island := 1.0 - smoothstep(4.0, 8.0, point.distance_to(Vector2(20.8, 32.2)))
	return lerpf(height, maxf(height, 0.25), island)


func add_water(outline: PackedVector2Array, material: ShaderMaterial) -> void:
	var vertices := Geometry2D.triangulate_polygon(outline)
	var surface := ImmediateMesh.new()
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for index in vertices:
		var point := outline[index]
		surface.surface_set_normal(Vector3.UP)
		surface.surface_add_vertex(Vector3(point.x, WATER_LEVEL, point.y))
	surface.surface_end()
	var pool := MeshInstance3D.new()
	pool.mesh = surface
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)


func add_yard_prop(model_name: String, point: Vector3, yaw: float) -> void:
	var scene := load(VILLAGE_MODEL % model_name) as PackedScene
	var prop := scene.instantiate() as Node3D
	prop.position = ground_position(point)
	prop.rotation.y = yaw
	add_child(prop)
	var mesh := prop.get_child(0) as MeshInstance3D
	var bounds := mesh.transform * mesh.get_aabb()
	var body := StaticBody3D.new()
	body.collision_layer = VillageHouse.SCENERY_LAYER
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = bounds.get_center()
	body.add_child(collider)
	prop.add_child(body)


func add_walkway(start: Vector2, end: Vector2, width: float) -> void:
	var direction := (end - start).normalized()
	var side := direction.orthogonal()
	var yaw := atan2(direction.x, direction.y)
	var plank_count := ceili(start.distance_to(end) / 0.37)
	var spacing := start.distance_to(end) / plank_count
	for index in range(plank_count):
		var point := start + direction * spacing * (index + 0.5)
		add_board(point + side * random.randf_range(-0.09, 0.09), 0.070, Vector3(width + random.randf_range(-0.16, 0.16), 0.055, spacing * 0.87), yaw + random.randf_range(-0.05, 0.05))
		if index % 7 == 0:
			for edge in [-1.0, 1.0]:
				var height := random.randf_range(0.45, 0.95)
				add_board(point + side * (width * 0.55 * edge), height * 0.45, Vector3(0.14, height, 0.15), yaw)


func add_fence(start: Vector2, end: Vector2) -> void:
	var direction := (end - start).normalized()
	var yaw := atan2(direction.x, direction.y)
	var count := ceili(start.distance_to(end) / 1.42)
	var spacing := start.distance_to(end) / count
	for index in range(count + 1):
		var point := start + direction * spacing * index
		var height := random.randf_range(0.76, 1.21)
		add_board(point, height / 2.0, Vector3(0.17, height, 0.18), yaw + 0.11)
		if index < count:
			add_board(point + direction * spacing * 0.50, random.randf_range(0.54, 0.72), Vector3(0.105, 0.16, spacing * 1.12), yaw)
			if index != 1:
				add_board(point + direction * spacing * 0.50, 0.29, Vector3(0.10, 0.095, spacing * 1.12), yaw + 0.025)


func add_board(point: Vector2, height: float, dimensions: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw).scaled_local(dimensions)
	var base := ground_position(Vector3(point.x, 0, point.y))
	boards.append(Transform3D(basis, base + Vector3.UP * height))
	board_colors.append(WOOD_DARK.lerp(WOOD_LIGHT, random.randf_range(0.16, 0.82)))


func add_lantern(point: Vector2) -> void:
	add_board(point, 1.28, Vector3(0.17, 2.56, 0.17), 0.08)
	add_board(point + Vector2(0, -0.21), 2.42, Vector3(0.15, 0.16, 0.50), 0.0)
	add_board(point + Vector2(0, -0.39), 2.06, Vector3(0.32, 0.09, 0.32), 0.0)
	add_board(point + Vector2(0, -0.39), 2.41, Vector3(0.35, 0.14, 0.35), 0.0)
	var wick := BoxMesh.new()
	wick.size = Vector3(0.19, 0.27, 0.19)
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color(1.0, 0.69, 0.29)
	wick.material = flame
	var lamp := MeshInstance3D.new()
	lamp.mesh = wick
	lamp.position = ground_position(Vector3(point.x, 0, point.y - 0.39)) + Vector3.UP * 2.23
	add_child(lamp)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.36)
	light.light_energy = 1.12
	light.omni_range = 5.4
	light.position = lamp.position
	light.add_to_group(&"world_lights")
	add_child(light)


func plant_swamp() -> void:
	var nature := NatureScatter.new()
	nature.name = "Nature"
	nature.ground_position = ground_position
	add_child(nature)
	for index in range(117):
		var x := random.randf_range(-72.0, 72.0)
		var shore := -1.0 if index % 2 == 0 else 1.0
		var z := shore * random.randf_range(17.5, 61.0)
		# Leave the boardwalks and peninsula open.
		if (x > 13.5 and x < 30.0) or is_near_house(Vector2(x, z)):
			continue
		var trees := NatureScatter.DEAD_TREES if index % 3 == 0 else NatureScatter.TWISTED_TREES
		nature.place(trees[index % trees.size()], Vector2(x, z), random.randf_range(3.2, 7.4), random.randf_range(0.0, TAU), true)

	for point: Vector2 in [Vector2(8.5, -8.8), Vector2(13.3, 6.9), Vector2(20.1, -12.1), Vector2(29.8, -2.5), Vector2(-13.1, -9.0)]:
		if not is_near_house(point):
			nature.place(NatureScatter.TWISTED_TREES[0], point, 5.2, random.randf_range(0.0, TAU), true)

	var shore_index := 0
	for outline in water_outlines:
		for index in range(outline.size()):
			var start := outline[index]
			var end := outline[(index + 1) % outline.size()]
			if start.distance_to(end) > 22.0:
				continue
			for _cluster in range(ceili(start.distance_to(end) / 2.0)):
				var point := start.lerp(end, random.randf()) + Vector2(random.randf_range(-0.75, 0.75), random.randf_range(-0.75, 0.75))
				if is_near_house(point):
					continue
				var grass := NatureScatter.GRASSES[shore_index % NatureScatter.GRASSES.size()]
				nature.place(grass, point, random.randf_range(0.35, 1.05), random.randf_range(0.0, TAU))
				shore_index += 1

	for index in range(90):
		var point := Vector2(random.randf_range(-70.0, 70.0), random.randf_range(4.5, 9.0) * (-1 if index % 2 == 0 else 1))
		if is_near_house(point):
			continue
		var cover := NatureScatter.BUSHES if index % 3 == 0 else NatureScatter.SMALL_PLANTS
		var height := random.randf_range(0.42, 0.80) if index % 3 == 0 else random.randf_range(0.12, 0.35)
		var variant := (floori(index / 3.0) + index % 3) % cover.size()
		nature.place(cover[variant], point, height, random.randf_range(0.0, TAU))

	var paving_count := NatureScatter.PAVING.size()
	for index in range(paving_count * 4):
		var side := -1.0 if index % 2 == 0 else 1.0
		var x := (12.0 + floorf(float(index) * 0.5) * 3.0) * side
		var lane_z := trail_z(x)
		var stone := NatureScatter.PAVING[index % paving_count]
		var point := Vector2(x, lane_z + random.randf_range(-0.74, 0.74))
		if not is_near_house(point):
			nature.place(stone, point, random.randf_range(0.09, 0.16), random.randf_range(0.0, TAU))
	nature.build()


func add_instances(node_name: String, mesh: PrimitiveMesh, transforms: Array[Transform3D], colors: Array[Color], cast_shadows: bool = true) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.93
	mesh.material = material
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
		multimesh.set_instance_color(index, colors[index])
	var batch := MultiMeshInstance3D.new()
	batch.name = node_name
	batch.multimesh = multimesh
	if not cast_shadows:
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
