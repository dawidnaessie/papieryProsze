extends PanelContainer
## Okienko odpraw granicznych (Monitor 1 w HARDWARE_FESTYN oraz lewy panel w DESKTOP_KBM).
## Zawiera scenę pixel-art, dymek z efektem maszyny do pisania (speech blips),
## zniecierpliwione pukanie po 25s, czerwony strobe ALARM oraz zsuwaną stalową roletę.

signal traveler_knocked

enum LampMode {
	WAITING,
	INSPECTING,
	ACCEPTED,
	REJECTED,
	ALARM,
}

const IMPATIENT_LINES: PackedStringArray = [
	"Długo jeszcze? Autobus mi odjedzie!",
	"Halo! Tam za szybą ktoś jest? Spieszę się!",
	"Ile mam tu jeszcze stać na tym mrozie?!",
]

@export var impatience_timeout_sec: float = 25.0
@export var typewriter_chars_per_sec: float = 48.0

@onready var _shift_date_label: Label = %ShiftDateLabel
@onready var _timer_label: Label = %BoothTimerLabel
@onready var _progress_label: Label = %BoothProgressLabel
@onready var _score_label: Label = %BoothScoreLabel
@onready var _lamp_panel: PanelContainer = %TrafficLampPanel
@onready var _lamp_label: Label = %TrafficLampLabel
@onready var _booth_canvas: BoothSceneCanvas = %BoothSceneCanvas
@onready var _alarm_strobe: ColorRect = %AlarmStrobeRect
@onready var _shutter_rect: TextureRect = %ShutterRect
@onready var _hw_bribe_banner: PanelContainer = %HardwareBribeBanner
@onready var _hw_bribe_label: Label = %HardwareBribeLabel
@onready var _dirty_cash_label: Label = %DirtyCashLabel
@onready var _traveler_name_label: Label = %TravelerNameLabel
@onready var _traveler_purpose_label: Label = %TravelerPurposeLabel
@onready var _dialogue_label: RichTextLabel = %DialogueRichLabel
@onready var _feedback_panel: PanelContainer = %FeedbackPanel
@onready var _feedback_label: Label = %FeedbackLabel

var _hardware_mode: bool = false
var _active_traveler_id: String = ""
var _is_inspecting: bool = false
var _inspect_elapsed: float = 0.0
var _knocked_current: bool = false
var _bribe_blink_accum: float = 0.0

var _typewriter_active: bool = false
var _typewriter_accum: float = 0.0
var _last_blip_char: int = -10
var _strobe_tween: Tween = null
var _shutter_tween: Tween = null


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override(
		"panel",
		RetroTheme.make_box(PixelArtGenerator.PAL_STEEL_DARK, PixelArtGenerator.PAL_STEEL_LIGHT, 2, 8, 8)
	)
	_shift_date_label.text = "DATA: %s" % CaseGenerator.SHIFT_DATE
	_shutter_rect.texture = PixelArtGenerator.get_shutter_texture(160, 100)
	_shutter_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shutter_rect.visible = false
	_alarm_strobe.color = Color(0.85, 0.10, 0.10, 0.0)

	_connect_signals()
	_reset_booth_visuals()


func _process(delta: float) -> void:
	if _typewriter_active and _dialogue_label != null:
		var total_chars := _dialogue_label.get_total_character_count()
		if _dialogue_label.visible_characters >= 0 and _dialogue_label.visible_characters < total_chars:
			_typewriter_accum += delta * typewriter_chars_per_sec
			var step := int(_typewriter_accum)
			if step > 0:
				_typewriter_accum -= float(step)
				_dialogue_label.visible_characters = mini(total_chars, _dialogue_label.visible_characters + step)
				if _dialogue_label.visible_characters - _last_blip_char >= 3:
					_last_blip_char = _dialogue_label.visible_characters
					if AudioManager != null:
						AudioManager.play_speech_blip(_active_traveler_id)
		else:
			_dialogue_label.visible_characters = -1
			_typewriter_active = false

	if _is_inspecting and not _knocked_current and impatience_timeout_sec > 0.0:
		_inspect_elapsed += delta
		if _inspect_elapsed >= impatience_timeout_sec:
			trigger_impatient_knock()

	if _hw_bribe_banner != null and _hw_bribe_banner.visible:
		_bribe_blink_accum += delta
		var blink := fmod(_bribe_blink_accum, 0.7) < 0.35
		var bg := Color(0.55, 0.12, 0.08) if blink else Color(0.32, 0.08, 0.06)
		var border := PixelArtGenerator.PAL_AMBER_GOLD if blink else PixelArtGenerator.PAL_RED_BRIGHT
		_hw_bribe_banner.add_theme_stylebox_override("panel", RetroTheme.make_box(bg, border, 2, 6, 4))


func set_hardware_mode(enabled: bool) -> void:
	_hardware_mode = enabled


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()


func trigger_impatient_knock() -> void:
	if _knocked_current:
		return
	_knocked_current = true
	if AudioManager != null:
		AudioManager.play_glass_knock()
	var idx := absi(_active_traveler_id.hash()) % IMPATIENT_LINES.size()
	_append_dialogue_with_typewriter("\n[color=#9c2b28][i]*PUK, PUK!*[/i] \"%s\"[/color]" % IMPATIENT_LINES[idx])
	traveler_knocked.emit()


func is_shutter_closed() -> bool:
	return _shutter_rect != null and _shutter_rect.visible


func _connect_signals() -> void:
	GameManager.shift_started.connect(_on_shift_started)
	GameManager.shift_timer_updated.connect(_on_shift_timer_updated)
	GameManager.calling_next_traveler.connect(_on_calling_next)
	GameManager.traveler_arrived.connect(_on_traveler_arrived)
	GameManager.interrogation_responded.connect(_on_interrogation_responded)
	GameManager.bribe_offered.connect(_on_bribe_offered)
	GameManager.bribe_accepted.connect(_on_bribe_accepted)
	GameManager.decision_evaluated.connect(_on_decision_evaluated)
	GameManager.shift_ended.connect(_on_shift_ended)


func _reset_booth_visuals() -> void:
	_is_inspecting = false
	_inspect_elapsed = 0.0
	_knocked_current = false
	_active_traveler_id = ""
	_typewriter_active = false
	_dialogue_label.visible_characters = -1
	_booth_canvas.is_calling = false
	_booth_canvas.traveler_portrait_id = ""
	_booth_canvas.traveler_archetype = 0
	_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.IDLE
	_hw_bribe_banner.visible = false
	_traveler_name_label.text = "STANOWISKO WOLNE"
	_traveler_purpose_label.text = "GOTOWOŚĆ"
	_dialogue_label.text = "[color=#343b3e]Naciśnij NASTĘPNY [SPACJA], aby wezwać petenta.[/color]"
	_feedback_panel.visible = false
	_alarm_strobe.color = Color(0.85, 0.10, 0.10, 0.0)
	_set_lamp(LampMode.WAITING, "CZEKA")


func _on_shift_started(total_travelers: int, duration_seconds: float) -> void:
	_score_label.text = "PKT: 0"
	_dirty_cash_label.visible = false
	_dirty_cash_label.text = ""
	_progress_label.text = "PETENT: 0/%d" % total_travelers
	_on_shift_timer_updated(duration_seconds, duration_seconds)
	if _shutter_tween != null and is_instance_valid(_shutter_tween):
		_shutter_tween.kill()
	_shutter_rect.visible = false
	_shutter_rect.position.y = 0.0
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
	_is_inspecting = false
	_inspect_elapsed = 0.0
	_knocked_current = false
	_typewriter_active = false
	_dialogue_label.visible_characters = -1
	_progress_label.text = "PETENT: %d/%d" % [index_one_based, total_travelers]
	_booth_canvas.traveler_portrait_id = ""
	_booth_canvas.traveler_archetype = 0
	_booth_canvas.is_calling = true
	_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.INSPECTING
	_hw_bribe_banner.visible = false
	_traveler_name_label.text = "PODCHODZENIE (%d/%d)..." % [index_one_based, total_travelers]
	_traveler_purpose_label.text = "SYGNAŁ"
	_dialogue_label.text = "[i]Podróżny zbliża się do okienka...[/i]"
	_feedback_panel.visible = false
	_set_lamp(LampMode.WAITING, "WEZWANO")


func _on_traveler_arrived(data: TravelerData) -> void:
	_is_inspecting = true
	_inspect_elapsed = 0.0
	_knocked_current = false
	_active_traveler_id = data.case_id
	_booth_canvas.is_calling = false
	_booth_canvas.traveler_archetype = int(data.archetype)
	_booth_canvas.traveler_portrait_id = data.actual_portrait_id
	_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.INSPECTING
	_hw_bribe_banner.visible = false
	_traveler_name_label.text = data.actual_full_name
	_traveler_purpose_label.text = "%s|%s" % [data.spoken_purpose, data.actual_nationality_code]
	_feedback_panel.visible = false
	_set_lamp(LampMode.INSPECTING, "KONTROLA")
	_set_dialogue_with_typewriter("\"%s\"" % data.dialogue_greeting)


func _on_interrogation_responded(response_text: String, _data: TravelerData) -> void:
	_append_dialogue_with_typewriter("\n[color=#9c2b28][b]PRZESŁUCHANIE:[/b] \"%s\"[/color]" % response_text)


func _on_bribe_offered(_traveler: TravelerData, amount_pln: int, whisper_text: String) -> void:
	_append_dialogue_with_typewriter("\n[color=#2a6e3b][b]SZEPT (%d zł):[/b] \"%s\"[/color]" % [amount_pln, whisper_text])
	if _hardware_mode and _hw_bribe_banner != null:
		_bribe_blink_accum = 0.0
		_hw_bribe_label.text = "[PETENT WSUWA KOPERTĘ (%d ZŁ) POD SZYBĘ] — WCIŚNIJ ALARM ZA PRÓBĘ PRZEKUPSTWA!" % amount_pln
		_hw_bribe_banner.visible = true


func _on_bribe_accepted(_traveler: TravelerData, _amount_pln: int, total_dirty_cash: int) -> void:
	_dirty_cash_label.text = "BRUDNA KASA:%d zł" % total_dirty_cash
	_dirty_cash_label.visible = true
	_hw_bribe_banner.visible = false


func _on_decision_evaluated(
	is_correct: bool,
	reason: String,
	decision: GameManager.PlayerDecision,
	data: TravelerData
) -> void:
	_is_inspecting = false
	_score_label.text = "PKT: %d" % GameManager.score
	_booth_canvas.is_calling = false
	_booth_canvas.traveler_portrait_id = ""
	_hw_bribe_banner.visible = false

	var reaction_text := ""
	match decision:
		GameManager.PlayerDecision.ACCEPT:
			_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.GREEN_OK
			_set_lamp(LampMode.ACCEPTED, "WJAZD")
			if data != null:
				reaction_text = data.reaction_accept
		GameManager.PlayerDecision.REJECT:
			_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.RED_DENY
			_set_lamp(LampMode.REJECTED, "ODMOWA")
			if data != null:
				reaction_text = data.reaction_reject
		GameManager.PlayerDecision.DETAIN:
			_booth_canvas.signal_lamp = BoothSceneCanvas.SignalLamp.ALARM_FLASH
			_set_lamp(LampMode.ALARM, "ALARM!")
			_play_alarm_strobe()
			if data != null:
				reaction_text = data.reaction_detain

	if not reaction_text.is_empty():
		_append_dialogue_with_typewriter("\n[b]REAKCJA:[/b] \"%s\"" % reaction_text)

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
	_is_inspecting = false
	_typewriter_active = false
	_dialogue_label.visible_characters = -1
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
	_close_shutter()


func _set_dialogue_with_typewriter(bbcode_text: String) -> void:
	_dialogue_label.text = bbcode_text
	if DisplayServer.get_name() == "headless":
		_dialogue_label.visible_characters = -1
		_typewriter_active = false
		return
	_dialogue_label.visible_characters = 0
	_typewriter_accum = 0.0
	_last_blip_char = -3
	_typewriter_active = true


func _append_dialogue_with_typewriter(bbcode_suffix: String) -> void:
	var prev_total := _dialogue_label.get_total_character_count()
	_dialogue_label.text += bbcode_suffix
	if DisplayServer.get_name() == "headless":
		_dialogue_label.visible_characters = -1
		_typewriter_active = false
		return
	_dialogue_label.visible_characters = prev_total
	_typewriter_accum = 0.0
	_last_blip_char = prev_total - 3
	_typewriter_active = true


func _play_alarm_strobe() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _strobe_tween != null and is_instance_valid(_strobe_tween):
		_strobe_tween.kill()
	_strobe_tween = create_tween()
	for _i in range(3):
		_strobe_tween.tween_property(_alarm_strobe, "color:a", 0.36, 0.12)
		_strobe_tween.tween_property(_alarm_strobe, "color:a", 0.0, 0.14)


func _close_shutter() -> void:
	_shutter_rect.visible = true
	if DisplayServer.get_name() == "headless":
		_shutter_rect.position.y = 0.0
		return
	if _shutter_tween != null and is_instance_valid(_shutter_tween):
		_shutter_tween.kill()
	var h := _shutter_rect.size.y if _shutter_rect.size.y > 10.0 else 260.0
	_shutter_rect.position.y = -h
	_shutter_tween = create_tween()
	_shutter_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_shutter_tween.tween_property(_shutter_rect, "position:y", 0.0, 0.42)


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
