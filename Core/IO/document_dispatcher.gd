extends Node
## Warstwa Abstrakcji Wyjścia Dokumentów (Autoload: DocumentDispatcher).
## Zarządza aktywną strategią (VirtualDeskAdapter lub ThermalPrinterAdapter)
## i przekazuje dokumenty podróżnych oraz podsumowania zmian bez wiedzy o UI/sprzęcie.

signal adapter_changed(adapter_name: String)
signal document_dispatched(kind: String, payload_summary: String)
signal dispatch_failed(kind: String, reason: String)

var _virtual_adapter: VirtualDeskAdapter = null
var _thermal_adapter: ThermalPrinterAdapter = null
var _active_adapter: DocumentAdapter = null


func _ready() -> void:
	_virtual_adapter = VirtualDeskAdapter.new()
	_virtual_adapter.name = "VirtualDeskAdapter"
	add_child(_virtual_adapter)
	_connect_adapter_signals(_virtual_adapter)

	_thermal_adapter = ThermalPrinterAdapter.new()
	_thermal_adapter.name = "ThermalPrinterAdapter"
	add_child(_thermal_adapter)
	_connect_adapter_signals(_thermal_adapter)

	use_virtual_desk()


func use_virtual_desk() -> VirtualDeskAdapter:
	_active_adapter = _virtual_adapter
	adapter_changed.emit(_active_adapter.get_adapter_name())
	return _virtual_adapter


func use_thermal_printer(
	endpoint_url: String = "http://127.0.0.1:5050/print",
	mock_mode: bool = true,
	fallback_to_mock_on_error: bool = true
) -> ThermalPrinterAdapter:
	_thermal_adapter.configure(endpoint_url, mock_mode, fallback_to_mock_on_error)
	_active_adapter = _thermal_adapter
	adapter_changed.emit(_active_adapter.get_adapter_name())
	return _thermal_adapter


func get_active_adapter() -> DocumentAdapter:
	return _active_adapter


func get_active_adapter_name() -> String:
	return _active_adapter.get_adapter_name() if _active_adapter != null else "NONE"


func get_virtual_adapter() -> VirtualDeskAdapter:
	return _virtual_adapter


func get_thermal_adapter() -> ThermalPrinterAdapter:
	return _thermal_adapter


func dispatch_traveler_documents(traveler: TravelerData) -> void:
	if _active_adapter == null:
		dispatch_failed.emit("PASSPORT", "Brak aktywnego adaptera dokumentów.")
		return
	_active_adapter.dispatch_traveler_documents(traveler)


func clear_traveler_documents() -> void:
	if _active_adapter != null:
		_active_adapter.clear_traveler_documents()


func dispatch_shift_summary(summary: ShiftSummary) -> void:
	if _active_adapter == null:
		dispatch_failed.emit("SHIFT_SUMMARY", "Brak aktywnego adaptera dokumentów.")
		return
	_active_adapter.dispatch_shift_summary(summary)


func _connect_adapter_signals(adapter: DocumentAdapter) -> void:
	adapter.document_dispatched.connect(_on_adapter_document_dispatched.bind(adapter))
	adapter.dispatch_failed.connect(_on_adapter_dispatch_failed.bind(adapter))


func _on_adapter_document_dispatched(kind: String, payload_summary: String, source: DocumentAdapter) -> void:
	if source == _active_adapter:
		document_dispatched.emit(kind, payload_summary)


func _on_adapter_dispatch_failed(kind: String, reason: String, source: DocumentAdapter) -> void:
	if source == _active_adapter:
		dispatch_failed.emit(kind, reason)
