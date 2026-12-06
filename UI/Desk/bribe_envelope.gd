extends DraggableDocument
## Koperta z łapówką wsuwająca się na biurko w trybie DESKTOP_KBM.
## Gracz może kliknąć „SCHOWAJ DO KIESZENI” lub przeciągnąć ją w dół poza krawędź biurka.

signal pocket_requested

@onready var _envelope_tex: TextureRect = %EnvelopeTex
@onready var _amount_label: Label = %BribeAmountLabel
@onready var _pocket_btn: Button = %PocketBribeButton

var _amount_pln: int = 200


func _ready() -> void:
	super._ready()
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_envelope_tex.texture = PixelArtGenerator.get_bribe_envelope_texture(120, 72)
	_envelope_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pocket_btn.focus_mode = Control.FOCUS_NONE
	_pocket_btn.pressed.connect(_on_pocket_pressed)
	_amount_label.text = "KOPERTA: %d ZŁ" % _amount_pln


func setup_bribe(amount_pln: int) -> void:
	_amount_pln = amount_pln
	if is_node_ready():
		_amount_label.text = "KOPERTA: %d ZŁ" % _amount_pln


func _on_pocket_pressed() -> void:
	if AudioManager != null:
		AudioManager.play_cash_pocket()
	pocket_requested.emit()
	InputRouter.emit_action("ACCEPT_BRIBE", "BRIBE_ENVELOPE")
