extends Control
## Scena testowa Fazy 2 — weryfikuje maszynę stanów GameManager, InputRouter (w tym UDP)
## oraz DocumentDispatcher (VirtualDeskAdapter i ThermalPrinterAdapter w trybie mock).

@onready var _output_label: RichTextLabel = $OutputLabel

var _passed: int = 0
var _failed: int = 0
var _lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run_tests()


func _run_tests() -> void:
	_lines.append("[b]=== TEST FAZY 2: Logic & IO ===[/b]")
	_lines.append("")

	# 1. Przygotowanie: zerowe opóźnienia w GameManager dla deterministycznego testu synchronicznego
	var orig_call_delay := GameManager.call_delay_sec
	var orig_post_delay := GameManager.post_decision_delay_sec
	GameManager.call_delay_sec = 0.0
	GameManager.post_decision_delay_sec = 0.0

	var desk_container := VBoxContainer.new()
	add_child(desk_container)
	DocumentDispatcher.get_virtual_adapter().register_desk_surface(desk_container)
	DocumentDispatcher.use_virtual_desk()

	var states_seen: Array[String] = []
	var state_cb := func(_old_s: GameManager.ShiftState, new_s: GameManager.ShiftState) -> void:
		states_seen.append(GameManager.get_state_name(new_s))
	GameManager.state_changed.connect(state_cb)

	var dispatched_kinds: Array[String] = []
	var dispatch_cb := func(kind: String, _summary: String) -> void:
		dispatched_kinds.append(kind)
	DocumentDispatcher.document_dispatched.connect(dispatch_cb)

	var interrogation_texts: Array[String] = []
	var interrog_cb := func(text: String, _t: TravelerData) -> void:
		interrogation_texts.append(text)
	GameManager.interrogation_responded.connect(interrog_cb)

	var summaries_received: Array[ShiftSummary] = []
	var end_cb := func(summary: ShiftSummary) -> void:
		summaries_received.append(summary)
	GameManager.shift_ended.connect(end_cb)

	# 2. Start zmiany z 5 przypadkami testowymi
	GameManager.start_shift(true, 1, -1, 240.0, 5)
	_assert_true(GameManager.current_state == GameManager.ShiftState.IDLE, "Stan początkowy po start_shift() to IDLE.")

	# 3. Przejście wszystkich 5 spraw przez InputRouter (4 poprawne + 1 celowy błąd w TEST-005)
	# Sprawa 1: TEST-001 -> ACCEPT (poprawna)
	InputRouter.trigger_next_traveler("TEST")
	_assert_true(GameManager.current_state == GameManager.ShiftState.INSPECTING, "Po trigger_next_traveler() stan to INSPECTING.")
	_assert_true(desk_container.get_child_count() == 1, "VirtualDeskAdapter utworzył kartę dokumentu w kontenerze biurka.")
	InputRouter.trigger_interrogate("TEST")
	_assert_true(interrogation_texts.size() == 1, "Przesłuchanie wyemitowało odpowiedź petenta.")
	InputRouter.trigger_accept("TEST")
	_assert_true(desk_container.get_child_count() == 0, "Po decyzji wirtualne dokumenty są czyszczone.")

	# Sprawa 2: TEST-002 -> REJECT (poprawna)
	InputRouter.trigger_next_traveler("TEST")
	InputRouter.trigger_reject("TEST")

	# Sprawa 3: TEST-003 -> ALARM/DETAIN (poprawna)
	InputRouter.trigger_next_traveler("TEST")
	InputRouter.trigger_alarm("TEST")

	# Sprawa 4: TEST-004 -> ALARM/DETAIN (poprawna)
	InputRouter.trigger_next_traveler("TEST")
	InputRouter.trigger_alarm("TEST")

	# Sprawa 5: TEST-005 -> celowo błędne ACCEPT (oczekiwano REJECT)
	InputRouter.trigger_next_traveler("TEST")
	InputRouter.trigger_accept("TEST")

	_assert_true(GameManager.current_state == GameManager.ShiftState.SHIFT_SUMMARY, "Po 5. sprawie stan przechodzi do SHIFT_SUMMARY.")
	var last_summary: ShiftSummary = summaries_received[0] if not summaries_received.is_empty() else null
	_assert_true(last_summary != null, "Emitowano ShiftSummary w sygnale shift_ended.")
	if last_summary != null:
		_assert_true(
			last_summary.processed_count == 5 and last_summary.correct_decisions == 4 and last_summary.wrong_decisions == 1,
			"Liczniki podsumowania poprawne (5 przetworzonych, 4 OK, 1 błąd)."
		)
		_assert_true(last_summary.score == 350, "Punktacja poprawna (4*100 - 50 = 350 pkt).")
		_assert_true(last_summary.grade == "DOBRA", "Ocena zmiany poprawna (DOBRA).")

	_assert_true(
		states_seen.has("CALLING_NEXT") and states_seen.has("INSPECTING") and states_seen.has("DECISION_MADE") and states_seen.has("SHIFT_SUMMARY"),
		"Maszyna stanów przeszła wszystkie stany: CALLING_NEXT, INSPECTING, DECISION_MADE, SHIFT_SUMMARY."
	)
	_assert_true(dispatched_kinds.count("PASSPORT_VIRTUAL") == 5, "VirtualDeskAdapter wysłał 5 paszportów.")
	_assert_true(dispatched_kinds.has("SHIFT_SUMMARY_VIRTUAL"), "VirtualDeskAdapter obsłużył podsumowanie zmiany.")

	# 4. Test ThermalPrinterAdapter w trybie MOCK + serializacja JSON
	var thermal := DocumentDispatcher.use_thermal_printer("http://127.0.0.1:5050/print", true, true)
	var payloads: Array[Dictionary] = []
	var payload_cb := func(doc_type: String, payload: Dictionary) -> void:
		payloads.append({"doc_type": doc_type, "payload": payload})
	thermal.print_payload_prepared.connect(payload_cb)

	GameManager.start_shift(true, 1, -1, 240.0, 5)
	InputRouter.trigger_next_traveler("TEST_PRINTER")
	InputRouter.trigger_accept("TEST_PRINTER")

	_assert_true(dispatched_kinds.has("PASSPORT_MOCK"), "ThermalPrinterAdapter (mock) wyemitował PASSPORT_MOCK.")
	_assert_true(
		payloads.size() >= 1 and payloads[0]["doc_type"] == "PASSPORT" and payloads[0]["payload"].has("passport"),
		"Payload JSON paszportu ma poprawną strukturę pod mostek drukarki 80mm."
	)

	# 5. Test odbiornika UDP w InputRouter
	var udp_err := InputRouter.enable_udp_listener(5056)
	_assert_true(udp_err == OK, "InputRouter uruchomił nasłuch UDP na porcie 5056.")
	if udp_err == OK:
		var udp_hits: Array[bool] = []
		var udp_cb := func() -> void:
			udp_hits.append(true)
		InputRouter.req_alarm.connect(udp_cb)

		var sender := PacketPeerUDP.new()
		sender.set_dest_address("127.0.0.1", 5056)
		sender.put_packet("{\"action\":\"ALARM\"}".to_utf8_buffer())
		await get_tree().process_frame
		await get_tree().process_frame
		sender.close()
		InputRouter.req_alarm.disconnect(udp_cb)
		InputRouter.disable_udp_listener()

		_assert_true(not udp_hits.is_empty(), "InputRouter odebrał pakiet UDP JSON {\"action\":\"ALARM\"} i wyemitował req_alarm.")

	# Porządkowanie
	GameManager.state_changed.disconnect(state_cb)
	DocumentDispatcher.document_dispatched.disconnect(dispatch_cb)
	GameManager.interrogation_responded.disconnect(interrog_cb)
	GameManager.shift_ended.disconnect(end_cb)
	thermal.print_payload_prepared.disconnect(payload_cb)
	DocumentDispatcher.get_virtual_adapter().unregister_desk_surface()
	DocumentDispatcher.use_virtual_desk()
	GameManager.call_delay_sec = orig_call_delay
	GameManager.post_decision_delay_sec = orig_post_delay
	GameManager.reset_to_idle()

	_lines.append("")
	_lines.append("[b]Podsumowanie: %d zaliczonych, %d niezaliczonych.[/b]" % [_passed, _failed])
	var report := "\n".join(_lines)
	_output_label.text = report
	print(report.replace("[b]", "").replace("[/b]", "").replace("[color=green]", "").replace("[color=red]", "").replace("[/color]", ""))

	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if _failed == 0 else 1)


func _assert_true(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		_lines.append("[color=green][PASS][/color] %s" % message)
	else:
		_failed += 1
		_lines.append("[color=red][FAIL][/color] %s" % message)
