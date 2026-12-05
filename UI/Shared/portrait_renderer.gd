class_name PortraitRenderer
extends Control
## Wyświetla proceduralny portret pixel-art (40x48 px) z PixelArtGenerator (filtr Nearest).

@export var portrait_id: String = "":
	set(value):
		portrait_id = value
		queue_redraw()

@export var is_passport_photo: bool = false:
	set(value):
		is_passport_photo = value
		queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rect.size.x < 4.0 or rect.size.y < 4.0:
		return

	if portrait_id.is_empty():
		draw_rect(rect, PixelArtGenerator.PAL_STEEL_DARK)
		draw_rect(rect, PixelArtGenerator.PAL_STEEL_MID, false, 1.0)
		return

	var tex := PixelArtGenerator.get_portrait_texture(portrait_id, is_passport_photo)
	draw_texture_rect(tex, rect, false)
