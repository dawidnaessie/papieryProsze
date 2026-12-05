class_name DraggableDocument
extends PanelContainer
## Bazowy dokument przeciągany myszką na wirtualnym biurku celnika (tryb DESKTOP_KBM).
## Odtwarza szelest papieru przy chwyceniu i odłożeniu oraz emituje sygnały ruchu.

signal drag_started(doc: DraggableDocument)
signal drag_moved(doc: DraggableDocument)
signal drag_ended(doc: DraggableDocument)

var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_offset = mb.position
				move_to_front()
				if AudioManager != null:
					AudioManager.play_paper_grab()
				drag_started.emit(self)
				accept_event()
			elif _dragging:
				_dragging = false
				if AudioManager != null:
					AudioManager.play_paper_drop()
				drag_ended.emit(self)
				accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		var new_pos := position + (motion.position - _drag_offset)
		var parent_ctrl := get_parent() as Control
		if parent_ctrl != null:
			var max_x := maxf(0.0, parent_ctrl.size.x - size.x)
			var max_y := maxf(0.0, parent_ctrl.size.y - size.y)
			new_pos.x = clampf(new_pos.x, 0.0, max_x)
			new_pos.y = clampf(new_pos.y, 0.0, max_y)
		position = new_pos
		drag_moved.emit(self)
		accept_event()
