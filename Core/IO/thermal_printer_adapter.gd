class_name ThermalPrinterAdapter
extends DocumentAdapter
## Adapter trybu HARDWARE_FESTYN: serializuje paszport i podsumowanie zmiany do JSON
## i wysyła asynchronicznie przez HTTPRequest do lokalnego mostka drukarki 80mm.
## Zawiera tryb mock oraz bezpieczny fallback przy braku połączenia z mostkiem.

signal print_payload_prepared(doc_type: String, payload: Dictionary)

@export var endpoint_url: String = "http://127.0.0.1:5050/print"
@export var mock_mode: bool = true
@export var fallback_to_mock_on_error: bool = true
@export var request_timeout_sec: float = 3.0

var _http_request: HTTPRequest = null
var _pending_doc_type: String = ""
var _pending_payload: Dictionary = {}
var _pending_queue: Array[Dictionary] = []
var _is_sending: bool = false


func _ready() -> void:
	_http_request = HTTPRequest.new()
	_http_request.name = "PrinterHttpRequest"
	_http_request.timeout = request_timeout_sec
	add_child(_http_request)
	_http_request.request_completed.connect(_on_request_completed)


func get_adapter_name() -> String:
	return "THERMAL_PRINTER_MOCK" if mock_mode else "THERMAL_PRINTER_HTTP"


func configure(p_endpoint_url: String, p_mock_mode: bool, p_fallback: bool = true) -> void:
	endpoint_url = p_endpoint_url
	mock_mode = p_mock_mode
	fallback_to_mock_on_error = p_fallback


func dispatch_traveler_documents(traveler: TravelerData) -> void:
	if traveler == null or traveler.passport == null:
		dispatch_failed.emit("PASSPORT_THERMAL", "Brak danych paszportu do wydruku.")
		return

	var payload := build_passport_payload(traveler)
	_send_or_mock("PASSPORT", payload)


func clear_traveler_documents() -> void:
	## Na drukarce fizycznej wydrukowany paragon zostaje u gracza (brak czyszczenia ekranu).
	pass


func dispatch_shift_summary(summary: ShiftSummary) -> void:
	if summary == null:
		dispatch_failed.emit("SHIFT_SUMMARY_THERMAL", "Brak danych podsumowania zmiany.")
		return

	var payload := build_shift_summary_payload(summary)
	_send_or_mock("SHIFT_SUMMARY", payload)


func build_passport_payload(traveler: TravelerData) -> Dictionary:
	return {
		"doc_type": "PASSPORT",
		"case_id": traveler.case_id,
		"spoken_purpose": traveler.spoken_purpose,
		"baggage_tag_id": traveler.luggage.baggage_tag_id if traveler.luggage != null else "",
		"passport": traveler.passport.to_dict(),
	}


func build_shift_summary_payload(summary: ShiftSummary) -> Dictionary:
	return {
		"doc_type": "SHIFT_SUMMARY",
		"summary": summary.to_dict(),
	}


func _send_or_mock(doc_type: String, payload: Dictionary) -> void:
	print_payload_prepared.emit(doc_type, payload)

	if mock_mode:
		document_dispatched.emit(
			"%s_MOCK" % doc_type,
			"Symulacja wydruku 80mm (%s)" % _describe_payload(doc_type, payload)
		)
		return

	if _http_request == null:
		dispatch_failed.emit(doc_type, "Brak węzła HTTPRequest w ThermalPrinterAdapter.")
		return

	if _is_sending:
		_pending_queue.append({"doc_type": doc_type, "payload": payload})
		return

	_dispatch_http(doc_type, payload)


func _dispatch_http(doc_type: String, payload: Dictionary) -> void:
	_is_sending = true
	_pending_doc_type = doc_type
	_pending_payload = payload

	var json_body := JSON.stringify(payload)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := _http_request.request(endpoint_url, headers, HTTPClient.METHOD_POST, json_body)
	if err != OK:
		_is_sending = false
		_handle_http_failure(doc_type, payload, "Błąd inicjalizacji HTTPRequest (kod %d)." % err)
		_process_next_queued()


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_is_sending = false
	var doc_type := _pending_doc_type
	var payload := _pending_payload
	_pending_doc_type = ""
	_pending_payload = {}

	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		document_dispatched.emit(
			"%s_HTTP" % doc_type,
			"Wysłano na drukarkę (%s, HTTP %d)" % [_describe_payload(doc_type, payload), response_code]
		)
	else:
		var body_text := body.get_string_from_utf8()
		var reason := "Błąd mostka drukarki (result=%d, status=%d) %s" % [result, response_code, body_text]
		_handle_http_failure(doc_type, payload, reason.strip_edges())

	_process_next_queued()


func _handle_http_failure(doc_type: String, payload: Dictionary, reason: String) -> void:
	dispatch_failed.emit(doc_type, reason)
	if fallback_to_mock_on_error:
		document_dispatched.emit(
			"%s_MOCK_FALLBACK" % doc_type,
			"Fallback MOCK (%s) — powód: %s" % [_describe_payload(doc_type, payload), reason]
		)


func _process_next_queued() -> void:
	if _pending_queue.is_empty():
		return
	var next_item: Dictionary = _pending_queue.pop_front()
	_dispatch_http(String(next_item["doc_type"]), next_item["payload"])


func _describe_payload(doc_type: String, payload: Dictionary) -> String:
	if doc_type == "PASSPORT":
		var p: Dictionary = payload.get("passport", {})
		return "%s / %s" % [String(p.get("full_name", "?")), String(p.get("document_number", "?"))]
	var s: Dictionary = payload.get("summary", {})
	return "Zmiana %s, ocena %s" % [String(s.get("shift_id", "?")), String(s.get("grade", "?"))]
