class_name DocumentAdapter
extends Node
## Bazowy interfejs strategii wyjścia dokumentów (wirtualne biurko lub drukarka termiczna).

signal document_dispatched(kind: String, payload_summary: String)
signal dispatch_failed(kind: String, reason: String)


func get_adapter_name() -> String:
	return "BASE_ADAPTER"


func dispatch_traveler_documents(_traveler: TravelerData) -> void:
	push_warning("DocumentAdapter.dispatch_traveler_documents() nie zostało nadpisane.")


func clear_traveler_documents() -> void:
	pass


func dispatch_shift_summary(_summary: ShiftSummary) -> void:
	push_warning("DocumentAdapter.dispatch_shift_summary() nie zostało nadpisane.")
