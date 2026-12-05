extends Control
## Scena testowa Fazy 4 — weryfikuje ViewManager w trybach DESKTOP_KBM i HARDWARE_FESTYN
## (wczytywanie config.cfg, ukrycie biurka/przycisków, 2 okna oraz adapter drukarki).

const VIEW_MANAGER_SCENE: PackedScene = preload("res://UI/ViewManager/view_manager.tscn")

var _passed: int = 0
var _failed: int = 0
var _lines: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_run_tests()


func _run_tests() -> void:
	_lines.append("=== TEST FAZY 4: ViewManager & HARDWARE_FESTYN ===")

	var orig_call_delay := GameManager.call_delay_sec
	var orig_post_delay := GameManager.post_decision_delay_sec
	GameManager.call_delay_sec = 0.0
	GameManager.post_decision_delay_sec = 0.0

	var vm := VIEW_MANAGER_SCENE.instantiate()
	vm.set("auto_initialize", false)
	add_child(vm)
	vm.call("load_config")

	# 1. Weryfikacja konfiguracji z config.cfg i trybu DESKTOP_KBM
	_assert_true(vm.call("get_active_mode") == "DESKTOP_KBM", "Domyślny tryb z config.cfg to DESKTOP_KBM.")
	vm.call("initialize_mode", "DESKTOP_KBM", true)
	await get_tree().process_frame

	_assert_true(vm.call("get_desktop_root") != null, "Tryb DESKTOP_KBM utworzył DesktopMain.")
	_assert_true(vm.call("get_terminal_window") == null, "Tryb DESKTOP_KBM nie otwiera drugiego okna.")
	_assert_true(DocumentDispatcher.get_active_adapter_name() == "VIRTUAL_DESK", "W DESKTOP_KBM aktywny jest VIRTUAL_DESK.")

	# 2. Przełączenie na HARDWARE_FESTYN (z trybem mock drukarki dla testu offline)
	vm.set("_printer_mock_mode", true)
	vm.call("initialize_mode", "HARDWARE_FESTYN", true)
	await get_tree().process_frame

	var booth_root: Control = vm.call("get_hardware_booth_root")
	var term_win: Window = vm.call("get_terminal_window")

	_assert_true(vm.call("is_hardware_mode") == true, "ViewManager przełączył się na tryb HARDWARE_FESTYN.")
	_assert_true(vm.call("get_desktop_root") == null, "DesktopMain (wirtualne biurko i ControlBar) został usunięty w HARDWARE_FESTYN.")
	_assert_true(booth_root != null, "Monitor 1 posiada HardwareMonitor1 (BoothView + ShiftSummaryOverlay).")
	_assert_true(term_win != null and term_win is Window, "Monitor 2 otworzył osobne okno Window dla Terminala.")
	_assert_true(DocumentDispatcher.get_active_adapter_name() == "THERMAL_PRINTER_MOCK", "Aktywny adapter to ThermalPrinterAdapter.")
	_assert_true(InputRouter.is_udp_listening(), "InputRouter uruchomił nasłuch UDP dla kontrolera sprzętowego.")

	if booth_root != null:
		_assert_true(booth_root.find_child("ControlBar", true, false) == null, "Brak ControlBar na ekranie w HARDWARE_FESTYN.")
		_assert_true(booth_root.find_child("DeskView", true, false) == null, "Brak DeskView na ekranie w HARDWARE_FESTYN.")
		_assert_true(booth_root.find_child("BoothView", true, false) != null, "BoothView jest obecny na Monitorze 1.")

	if term_win != null:
		_assert_true(term_win.find_child("TerminalView", true, false) != null, "TerminalView jest osadzony w oknie Monitora 2.")

	# 3. Przejście całej zmiany w trybie HARDWARE_FESTYN i sprawdzenie generowania paragonów
	var printer_docs: Array[String] = []
	var doc_cb := func(kind: String, _summary: String) -> void:
		printer_docs.append(kind)
	DocumentDispatcher.document_dispatched.connect(doc_cb)

	InputRouter.trigger_next_traveler("FESTYN_HW")
	InputRouter.trigger_accept("FESTYN_HW")
	InputRouter.trigger_next_traveler("FESTYN_HW")
	InputRouter.trigger_reject("FESTYN_HW")
	InputRouter.trigger_next_traveler("FESTYN_HW")
	InputRouter.trigger_alarm("FESTYN_HW")
	InputRouter.trigger_next_traveler("FESTYN_HW")
	InputRouter.trigger_alarm("FESTYN_HW")
	InputRouter.trigger_next_traveler("FESTYN_HW")
	InputRouter.trigger_reject("FESTYN_HW")
	await get_tree().process_frame

	_assert_true(GameManager.current_state == GameManager.ShiftState.SHIFT_SUMMARY, "Zmiana w HARDWARE_FESTYN zakończona stanem SHIFT_SUMMARY.")
	_assert_true(printer_docs.count("PASSPORT_MOCK") == 5, "Wysłano 5 paszportów do druku 80mm.")
	_assert_true(printer_docs.has("SHIFT_SUMMARY_MOCK"), "Wysłano paragon podsumowania zmiany do druku 80mm.")

	# Sprzątanie
	DocumentDispatcher.document_dispatched.disconnect(doc_cb)
	InputRouter.disable_udp_listener()
	vm.queue_free()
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
