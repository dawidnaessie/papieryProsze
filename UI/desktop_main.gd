extends VBoxContainer
## Główny zintegrowany ekran trybu DESKTOP_KBM.
## Struktura: VBoxContainer (PRESET_FULL_RECT) z górną strefą gry (SIZE_EXPAND_FILL)
## i dolnym stalowym pulpitem ControlBar o stałej wysokości (84 px).

@export var auto_start_shift: bool = true
@export var default_use_test_suite_5: bool = true


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	DocumentDispatcher.use_virtual_desk()
	if auto_start_shift:
		GameManager.start_shift(default_use_test_suite_5, 1, -1, 240.0, 5 if default_use_test_suite_5 else 6)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			match key_event.keycode:
				KEY_F1:
					GameManager.start_shift(true, 1, -1, 240.0, 5)
					get_viewport().set_input_as_handled()
				KEY_F2:
					GameManager.start_shift(false, 2, -1, 240.0, 6)
					get_viewport().set_input_as_handled()
