extends PanelContainer
## Wirtualne biurko celnika (tryb DESKTOP_KBM).
## Rejestruje powierzchnię w VirtualDeskAdapter oraz zarządza dodatkową deklaracją celną.

const PASSPORT_SCENE: PackedScene = preload("res://UI/Desk/passport_document.tscn")
const DECLARATION_SCENE: PackedScene = preload("res://UI/Desk/declaration_document.tscn")

@onready var _desk_surface: Control = %DeskSurface
@onready var _hint_label: Label = %DeskHintLabel

var _declaration_node: Control = null


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var adapter := DocumentDispatcher.get_virtual_adapter()
	adapter.register_desk_surface(_desk_surface, PASSPORT_SCENE)
	adapter.virtual_passport_spawned.connect(_on_virtual_passport_spawned)
	adapter.virtual_desk_cleared.connect(_on_virtual_desk_cleared)


func _exit_tree() -> void:
	if DocumentDispatcher != null and DocumentDispatcher.get_virtual_adapter() != null:
		var adapter := DocumentDispatcher.get_virtual_adapter()
		if adapter.virtual_passport_spawned.is_connected(_on_virtual_passport_spawned):
			adapter.virtual_passport_spawned.disconnect(_on_virtual_passport_spawned)
		if adapter.virtual_desk_cleared.is_connected(_on_virtual_desk_cleared):
			adapter.virtual_desk_cleared.disconnect(_on_virtual_desk_cleared)
		adapter.unregister_desk_surface()


func _on_virtual_passport_spawned(traveler: TravelerData, spawned_node: Control) -> void:
	_hint_label.visible = false
	if spawned_node != null:
		spawned_node.position = Vector2(12.0, 10.0)

	_clear_declaration_node()
	if traveler != null and traveler.luggage != null:
		var decl := DECLARATION_SCENE.instantiate()
		if decl is Control:
			_declaration_node = decl
			if _declaration_node.has_method("setup_declaration"):
				_declaration_node.call("setup_declaration", traveler)
			_desk_surface.add_child(_declaration_node)
			var decl_x := maxf(16.0, _desk_surface.size.x - _declaration_node.custom_minimum_size.x - 16.0)
			_declaration_node.position = Vector2(minf(414.0, decl_x), 14.0)


func _on_virtual_desk_cleared() -> void:
	_clear_declaration_node()
	_hint_label.visible = true


func _clear_declaration_node() -> void:
	if _declaration_node != null and is_instance_valid(_declaration_node):
		if _declaration_node.get_parent() != null:
			_declaration_node.get_parent().remove_child(_declaration_node)
		_declaration_node.queue_free()
	_declaration_node = null
