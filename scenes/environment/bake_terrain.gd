@tool
extends EditorScript

const Location = preload("res://scenes/environment/location.gd")
const MAPS := [
	"res://scenes/swamp/marsh_village.tscn",
	"res://scenes/woodland/pine_woodland.tscn",
]


func _run() -> void:
	for path: String in MAPS:
		var scene := load(path) as PackedScene
		var location := scene.instantiate() as Location
		var terrain := location.bake_terrain()
		location.free()
		var output := path.get_basename() + "_terrain.res"
		var result := ResourceSaver.save(terrain, output, ResourceSaver.FLAG_COMPRESS)
		if result != OK:
			push_error("Could not save terrain: " + output)
	get_editor_interface().get_resource_filesystem().scan()
