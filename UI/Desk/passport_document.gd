extends DraggableDocument
## Przeciągany paszport w 1280x720 (tło pixel-art 186x114 + portret 48x56 skalowane ostro Nearest, czytelny tekst 12-16px).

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

var _pending_passport: PassportData = null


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
