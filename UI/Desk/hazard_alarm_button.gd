extends Button
## Przycisk awaryjny ALARM z pikselowymi żółto-czarnymi pasami ostrzegawczymi (16-kolorowa paleta).


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rect.size.x < 12.0 or rect.size.y < 12.0:
		return

	var b := 5.0
	var seg := 10.0
	var yellow := PixelArtGenerator.PAL_AMBER_GOLD
	var black := PixelArtGenerator.PAL_BLACK

	var x := 0.0
	var idx := 0
	while x < rect.size.x:
		var w := minf(seg, rect.size.x - x)
		var col := yellow if idx % 2 == 0 else black
		draw_rect(Rect2(x, 0.0, w, b), col)
		draw_rect(Rect2(x, rect.size.y - b, w, b), black if idx % 2 == 0 else yellow)
		x += seg
		idx += 1

	var y := b
	var y_idx := 1
	while y < rect.size.y - b:
		var h := minf(seg, rect.size.y - b - y)
		var col := yellow if y_idx % 2 == 0 else black
		draw_rect(Rect2(0.0, y, b, h), col)
		draw_rect(Rect2(rect.size.x - b, y, b, h), black if y_idx % 2 == 0 else yellow)
		y += seg
		y_idx += 1
