extends Node3D

var loot_id: String
var gold: int
var health_potions: int
var has_ring := false
var opened := false


func has_loot(ring_available: bool) -> bool:
	return not opened or (has_ring and ring_available)

@onready var animations := get_parent().find_child("AnimationPlayer", true, false) as AnimationPlayer


func marker_position() -> Vector3:
	return to_global(Vector3(0, 0.79, 0))


func open_chest(restored: bool = false) -> void:
	opened = true
	animations.play(&"Chest_Opened" if restored else &"Chest_Open")
	if restored:
		animations.advance(0.0)
