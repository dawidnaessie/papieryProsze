class_name VirtualDeskAdapter
extends DocumentAdapter
## Adapter trybu DESKTOP_KBM: zarządza dokumentami na wirtualnym biurku gracza.
## Jeśli przypisano kontener UI (register_desk_surface) oraz opcjonalną fabrykę/scenę dokumentu,
## spawnuje interaktywne węzły Control; w przeciwnym razie emituje czyste sygnały dla widoku.

signal virtual_passport_spawned(traveler: TravelerData, spawned_node: Control)
signal virtual_desk_cleared()
signal virtual_summary_ready(summary: ShiftSummary)

var _desk_container: Control = null
var _passport_scene: PackedScene = null
var _spawned_nodes: Array[Node] = []


func get_adapter_name() -> String:
	return "VIRTUAL_DESK"


func register_desk_surface(container: Control, passport_scene: PackedScene = null) -> void:
	_desk_container = container
	_passport_scene = passport_scene


func unregister_desk_surface() -> void:
	clear_traveler_documents()
	_desk_container = null
	_passport_scene = null


func dispatch_traveler_documents(traveler: TravelerData) -> void:
	clear_traveler_documents()
	if traveler == null or traveler.passport == null:
		dispatch_failed.emit("PASSPORT_VIRTUAL", "Brak danych podróżnego lub paszportu.")
		return

	var spawned_control: Control = null
	if _desk_container != null and is_instance_valid(_desk_container):
		if _passport_scene != null:
			var instance := _passport_scene.instantiate()
			if instance is Control:
				spawned_control = instance
				if spawned_control.has_method("setup_passport"):
					spawned_control.call("setup_passport", traveler.passport, traveler)
				_desk_container.add_child(spawned_control)
				_spawned_nodes.append(spawned_control)
		else:
			spawned_control = _create_fallback_card(traveler)
			_desk_container.add_child(spawned_control)
			_spawned_nodes.append(spawned_control)

	virtual_passport_spawned.emit(traveler, spawned_control)
	document_dispatched.emit(
		"PASSPORT_VIRTUAL",
		"%s (%s) [%s]" % [
			traveler.passport.full_name,
			traveler.passport.document_number,
			traveler.case_id,
		]
	)


func clear_traveler_documents() -> void:
	for node in _spawned_nodes:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	_spawned_nodes.clear()
	virtual_desk_cleared.emit()


func dispatch_shift_summary(summary: ShiftSummary) -> void:
	if summary == null:
		dispatch_failed.emit("SHIFT_SUMMARY_VIRTUAL", "Puste podsumowanie zmiany.")
		return
	virtual_summary_ready.emit(summary)
	document_dispatched.emit(
		"SHIFT_SUMMARY_VIRTUAL",
		"Zmiana %s: %d/%d poprawnych, ocena=%s" % [
			summary.shift_id,
			summary.correct_decisions,
			summary.total_travelers,
			summary.grade,
		]
	)


func _create_fallback_card(traveler: TravelerData) -> Control:
	var panel := PanelContainer.new()
	panel.name = "PassportCard_%s" % traveler.case_id
	panel.custom_minimum_size = Vector2(260, 140)
	var label := Label.new()
	label.text = "PASZPORT %s\n%s\nWażny do: %s" % [
		traveler.passport.document_number,
		traveler.passport.full_name,
		traveler.passport.expiry_date,
	]
	panel.add_child(label)
	return panel
