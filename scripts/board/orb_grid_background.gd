class_name OrbGridBackground
extends Control

@export var cols: int = GameConstants.BOARD_COLS
@export var rows: int = GameConstants.BOARD_ROWS
@export var tile_color_a: Color = Color(0.13, 0.15, 0.21, 0.96)
@export var tile_color_b: Color = Color(0.16, 0.19, 0.26, 0.96)
@export var border_color: Color = Color(0.32, 0.37, 0.48, 1.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if cols <= 0 or rows <= 0:
		return
	var cell_w: float = size.x / float(cols)
	var cell_h: float = size.y / float(rows)

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.13, 0.98), true)

	for r: int in range(rows):
		for c: int in range(cols):
			var col: Color = tile_color_a if ((r + c) % 2 == 0) else tile_color_b
			var rect := Rect2(
				Vector2(c * cell_w + 1.5, r * cell_h + 1.5),
				Vector2(maxf(1.0, cell_w - 3.0), maxf(1.0, cell_h - 3.0))
			)
			draw_rect(rect, col, true)

	draw_rect(Rect2(Vector2.ZERO, size), border_color, false, 3.0)
