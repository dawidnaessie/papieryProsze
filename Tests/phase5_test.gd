extends Control
## Scena testowa Fazy 5 — weryfikuje AudioManager, StampBar (odbicie tuszu na paszporcie),
## uchylne szkiełko przycisku ALARM, komunikaty z Centrali, pukanie, roletę oraz izolację trybów.

const DESKTOP_MAIN_SCENE: PackedScene = preload("res://UI/desktop_main.tscn")
const VIEW_MANAGER_SCENE: PackedScene = preload("res://UI/ViewManager/view_manager.tscn")

var _passed: int = 0
var _failed: int = 0
var _lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run_tests()


func _run_tests() -> void:
	_lines.append("=== TEST FAZY 5: Audio, StampBar, Szkiełko ALARM & Juice ===")

	# 1. Weryfikacja AudioManager i syntezy AudioStreamWAV
	_assert_true(AudioManager != null, "Autoload AudioManager jest dostępny.")
	var expected_streams := [
		"speech_blip",
		"stamp_hit",
		"glass_flip",
		"alarm_siren",
		"paper_grab",
		"paper_drop",
		"intercom_call",
		"mrz_beep",
		"glass_knock",
		"shutter_close",
		"radio_alert",
	]
	var all_streams_ok := true
	for s_key in expected_streams:
		if not AudioManager.has_stream(s_key):
			all_streams_ok = false
	_assert_true(all_streams_ok, "AudioManager wygenerował wszystkie 11 proceduralnych dźwięków AudioStreamWAV.")
	AudioManager.set_muted(true)
	AudioManager.play_speech_blip("TEST-001")
	AudioManager.play_stamp_hit()
	AudioManager.play_glass_flip()

	# 2. Weryfikacja tekstur pixel-art Fazy 5
	_assert_true(
		PixelArtGenerator.get_stamp_bar_texture(128, 72).get_size() == Vector2(128, 72)
		and PixelArtGenerator.get_stamp_head_texture("ACCEPT", false).get_size() == Vector2(56, 34)
		and PixelArtGenerator.get_ink_stamp_texture("ACCEPT").get_size() == Vector2(82, 34)
		and PixelArtGenerator.get_alarm_cover_texture(false, 94, 27).get_size() == Vector2(94, 27)
		and PixelArtGenerator.get_shutter_texture(160, 100).get_size() == Vector2(160, 100),
		"PixelArtGenerator generuje wszystkie tekstury Fazy 5 (StampBar, głowice, tusz, szkiełko, roleta)."
	)

	# 3. Test DesktopMain: szkiełko ALARM + StampBar + odbicie tuszu + pukanie + alert Centrali + roleta
	var orig_call := GameManager.call_delay_sec
	var orig_post := GameManager.post_decision_delay_sec
	GameManager.call_delay_sec = 0.0
	GameManager.post_decision_delay_sec = 0.0

	var desktop := DESKTOP_MAIN_SCENE.instantiate() as Control
	add_child(desktop)
	await get_tree().process_frame
	await get_tree().process_frame

	var booth := desktop.get_node("%BoothView")
	var terminal := desktop.get_node("%TerminalView")
	var desk := desktop.get_node("%DeskView")
	var desk_surface := desk.get_node("%DeskSurface") as Control
	var control_bar := desktop.get_node("%ControlBar")
	var stamp_bar := desk.get_node("%StampBar")

	var btn_alarm := control_bar.get_node("%StampAlarmButton") as Button
	var glass_cover := control_bar.get_node("%AlarmGlassCoverButton") as TextureButton
	var accept_stamp_btn := stamp_bar.get_node("%AcceptStampBtn") as TextureButton

	# Przywołanie TEST-001
	InputRouter.emit_action("NEXT", "TEST5")
	await get_tree().process_frame
	_assert_true(GameManager.current_state == GameManager.ShiftState.INSPECTING, "TEST-001 w stanie INSPECTING.")

	# Weryfikacja szkiełka ALARM: zablokowany przed otwarciem -> aktywny po otwarciu
	_assert_true(not control_bar.call("is_glass_open") and btn_alarm.disabled, "Przycisk ALARM jest zablokowany przy zamkniętym szkiełku.")
	btn_alarm.pressed.emit()
	_assert_true(GameManager.current_state == GameManager.ShiftState.INSPECTING, "Kliknięcie ALARM przy zamkniętym szkiełku nie wyzwala alarmu.")

	glass_cover.pressed.emit()
	_assert_true(control_bar.call("is_glass_open") and not btn_alarm.disabled, "Kliknięcie klapki otwiera szkiełko i odblokowuje przycisk ALARM.")

	# Zamykamy szkiełko z powrotem i testujemy fizyczne podłożenie paszportu pod StampBar
	control_bar.call("set_glass_open", false, false)

	var passport_doc: Control = null
	for child in desk_surface.get_children():
		if child.name.begins_with("Passport"):
			passport_doc = child as Control

	_assert_true(passport_doc != null, "PassportDocument obecny na biurku.")
	stamp_bar.call("set_open", true, false)
	await get_tree().process_frame

	# Bez podłożenia paszportu pod stempel decyzja nie przechodzi
	_assert_true(not stamp_bar.call("is_passport_under_stamp", "ACCEPT"), "Paszport na starcie nie leży pod stemplem ACCEPT.")
	accept_stamp_btn.pressed.emit()
	_assert_true(GameManager.current_state == GameManager.ShiftState.INSPECTING, "Kliknięcie stempla bez podłożonego paszportu nie wysyła decyzji.")

	# Podkładamy paszport pod stempel ACCEPT i stemplujemy (włączamy chwilę opóźnienia, by obejrzeć tusz na paszporcie)
	GameManager.post_decision_delay_sec = 0.5
	var stamp_target_global := accept_stamp_btn.get_global_rect().get_center()
	passport_doc.global_position = stamp_target_global - Vector2(passport_doc.size.x * 0.5, 40.0)
	_assert_true(stamp_bar.call("is_passport_under_stamp", "ACCEPT"), "Po przesunięciu paszportu pod tłok is_passport_under_stamp('ACCEPT') zwraca true.")

	accept_stamp_btn.pressed.emit()
	_assert_true(passport_doc.call("has_ink_stamp") and passport_doc.call("get_last_ink_kind") == "ACCEPT", "Po stemplowaniu na paszporcie pojawia się trwały ślad tuszu ACCEPT.")
	stamp_bar.call("flush_pending_decision")
	await get_tree().process_frame
	_assert_true(GameManager.current_state == GameManager.ShiftState.DECISION_MADE, "Po podbiciu paszportu decyzja trafia do GameManager (DECISION_MADE).")

	# Przejście przez TEST-002 i dotarcie do TEST-003 (pilny komunikat Centrali + pukanie + ALARM ze szkiełkiem)
	GameManager.post_decision_delay_sec = 0.0
	InputRouter.emit_action("NEXT", "TEST5")
	InputRouter.emit_action("REJECT", "TEST5")
	InputRouter.emit_action("NEXT", "TEST5")
	await get_tree().process_frame

	_assert_true(terminal.call("is_hq_alert_visible"), "Przy 3. petencie TerminalView wyświetla pilny komunikat z Centrali.")

	# Test zniecierpliwionego pukania w szybę
	var knock_hits: Array[bool] = []
	booth.connect("traveler_knocked", func() -> void: knock_hits.append(true))
	booth.call("trigger_impatient_knock")
	var dialogue_lbl := booth.get_node("%DialogueRichLabel") as RichTextLabel
	_assert_true(not knock_hits.is_empty() and dialogue_lbl.text.contains("PUK"), "Pukanie w szybę emituje traveler_knocked i dopisuje tekst zniecierpliwienia.")

	# Otwieramy szkiełko i wciskamy ALARM na TEST-003
	glass_cover.pressed.emit()
	btn_alarm.pressed.emit()
	await get_tree().process_frame
	_assert_true(not control_bar.call("is_glass_open"), "Po użyciu ALARM szkiełko zatrzaskuje się z powrotem.")

	# Dokończenie zmiany (TEST-004 i TEST-005) -> weryfikacja rolety
	InputRouter.emit_action("NEXT", "TEST5")
	InputRouter.emit_action("ALARM", "TEST5")
	InputRouter.emit_action("NEXT", "TEST5")
	InputRouter.emit_action("REJECT", "TEST5")
	await get_tree().process_frame

	_assert_true(GameManager.current_state == GameManager.ShiftState.SHIFT_SUMMARY, "Zmiana kończy się stanem SHIFT_SUMMARY.")
	_assert_true(booth.call("is_shutter_closed"), "Po zakończeniu zmiany zjeżdża stalowa roleta na okienku.")

	desktop.queue_free()
	await get_tree().process_frame

	# 4. Izolacja trybu HARDWARE_FESTYN (brak wirtualnego StampBar i brak szkiełka na ekranie)
	var vm := VIEW_MANAGER_SCENE.instantiate()
	vm.set("auto_initialize", false)
	add_child(vm)
	vm.call("load_config")
	vm.set("_printer_mock_mode", true)
	vm.call("initialize_mode", "HARDWARE_FESTYN", true)
	await get_tree().process_frame

	var hw_booth_root: Control = vm.call("get_hardware_booth_root")
	_assert_true(hw_booth_root.find_child("StampBar", true, false) == null, "W HARDWARE_FESTYN brak wirtualnej listwy StampBar.")
	_assert_true(hw_booth_root.find_child("ControlBar", true, false) == null, "W HARDWARE_FESTYN brak wirtualnego ControlBar i szkiełka ALARM.")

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
