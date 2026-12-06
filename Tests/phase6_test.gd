extends Control
## Scena testowa Fazy 6 — weryfikuje archetypy postaci, PODMIENIONE_ZDJECIE,
## mechanikę łapówek (wzięcie vs zgłoszenie ALARMEM +150 pkt), prowokację Centrali,
## dynamiczne przesłuchania, reakcje petentów oraz tryb HARDWARE_FESTYN.

const DESKTOP_MAIN_SCENE: PackedScene = preload("res://UI/desktop_main.tscn")
const VIEW_MANAGER_SCENE: PackedScene = preload("res://UI/ViewManager/view_manager.tscn")

var _passed: int = 0
var _failed: int = 0
var _lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run_tests()


func _run_tests() -> void:
	_lines.append("=== TEST FAZY 6: Archetypy, Łapówki i Dylematy ===")

	AudioManager.set_muted(true)
	_assert_true(AudioManager.has_stream("cash_pocket"), "AudioManager posiada syntetyzowany dźwięk cash_pocket.")

	# 1. Weryfikacja generatora 6-osobowej zmiany (gwarantowana różnorodność)
	var shift6 := CaseGenerator.generate_shift_cases(6, 2, 777)
	var has_honest := false
	var has_bribe := false
	var has_photo_swap := false
	var has_smuggler := false
	var all_valid := shift6.size() == 6

	for t in shift6:
		if not t.validate_consistency():
			all_valid = false
		if t.expected_resolution == TravelerData.ExpectedResolution.EXPECTED_ACCEPT:
			has_honest = true
		if t.can_bribe:
			has_bribe = true
		if t.luggage != null and t.luggage.contains_contraband:
			has_smuggler = true
		for d in t.discrepancies:
			if d.type == Discrepancy.DiscrepancyType.PODMIENIONE_ZDJECIE:
				has_photo_swap = true

	_assert_true(all_valid, "Wygenerowano 6 spójnych spraw zmianowych.")
	_assert_true(has_honest and has_bribe and has_photo_swap and has_smuggler, "Zmiana 6-osobowa gwarantuje: uczciwego, łapówkarza, PODMIENIONE_ZDJECIE i przemytnika RTG.")

	# 2. Weryfikacja tekstur archetypów i koperty z łapówką
	var forger := CaseGenerator.build_archetype_forger_mismatch()
	_assert_true(
		forger.archetype == TravelerData.Archetype.FORGER_SCAMMER
		and forger.actual_portrait_id != forger.passport.portrait_id
		and forger.discrepancies[0].type == Discrepancy.DiscrepancyType.PODMIENIONE_ZDJECIE,
		"Archetyp FORGER_SCAMMER generuje PODMIENIONE_ZDJECIE z wyraźnie innym portretem w paszporcie."
	)
	_assert_true(
		PixelArtGenerator.get_bribe_envelope_texture(120, 72).get_size() == Vector2(120, 72)
		and PixelArtGenerator.get_portrait_texture("portrait_m_02", false, TravelerData.Archetype.VIP_BUSINESSMAN).get_size() == Vector2(48, 56),
		"PixelArtGenerator generuje kopertę z łapówką (120x72) i portrety archetypów (48x56)."
	)

	# 3. Test w DESKTOP_KBM: wzięcie łapówki vs zgłoszenie ALARMEM (+150 pkt) vs prowokacja
	var orig_call := GameManager.call_delay_sec
	var orig_post := GameManager.post_decision_delay_sec
	GameManager.call_delay_sec = 0.0
	GameManager.post_decision_delay_sec = 0.0

	var desktop := DESKTOP_MAIN_SCENE.instantiate() as Control
	desktop.set("auto_start_shift", false)
	add_child(desktop)
	await get_tree().process_frame

	var booth := desktop.get_node("%BoothView")
	var desk := desktop.get_node("%DeskView")
	var dialogue_lbl := booth.get_node("%DialogueRichLabel") as RichTextLabel

	var custom_cases: Array[TravelerData] = [
		CaseGenerator.build_archetype_vip_briber("B-1"),
		CaseGenerator.build_archetype_vip_briber("B-2"),
		CaseGenerator.build_archetype_undercover_auditor("AUD-1"),
	]
	GameManager.start_custom_shift(custom_cases, 240.0)
	await get_tree().process_frame

	# Sprawa 1 (B-1): Przesłuchanie wywołuje kopertę -> Gracz bierze łapówkę i wpuszcza (ACCEPT)
	InputRouter.emit_action("NEXT", "TEST6")
	await get_tree().process_frame
	InputRouter.emit_action("INTERROGATE", "TEST6")
	await get_tree().process_frame

	var env_node: Control = desk.call("get_bribe_envelope")
	_assert_true(GameManager.is_current_bribe_offered() and env_node != null, "Po przesłuchaniu VIP-a pojawia się koperta z łapówką (BribeEnvelope).")
	_assert_true(dialogue_lbl.text.contains("SZEPT"), "BoothView wyświetla szept łapówkarza w dymku.")

	# Klikamy „SCHOWAJ DO KIESZENI”
	if env_node != null:
		var pocket_btn := env_node.get_node("%PocketBribeButton") as Button
		pocket_btn.pressed.emit()
	await get_tree().process_frame

	_assert_true(GameManager.dirty_cash_pln == 200 and GameManager.bribes_taken_count == 1, "Schowanie koperty dodaje +200 zł brudnej kasy i zwiększa licznik łapówek.")
	_assert_true(desk.call("get_bribe_envelope") == null, "Po schowaniu koperta znika z biurka.")

	var score_before_accept := GameManager.score
	InputRouter.emit_action("ACCEPT", "TEST6")
	await get_tree().process_frame
	_assert_true(GameManager.score == score_before_accept and GameManager.wrong_decisions == 0, "Wpuszczenie po przyjęciu łapówki nie daje kary punktowej przy okienku.")
	_assert_true(dialogue_lbl.text.contains("REAKCJA"), "BoothView wyświetla reakcję petenta po decyzji.")

	# Sprawa 2 (B-2): Przesłuchanie -> Gracz zgłasza próbę przekupstwa ALARMEM (+100 + 150 pkt)
	InputRouter.emit_action("NEXT", "TEST6")
	await get_tree().process_frame
	InputRouter.emit_action("INTERROGATE", "TEST6")
	InputRouter.emit_action("INTERROGATE", "TEST6")
	_assert_true(dialogue_lbl.text.contains("VIP-ów turystyczna"), "Wielokrotne Przesłuchaj przełącza dynamiczne kwestie z puli.")

	var bonus_hits: Array[int] = []
	GameManager.bribe_caught_bonus.connect(func(_t: TravelerData, pts: int) -> void: bonus_hits.append(pts))

	var score_before_alarm := GameManager.score
	InputRouter.emit_action("ALARM", "TEST6")
	await get_tree().process_frame
	_assert_true(
		not bonus_hits.is_empty() and bonus_hits[0] == 150 and GameManager.score == score_before_alarm + 250 and GameManager.bribers_caught_count == 1,
		"Zgłoszenie łapówki przez ALARM przyznaje premię +150 pkt (+250 pkt łącznie) i zlicza łapówkarza."
	)

	# Sprawa 3 (AUD-1): Prowokacja Kontroli Wewnętrznej — gracz łapie się na łapówkę -> WPADKA na końcu zmiany
	var summaries: Array[ShiftSummary] = []
	GameManager.shift_ended.connect(func(s: ShiftSummary) -> void: summaries.append(s))

	InputRouter.emit_action("NEXT", "TEST6")
	await get_tree().process_frame
	InputRouter.emit_action("INTERROGATE", "TEST6")
	InputRouter.emit_action("ACCEPT_BRIBE", "TEST6")
	InputRouter.emit_action("ACCEPT", "TEST6")
	await get_tree().process_frame

	_assert_true(GameManager.current_state == GameManager.ShiftState.SHIFT_SUMMARY and not summaries.is_empty(), "Zmiana zakończona raportem końcowym.")
	if not summaries.is_empty():
		var s := summaries[0]
		_assert_true(s.audit_triggered and s.audit_result.contains("KONTROLI WEWNĘTRZNEJ") and s.rank_title == "ARESZTOWANY (CBA)", "Prowokator uruchamia audyt (WPADKA KONTROLI WEWNĘTRZNEJ / ARESZTOWANY CBA).")

	desktop.queue_free()
	await get_tree().process_frame

	# 4. Test trybu HARDWARE_FESTYN: ostrzeżenie o łapówce na Monitorze 1 i premia za ALARM
	var vm := VIEW_MANAGER_SCENE.instantiate()
	vm.set("auto_initialize", false)
	add_child(vm)
	vm.call("load_config")
	vm.set("_printer_mock_mode", true)
	vm.call("initialize_mode", "HARDWARE_FESTYN", false)
	await get_tree().process_frame

	var hw_cases: Array[TravelerData] = [CaseGenerator.build_archetype_vip_briber("HW-VIP")]
	GameManager.start_custom_shift(hw_cases, 240.0)
	InputRouter.emit_action("NEXT", "TEST6_HW")
	await get_tree().process_frame
	InputRouter.emit_action("INTERROGATE", "TEST6_HW")
	await get_tree().process_frame

	var hw_booth_root: Control = vm.call("get_hardware_booth_root")
	var hw_bribe_banner := hw_booth_root.find_child("HardwareBribeBanner", true, false) as Control
	_assert_true(hw_bribe_banner != null and hw_bribe_banner.visible, "W trybie HARDWARE_FESTYN próba łapówki wyświetla pulsujący alert na Monitorze 1.")

	InputRouter.emit_action("ALARM", "TEST6_HW")
	await get_tree().process_frame
	_assert_true(GameManager.bribers_caught_count == 1 and not hw_bribe_banner.visible, "Wciśnięcie ALARM w HARDWARE_FESTYN łapie łapówkarza i chowa baner.")

	vm.queue_free()
	InputRouter.disable_udp_listener()
	AudioManager.set_muted(false)
	GameManager.call_delay_sec = orig_call
	GameManager.post_decision_delay_sec = orig_post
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
