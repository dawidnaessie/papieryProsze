extends PanelContainer
## Dolny stalowy pulpit sterowniczy (640x42 px) z pikselowymi ikonami i 1px efektem wciśnięcia.

@onready var _btn_next: Button = %StampNextButton
@onready var _btn_interrogate: Button = %StampInterrogateButton
@onready var _btn_accept: Button = %StampAcceptButton
@onready var _btn_reject: Button = %StampRejectButton
@onready var _btn_alarm: Button = %StampAlarmButton


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override(
		"panel",
		RetroTheme.make_box(PixelArtGenerator.PAL_STEEL_DARK, PixelArtGenerator.PAL_STEEL_LIGHT, 2, 12, 10)
	)
	custom_minimum_size = Vector2(0, 76)
	size_flags_vertical = Control.SIZE_SHRINK_END

	_btn_next.icon = PixelArtGenerator.get_stamp_icon_texture("NEXT")
	_btn_interrogate.icon = PixelArtGenerator.get_stamp_icon_texture("INTERROGATE")
	_btn_accept.icon = PixelArtGenerator.get_stamp_icon_texture("ACCEPT")
	_btn_reject.icon = PixelArtGenerator.get_stamp_icon_texture("REJECT")
	_btn_alarm.icon = PixelArtGenerator.get_stamp_icon_texture("ALARM")

	for btn in [_btn_next, _btn_interrogate, _btn_accept, _btn_reject, _btn_alarm]:
		btn.focus_mode = Control.FOCUS_NONE
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_apply_tactile_button_styles(_btn_interrogate, PixelArtGenerator.PAL_STEEL_MID, PixelArtGenerator.PAL_STEEL_LIGHT)
	_apply_tactile_button_styles(_btn_accept, PixelArtGenerator.PAL_GREEN_MUTED, PixelArtGenerator.PAL_OLIVE_LIGHT)
	_apply_tactile_button_styles(_btn_reject, PixelArtGenerator.PAL_RED_MUTED, PixelArtGenerator.PAL_RED_BRIGHT)
	_apply_alarm_styles()

	_btn_next.pressed.connect(func() -> void: InputRouter.emit_action("NEXT", "DESKTOP_UI"))
	_btn_interrogate.pressed.connect(func() -> void: InputRouter.emit_action("INTERROGATE", "DESKTOP_UI"))
	_btn_accept.pressed.connect(func() -> void: InputRouter.emit_action("ACCEPT", "DESKTOP_UI"))
	_btn_reject.pressed.connect(func() -> void: InputRouter.emit_action("REJECT", "DESKTOP_UI"))
	_btn_alarm.pressed.connect(func() -> void: InputRouter.emit_action("ALARM", "DESKTOP_UI"))

	GameManager.state_changed.connect(_on_state_changed)
	_apply_state(GameManager.current_state)


func _on_state_changed(_old_state: GameManager.ShiftState, new_state: GameManager.ShiftState) -> void:
	_apply_state(new_state)


func _apply_state(state: GameManager.ShiftState) -> void:
	var next_active := state == GameManager.ShiftState.IDLE or state == GameManager.ShiftState.DECISION_MADE
	_style_next_button(next_active)

	match state:
		GameManager.ShiftState.IDLE, GameManager.ShiftState.DECISION_MADE:
			_btn_next.disabled = false
			_btn_interrogate.disabled = true
			_btn_accept.disabled = true
			_btn_reject.disabled = true
			_btn_alarm.disabled = true
		GameManager.ShiftState.CALLING_NEXT, GameManager.ShiftState.SHIFT_SUMMARY:
			_btn_next.disabled = true
			_btn_interrogate.disabled = true
			_btn_accept.disabled = true
			_btn_reject.disabled = true
			_btn_alarm.disabled = true
		GameManager.ShiftState.INSPECTING:
			_btn_next.disabled = true
			_btn_interrogate.disabled = false
			_btn_accept.disabled = false
			_btn_reject.disabled = false
			_btn_alarm.disabled = false


func _style_next_button(highlighted: bool) -> void:
	if highlighted:
		_apply_tactile_button_styles(_btn_next, PixelArtGenerator.PAL_AMBER_GOLD, PixelArtGenerator.PAL_BLACK)
		_btn_next.add_theme_color_override("font_color", PixelArtGenerator.PAL_BLACK)
		_btn_next.add_theme_color_override("font_hover_color", PixelArtGenerator.PAL_BLACK)
	else:
		_apply_tactile_button_styles(_btn_next, Color(0.24, 0.21, 0.14), PixelArtGenerator.PAL_STEEL_MID)
		_btn_next.add_theme_color_override("font_color", PixelArtGenerator.PAL_STEEL_LIGHT)
	_btn_alarm.queue_redraw()


func _apply_tactile_button_styles(btn: Button, bg: Color, border: Color) -> void:
	var normal := RetroTheme.make_box(bg, border, 2, 10, 6)
	normal.border_width_bottom = 3

	var hover := RetroTheme.make_box(bg.lightened(0.08), PixelArtGenerator.PAL_WHITE_OFF, 2, 10, 6)
	hover.border_width_bottom = 3

	# 1px efekt wciśnięcia: zawartość przesunięta o 1px w dół
	var pressed := RetroTheme.make_box(bg.darkened(0.18), border, 2, 10, 6)
	pressed.border_width_top = 3
	pressed.border_width_bottom = 2
	pressed.content_margin_top = 7.0
	pressed.content_margin_bottom = 5.0

	var disabled_box := RetroTheme.make_box(PixelArtGenerator.PAL_STEEL_DARK, PixelArtGenerator.PAL_STEEL_MID, 2, 10, 6)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled_box)


func _apply_alarm_styles() -> void:
	var normal := RetroTheme.make_box(PixelArtGenerator.PAL_RED_MUTED, PixelArtGenerator.PAL_BLACK, 5, 10, 6)
	var hover := RetroTheme.make_box(PixelArtGenerator.PAL_RED_BRIGHT, PixelArtGenerator.PAL_BLACK, 5, 10, 6)
	var pressed := RetroTheme.make_box(Color(0.45, 0.10, 0.10), PixelArtGenerator.PAL_BLACK, 5, 10, 6)
	pressed.content_margin_top = 7.0
	pressed.content_margin_bottom = 5.0
	var disabled_box := RetroTheme.make_box(Color(0.24, 0.12, 0.12), PixelArtGenerator.PAL_BLACK, 5, 10, 6)

	_btn_alarm.add_theme_stylebox_override("normal", normal)
	_btn_alarm.add_theme_stylebox_override("hover", hover)
	_btn_alarm.add_theme_stylebox_override("pressed", pressed)
	_btn_alarm.add_theme_stylebox_override("disabled", disabled_box)
