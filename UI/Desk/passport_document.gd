extends DraggableDocument
## Przeciągany paszport w 1280x720 z warstwą trwałych odbić tuszu pieczątek (WJAZD / ODMOWA).

@onready var _card_bg: TextureRect = %PassportCardBg
@onready var _country_header: Label = %PassportCountryLabel
@onready var _doc_number_label: Label = %PassportDocNumLabel
@onready var _portrait: PortraitRenderer = %PassportPortrait
@onready var _full_name_label: Label = %PassportNameLabel
@onready var _dob_sex_label: Label = %PassportDobSexLabel
@onready var _dates_label: Label = %PassportDatesLabel
@onready var _visa_label: Label = %PassportVisaLabel
@onready var _stamp_label: Label = %PassportStampLabel
@onready var _mrz_label: Label = %PassportMrzLabel
@onready var _ink_layer: Control = %InkLayer

var _pending_passport: PassportData = null
var _ink_stamps: Array[Dictionary] = []


func _ready() -> void:
	super._ready()
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _pending_passport != null:
		_apply_passport(_pending_passport)


func setup_passport(passport: PassportData, _traveler: TravelerData = null) -> void:
	_pending_passport = passport
	if is_node_ready():
		_apply_passport(passport)


func apply_ink_stamp(kind: String, local_center: Vector2 = Vector2(-1.0, -1.0)) -> Control:
	## Odbija trwały, pikselowy ślad tuszu (ACCEPT / REJECT) na powierzchni paszportu.
	if _ink_layer == null:
		return null

	var stamp_w := 148.0
	var stamp_h := 60.0
	var target_pos := local_center - Vector2(stamp_w * 0.5, stamp_h * 0.5)
	if local_center.x < 0.0 or local_center.y < 0.0:
		target_pos = Vector2(182.0, 110.0)

	target_pos.x = clampf(target_pos.x, 8.0, maxf(8.0, size.x - stamp_w - 8.0))
	target_pos.y = clampf(target_pos.y, 24.0, maxf(24.0, size.y - stamp_h - 10.0))

	var stamp_node := Control.new()
	stamp_node.name = "InkStamp_%s_%d" % [kind, _ink_stamps.size() + 1]
	stamp_node.position = target_pos
	stamp_node.size = Vector2(stamp_w, stamp_h)
	stamp_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var tex_rect := TextureRect.new()
	tex_rect.texture = PixelArtGenerator.get_ink_stamp_texture(kind)
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_node.add_child(tex_rect)

	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 14)
	if kind == "ACCEPT":
		label.text = "WJAZD\n%s" % CaseGenerator.SHIFT_DATE
		label.add_theme_color_override("font_color", Color(0.10, 0.48, 0.20, 0.94))
	else:
		label.text = "ODMOWA\n%s" % CaseGenerator.SHIFT_DATE
		label.add_theme_color_override("font_color", Color(0.70, 0.12, 0.12, 0.94))
	stamp_node.add_child(label)

	_ink_layer.add_child(stamp_node)
	_ink_stamps.append({"kind": kind, "node": stamp_node})
	return stamp_node


func has_ink_stamp() -> bool:
	return not _ink_stamps.is_empty()


func get_ink_stamp_count() -> int:
	return _ink_stamps.size()


func get_last_ink_kind() -> String:
	if _ink_stamps.is_empty():
		return ""
	return String(_ink_stamps[_ink_stamps.size() - 1]["kind"])


func _apply_passport(p: PassportData) -> void:
	if p == null:
		return

	_card_bg.texture = PixelArtGenerator.get_passport_card_texture(p.country_code, 186, 114)
	_country_header.text = "PASZPORT • %s" % p.country_code
	_doc_number_label.text = p.document_number
	_portrait.is_passport_photo = true
	_portrait.portrait_id = p.portrait_id
	_full_name_label.text = p.full_name
	_dob_sex_label.text = "UR: %s | PŁEĆ: %s" % [p.date_of_birth, p.sex]
	_dates_label.text = "WYD: %s\nWAŻNY: %s" % [p.issue_date, p.expiry_date]
	_visa_label.text = "WIZA: %s (%s)" % [p.visa_type, p.declared_purpose]
	_stamp_label.text = "PIECZĘĆ: %s" % p.security_stamp_code
	_mrz_label.text = "%s\n%s" % [p.mrz_line_1, p.mrz_line_2]
