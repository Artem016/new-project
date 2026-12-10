extends Node3D

@onready var gate: StaticBody3D = $Gate
@onready var approach: Marker3D = $Approach


func set_open(open: bool) -> void:
	gate.visible = not open
	gate.collision_layer = 0 if open else 4
