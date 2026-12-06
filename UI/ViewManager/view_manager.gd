extends Control
## Warstwa Prezentacji (ViewManager).
## Wczytuje config.cfg i uruchamia jeden z dwóch równoważnych trybów pracy:
## - DESKTOP_KBM: jeden zintegrowany ekran z biurkiem i pieczątkami.
## - HARDWARE_FESTYN: 2 monitory (Okienko na Monitorze 1, Terminal w osobnym oknie
##   na Monitorze 2), ukryte przyciski ekranowe i wydruk dokumentów na drukarce 80mm.

const DESKTOP_MAIN_SCENE: PackedScene = preload("res://UI/desktop_main.tscn")
const BOOTH_VIEW_SCENE: PackedScene = preload("res://UI/Booth/booth_view.tscn")
const TERMINAL_VIEW_SCENE: PackedScene = preload("res://UI/Terminal/terminal_view.tscn")
const SUMMARY_OVERLAY_SCENE: PackedScene = preload("res://UI/Shared/shift_summary_overlay.tscn")

const MODE_DESKTOP: String = "DESKTOP_KBM"
const MODE_HARDWARE: String = "HARDWARE_FESTYN"

@export var auto_initialize: bool = true

var _active_mode: String = MODE_DESKTOP
var _shift_type: String = "TEST_5"
var _shift_duration_sec: float = 240.0
var _booth_screen_index: int = 0
var _terminal_screen_index: int = 1
var _fullscreen_on_hardware: bool = true
var _udp_enabled: bool = true
var _udp_port: int = 5055
var _printer_endpoint: String = "http://127.0.0.1:5050/print"
var _printer_mock_mode: bool = false
var _printer_fallback_to_mock: bool = true

var _active_desktop_root: Control = null
var _hardware_booth_root: Control = null
var _terminal_window: Window = null


func _ready() -> void:
	if auto_initialize:
		load_config()
		_apply_cmdline_overrides()
		initialize_mode(_active_mode)


func _exit_tree() -> void:
	_teardown_views()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			match key_event.keycode:
				KEY_F1:
					_start_configured_shift("TEST_5")
					get_viewport().set_input_as_handled()
				KEY_F2:
					_start_configured_shift("FESTYN_6")
					get_viewport().set_input_as_handled()


func load_config() -> void:
	var cfg := ConfigFile.new()
	var path := "user://config.cfg" if FileAccess.file_exists("user://config.cfg") else "res://config.cfg"
	var err := cfg.load(path)
	if err != OK:
		push_warning("ViewManager: nie wczytano %s (kod %d), używam ustawień domyślnych." % [path, err])
		return

	_active_mode = String(cfg.get_value("general", "mode", MODE_DESKTOP)).strip_edges().to_upper()
	_shift_type = String(cfg.get_value("general", "shift_type", "TEST_5")).strip_edges().to_upper()
	_shift_duration_sec = float(cfg.get_value("general", "shift_duration_sec", 240.0))

	_booth_screen_index = int(cfg.get_value("display", "booth_screen_index", 0))
	_terminal_screen_index = int(cfg.get_value("display", "terminal_screen_index", 1))
	_fullscreen_on_hardware = bool(cfg.get_value("display", "fullscreen_on_hardware", true))

	_udp_enabled = bool(cfg.get_value("hardware", "udp_enabled", true))
	_udp_port = int(cfg.get_value("hardware", "udp_port", 5055))
	_printer_endpoint = String(cfg.get_value("hardware", "printer_endpoint", "http://127.0.0.1:5050/print"))
	_printer_mock_mode = bool(cfg.get_value("hardware", "printer_mock_mode", false))
	_printer_fallback_to_mock = bool(cfg.get_value("hardware", "printer_fallback_to_mock", true))


func initialize_mode(mode_name: String, start_shift_now: bool = true) -> void:
	_teardown_views()

	_active_mode = MODE_HARDWARE if mode_name.strip_edges().to_upper() == MODE_HARDWARE else MODE_DESKTOP

	if _active_mode == MODE_HARDWARE:
		_setup_hardware_festyn_mode()
	else:
		_setup_desktop_kbm_mode()

	if start_shift_now:
		_start_configured_shift(_shift_type)


func get_active_mode() -> String:
	return _active_mode


func is_hardware_mode() -> bool:
	return _active_mode == MODE_HARDWARE


func get_terminal_window() -> Window:
	return _terminal_window


func get_desktop_root() -> Control:
	return _active_desktop_root


func get_hardware_booth_root() -> Control:
	return _hardware_booth_root


func _setup_desktop_kbm_mode() -> void:
	InputRouter.disable_udp_listener()
	DocumentDispatcher.use_virtual_desk()

	var desktop := DESKTOP_MAIN_SCENE.instantiate() as Control
	desktop.set("auto_start_shift", false)
	add_child(desktop)
	_active_desktop_root = desktop


func _setup_hardware_festyn_mode() -> void:
	DocumentDispatcher.use_thermal_printer(_printer_endpoint, _printer_mock_mode, _printer_fallback_to_mock)
	if _udp_enabled:
		InputRouter.enable_udp_listener(_udp_port)

	var is_headless := DisplayServer.get_name() == "headless"
	var screen_count := DisplayServer.get_screen_count()
	var main_win := get_window()
	if not is_headless and main_win != null and screen_count > 0:
		var clamped_booth := clampi(_booth_screen_index, 0, screen_count - 1)
		main_win.current_screen = clamped_booth
		if _fullscreen_on_hardware:
			main_win.mode = Window.MODE_FULLSCREEN

	# Monitor 1: Okienko odpraw + raport końcowy (bez wirtualnego biurka i przycisków ekranowych)
	var booth_container := Control.new()
	booth_container.name = "HardwareMonitor1"
	booth_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(booth_container)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.06, 0.08, 1.0)
	booth_container.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	booth_container.add_child(margin)

	var booth := BOOTH_VIEW_SCENE.instantiate() as Control
	if booth.has_method("set_hardware_mode"):
		booth.call("set_hardware_mode", true)
	margin.add_child(booth)

	var hw_shaker := ScreenShaker.new()
	hw_shaker.name = "HardwareBoothShaker"
	hw_shaker.target_control = booth_container
	booth_container.add_child(hw_shaker)
	if booth.has_signal("traveler_knocked"):
		booth.connect("traveler_knocked", func() -> void:
			if is_instance_valid(hw_shaker):
				hw_shaker.shake(3.5, 0.18)
		)
	var hw_alarm_cb := func(_ok: bool, _r: String, decision: GameManager.PlayerDecision, _d: TravelerData) -> void:
		if decision == GameManager.PlayerDecision.DETAIN and is_instance_valid(hw_shaker):
			hw_shaker.shake(10.0, 0.45)
	GameManager.decision_evaluated.connect(hw_alarm_cb)
	booth_container.tree_exiting.connect(func() -> void:
		if GameManager != null and GameManager.decision_evaluated.is_connected(hw_alarm_cb):
			GameManager.decision_evaluated.disconnect(hw_alarm_cb)
	)

	var summary_overlay := SUMMARY_OVERLAY_SCENE.instantiate() as Control
	if summary_overlay.has_method("set_hardware_mode"):
		summary_overlay.call("set_hardware_mode", true)
	booth_container.add_child(summary_overlay)
	_hardware_booth_root = booth_container

	# Monitor 2: Osobne okno z Terminalem Kontrolnym
	_terminal_window = Window.new()
	_terminal_window.name = "HardwareMonitor2Terminal"
	_terminal_window.title = "Terminal Kontrolny SG-OS 4.2 (Monitor 2)"
	_terminal_window.transient = false
	_terminal_window.exclusive = false
	_terminal_window.wrap_controls = false

	var term_bg := ColorRect.new()
	term_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	term_bg.color = Color(0.04, 0.07, 0.09, 1.0)
	_terminal_window.add_child(term_bg)

	var term_margin := MarginContainer.new()
	term_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	term_margin.add_theme_constant_override("margin_left", 14)
	term_margin.add_theme_constant_override("margin_top", 14)
	term_margin.add_theme_constant_override("margin_right", 14)
	term_margin.add_theme_constant_override("margin_bottom", 14)
	_terminal_window.add_child(term_margin)

	var terminal := TERMINAL_VIEW_SCENE.instantiate() as Control
	term_margin.add_child(terminal)

	_terminal_window.window_input.connect(_on_terminal_window_input)
	_terminal_window.close_requested.connect(func() -> void:
		if _terminal_window != null:
			_terminal_window.hide()
	)

	add_child(_terminal_window)

	if not is_headless:
		if screen_count > 1:
			var target_screen := clampi(_terminal_screen_index, 0, screen_count - 1)
			_terminal_window.current_screen = target_screen
			if _fullscreen_on_hardware:
				_terminal_window.mode = Window.MODE_FULLSCREEN
			else:
				_terminal_window.size = Vector2i(1280, 800)
		else:
			push_warning("ViewManager: wykryto tylko 1 monitor — otwieram okno Terminala jako osobne okno podglądowe.")
			_terminal_window.size = Vector2i(1024, 720)
			_terminal_window.position = Vector2i(80, 80)
		_terminal_window.show()


func _on_terminal_window_input(event: InputEvent) -> void:
	## Przekierowuje skróty klawiszowe do InputRouter/ViewManager nawet gdy aktywne jest okno Monitora 2.
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if _terminal_window != null and _terminal_window.gui_get_focus_owner() is LineEdit:
		return

	match key_event.keycode:
		KEY_F1:
			_start_configured_shift("TEST_5")
		KEY_F2:
			_start_configured_shift("FESTYN_6")
		KEY_SPACE, KEY_N:
			InputRouter.trigger_next_traveler("MONITOR2_KBD")
		KEY_A, KEY_1, KEY_KP_1:
			InputRouter.trigger_accept("MONITOR2_KBD")
		KEY_R, KEY_2, KEY_KP_2:
			InputRouter.trigger_reject("MONITOR2_KBD")
		KEY_X, KEY_F, KEY_3, KEY_KP_3:
			InputRouter.trigger_alarm("MONITOR2_KBD")
		KEY_E, KEY_I:
			InputRouter.trigger_interrogate("MONITOR2_KBD")


func _start_configured_shift(shift_type: String) -> void:
	var use_test5 := shift_type == "TEST_5"
	var count := 5 if use_test5 else 6
	GameManager.start_shift(use_test5, 1 if use_test5 else 2, -1, _shift_duration_sec, count)


func _apply_cmdline_overrides() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			_active_mode = arg.trim_prefix("--mode=").strip_edges().to_upper()
		elif arg.begins_with("--shift="):
			_shift_type = arg.trim_prefix("--shift=").strip_edges().to_upper()


func _teardown_views() -> void:
	if _active_desktop_root != null and is_instance_valid(_active_desktop_root):
		if _active_desktop_root.get_parent() != null:
			_active_desktop_root.get_parent().remove_child(_active_desktop_root)
		_active_desktop_root.queue_free()
	_active_desktop_root = null

	if _hardware_booth_root != null and is_instance_valid(_hardware_booth_root):
		if _hardware_booth_root.get_parent() != null:
			_hardware_booth_root.get_parent().remove_child(_hardware_booth_root)
		_hardware_booth_root.queue_free()
	_hardware_booth_root = null

	if _terminal_window != null and is_instance_valid(_terminal_window):
		if _terminal_window.get_parent() != null:
			_terminal_window.get_parent().remove_child(_terminal_window)
		_terminal_window.queue_free()
	_terminal_window = null
