extends Node
## Warstwa Abstrakcji Wejścia (Autoload: InputRouter).
## Tłumaczy zdarzenia z UI (DESKTOP_KBM), klawiatury, kontrolera USB HID
## oraz opcjonalnego odbiornika UDP (ESP32/Arduino) na ujednolicone sygnały akcji.

signal req_next_traveler
signal req_accept
signal req_reject
signal req_alarm
signal req_interrogate
signal req_accept_bribe
signal action_triggered(action_name: String, source: String)

@export var keyboard_enabled: bool = true
@export var joypad_enabled: bool = true

var _udp_peer: PacketPeerUDP = null
var _udp_enabled: bool = false
var _udp_port: int = 5055


func _process(_delta: float) -> void:
	if _udp_enabled and _udp_peer != null:
		_poll_udp_packets()


func _input(event: InputEvent) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		return

	if keyboard_enabled and event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if _handle_key_event(key_event):
				get_viewport().set_input_as_handled()
		return

	if joypad_enabled and event is InputEventJoypadButton:
		var pad_event := event as InputEventJoypadButton
		if pad_event.pressed:
			if _handle_joypad_event(pad_event):
				get_viewport().set_input_as_handled()


func emit_action(action_name: String, source: String = "UI") -> void:
	match action_name.strip_edges().to_upper():
		"NEXT", "NEXT_TRAVELER", "CALL":
			trigger_next_traveler(source)
		"ACCEPT", "APPROVE":
			trigger_accept(source)
		"REJECT", "DENY":
			trigger_reject(source)
		"ALARM", "DETAIN":
			trigger_alarm(source)
		"INTERROGATE", "ASK":
			trigger_interrogate(source)
		"ACCEPT_BRIBE", "TAKE_BRIBE":
			trigger_accept_bribe(source)
		_:
			push_warning("InputRouter: nieznana akcja '%s'" % action_name)


func enable_udp_listener(port: int = 5055) -> Error:
	disable_udp_listener()
	_udp_peer = PacketPeerUDP.new()
	var err := _udp_peer.bind(port, "0.0.0.0")
	if err != OK:
		_udp_peer = null
		_udp_enabled = false
		push_warning("InputRouter: nie udało się uruchomić nasłuchu UDP na porcie %d (kod %d)." % [port, err])
		return err
	_udp_port = port
	_udp_enabled = true
	return OK


func disable_udp_listener() -> void:
	if _udp_peer != null:
		_udp_peer.close()
		_udp_peer = null
	_udp_enabled = false


func is_udp_listening() -> bool:
	return _udp_enabled


func get_udp_port() -> int:
	return _udp_port


func trigger_next_traveler(source: String = "UI") -> void:
	action_triggered.emit("NEXT_TRAVELER", source)
	req_next_traveler.emit()


func trigger_accept(source: String = "UI") -> void:
	action_triggered.emit("ACCEPT", source)
	req_accept.emit()


func trigger_reject(source: String = "UI") -> void:
	action_triggered.emit("REJECT", source)
	req_reject.emit()


func trigger_alarm(source: String = "UI") -> void:
	action_triggered.emit("ALARM", source)
	req_alarm.emit()


func trigger_interrogate(source: String = "UI") -> void:
	action_triggered.emit("INTERROGATE", source)
	req_interrogate.emit()


func trigger_accept_bribe(source: String = "UI") -> void:
	action_triggered.emit("ACCEPT_BRIBE", source)
	req_accept_bribe.emit()


func _handle_key_event(key_event: InputEventKey) -> bool:
	if InputMap.has_action("border_next") and key_event.is_action_pressed("border_next"):
		trigger_next_traveler("INPUT_MAP")
		return true
	if InputMap.has_action("border_accept") and key_event.is_action_pressed("border_accept"):
		trigger_accept("INPUT_MAP")
		return true
	if InputMap.has_action("border_reject") and key_event.is_action_pressed("border_reject"):
		trigger_reject("INPUT_MAP")
		return true
	if InputMap.has_action("border_alarm") and key_event.is_action_pressed("border_alarm"):
		trigger_alarm("INPUT_MAP")
		return true
	if InputMap.has_action("border_interrogate") and key_event.is_action_pressed("border_interrogate"):
		trigger_interrogate("INPUT_MAP")
		return true

	match key_event.keycode:
		KEY_SPACE, KEY_N:
			trigger_next_traveler("KEYBOARD")
			return true
		KEY_A, KEY_1, KEY_KP_1:
			trigger_accept("KEYBOARD")
			return true
		KEY_R, KEY_2, KEY_KP_2:
			trigger_reject("KEYBOARD")
			return true
		KEY_X, KEY_F, KEY_3, KEY_KP_3:
			trigger_alarm("KEYBOARD")
			return true
		KEY_E, KEY_I:
			trigger_interrogate("KEYBOARD")
			return true
	return false


func _handle_joypad_event(pad_event: InputEventJoypadButton) -> bool:
	match pad_event.button_index:
		JOY_BUTTON_START, JOY_BUTTON_RIGHT_SHOULDER:
			trigger_next_traveler("USB_HID")
			return true
		JOY_BUTTON_A:
			trigger_accept("USB_HID")
			return true
		JOY_BUTTON_B:
			trigger_reject("USB_HID")
			return true
		JOY_BUTTON_Y:
			trigger_alarm("USB_HID")
			return true
		JOY_BUTTON_X:
			trigger_interrogate("USB_HID")
			return true
	return false


func _poll_udp_packets() -> void:
	while _udp_peer.get_available_packet_count() > 0:
		var raw_bytes := _udp_peer.get_packet()
		var text := raw_bytes.get_string_from_utf8().strip_edges()
		if text.is_empty():
			continue

		var action_cmd := text.to_upper()
		if text.begins_with("{"):
			var parsed: Variant = JSON.parse_string(text)
			if parsed is Dictionary:
				action_cmd = String(parsed.get("action", "")).strip_edges().to_upper()

		match action_cmd:
			"NEXT", "NEXT_TRAVELER", "CALL":
				trigger_next_traveler("UDP:%d" % _udp_port)
			"ACCEPT", "APPROVE":
				trigger_accept("UDP:%d" % _udp_port)
			"REJECT", "DENY":
				trigger_reject("UDP:%d" % _udp_port)
			"ALARM", "DETAIN":
				trigger_alarm("UDP:%d" % _udp_port)
			"INTERROGATE", "ASK":
				trigger_interrogate("UDP:%d" % _udp_port)
			"ACCEPT_BRIBE", "TAKE_BRIBE":
				trigger_accept_bribe("UDP:%d" % _udp_port)
			_:
				push_warning("InputRouter: nieznana komenda UDP '%s'" % text)
