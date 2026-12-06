extends PanelContainer
## Wirtualne biurko celnika (tryb DESKTOP_KBM) z wysuwaną listwą pieczątek StampBar.

signal stamp_impacted(kind: String)

const PASSPORT_SCENE: PackedScene = preload("res://UI/Desk/passport_document.tscn")
const DECLARATION_SCENE: PackedScene = preload("res://UI/Desk/declaration_document.tscn")
const BRIBE_ENVELOPE_SCENE: PackedScene = preload("res://UI/Desk/bribe_envelope.tscn")

@onready var _desk_surface: Control = %DeskSurface
@onready var _hint_label: Label = %DeskHintLabel
@onready var _stamp_bar: Control = %StampBar

var _declaration_node: Control = null
var _bribe_node: Control = null


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var adapter := DocumentDispatcher.get_virtual_adapter()
	adapter.register_desk_surface(_desk_surface, PASSPORT_SCENE)
	adapter.virtual_passport_spawned.connect(_on_virtual_passport_spawned)
	adapter.virtual_desk_cleared.connect(_on_virtual_desk_cleared)

	GameManager.bribe_offered.connect(_on_bribe_offered)
	GameManager.bribe_accepted.connect(_on_bribe_accepted)

	if _stamp_bar != null and _stamp_bar.has_signal("stamp_impacted"):
		_stamp_bar.connect("stamp_impacted", func(kind: String) -> void: stamp_impacted.emit(kind))


func _exit_tree() -> void:
	if GameManager != null:
		if GameManager.bribe_offered.is_connected(_on_bribe_offered):
			GameManager.bribe_offered.disconnect(_on_bribe_offered)
		if GameManager.bribe_accepted.is_connected(_on_bribe_accepted):
			GameManager.bribe_accepted.disconnect(_on_bribe_accepted)
	if DocumentDispatcher != null and DocumentDispatcher.get_virtual_adapter() != null:
		var adapter := DocumentDispatcher.get_virtual_adapter()
		if adapter.virtual_passport_spawned.is_connected(_on_virtual_passport_spawned):
			adapter.virtual_passport_spawned.disconnect(_on_virtual_passport_spawned)
		if adapter.virtual_desk_cleared.is_connected(_on_virtual_desk_cleared):
			adapter.virtual_desk_cleared.disconnect(_on_virtual_desk_cleared)
		adapter.unregister_desk_surface()


func get_stamp_bar() -> Control:
	return _stamp_bar


func get_bribe_envelope() -> Control:
	return _bribe_node


func _on_virtual_passport_spawned(traveler: TravelerData, spawned_node: Control) -> void:
	_hint_label.visible = false
	if spawned_node != null:
		spawned_node.position = Vector2(12.0, 10.0)
		if spawned_node is DraggableDocument:
			var drag_doc := spawned_node as DraggableDocument
			drag_doc.drag_moved.connect(_on_passport_drag_moved)
			drag_doc.drag_ended.connect(_on_passport_drag_ended)
		if _stamp_bar != null and _stamp_bar.has_method("set_active_passport"):
			_stamp_bar.call("set_active_passport", spawned_node)

	_clear_declaration_node()
	if traveler != null and traveler.luggage != null:
		var decl := DECLARATION_SCENE.instantiate()
		if decl is Control:
			_declaration_node = decl
			if _declaration_node.has_method("setup_declaration"):
				_declaration_node.call("setup_declaration", traveler)
			_desk_surface.add_child(_declaration_node)
			var decl_x := maxf(16.0, _desk_surface.size.x - _declaration_node.custom_minimum_size.x - 36.0)
			_declaration_node.position = Vector2(minf(414.0, decl_x), 14.0)

	if _stamp_bar != null:
		_stamp_bar.move_to_front()


func _on_virtual_desk_cleared() -> void:
	_clear_declaration_node()
	_clear_bribe_node()
	if _stamp_bar != null and _stamp_bar.has_method("set_active_passport"):
		_stamp_bar.call("set_active_passport", null)
	_hint_label.visible = true


func _on_bribe_offered(_traveler: TravelerData, amount_pln: int, _whisper: String) -> void:
	_clear_bribe_node()
	var env := BRIBE_ENVELOPE_SCENE.instantiate()
	if env is Control:
		_bribe_node = env
		if _bribe_node.has_method("setup_bribe"):
			_bribe_node.call("setup_bribe", amount_pln)
		_desk_surface.add_child(_bribe_node)
		var target_x := maxf(24.0, _desk_surface.size.x - _bribe_node.custom_minimum_size.x - 28.0)
		var target_y := maxf(40.0, _desk_surface.size.y - _bribe_node.custom_minimum_size.y - 10.0)
		if _bribe_node is DraggableDocument:
			var drag_env := _bribe_node as DraggableDocument
			drag_env.drag_moved.connect(_on_bribe_drag_moved)
		if AudioManager != null:
			AudioManager.play_paper_grab()
		if DisplayServer.get_name() != "headless":
			_bribe_node.position = Vector2(target_x, _desk_surface.size.y + 10.0)
			var tw := create_tween()
			tw.tween_property(_bribe_node, "position:y", target_y, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			_bribe_node.position = Vector2(target_x, target_y)
		if _stamp_bar != null:
			_stamp_bar.move_to_front()


func _on_bribe_accepted(_traveler: TravelerData, _amount: int, _total_dirty: int) -> void:
	_clear_bribe_node()


func _on_bribe_drag_moved(doc: DraggableDocument) -> void:
	if doc.position.y + doc.size.y >= _desk_surface.size.y - 6.0:
		if AudioManager != null:
			AudioManager.play_cash_pocket()
		InputRouter.emit_action("ACCEPT_BRIBE", "BRIBE_DRAG_OFF")


func _on_passport_drag_moved(doc: DraggableDocument) -> void:
	if _stamp_bar == null:
		return
	if doc.position.x + doc.size.x >= _desk_surface.size.x - 190.0:
		if _stamp_bar.has_method("set_open"):
			_stamp_bar.call("set_open", true, true)
	if _stamp_bar.has_method("is_waiting_return") and _stamp_bar.call("is_waiting_return"):
		if doc.position.x <= 24.0:
			_stamp_bar.call("flush_pending_decision")


func _on_passport_drag_ended(doc: DraggableDocument) -> void:
	if _stamp_bar != null and _stamp_bar.has_method("is_waiting_return") and _stamp_bar.call("is_waiting_return"):
		if doc.position.x <= 32.0:
			_stamp_bar.call("flush_pending_decision")


func _clear_declaration_node() -> void:
	if _declaration_node != null and is_instance_valid(_declaration_node):
		if _declaration_node.get_parent() != null:
			_declaration_node.get_parent().remove_child(_declaration_node)
		_declaration_node.queue_free()
	_declaration_node = null


func _clear_bribe_node() -> void:
	if _bribe_node != null and is_instance_valid(_bribe_node):
		if _bribe_node.get_parent() != null:
			_bribe_node.get_parent().remove_child(_bribe_node)
		_bribe_node.queue_free()
	_bribe_node = null
