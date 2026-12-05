extends PanelContainer
## Dolny stalowy pulpit sterowniczy (tryb DESKTOP_KBM):
## Przycisk przywołania petenta, przesłuchania oraz ALARM pod uchylnym szkiełkiem.
## Pieczątki ACCEPT/REJECT zostały przeniesione na wysuwaną listwę StampBar na biurku.

signal alarm_glass_toggled(is_open: bool)

@onready var _btn_next: Button = %StampNextButton
@onready var _btn_interrogate: Button = %StampInterrogateButton
@onready var _btn_alarm: Button = %StampAlarmButton
@onready var _glass_cover_btn: TextureButton = %AlarmGlassCoverButton

var _glass_open: bool = false
var _tex_cover_closed: ImageTexture = null
var _tex_cover_open: ImageTexture = null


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
	_btn_alarm.icon = PixelArtGenerator.get_stamp_icon_texture("ALARM")

	_tex_cover_closed = PixelArtGenerator.get_alarm_cover_texture(false, 94, 27)
	_tex_cover_open = PixelArtGenerator.get_alarm_cover_texture(true, 94, 27)
	_glass_cover_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_glass_cover_btn.stretch_mode = TextureButton.STRETCH_SCALE

	for ctrl in [_btn_next, _btn_interrogate, _btn_alarm, _glass_cover_btn]:
		ctrl.focus_mode = Control.FOCUS_NONE
		ctrl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_apply_tactile_button_styles(_btn_interrogate, PixelArtGenerator.PAL_STEEL_MID, PixelArtGenerator.PAL_STEEL_LIGHT)
	_apply_alarm_styles()

	_btn_next.pressed.connect(func() -> void: InputRouter.emit_action("NEXT", "DESKTOP_UI"))
	_btn_interrogate.pressed.connect(func() -> void: InputRouter.emit_action("INTERROGATE", "DESKTOP_UI"))
	_glass_cover_btn.pressed.connect(_on_glass_cover_pressed)
	_btn_alarm.pressed.connect(_on_alarm_pressed)

	GameManager.state_changed.connect(_on_state_changed)
	GameManager.shift_started.connect(func(_t: int, _d: float) -> void: set_glass_open(false, false))
	GameManager.decision_evaluated.connect(func(_ok: bool, _r: String, _d: GameManager.PlayerDecision, _tr: TravelerData) -> void:
		if _glass_open:
			set_glass_open(false, true)
	)

	set_glass_open(false, false)
	_apply_state(GameManager.current_state)


func is_glass_open() -> bool:
	return _glass_open


func set_glass_open(open_state: bool, play_sfx: bool = true) -> void:
	_glass_open = open_state
	if play_sfx and AudioManager != null:
		AudioManager.play_glass_flip()

	if _glass_open:
		_glass_cover_btn.texture_normal = _tex_cover_open
		_glass_cover_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glass_cover_btn.tooltip_text = ""
	else:
		_glass_cover_btn.texture_normal = _tex_cover_closed
		_glass_cover_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		_glass_cover_btn.tooltip_text = "Kliknij, aby uchylić osłonę przycisku ALARM"

	_apply_state(GameManager.current_state)
	alarm_glass_toggled.emit(_glass_open)


func _on_glass_cover_pressed() -> void:
	if not _glass_open:
		set_glass_open(true, true)


func _on_alarm_pressed() -> void:
	if not _glass_open:
		return
	InputRouter.emit_action("ALARM", "DESKTOP_UI")


func _on_state_changed(_old_state: GameManager.ShiftState, new_state: GameManager.ShiftState) -> void:
	_apply_state(new_state)


func _apply_state(state: GameManager.ShiftState) -> void:
	var next_active := state == GameManager.ShiftState.IDLE or state == GameManager.ShiftState.DECISION_MADE
	_style_next_button(next_active)

	match state:
		GameManager.ShiftState.IDLE, GameManager.ShiftState.DECISION_MADE:
			_btn_next.disabled = false
			_btn_interrogate.disabled = true
			_btn_alarm.disabled = true
		GameManager.ShiftState.CALLING_NEXT, GameManager.ShiftState.SHIFT_SUMMARY:
			_btn_next.disabled = true
			_btn_interrogate.disabled = true
			_btn_alarm.disabled = true
		GameManager.ShiftState.INSPECTING:
			_btn_next.disabled = true
			_btn_interrogate.disabled = false
			_btn_alarm.disabled = not _glass_open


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
