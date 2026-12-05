extends PanelContainer
## Ekran podsumowania zmiany (wyświetlany na końcu zmiany w trybie DESKTOP_KBM oraz na Monitorze 1 w HARDWARE_FESTYN).

@onready var _title_label: Label = %SummaryTitleLabel
@onready var _stats_label: RichTextLabel = %SummaryStatsLabel
@onready var _log_label: RichTextLabel = %SummaryLogLabel
@onready var _buttons_hbox: HBoxContainer = $VBox/ButtonsHBox
@onready var _hardware_hint_label: Label = %SummaryHardwareHintLabel
@onready var _btn_test5: Button = %SummaryBtnTest5
@onready var _btn_festyn6: Button = %SummaryBtnFestyn6

var _hardware_mode: bool = false


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	_btn_test5.focus_mode = Control.FOCUS_NONE
	_btn_festyn6.focus_mode = Control.FOCUS_NONE
	_btn_test5.pressed.connect(_on_restart_test5)
	_btn_festyn6.pressed.connect(_on_restart_festyn6)
	GameManager.shift_ended.connect(_on_shift_ended)
	GameManager.shift_started.connect(func(_total: int, _dur: float) -> void: visible = false)
	_apply_hardware_visibility()


func set_hardware_mode(enabled: bool) -> void:
	_hardware_mode = enabled
	if is_node_ready():
		_apply_hardware_visibility()


func _apply_hardware_visibility() -> void:
	_buttons_hbox.visible = not _hardware_mode
	_hardware_hint_label.visible = _hardware_mode


func _on_shift_ended(summary: ShiftSummary) -> void:
	if summary == null:
		return
	_title_label.text = "RAPORT KOŃCOWY ZMIANY • %s" % summary.shift_id
	_stats_label.text = """[b]Ocena służbowa:[/b] [color=#fde047]%s[/color]
[b]Wynik punktowy:[/b] %d pkt
[b]Odprawieni podróżni:[/b] %d / %d
[b]Poprawne decyzje:[/b] [color=#6ee787]%d[/color]   |   [b]Błędne:[/b] [color=#f87171]%d[/color]
[b]Czas zmiany:[/b] %.1f s%s""" % [
		summary.grade,
		summary.score,
		summary.processed_count,
		summary.total_travelers,
		summary.correct_decisions,
		summary.wrong_decisions,
		summary.elapsed_seconds,
		" (LIMIT CZASU)" if summary.ended_by_timeout else "",
	]

	var lines: PackedStringArray = PackedStringArray()
	for entry in summary.decision_log:
		var ok := bool(entry.get("is_correct", false))
		var badge := "[color=#6ee787]OK[/color]" if ok else "[color=#f87171]BŁĄD[/color]"
		lines.append("[%s] %s (%s) — wybór: %s, oczekiwano: %s" % [
			badge,
			String(entry.get("traveler_name", "?")),
			String(entry.get("case_id", "?")),
			String(entry.get("player_decision", "?")),
			String(entry.get("expected", "?")),
		])
	_log_label.text = "\n".join(lines) if not lines.is_empty() else "Brak odprawionych podróżnych."
	visible = true


func _on_restart_test5() -> void:
	visible = false
	GameManager.start_shift(true, 1, -1, 240.0, 5)


func _on_restart_festyn6() -> void:
	visible = false
	GameManager.start_shift(false, 2, -1, 240.0, 6)
