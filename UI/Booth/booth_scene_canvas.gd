class_name BoothSceneCanvas
extends Control
## Okienko graniczne: tekstury 160x100 px i portret 48x56 px skalowane ostro (Nearest) w 1280x720.

enum SignalLamp {
	IDLE,
	INSPECTING,
	GREEN_OK,
	RED_DENY,
	ALARM_FLASH,
}

var traveler_portrait_id: String = "":
	set(value):
		traveler_portrait_id = value
		queue_redraw()

var traveler_archetype: int = 0:
	set(value):
		traveler_archetype = value
		queue_redraw()

var signal_lamp: SignalLamp = SignalLamp.IDLE:
	set(value):
		signal_lamp = value
		queue_redraw()

var is_calling: bool = false:
	set(value):
		is_calling = value
		queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rect.size.x < 32.0 or rect.size.y < 32.0:
		return

	var bg_tex := PixelArtGenerator.get_booth_background_texture(160, 100)
	draw_texture_rect(bg_tex, rect, false)

	if not traveler_portrait_id.is_empty():
		var port_tex := PixelArtGenerator.get_portrait_texture(traveler_portrait_id, false, traveler_archetype)
		var scale_factor := maxi(2, int(floorf(minf(rect.size.x / 68.0, (rect.size.y - 28.0) / 56.0))))
		var draw_w := 48.0 * float(scale_factor)
		var draw_h := 56.0 * float(scale_factor)
		var px := floorf((rect.size.x - draw_w) * 0.5)
		var py := floorf(rect.size.y - 12.0 - draw_h)
		draw_texture_rect(port_tex, Rect2(px, py, draw_w, draw_h), false)
	elif is_calling:
		var cx := floorf(rect.size.x * 0.5)
		var by := floorf(rect.size.y - 12.0)
		draw_rect(Rect2(cx - 32.0, by - 96.0, 64.0, 96.0), PixelArtGenerator.PAL_BLACK)
		draw_rect(Rect2(cx - 20.0, by - 128.0, 40.0, 32.0), PixelArtGenerator.PAL_BLACK)

	var frame_tex := PixelArtGenerator.get_booth_frame_texture(160, 100, int(signal_lamp))
	draw_texture_rect(frame_tex, rect, false)
