extends Button

enum Item { EMPTY, HEALTH_POTION, GOLD, RING, RING_WITHOUT_STONE, GEM }

var item := Item.EMPTY
var quantity := 0


func set_stack(kind: Item, count: int, can_use: bool = false) -> void:
	item = kind
	quantity = count
	disabled = not can_use
	focus_mode = Control.FOCUS_ALL if can_use else Control.FOCUS_NONE
	match item:
		Item.HEALTH_POTION:
			tooltip_text = "Зелье здоровья · ЛКМ — выпить" if can_use else "Зелье здоровья · здоровье полное"
		Item.GOLD:
			tooltip_text = "Золото"
		Item.RING:
			tooltip_text = "Кольцо старика · ЛКМ — осмотреть"
		Item.RING_WITHOUT_STONE:
			tooltip_text = "Кольцо без камня · ЛКМ — осмотреть"
		Item.GEM:
			tooltip_text = "Драгоценный камень"
		_:
			tooltip_text = ""
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	match item:
		Item.HEALTH_POTION:
			draw_potion(center)
		Item.GOLD:
			draw_coin(center + Vector2(8, -4))
			draw_coin(center + Vector2(-5, 1))
		Item.RING:
			draw_ring(center, true)
		Item.RING_WITHOUT_STONE:
			draw_ring(center, false)
		Item.GEM:
			draw_gem(center + Vector2(0, 9))
		_:
			return
	var font := get_theme_default_font()
	var count := str(quantity)
	var width := font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var baseline := size - Vector2(width + 7, 7)
	draw_string_outline(font, baseline, count, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0.06, 0.07, 0.08))
	draw_string(font, baseline, count, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)


func draw_coin(center: Vector2) -> void:
	draw_circle(center, 13.0, Color(0.24, 0.14, 0.05), true, -1.0, true)
	draw_circle(center, 11.5, Color(0.82, 0.52, 0.18), true, -1.0, true)
	draw_arc(center, 8.5, 0.0, TAU, 28, Color(1.0, 0.78, 0.35), 1.5, true)
	draw_line(center - Vector2(0, 4), center + Vector2(0, 4), Color(1.0, 0.83, 0.44), 2.0, true)


func draw_potion(center: Vector2) -> void:
	var glass := Color(0.69, 0.81, 0.80)
	draw_rect(Rect2(center + Vector2(-5, -17), Vector2(10, 14)), glass)
	draw_rect(Rect2(center + Vector2(-6, -20), Vector2(12, 6)), Color(0.68, 0.46, 0.26))
	draw_circle(center + Vector2(0, 4), 14.0, glass, true, -1.0, true)
	draw_circle(center + Vector2(0, 5), 11.0, Color(0.66, 0.16, 0.23), true, -1.0, true)
	draw_line(center + Vector2(-5, 5), center + Vector2(5, 5), Color(1.0, 0.80, 0.72), 2.0, true)
	draw_line(center, center + Vector2(0, 10), Color(1.0, 0.80, 0.72), 2.0, true)


func draw_ring(center: Vector2, has_stone: bool) -> void:
	draw_arc(center + Vector2(0, 5), 11.0, 0.0, TAU, 28, Color(0.27, 0.16, 0.06), 6.0, true)
	draw_arc(center + Vector2(0, 5), 11.0, 0.0, TAU, 28, Color(0.96, 0.68, 0.28), 3.0, true)
	if has_stone:
		draw_gem(center)
	else:
		draw_arc(center + Vector2(0, -8), 5.0, 0.0, TAU, 16, Color(0.96, 0.68, 0.28), 2.0, true)


func draw_gem(center: Vector2) -> void:
	var stone := PackedVector2Array([center + Vector2(-7, -9), center + Vector2(0, -17), center + Vector2(7, -9), center + Vector2(0, -3)])
	draw_colored_polygon(stone, Color(0.35, 0.74, 0.69))
	stone.append(stone[0])
	draw_polyline(stone, Color(0.98, 0.77, 0.39), 1.5, true)
