extends Control
## Wysuwana listwa z dwoma fizycznymi stemplami (WJAZD / ODMOWA) przy prawej krawędzi biurka.
## Aktywna wyłącznie w trybie DESKTOP_KBM.

signal stamp_impacted(kind: String)

const BAR_WIDTH: float = 246.0
const BAR_HEIGHT: float = 138.0
const HANDLE_PEEK: float = 28.0

@onready var _bar_bg: TextureRect = %StampBarBg
@onready var _toggle_handle: Button = %StampToggleHandle
@onready var _hint_label: Label = %StampHintLabel
@onready var _accept_btn: TextureButton = %AcceptStampBtn
@onready var _reject_btn: TextureButton = %RejectStampBtn

var _is_open: bool = false
var _slide_tween: Tween = null
var _active_passport: Control = null
var _pending_kind: String = ""
var _submit_timer: float = -1.0
var _stamped_this_case: bool = false


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10

	_bar_bg.texture = PixelArtGenerator.get_stamp_bar_texture(128, 72)
	_bar_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_accept_btn.texture_normal = PixelArtGenerator.get_stamp_head_texture("ACCEPT", false)
	_accept_btn.texture_pressed = PixelArtGenerator.get_stamp_head_texture("ACCEPT", true)
	_accept_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_reject_btn.texture_normal = PixelArtGenerator.get_stamp_head_texture("REJECT", false)
	_reject_btn.texture_pressed = PixelArtGenerator.get_stamp_head_texture("REJECT", true)
	_reject_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_toggle_handle.focus_mode = Control.FOCUS_NONE
	_accept_btn.focus_mode = Control.FOCUS_NONE
	_reject_btn.focus_mode = Control.FOCUS_NONE

	_toggle_handle.pressed.connect(toggle_open)
	_accept_btn.pressed.connect(func() -> void: _on_stamp_pressed("ACCEPT"))
	_reject_btn.pressed.connect(func() -> void: _on_stamp_pressed("REJECT"))

	GameManager.decision_evaluated.connect(_on_decision_evaluated)
	GameManager.traveler_arrived.connect(_on_traveler_arrived)

	var parent_ctrl := get_parent() as Control
	if parent_ctrl != null:
		parent_ctrl.resized.connect(func() -> void: _snap_position())

	call_deferred("_snap_position")


func _process(delta: float) -> void:
	if _submit_timer > 0.0:
		_submit_timer -= delta
		if _submit_timer <= 0.0:
			_submit_timer = -1.0
			flush_pending_decision()


func set_active_passport(passport: Control) -> void:
	_active_passport = passport
	_pending_kind = ""
	_submit_timer = -1.0
	_stamped_this_case = false
	_hint_label.text = "STEMPLE [A/R]"


func is_open() -> bool:
	return _is_open


func is_waiting_return() -> bool:
	return not _pending_kind.is_empty()


func toggle_open() -> void:
	set_open(not _is_open, true)


func set_open(open_state: bool, animate: bool = true) -> void:
	if _is_open == open_state and animate:
		return
	_is_open = open_state
	_toggle_handle.text = ">" if _is_open else "<"
	var target_x := _compute_target_x(_is_open)

	if _slide_tween != null and is_instance_valid(_slide_tween):
		_slide_tween.kill()

	if animate and is_inside_tree() and DisplayServer.get_name() != "headless":
		_slide_tween = create_tween()
		_slide_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_slide_tween.tween_property(self, "position:x", target_x, 0.18)
	else:
		position.x = target_x


func is_passport_under_stamp(kind: String) -> bool:
	if _active_passport == null or not is_instance_valid(_active_passport):
		return false
	var btn := _accept_btn if kind == "ACCEPT" else _reject_btn
	var stamp_zone := btn.get_global_rect().grow_individual(8.0, 4.0, 8.0, 42.0)
	return _active_passport.get_global_rect().intersects(stamp_zone)


func trigger_stamp_visual_only(kind: String) -> void:
	## Używane przy skrótach klawiszowych [A]/[R] — otwiera listwę, przybija tusz i odtwarza dźwięk.
	if _stamped_this_case:
		return
	_stamped_this_case = true
	set_open(true, false)
	var btn := _accept_btn if kind == "ACCEPT" else _reject_btn
	_animate_plunger(btn)
	if AudioManager != null:
		AudioManager.play_stamp_hit()
	if _active_passport != null and is_instance_valid(_active_passport) and _active_passport.has_method("apply_ink_stamp"):
		_active_passport.call("apply_ink_stamp", kind, Vector2(-1.0, -1.0))
	stamp_impacted.emit(kind)


func flush_pending_decision() -> void:
	if _pending_kind.is_empty():
		return
	var kind := _pending_kind
	_pending_kind = ""
	_submit_timer = -1.0
	if GameManager.current_state == GameManager.ShiftState.INSPECTING:
		InputRouter.emit_action(kind, "STAMP_BAR")


func _on_stamp_pressed(kind: String) -> void:
	if GameManager.current_state != GameManager.ShiftState.INSPECTING:
		return
	if not _pending_kind.is_empty():
		flush_pending_decision()
		return
	if not _is_open:
		set_open(true, true)
		return
	if not is_passport_under_stamp(kind):
		_hint_label.text = "PODŁÓŻ PASZPORT!"
		if AudioManager != null:
			AudioManager.play_paper_drop()
		return

	_stamped_this_case = true
	var btn := _accept_btn if kind == "ACCEPT" else _reject_btn
	_animate_plunger(btn)
	if AudioManager != null:
		AudioManager.play_stamp_hit()

	var stamp_world := btn.get_global_rect().get_center() + Vector2(0.0, 22.0)
	var local_pt := _active_passport.get_global_transform().affine_inverse() * stamp_world
	if _active_passport.has_method("apply_ink_stamp"):
		_active_passport.call("apply_ink_stamp", kind, local_pt)

	_hint_label.text = "ZATWIERDZONO!" if kind == "ACCEPT" else "ODRZUCONO!"
	stamp_impacted.emit(kind)

	_pending_kind = kind
	_submit_timer = 0.55 if DisplayServer.get_name() != "headless" else 0.0
	if _submit_timer <= 0.0:
		flush_pending_decision()


func _animate_plunger(btn: TextureButton) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var base_y := 24.0
	var tw := create_tween()
	tw.tween_property(btn, "position:y", base_y + 14.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(btn, "position:y", base_y, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_traveler_arrived(_data: TravelerData) -> void:
	_pending_kind = ""
	_submit_timer = -1.0
	_stamped_this_case = false
	_hint_label.text = "STEMPLE [A/R]"
	set_open(false, true)


func _on_decision_evaluated(_ok: bool, _reason: String, decision: GameManager.PlayerDecision, _data: TravelerData) -> void:
	if decision == GameManager.PlayerDecision.ACCEPT:
		trigger_stamp_visual_only("ACCEPT")
	elif decision == GameManager.PlayerDecision.REJECT:
		trigger_stamp_visual_only("REJECT")
	_pending_kind = ""
	_submit_timer = -1.0


func _compute_target_x(open_state: bool) -> float:
	var parent_ctrl := get_parent() as Control
	var parent_w := parent_ctrl.size.x if parent_ctrl != null else 715.0
	return parent_w - (BAR_WIDTH if open_state else HANDLE_PEEK)


func _snap_position() -> void:
	position = Vector2(_compute_target_x(_is_open), 6.0)
	size = Vector2(BAR_WIDTH, BAR_HEIGHT)
