extends Control
## Scena debugowa Fazy 2 — umożliwia przeklikanie całej zmiany z klawiatury
## oraz testowanie przełączania strategii w DocumentDispatcher.

@onready var _state_label: Label = %StateLabel
@onready var _timer_label: Label = %TimerLabel
@onready var _score_label: Label = %ScoreLabel
@onready var _progress_label: Label = %ProgressLabel
@onready var _adapter_label: Label = %AdapterLabel
@onready var _traveler_info: RichTextLabel = %TravelerInfo
@onready var _desk_preview: VBoxContainer = %DeskPreviewContainer
@onready var _event_log: RichTextLabel = %EventLog

@onready var _btn_shift_test5: Button = %BtnShiftTest5
@onready var _btn_shift_proc6: Button = %BtnShiftProc6
@onready var _btn_next: Button = %BtnNext
@onready var _btn_interrogate: Button = %BtnInterrogate
@onready var _btn_accept: Button = %BtnAccept
@onready var _btn_reject: Button = %BtnReject
@onready var _btn_alarm: Button = %BtnAlarm
@onready var _btn_toggle_adapter: Button = %BtnToggleAdapter

var _adapter_cycle_index: int = 0
var _log_lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_setup_button_focus()
	_connect_signals()

	DocumentDispatcher.get_virtual_adapter().register_desk_surface(_desk_preview)
	DocumentDispatcher.use_virtual_desk()
	_update_adapter_label()

	_append_log("Gotowy. Naciśnij [F1] (5 spraw testowych) lub [F2] (6 losowych spraw).")
	GameManager.start_shift(true, 1, -1, 240.0, 5)


func _exit_tree() -> void:
	if DocumentDispatcher != null and DocumentDispatcher.get_virtual_adapter() != null:
		DocumentDispatcher.get_virtual_adapter().unregister_desk_surface()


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
				KEY_M:
					_cycle_adapter()
					get_viewport().set_input_as_handled()


func _setup_button_focus() -> void:
	var buttons: Array[Button] = [
		_btn_shift_test5,
		_btn_shift_proc6,
		_btn_next,
		_btn_interrogate,
		_btn_accept,
		_btn_reject,
		_btn_alarm,
		_btn_toggle_adapter,
	]
	for btn in buttons:
		btn.focus_mode = Control.FOCUS_NONE


func _connect_signals() -> void:
	_btn_shift_test5.pressed.connect(func() -> void: GameManager.start_shift(true, 1, -1, 240.0, 5))
	_btn_shift_proc6.pressed.connect(func() -> void: GameManager.start_shift(false, 2, -1, 240.0, 6))
	_btn_next.pressed.connect(func() -> void: InputRouter.trigger_next_traveler("DEBUG_BTN"))
	_btn_interrogate.pressed.connect(func() -> void: InputRouter.trigger_interrogate("DEBUG_BTN"))
	_btn_accept.pressed.connect(func() -> void: InputRouter.trigger_accept("DEBUG_BTN"))
	_btn_reject.pressed.connect(func() -> void: InputRouter.trigger_reject("DEBUG_BTN"))
	_btn_alarm.pressed.connect(func() -> void: InputRouter.trigger_alarm("DEBUG_BTN"))
	_btn_toggle_adapter.pressed.connect(_cycle_adapter)

	GameManager.state_changed.connect(_on_state_changed)
	GameManager.shift_started.connect(_on_shift_started)
	GameManager.shift_timer_updated.connect(_on_shift_timer_updated)
	GameManager.calling_next_traveler.connect(_on_calling_next)
	GameManager.traveler_arrived.connect(_on_traveler_arrived)
	GameManager.interrogation_responded.connect(_on_interrogation_responded)
	GameManager.decision_evaluated.connect(_on_decision_evaluated)
	GameManager.shift_ended.connect(_on_shift_ended)

	InputRouter.action_triggered.connect(_on_input_action)
	DocumentDispatcher.adapter_changed.connect(func(_name: String) -> void: _update_adapter_label())
	DocumentDispatcher.document_dispatched.connect(_on_document_dispatched)
	DocumentDispatcher.dispatch_failed.connect(_on_dispatch_failed)
	DocumentDispatcher.get_thermal_adapter().print_payload_prepared.connect(_on_thermal_payload_prepared)


func _cycle_adapter() -> void:
	_adapter_cycle_index = (_adapter_cycle_index + 1) % 3
	match _adapter_cycle_index:
		0:
			DocumentDispatcher.use_virtual_desk()
		1:
			DocumentDispatcher.use_thermal_printer("http://127.0.0.1:5050/print", true, true)
		2:
			DocumentDispatcher.use_thermal_printer("http://127.0.0.1:5050/print", false, true)
	_append_log("[color=aqua]Adapter zmieniony na: %s[/color]" % DocumentDispatcher.get_active_adapter_name())


func _update_adapter_label() -> void:
	_adapter_label.text = "Adapter: %s" % DocumentDispatcher.get_active_adapter_name()


func _on_state_changed(old_state: GameManager.ShiftState, new_state: GameManager.ShiftState) -> void:
	_state_label.text = "Stan: %s" % GameManager.get_state_name(new_state)
	_append_log("Stan: %s -> [b]%s[/b]" % [
		GameManager.get_state_name(old_state),
		GameManager.get_state_name(new_state),
	])


func _on_shift_started(total_travelers: int, duration_seconds: float) -> void:
	_score_label.text = "Wynik: 0"
	_progress_label.text = "Petent: 0/%d" % total_travelers
	_on_shift_timer_updated(duration_seconds, duration_seconds)
	_traveler_info.text = "[b]Zmiana rozpoczęta.[/b]\nNaciśnij [b]Spację / N[/b], aby przywołać pierwszego podróżnego."
	_append_log("[color=yellow]Nowa zmiana: %d podróżnych, czas: %.0f s[/color]" % [total_travelers, duration_seconds])


func _on_shift_timer_updated(remaining: float, _total: float) -> void:
	var mins := int(remaining) / 60
	var secs := int(remaining) % 60
	_timer_label.text = "Czas: %02d:%02d" % [mins, secs]


func _on_calling_next(index_one_based: int, total_travelers: int) -> void:
	_progress_label.text = "Petent: %d/%d" % [index_one_based, total_travelers]
	_traveler_info.text = "Przywoływanie podróżnego %d z %d..." % [index_one_based, total_travelers]


func _on_traveler_arrived(data: TravelerData) -> void:
	var p := data.passport
	var l := data.luggage
	var wanted_tag := "[color=red]POSZUKIWANY (%s)[/color]" % data.wanted_warrant_id if data.is_wanted else "[color=green]CZYSTY[/color]"
	var xray_items := ", ".join(l.xray_detected_items)
	var decl_items := ", ".join(l.declared_items)

	_traveler_info.text = """[b]Sprawa: %s[/b]
[b]Podróżny:[/b] %s (ur. %s, kraj: %s, portret: %s)
[b]Deklarowany cel (ustnie):[/b] %s
[b]Powitanie:[/b] "%s"

[b]--- PASZPORT ---[/b]
Numer: %s | Kraj: %s | Pieczęć: %s
Imię i nazwisko: %s | Data ur.: %s
Ważny do: %s (dziś: %s)
Wiza: %s | Cel w wizie: %s | Portret w dok.: %s
MRZ1: %s

[b]--- TERMINAL: REJESTR & RTG ---[/b]
Baza poszukiwanych: %s
Bagaż %s | Waga deklar.: %.1f kg | Waga zmierzona: %.1f kg
Deklaracja: %s
Skan RTG: %s""" % [
		data.case_id,
		data.actual_full_name,
		data.actual_date_of_birth,
		data.actual_nationality_code,
		data.actual_portrait_id,
		data.spoken_purpose,
		data.dialogue_greeting,
		p.document_number,
		p.country_code,
		p.security_stamp_code,
		p.full_name,
		p.date_of_birth,
		p.expiry_date,
		CaseGenerator.SHIFT_DATE,
		p.visa_type,
		p.declared_purpose,
		p.portrait_id,
		p.mrz_line_1,
		wanted_tag,
		l.baggage_tag_id,
		l.declared_weight_kg,
		l.measured_weight_kg,
		decl_items,
		xray_items,
	]


func _on_interrogation_responded(response_text: String, data: TravelerData) -> void:
	_append_log("[color=light_blue]Przesłuchanie (%s):[/color] \"%s\"" % [data.actual_full_name, response_text])


func _on_decision_evaluated(is_correct: bool, reason: String, _decision: GameManager.PlayerDecision, _data: TravelerData) -> void:
	_score_label.text = "Wynik: %d" % GameManager.score
	var color := "green" if is_correct else "red"
	_append_log("[color=%s]%s[/color]" % [color, reason])


func _on_shift_ended(summary: ShiftSummary) -> void:
	_traveler_info.text = """[b]=== KONIEC ZMIANY (%s) ===[/b]
Przetworzono: %d / %d
Poprawne: %d | Błędne: %d
Wynik: %d pkt
Ocena końcowa: [b]%s[/b]
Przekroczenie czasu: %s

Naciśnij [b]F1[/b] lub [b]F2[/b], aby rozpocząć kolejną zmianę.""" % [
		summary.shift_id,
		summary.processed_count,
		summary.total_travelers,
		summary.correct_decisions,
		summary.wrong_decisions,
		summary.score,
		summary.grade,
		"TAK" if summary.ended_by_timeout else "NIE",
	]
	_append_log("[color=yellow]Koniec zmiany %s — ocena: %s (%d pkt)[/color]" % [summary.shift_id, summary.grade, summary.score])


func _on_input_action(action_name: String, source: String) -> void:
	_append_log("Wejście [%s] -> %s" % [source, action_name])


func _on_document_dispatched(kind: String, payload_summary: String) -> void:
	_append_log("[color=silver]Dokument [%s]: %s[/color]" % [kind, payload_summary])


func _on_dispatch_failed(kind: String, reason: String) -> void:
	_append_log("[color=orange]Ostrzeżenie I/O [%s]: %s[/color]" % [kind, reason])


func _on_thermal_payload_prepared(doc_type: String, payload: Dictionary) -> void:
	for child in _desk_preview.get_children():
		child.queue_free()
	var preview_label := Label.new()
	preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_label.text = "[JSON -> Drukarka 80mm: %s]\n%s" % [doc_type, JSON.stringify(payload, "  ")]
	_desk_preview.add_child(preview_label)


func _append_log(line: String) -> void:
	_log_lines.append(line)
	if _log_lines.size() > 60:
		_log_lines = _log_lines.slice(_log_lines.size() - 60)
	_event_log.text = "\n".join(_log_lines)
	_event_log.scroll_to_line(maxi(0, _event_log.get_line_count() - 1))
