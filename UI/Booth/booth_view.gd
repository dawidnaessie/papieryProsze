extends PanelContainer
## Okienko odpraw granicznych w rozdzielczości 640x360 (pixel art).

enum LampMode {
	WAITING,
	INSPECTING,
	ACCEPTED,
	REJECTED,
	ALARM,
}

@onready var _shift_date_label: Label = %ShiftDateLabel
@onready var _timer_label: Label = %BoothTimerLabel
@onready var _progress_label: Label = %BoothProgressLabel
@onready var _score_label: Label = %BoothScoreLabel
@onready var _lamp_panel: PanelContainer = %TrafficLampPanel
@onready var _lamp_label: Label = %TrafficLampLabel
@onready var _booth_canvas: BoothSceneCanvas = %BoothSceneCanvas
@onready var _traveler_name_label: Label = %TravelerNameLabel
@onready var _traveler_purpose_label: Label = %TravelerPurposeLabel
@onready var _dialogue_label: RichTextLabel = %DialogueRichLabel
@onready var _feedback_panel: PanelContainer = %FeedbackPanel
@onready var _feedback_label: Label = %FeedbackLabel

var _interrogated_current: bool = false


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override(
		"panel",
		RetroTheme.make_box(PixelArtGenerator.PAL_STEEL_DARK, PixelArtGenerator.PAL_STEEL_LIGHT, 2, 8, 8)
	)
	_shift_date_label.text = "DATA: %s" % CaseGenerator.SHIFT_DATE
	_connect_signals()
	_reset_booth_visuals()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()


func _connect_signals() -> void:
	GameManager.shift_started.connect(_on_shift_started)
	GameManager.shift_timer_updated.connect(_on_shift_timer_updated)
	GameManager.calling_next_traveler.connect(_on_calling_next)
	GameManager.traveler_arrived.connect(_on_traveler_arrived)
	GameManager.interrogation_responded.connect(_on_interrogation_responded)
	GameManager.decision_evaluated.connect(_on_decision_evaluated)
	GameManager.shift_ended.connect(_on_shift_ended)


func _reset_booth_visuals() -> void:
	_booth_canvas.is_calling = false
	_booth_canvas.traveler_portrait_id = ""
	_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.IDLE
	_traveler_name_label.text = "STANOWISKO WOLNE"
	_traveler_purpose_label.text = "GOTOWOŚĆ"
	_dialogue_label.text = "[color=#343b3e]Naciśnij NASTĘPNY [SPACJA], aby wezwać petenta.[/color]"
	_feedback_panel.visible = false
	_set_lamp(LampMode.WAITING, "CZEKA")


func _on_shift_started(total_travelers: int, duration_seconds: float) -> void:
	_score_label.text = "PKT: 0"
	_progress_label.text = "PETENT: 0/%d" % total_travelers
	_on_shift_timer_updated(duration_seconds, duration_seconds)
	_reset_booth_visuals()


func _on_shift_timer_updated(remaining: float, _total: float) -> void:
	var mins := int(remaining) / 60
	var secs := int(remaining) % 60
	_timer_label.text = "%02d:%02d" % [mins, secs]
	if remaining <= 30.0 and remaining > 0.0:
		_timer_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_RED_BRIGHT)
	else:
		_timer_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_WHITE_OFF)


func _on_calling_next(index_one_based: int, total_travelers: int) -> void:
	_progress_label.text = "PETENT: %d/%d" % [index_one_based, total_travelers]
	_booth_canvas.traveler_portrait_id = ""
	_booth_canvas.is_calling = true
	_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.INSPECTING
	_traveler_name_label.text = "PODCHODZI (%d/%d)..." % [index_one_based, total_travelers]
	_traveler_purpose_label.text = "SYGNAŁ"
	_dialogue_label.text = "[i]Podróżny zbliża się do okienka...[/i]"
	_feedback_panel.visible = false
	_set_lamp(LampMode.WAITING, "WEZWANO")


func _on_traveler_arrived(data: TravelerData) -> void:
	_interrogated_current = false
	_booth_canvas.is_calling = false
	_booth_canvas.traveler_portrait_id = data.actual_portrait_id
	_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.INSPECTING
	_traveler_name_label.text = data.actual_full_name
	_traveler_purpose_label.text = "%s|%s" % [data.spoken_purpose, data.actual_nationality_code]
	_dialogue_label.text = "\"%s\"" % data.dialogue_greeting
	_feedback_panel.visible = false
	_set_lamp(LampMode.INSPECTING, "KONTROLA")


func _on_interrogation_responded(response_text: String, _data: TravelerData) -> void:
	if _interrogated_current:
		return
	_interrogated_current = true
	_dialogue_label.text += "\n[color=#9c2b28][b]PRZESŁUCHANIE:[/b] \"%s\"[/color]" % response_text


func _on_decision_evaluated(
	is_correct: bool,
	reason: String,
	decision: GameManager.PlayerDecision,
	_data: TravelerData
) -> void:
	_score_label.text = "PKT:%d" % GameManager.score
	_booth_canvas.is_calling = false
	_booth_canvas.traveler_portrait_id = ""

	match decision:
		GameManager.PlayerDecision.ACCEPT:
			_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.GREEN_OK
			_set_lamp(LampMode.ACCEPTED, "WJAZD")
		GameManager.PlayerDecision.REJECT:
			_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.RED_DENY
			_set_lamp(LampMode.REJECTED, "ODMOWA")
		GameManager.PlayerDecision.DETAIN:
			_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.ALARM_FLASH
			_set_lamp(LampMode.ALARM, "ALARM!")

	_feedback_panel.visible = true
	if is_correct:
		_feedback_panel.add_theme_stylebox_override(
			"panel",
			RetroTheme.make_box(PixelArtGenerator.PAL_OLIVE_DARK, PixelArtGenerator.PAL_GREEN_MUTED, 2, 8, 5)
		)
		_feedback_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_WHITE_OFF)
	else:
		_feedback_panel.add_theme_stylebox_override(
			"panel",
			RetroTheme.make_box(Color(0.28, 0.08, 0.08), PixelArtGenerator.PAL_RED_BRIGHT, 2, 8, 5)
		)
		_feedback_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_WHITE_OFF)
	_feedback_label.text = reason


func _on_shift_ended(summary: ShiftSummary) -> void:
	_booth_canvas.is_calling = false
	_booth_canvas.traveler_portrait_id = ""
	_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.IDLE
	_traveler_name_label.text = "KONIEC (%s)" % summary.shift_id
	_traveler_purpose_label.text = "%s|%d" % [summary.grade, summary.score]
	_dialogue_label.text = "ZMIANA ZAKOŃCZONA (%d/%d)." % [
		summary.processed_count,
		summary.total_travelers,
	]
	_set_lamp(LampMode.WAITING, "KONIEC")


func _set_lamp(mode: LampMode, text: String) -> void:
	_lamp_label.text = text
	var bg := PixelArtGenerator.PAL_STEEL_MID
	var border := PixelArtGenerator.PAL_STEEL_LIGHT
	match mode:
		LampMode.WAITING:
			bg = PixelArtGenerator.PAL_STEEL_MID
			border = PixelArtGenerator.PAL_STEEL_LIGHT
		LampMode.INSPECTING:
			bg = Color(0.45, 0.32, 0.08)
			border = PixelArtGenerator.PAL_AMBER_GOLD
		LampMode.ACCEPTED:
			bg = PixelArtGenerator.PAL_GREEN_MUTED
			border = PixelArtGenerator.PAL_WHITE_OFF
		LampMode.REJECTED:
			bg = PixelArtGenerator.PAL_RED_MUTED
			border = PixelArtGenerator.PAL_RED_BRIGHT
		LampMode.ALARM:
			bg = PixelArtGenerator.PAL_RED_BRIGHT
			border = PixelArtGenerator.PAL_AMBER_GOLD
	_lamp_panel.add_theme_stylebox_override("panel", RetroTheme.make_box(bg, border, 1, 4, 1))
