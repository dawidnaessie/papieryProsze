extends Control
## Fizyczny blat biurka strażnika w pixel-arcie (Image + ImageTexture, filtr Nearest).

var _cached_tex: ImageTexture = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cached_tex = PixelArtGenerator.get_desk_surface_texture(180, 90)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()


func _draw() -> void:
	if _cached_tex != null:
		draw_texture_rect(_cached_tex, Rect2(Vector2.ZERO, size), false)
