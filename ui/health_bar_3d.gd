extends Sprite3D

const WIDTH := 128
const HEIGHT := 14
const BORDER := 2

@export var fill_color := Color(0.82, 0.26, 0.22)

var pixels := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
var bar_texture: ImageTexture


func set_health(health: int, maximum: int) -> void:
	pixels.fill(Color(0.11, 0.09, 0.09))
	pixels.fill_rect(Rect2i(BORDER, BORDER, WIDTH - 2 * BORDER, HEIGHT - 2 * BORDER), Color(0.26, 0.21, 0.20))
	var fill_width := roundi((WIDTH - 2 * BORDER) * clampf(float(health) / maximum, 0.0, 1.0))
	if fill_width > 0:
		pixels.fill_rect(Rect2i(BORDER, BORDER, fill_width, HEIGHT - 2 * BORDER), fill_color)
	if bar_texture == null:
		bar_texture = ImageTexture.create_from_image(pixels)
		texture = bar_texture
	else:
		bar_texture.update(pixels)
