extends Marker3D

enum State { DORMANT, AVAILABLE, ACTIVATED }

const MARKS := ["○", "E", "✓"]
const COLORS := [
	Color(0.58, 0.62, 0.69),
	Color(0.48, 0.83, 1.0),
	Color(1.0, 0.80, 0.42),
]

@onready var marker: Label3D = $Rune
@onready var aura: MeshInstance3D = $Aura
@onready var material: StandardMaterial3D = aura.material_override

var state := State.DORMANT


func set_state(next: State, show_marker: bool = true) -> void:
	state = next
	marker.visible = show_marker
	marker.text = MARKS[state]
	marker.modulate = COLORS[state]
	aura.visible = show_marker and state != State.DORMANT
	material.albedo_color = COLORS[state]
	material.emission = COLORS[state]
