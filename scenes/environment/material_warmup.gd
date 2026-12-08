extends SubViewport

const PREVIEW_SIZE := Vector2i(128, 128)
const COLUMNS := 7

var samples: Dictionary = {}


func _init() -> void:
	size = PREVIEW_SIZE
	world_3d = World3D.new()
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func prepare(sources: Array[Node], sun: DirectionalLight3D, sky: Environment) -> void:
	var light := sun.duplicate() as DirectionalLight3D
	add_child(light)
	var world_environment := WorldEnvironment.new()
	world_environment.environment = sky
	add_child(world_environment)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = COLUMNS
	camera.position = Vector3(0, 0, 9)
	add_child(camera)

	for source in sources:
		for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
			var key := [mesh.mesh, mesh.material_override, mesh.material_overlay, mesh.cast_shadow]
			for index in range(mesh.get_surface_override_material_count()):
				key.append(mesh.get_surface_override_material(index))
			if mesh.mesh != null and not samples.has(key):
				var sample := MeshInstance3D.new()
				sample.mesh = mesh.mesh
				sample.material_override = mesh.material_override
				sample.material_overlay = mesh.material_overlay
				sample.cast_shadow = mesh.cast_shadow
				for index in range(mesh.get_surface_override_material_count()):
					sample.set_surface_override_material(index, mesh.get_surface_override_material(index))
				add_sample(key, sample, mesh.mesh.get_aabb())
		for mesh: MultiMeshInstance3D in source.find_children("*", "MultiMeshInstance3D", true, false):
			var key := [&"instanced", mesh.multimesh.mesh, mesh.multimesh.use_colors, mesh.cast_shadow]
			if samples.has(key):
				continue
			var instance := MultiMesh.new()
			instance.transform_format = MultiMesh.TRANSFORM_3D
			instance.use_colors = mesh.multimesh.use_colors
			instance.mesh = mesh.multimesh.mesh
			instance.instance_count = 1
			instance.set_instance_transform(0, Transform3D.IDENTITY)
			if instance.use_colors:
				instance.set_instance_color(0, Color.WHITE)
			var sample := MultiMeshInstance3D.new()
			sample.multimesh = instance
			sample.cast_shadow = mesh.cast_shadow
			add_sample(key, sample, instance.mesh.get_aabb())
	camera.size = maxf(COLUMNS, ceilf(float(samples.size()) / COLUMNS))
	camera.position.y = -0.5 * (camera.size - 1.0)
	render_target_update_mode = SubViewport.UPDATE_ONCE


func add_sample(key: Array, sample: GeometryInstance3D, bounds: AABB) -> void:
	var index := samples.size()
	samples[key] = true
	var factor := 0.72 / maxf(bounds.size[bounds.get_longest_axis_index()], 0.01)
	var center := Vector3(index % COLUMNS - (COLUMNS - 1) * 0.5, -floorf(float(index) / COLUMNS), 0.0)
	if bounds.size.y < 0.01:
		sample.rotation.x = PI * 0.5
	sample.scale = Vector3.ONE * factor
	sample.position = center - sample.basis * bounds.get_center()
	add_child(sample)
