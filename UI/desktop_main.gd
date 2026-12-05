extends VBoxContainer
## Główny zintegrowany ekran trybu DESKTOP_KBM.
## Struktura: VBoxContainer (PRESET_FULL_RECT) z górną strefą gry (SIZE_EXPAND_FILL)
## i dolnym stalowym pulpitem ControlBar o stałej wysokości (84 px).

@export var auto_start_shift: bool = true
@export var default_use_test_suite_5: bool = true

var _shaker: ScreenShaker = null


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	DocumentDispatcher.use_virtual_desk()

	_shaker = ScreenShaker.new()
	_shaker.name = "ScreenShaker"
	_shaker.target_control = self
	add_child(_shaker)

	var desk := get_node_or_null("%DeskView")
	if desk != null and desk.has_signal("stamp_impacted"):
		desk.connect("stamp_impacted", func(_kind: String) -> void:
			if _shaker != null:
				_shaker.shake(4.5, 0.14)
		)

	var booth := get_node_or_null("%BoothView")
	if booth != null and booth.has_signal("traveler_knocked"):
		booth.connect("traveler_knocked", func() -> void:
			if _shaker != null:
				_shaker.shake(3.5, 0.18)
		)

	GameManager.decision_evaluated.connect(_on_decision_evaluated)

	if auto_start_shift:
		GameManager.start_shift(default_use_test_suite_5, 1, -1, 240.0, 5 if default_use_test_suite_5 else 6)


func _exit_tree() -> void:
	if GameManager != null and GameManager.decision_evaluated.is_connected(_on_decision_evaluated):
		GameManager.decision_evaluated.disconnect(_on_decision_evaluated)


func _on_decision_evaluated(_ok: bool, _reason: String, decision: GameManager.PlayerDecision, _data: TravelerData) -> void:
	if decision == GameManager.PlayerDecision.DETAIN and _shaker != null:
		_shaker.shake(10.0, 0.45)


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
