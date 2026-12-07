extends Node3D

const WaterShader = preload("res://scenes/swamp/swamp_water.gdshader")
const WOOD_DARK := Color(0.19, 0.134, 0.090)
const WOOD_LIGHT := Color(0.43, 0.34, 0.23)
const HOUSE_CORNERS := [Vector2(-2.10, -1.99), Vector2(2.10, -1.99), Vector2(2.10, 1.99), Vector2(-2.10, 1.99)]

var water_outlines: Array[PackedVector2Array] = [
	PackedVector2Array([
		Vector2(-54, -46), Vector2(54, -46), Vector2(54, -12), Vector2(47, -16),
		Vector2(40, -13.6), Vector2(34, -17.5), Vector2(29, -15.0), Vector2(22, -11.9),
		Vector2(18, -15.7), Vector2(11, -13.5), Vector2(4, -15.9), Vector2(-3, -13.7),
		Vector2(-10, -17), Vector2(-21, -19), Vector2(-31, -15), Vector2(-41, -18), Vector2(-54, -15.4),
	]),
	PackedVector2Array([
		Vector2(-54, 15), Vector2(-44, 13.4), Vector2(-36, 16.3), Vector2(-28, 12.1),
		Vector2(-20, 14.5), Vector2(-12, 12.3), Vector2(-3, 10.1), Vector2(4, 12.9),
		Vector2(10, 10.5), Vector2(16, 13.6), Vector2(17, 27), Vector2(18.9, 35),
		Vector2(24, 35.5), Vector2(27.5, 27), Vector2(28.5, 14), Vector2(36, 16.4),
		Vector2(45, 12), Vector2(54, 15.7), Vector2(54, 46), Vector2(-54, 46),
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
var house_outlines: Array[PackedVector2Array] = []

var random := RandomNumberGenerator.new()
var reeds: Array[Transform3D] = []
var reed_colors: Array[Color] = []
var branches: Array[Transform3D] = []
var branch_colors: Array[Color] = []
var crowns: Array[Transform3D] = []
var crown_colors: Array[Color] = []
var boards: Array[Transform3D] = []
var board_colors: Array[Color] = []


func _ready() -> void:
	random.seed = 61227
	var water := ShaderMaterial.new()
	water.shader = WaterShader
	for outline in water_outlines:
		add_water(outline, water)
	cache_house_outlines()
	add_walkway(Vector2(15.8, 8.1), Vector2(20.1, 26.4), 2.12)
	add_walkway(Vector2(22.7, -10.0), Vector2(26.8, -29.8), 1.85)
	add_walkway(Vector2(8.3, -5.0), Vector2(9.4, -10.6), 1.72)
	add_fence(Vector2(14.9, -6.5), Vector2(13.2, -11.1))
	add_fence(Vector2(19.2, -1.75), Vector2(27.9, -2.42))
	add_fence(Vector2(24.4, 5.23), Vector2(28.9, 5.05))
	add_fence(Vector2(34.55, -1.2), Vector2(38.45, -1.66))
	add_lantern(Vector2(12.8, 4.82))
	add_lantern(Vector2(17.2, -1.15))
	add_lantern(Vector2(26.5, 2.62))
	add_lantern(Vector2(-16.2, 3.5))
	plant_swamp()
	add_instances("WeatheredWood", BoxMesh.new(), boards, board_colors)
	var twig := CylinderMesh.new()
	twig.top_radius = 0.29
	twig.bottom_radius = 0.56
	twig.height = 1.0
	twig.radial_segments = 5
	twig.rings = 0
	add_instances("Trees", twig, branches, branch_colors)
	add_instances("Rushes", twig, reeds, reed_colors, false)
	var foliage := SphereMesh.new()
	foliage.radius = 0.5
	foliage.height = 1.0
	foliage.radial_segments = 7
	foliage.rings = 3
	add_instances("Canopies", foliage, crowns, crown_colors)


func add_water(outline: PackedVector2Array, material: ShaderMaterial) -> void:
	var vertices := Geometry2D.triangulate_polygon(outline)
	var surface := ImmediateMesh.new()
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for index in vertices:
		var point := outline[index]
		surface.surface_set_normal(Vector3.UP)
		surface.surface_add_vertex(Vector3(point.x, 0.047, point.y))
	surface.surface_end()
	var pool := MeshInstance3D.new()
	pool.mesh = surface
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)


func cache_house_outlines() -> void:
	for house: Node3D in $Houses.get_children():
		var outline := PackedVector2Array()
		for corner: Vector2 in HOUSE_CORNERS:
			var point := house.to_global(Vector3(corner.x, 0, corner.y))
			outline.append(Vector2(point.x, point.z))
		house_outlines.append(outline)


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
	boards.append(Transform3D(basis, Vector3(point.x, height, point.y)))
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
	lamp.position = Vector3(point.x, 2.23, point.y - 0.39)
	add_child(lamp)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.36)
	light.light_energy = 1.12
	light.omni_range = 5.4
	light.position = lamp.position
	add_child(light)


func plant_swamp() -> void:
	for index in range(83):
		var x := random.randf_range(-52.0, 52.0)
		var shore := -1.0 if index % 2 == 0 else 1.0
		var z := shore * random.randf_range(16.0, 43.5)
		# Leave an open approach to each of the two boardwalks and the peninsula.
		if x > 13.5 and x < 30.0:
			continue
		add_tree(Vector2(x, z), random.randf_range(3.4, 8.2), index % 3 != 0)
	add_tree(Vector2(8.5, -8.8), 5.8, false)
	add_tree(Vector2(13.3, 6.9), 6.6, true)
	add_tree(Vector2(20.1, -12.1), 6.1, false)
	add_tree(Vector2(29.8, -2.5), 7.1, true)
	add_tree(Vector2(-13.1, -9.0), 6.2, true)
	branches.append(segment(Vector3(10.3, 0.24, 10.77), Vector3(14.1, 0.29, 12.26), 0.59))
	branch_colors.append(Color(0.23, 0.164, 0.093))
	branches.append(segment(Vector3(23.9, 0.18, -13.1), Vector3(27.1, 0.22, -13.91), 0.45))
	branch_colors.append(Color(0.24, 0.18, 0.113))
	for outline in water_outlines:
		for index in range(outline.size()):
			var start := outline[index]
			var end := outline[(index + 1) % outline.size()]
			if start.distance_to(end) > 22.0:
				continue
			for _cluster in range(ceili(start.distance_to(end) / 2.8)):
				var point := start.lerp(end, random.randf())
				add_reed_cluster(point)
	for index in range(30):
		var x := random.randf_range(-44, 46)
		var z := random.randf_range(4.7, 8.8) * (-1 if index % 2 == 0 else 1)
		add_reed_cluster(Vector2(x, z))


func add_tree(point: Vector2, height: float, leafy: bool) -> void:
	var foot := Vector3(point.x, 0, point.y)
	var crown := foot + Vector3(random.randf_range(-0.62, 0.62), height, random.randf_range(-0.74, 0.74))
	var fork := foot.lerp(crown, 0.58)
	var tree_color := Color(0.21, 0.163, 0.109).lerp(Color(0.35, 0.29, 0.19), random.randf())
	branches.append(segment(foot, fork, height * 0.105))
	branch_colors.append(tree_color)
	branches.append(segment(fork, crown, height * 0.072))
	branch_colors.append(tree_color)
	for index in range(3):
		var angle := index * TAU / 3.0 + random.randf_range(-0.30, 0.30)
		var spread := random.randf_range(0.17, 0.37) * height
		var tip := fork + Vector3(cos(angle) * spread, height * random.randf_range(0.21, 0.36), sin(angle) * spread)
		branches.append(segment(fork, tip, height * 0.043))
		branch_colors.append(tree_color.darkened(0.066))
		var twig_tip := tip + Vector3(cos(angle + 0.82) * height * 0.14, height * 0.11, sin(angle + 0.82) * height * 0.14)
		branches.append(segment(fork.lerp(tip, 0.62), twig_tip, height * 0.021))
		branch_colors.append(tree_color)
		if leafy:
			add_crown(tip, height * random.randf_range(0.34, 0.62))
	if leafy:
		add_crown(crown, height * 0.52)


func add_crown(point: Vector3, width: float) -> void:
	var basis := Basis(Vector3.UP, random.randf_range(0, TAU)).scaled_local(Vector3(width, width * 0.62, width * 0.87))
	crowns.append(Transform3D(basis, point))
	crown_colors.append(Color(0.19, 0.24, 0.097).lerp(Color(0.43, 0.45, 0.22), random.randf_range(0.12, 0.85)))


func add_reed_cluster(center: Vector2) -> void:
	for index in range(9):
		var point := center + Vector2(random.randf_range(-0.6, 0.6), random.randf_range(-0.6, 0.6))
		var base := Vector3(point.x, 0.02, point.y)
		var height := random.randf_range(0.31, 1.04)
		var end := base + Vector3(random.randf_range(-0.14, 0.14), height, random.randf_range(-0.14, 0.14))
		reeds.append(segment(base, end, random.randf_range(0.021, 0.048)))
		reed_colors.append(Color(0.24, 0.28, 0.096).lerp(Color(0.66, 0.55, 0.26), random.randf()))


func segment(start: Vector3, end: Vector3, width: float) -> Transform3D:
	var direction := (end - start).normalized()
	var side := direction.cross(Vector3.FORWARD).normalized()
	var basis := Basis(side * width, end - start, side.cross(direction) * width)
	return Transform3D(basis, (start + end) / 2.0)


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
