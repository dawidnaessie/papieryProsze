extends Control
## Scena testowa Fazy 3 — weryfikuje zintegrowane UI trybu DESKTOP_KBM
## (BoothView, TerminalView, DeskView z przeciąganymi dokumentami, ControlBar, ShiftSummaryOverlay).

const DESKTOP_MAIN_SCENE: PackedScene = preload("res://UI/desktop_main.tscn")

var _passed: int = 0
var _failed: int = 0
var _lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run_tests()


func _run_tests() -> void:
	_lines.append("=== TEST FAZY 3: DESKTOP_KBM UI ===")

	var orig_call_delay := GameManager.call_delay_sec
	var orig_post_delay := GameManager.post_decision_delay_sec
	GameManager.call_delay_sec = 0.0
	GameManager.post_decision_delay_sec = 0.0

	var desktop := DESKTOP_MAIN_SCENE.instantiate() as Control
	add_child(desktop)
	await get_tree().process_frame
	await get_tree().process_frame

	var booth := desktop.get_node("%BoothView")
	var terminal := desktop.get_node("%TerminalView")
	var desk := desktop.get_node("%DeskView")
	var control_bar := desktop.get_node("%ControlBar") as Control
	var summary_overlay := desktop.get_node("%ShiftSummaryOverlay") as Control
	var desk_surface := desk.get_node("%DeskSurface") as Control

	_assert_true(GameManager.current_state == GameManager.ShiftState.IDLE, "DesktopMain uruchamia zmianę w stanie IDLE.")
	_assert_true(DocumentDispatcher.get_active_adapter_name() == "VIRTUAL_DESK", "Aktywny adapter to VIRTUAL_DESK.")
	_assert_true(not summary_overlay.visible, "ShiftSummaryOverlay jest ukryty na starcie.")
	_assert_true(
		control_bar.size.y >= 74.0 and control_bar.get_global_rect().end.y <= desktop.get_global_rect().end.y + 1.0,
		"ControlBar (%.0fpx) mieści się w całości w oknie 1280x720." % control_bar.size.y
	)
	_assert_true(
		desk_surface.size.x >= 680.0 and desk_surface.size.y >= 228.0,
		"DeskSurface (%.0fx%.0f) mieści paszport 388x228 i deklarację 280x196." % [desk_surface.size.x, desk_surface.size.y]
	)
	_assert_true(
		PixelArtGenerator.get_portrait_texture("portrait_m_01", false).get_size() == Vector2(48, 56)
		and PixelArtGenerator.get_portrait_texture("portrait_m_01", true).get_size() == Vector2(48, 56),
		"PixelArtGenerator generuje portrety 48x56 px (kolor i monochromatyczny dithering)."
	)
	var sample_bag := CaseGenerator.generate_test_suite_5()[3].luggage
	_assert_true(
		PixelArtGenerator.get_xray_texture(sample_bag).get_size() == Vector2(140, 90),
		"PixelArtGenerator generuje obraz RTG 140x90 px z modelami przedmiotów."
	)

	# Test KEY_SPACE w InputRouter: w LineEdit przepuszczony, poza LineEdit wywołuje petenta
	var doc_input := terminal.get_node("%DocVerifyInput") as LineEdit
	doc_input.grab_focus()
	var space_ev := InputEventKey.new()
	space_ev.keycode = KEY_SPACE
	space_ev.pressed = true
	InputRouter._input(space_ev)
	_assert_true(GameManager.current_state == GameManager.ShiftState.IDLE, "W LineEdit klawisz Spacja nie wywołuje petenta (można pisać).")
	doc_input.release_focus()

	InputRouter._input(space_ev)
	await get_tree().process_frame
	_assert_true(GameManager.current_state == GameManager.ShiftState.INSPECTING, "Po zwolnieniu fokusu klawisz Spacja w IDLE przywołuje petenta.")
	InputRouter.emit_action("ACCEPT", "TEST_SPACE_CLEANUP")
	await get_tree().process_frame
	# Restart zmiany na pełny test 5 spraw przyciskami ControlBar
	GameManager.start_shift(true, 1, -1, 240.0, 5)
	await get_tree().process_frame

	# Przywołanie TEST-001 (Poprawny)
	var btn_next := control_bar.get_node("%StampNextButton") as Button
	var btn_alarm := control_bar.get_node("%StampAlarmButton") as Button
	var glass_cover := control_bar.get_node("%AlarmGlassCoverButton") as TextureButton
	var btn_interrogate := control_bar.get_node("%StampInterrogateButton") as Button

	_assert_true(not btn_next.disabled and btn_interrogate.disabled and btn_alarm.disabled, "W stanie IDLE aktywny jest tylko przycisk NASTĘPNY PETENT.")

	btn_next.pressed.emit()
	await get_tree().process_frame

	_assert_true(GameManager.current_state == GameManager.ShiftState.INSPECTING, "Przycisk ControlBar uruchomił INSPECTING.")
	_assert_true(btn_next.disabled and not btn_interrogate.disabled and btn_alarm.disabled, "W INSPECTING aktywne jest Przesłuchaj, a ALARM czeka na uchylenie szkiełka.")
	_assert_true(desk_surface.get_child_count() == 4, "DeskSurface ma HintLabel + StampBar + PassportDocument + DeclarationDocument (4 dzieci).")

	var passport_doc: Control = null
	var decl_doc: Control = null
	for child in desk_surface.get_children():
		if child.name.begins_with("Passport"):
			passport_doc = child as Control
		elif child.name.begins_with("Declaration"):
			decl_doc = child as Control

	_assert_true(passport_doc is DraggableDocument and decl_doc is DraggableDocument, "Oba dokumenty na biurku dziedziczą po DraggableDocument.")

	# Test czytnika MRZ w TerminalView
	var mrz_btn := terminal.get_node("%DocMrzReadButton") as Button
	var verify_result := terminal.get_node("%DocVerifyResult") as RichTextLabel
	mrz_btn.pressed.emit()
	_assert_true(verify_result.text.contains("VOS-409112") and verify_result.text.contains("AUTENTYCZNA"), "TerminalView weryfikuje numer dokumentu przez czytnik MRZ.")

	# Test przesłuchania
	var dialogue_label := booth.get_node("%DialogueRichLabel") as RichTextLabel
	btn_interrogate.pressed.emit()
	_assert_true(dialogue_label.text.to_lower().contains("przesłuchanie"), "BoothView dopisuje odpowiedź przesłuchania do dialogu.")

	# Decyzja 1: ACCEPT (skrót A)
	InputRouter.emit_action("ACCEPT", "TEST_PHASE3")
	await get_tree().process_frame
	_assert_true(desk_surface.get_child_count() == 2, "Po decyzji PassportDocument i DeclarationDocument zostały usunięte (został HintLabel + StampBar).")

	# Przejście pozostałych 4 spraw (TEST-002 REJECT, TEST-003 ALARM, TEST-004 ALARM, TEST-005 REJECT)
	# TEST-002: REJECT
	btn_next.pressed.emit()
	InputRouter.emit_action("REJECT", "TEST_PHASE3")

	# TEST-003: WANTED -> weryfikacja alertu w terminalu, otwarcie szkiełka i ALARM
	btn_next.pressed.emit()
	var wanted_label := terminal.get_node("%WantedStatusLabel") as RichTextLabel
	_assert_true(wanted_label.text.contains("POSZUKIWANA"), "TerminalView wyświetla alert POSZUKIWANA dla TEST-003.")
	glass_cover.pressed.emit()
	btn_alarm.pressed.emit()

	# TEST-004: SMUGGLER -> weryfikacja wagi w RTG, przycisku analizy, otwarcie szkiełka i ALARM
	btn_next.pressed.emit()
	var weight_label := terminal.get_node("%BaggageWeightLabel") as Label
	var analyze_btn := terminal.get_node("%AnalyzeBagButton") as Button
	var anomaly_label := terminal.get_node("%BagAnomalyLabel") as Label
	_assert_true(weight_label.text.contains("RÓŻNICA"), "TerminalView wykrywa rozbieżność wagi RTG dla TEST-004.")
	analyze_btn.pressed.emit()
	_assert_true(anomaly_label.text.contains("ANOMALIA"), "Przycisk Analizuj wagę wykrywa anomalię dla TEST-004.")
	glass_cover.pressed.emit()
	btn_alarm.pressed.emit()

	# TEST-005: REJECT
	btn_next.pressed.emit()
	InputRouter.emit_action("REJECT", "TEST_PHASE3")
	await get_tree().process_frame

	_assert_true(GameManager.current_state == GameManager.ShiftState.SHIFT_SUMMARY, "Po 5. sprawie gra osiąga SHIFT_SUMMARY.")
	_assert_true(summary_overlay.visible, "ShiftSummaryOverlay jest widoczny po zakończeniu zmiany.")
	_assert_true(GameManager.score == 500, "Pełna poprawna zmiana daje 500 pkt.")

	# Sprzątanie
	desktop.queue_free()
	GameManager.call_delay_sec = orig_call_delay
	GameManager.post_decision_delay_sec = orig_post_delay
	GameManager.reset_to_idle()

	_lines.append("")
	_lines.append("Podsumowanie: %d zaliczonych, %d niezaliczonych." % [_passed, _failed])
	print("\n".join(_lines))

	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if _failed == 0 else 1)


func _assert_true(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		_lines.append("[PASS] %s" % message)
	else:
		_failed += 1
		_lines.append("[FAIL] %s" % message)
