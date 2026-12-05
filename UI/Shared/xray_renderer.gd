class_name XRayRenderer
extends Control
## Pikselowy skaner RTG bagażu (tekstura 140x90 px skalowana ostro z filtrem Nearest).

var _luggage: LuggageScanData = null
var _cached_tex: ImageTexture = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rebuild_texture()


func set_luggage(luggage: LuggageScanData) -> void:
	_luggage = luggage
	_rebuild_texture()
	queue_redraw()


func _rebuild_texture() -> void:
	_cached_tex = PixelArtGenerator.get_xray_texture(_luggage)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rect.size.x < 10.0 or rect.size.y < 10.0:
		return
	draw_rect(rect, PixelArtGenerator.XRAY_BG)
	if _cached_tex != null:
		# Zachowujemy proporcje 140:90, wycentrowane na ekranie skanera RTG
		var tex_size := Vector2(140.0, 90.0)
		var scale_f := minf(rect.size.x / tex_size.x, rect.size.y / tex_size.y)
		var draw_size := tex_size * scale_f
		var draw_pos := (rect.size - draw_size) * 0.5
		draw_texture_rect(_cached_tex, Rect2(draw_pos, draw_size), false)
