extends DraggableDocument
## Przeciągana deklaracja celna pixel-art (140x98 px) na biurku celnika.

@onready var _card_bg: TextureRect = %DeclCardBg
@onready var _tag_label: Label = %DeclTagLabel
@onready var _weight_label: Label = %DeclWeightLabel
@onready var _items_label: Label = %DeclItemsLabel
@onready var _signature_label: Label = %DeclSignatureLabel

var _pending_traveler: TravelerData = null


func _ready() -> void:
	super._ready()
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card_bg.texture = PixelArtGenerator.get_declaration_card_texture(140, 98)
	if _pending_traveler != null:
		_apply_traveler(_pending_traveler)


func setup_declaration(traveler: TravelerData) -> void:
	_pending_traveler = traveler
	if is_node_ready():
		_apply_traveler(traveler)


func _apply_traveler(t: TravelerData) -> void:
	if t == null or t.luggage == null:
		return
	_tag_label.text = "KWIT:%s" % t.luggage.baggage_tag_id
	_weight_label.text = "DEKLAR:%.1f kg" % t.luggage.declared_weight_kg
	var items_text := ""
	for item in t.luggage.declared_items:
		items_text += "• %s\n" % item
	_items_label.text = items_text.strip_edges()
	_signature_label.text = "%s (%s)" % [t.actual_full_name, t.spoken_purpose]
