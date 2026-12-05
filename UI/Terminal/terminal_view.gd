extends PanelContainer
## Terminal komputerowy Straży Granicznej w 1280x720 (ostry tekst 14-20px + pikselowy skaner RTG 140x90).

@export var hq_alert_traveler_index: int = 3

@onready var _tab_container: TabContainer = %TerminalTabs
@onready var _hq_alert_panel: PanelContainer = %HqAlertPanel
@onready var _hq_alert_label: Label = %HqAlertLabel
@onready var _wanted_status_panel: PanelContainer = %WantedStatusPanel
@onready var _wanted_status_label: RichTextLabel = %WantedStatusLabel
@onready var _doc_input: LineEdit = %DocVerifyInput
@onready var _doc_verify_btn: Button = %DocVerifyButton
@onready var _doc_mrz_btn: Button = %DocMrzReadButton
@onready var _doc_verify_result: RichTextLabel = %DocVerifyResult

@onready var _xray_renderer: XRayRenderer = %XRayCanvas
@onready var _baggage_tag_label: Label = %BaggageTagLabel
@onready var _weight_label: Label = %BaggageWeightLabel
@onready var _analyze_bag_btn: Button = %AnalyzeBagButton
@onready var _bag_anomaly_label: Label = %BagAnomalyLabel
@onready var _xray_items_label: RichTextLabel = %XRayItemsLabel

@onready var _guidelines_label: RichTextLabel = %GuidelinesLabel

var _current_traveler: TravelerData = null
var _alert_flash_accum: float = 0.0
var _hq_alert_active: bool = false


func _ready() -> void:
	theme = RetroTheme.get_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override(
		"panel",
		RetroTheme.make_box(PixelArtGenerator.PAL_OLIVE_DARK, PixelArtGenerator.PAL_OLIVE_LIGHT, 2, 8, 6)
	)
	_tab_container.get_tab_bar().focus_mode = Control.FOCUS_NONE
	_doc_verify_btn.focus_mode = Control.FOCUS_NONE
	_doc_mrz_btn.focus_mode = Control.FOCUS_NONE
	_analyze_bag_btn.focus_mode = Control.FOCUS_NONE
	_doc_verify_btn.pressed.connect(_on_verify_pressed)
	_doc_mrz_btn.pressed.connect(_on_mrz_read_pressed)
	_analyze_bag_btn.pressed.connect(_on_analyze_bag_pressed)
	_doc_input.text_submitted.connect(func(_text: String) -> void:
		_on_verify_pressed()
		_doc_input.release_focus()
	)

	GameManager.shift_started.connect(_on_shift_started)
	GameManager.calling_next_traveler.connect(_on_calling_next)
	GameManager.traveler_arrived.connect(_on_traveler_arrived)
	GameManager.decision_evaluated.connect(_on_decision_evaluated)
	GameManager.shift_ended.connect(_on_shift_ended)

	_populate_guidelines()
	_reset_terminal()


func _process(delta: float) -> void:
	if _hq_alert_active and _hq_alert_panel != null and _hq_alert_panel.visible:
		_alert_flash_accum += delta
		var blink := fmod(_alert_flash_accum, 0.7) < 0.35
		var bg := Color(0.55, 0.09, 0.09) if blink else Color(0.32, 0.06, 0.06)
		var border := PixelArtGenerator.PAL_AMBER_GOLD if blink else PixelArtGenerator.PAL_RED_BRIGHT
		_hq_alert_panel.add_theme_stylebox_override("panel", RetroTheme.make_box(bg, border, 2, 6, 3))


func _populate_guidelines() -> void:
	_guidelines_label.text = """[b]WYTYCZNE ZMIANY NA DZIEŃ %s[/b]

[b]1. Obsługiwane kraje wschodnie:[/b] %s
[b]2. Ważna pieczęć zabezpieczająca:[/b] [color=#8ae6a8]%s[/color]
[b]3. Ważność paszportu:[/b] data ważności >= %s
[b]4. Zgodność wizy z celem:[/b] TURYSTYKA→TURYSTYCZNA, TRANZYT→TRANZYTOWA, PRACA→PRACOWNICZA, ODWIEDZINY→GOŚCINNA
[b]5. Legenda RTG:[/b] [color=#ffad42]Pomarańcz[/color]=organiczne/papierosy | [color=#73e894]Zieleń[/color]=elektronika | [color=#5dc8f5]Niebieski[/color]=metal/broń
[b]6. Decyzje:[/b] [color=#6ee787][b]ACCEPT[/b][/color]=OK | [color=#fbbf24][b]REJECT[/b][/color]=nieważny/niezgodność | [color=#f87171][b]ALARM[/b][/color]=poszukiwany/przemyt/fałsz.""" % [
		CaseGenerator.SHIFT_DATE,
		", ".join(CaseGenerator.VALID_COUNTRIES),
		CaseGenerator.VALID_STAMP_CODE,
		CaseGenerator.SHIFT_DATE,
	]


func _reset_terminal() -> void:
	_current_traveler = null
	_set_wanted_banner(false, "SYSTEM GOTOWY", "Oczekiwanie na dane podróżnego w systemie SIS/KGP.")
	_doc_input.text = ""
	_doc_verify_result.text = "[color=#a6b2a6]Wprowadź numer dokumentu lub użyj czytnika MRZ podczas kontroli.[/color]"
	_xray_renderer.set_luggage(null)
	_baggage_tag_label.text = "Bagaż: brak"
	_weight_label.text = "Waga: -- kg"
	_weight_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_WHITE_OFF)
	_bag_anomaly_label.text = "STATUS RTG: BRAK BAGAŻU"
	_bag_anomaly_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_STEEL_LIGHT)
	_xray_items_label.text = "[color=#a6b2a6]Taśma skanera RTG pusta.[/color]"


func _on_shift_started(_total: int, _duration: float) -> void:
	_hq_alert_active = false
	_hq_alert_panel.visible = false
	_reset_terminal()


func _on_calling_next(index: int, _total: int) -> void:
	_reset_terminal()
	if index == hq_alert_traveler_index and not _hq_alert_active:
		_trigger_hq_alert("PILNE Z CENTRALI: Wzmożona kontrola bagażu — wzrosło ryzyko przemytu z regionu VOS!")


func _trigger_hq_alert(message: String) -> void:
	_hq_alert_active = true
	_alert_flash_accum = 0.0
	_hq_alert_label.text = message
	_hq_alert_panel.visible = true
	if AudioManager != null:
		AudioManager.play_radio_alert()


func is_hq_alert_visible() -> bool:
	return _hq_alert_panel != null and _hq_alert_panel.visible


func _on_traveler_arrived(data: TravelerData) -> void:
	_current_traveler = data
	if data.is_wanted:
		_set_wanted_banner(
			true,
			"ALERT! OSOBA POSZUKIWANA (%s)" % data.wanted_warrant_id,
			"%s — %s" % [data.actual_full_name, data.wanted_reason]
		)
	else:
		_set_wanted_banner(
			false,
			"REJESTR SIS/KGP: CZYSTY",
			"Brak aktywnych nakazów zatrzymania dla: %s." % data.actual_full_name
		)

	_doc_input.text = ""
	_doc_verify_result.text = "[color=#a6b2a6]Gotowy do weryfikacji numeru. Kod pieczęci wzorcowej: [b]%s[/b].[/color]" % CaseGenerator.VALID_STAMP_CODE

	var l := data.luggage
	_xray_renderer.set_luggage(l)
	if l != null:
		_baggage_tag_label.text = "Bagaż: %s" % l.baggage_tag_id
		var delta := l.get_weight_delta_kg()
		if l.has_weight_discrepancy():
			_weight_label.text = "Pomiar: %.1f kg | Deklar.: %.1f kg | RÓŻNICA +%.1f kg!" % [
				l.measured_weight_kg,
				l.declared_weight_kg,
				delta,
			]
			_weight_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_RED_BRIGHT)
			_bag_anomaly_label.text = "WYKRYTO NIEZGODNOŚĆ WAGI!"
			_bag_anomaly_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_RED_BRIGHT)
		else:
			_weight_label.text = "Pomiar: %.1f kg | Deklar.: %.1f kg (norma)" % [
				l.measured_weight_kg,
				l.declared_weight_kg,
			]
			_weight_label.add_theme_color_override("font_color", Color(0.65, 0.92, 0.72))
			_bag_anomaly_label.text = "WAGA W NORMIE — SPRAWDŹ OBRAZ RTG"
			_bag_anomaly_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_AMBER_GOLD)

		var item_lines: PackedStringArray = PackedStringArray()
		for item in l.xray_detected_items:
			if item.contains("PODWÓJNE_DNO") or item.contains("PAKIETY") or item.contains("pistolet"):
				item_lines.append("[color=#ff6b6b]• [ALARM] %s[/color]" % item)
			else:
				item_lines.append("• %s" % item)
		_xray_items_label.text = " ".join(item_lines)


func _on_analyze_bag_pressed() -> void:
	if _current_traveler == null or _current_traveler.luggage == null:
		_bag_anomaly_label.text = "BRAK BAGAŻU NA TAŚMIE"
		return
	var l := _current_traveler.luggage
	if l.contains_contraband or l.has_weight_discrepancy():
		_bag_anomaly_label.text = "ANOMALIA: %s (%.1f vs %.1f kg)" % [
			l.get_contraband_label(),
			l.measured_weight_kg,
			l.declared_weight_kg,
		]
		_bag_anomaly_label.add_theme_color_override("font_color", PixelArtGenerator.PAL_RED_BRIGHT)
	else:
		_bag_anomaly_label.text = "ZGODNOŚĆ WAGI I DEKLARACJI: OK"
		_bag_anomaly_label.add_theme_color_override("font_color", Color(0.55, 0.92, 0.62))


func _on_decision_evaluated(_ok: bool, _reason: String, _decision: GameManager.PlayerDecision, _data: TravelerData) -> void:
	_current_traveler = null


func _on_shift_ended(_summary: ShiftSummary) -> void:
	_hq_alert_active = false
	_hq_alert_panel.visible = false
	_reset_terminal()
	_tab_container.current_tab = 0


func _on_mrz_read_pressed() -> void:
	if AudioManager != null:
		AudioManager.play_mrz_beep()
	if _current_traveler == null or _current_traveler.passport == null:
		_doc_verify_result.text = "[color=#fbbf24]Brak dokumentu w czytniku.[/color]"
		return
	_doc_input.text = _current_traveler.passport.document_number
	_verify_document_number(_doc_input.text)


func _on_verify_pressed() -> void:
	if AudioManager != null:
		AudioManager.play_mrz_beep()
	_verify_document_number(_doc_input.text.strip_edges().to_upper())


func _verify_document_number(doc_num: String) -> void:
	if doc_num.is_empty():
		_doc_verify_result.text = "[color=#fbbf24]Wpisz numer dokumentu (np. VOS-409112).[/color]"
		return

	var parts := doc_num.split("-")
	var prefix := parts[0] if not parts.is_empty() else ""
	var country_valid := CaseGenerator.VALID_COUNTRIES.has(prefix)

	if _current_traveler != null and _current_traveler.passport != null:
		var p := _current_traveler.passport
		if doc_num == p.document_number.to_upper():
			var exp_ok := not p.is_expired_on(CaseGenerator.SHIFT_DATE)
			var stamp_ok := p.security_stamp_code == CaseGenerator.VALID_STAMP_CODE
			_doc_verify_result.text = """[b]Wynik zapytania dla %s:[/b]
• Kod kraju (%s): %s
• Data ważności (%s vs %s): %s
• Pieczęć zabezpieczająca (%s): %s""" % [
				doc_num,
				p.country_code,
				"[color=#6ee787]POPRAWNY[/color]" if country_valid else "[color=#f87171]NIEZNANY KRAJ[/color]",
				p.expiry_date,
				CaseGenerator.SHIFT_DATE,
				"[color=#6ee787]WAŻNY[/color]" if exp_ok else "[color=#f87171]PRZETERMINOWANY[/color]",
				p.security_stamp_code,
				"[color=#6ee787]AUTENTYCZNA[/color]" if stamp_ok else "[color=#f87171]FAŁSZYWA[/color]",
			]
			return

	_doc_verify_result.text = "[color=#fbbf24]Numer %s nie odpowiada aktywnemu dokumentowi na stanowisku.[/color]" % doc_num


func _set_wanted_banner(is_alert: bool, title: String, details: String) -> void:
	var style: StyleBoxFlat
	if is_alert:
		style = RetroTheme.make_box(Color(0.34, 0.08, 0.08), PixelArtGenerator.PAL_RED_BRIGHT, 2, 8, 5)
	else:
		style = RetroTheme.make_box(PixelArtGenerator.PAL_OLIVE_DARK, PixelArtGenerator.PAL_GREEN_MUTED, 2, 8, 5)
	_wanted_status_panel.add_theme_stylebox_override("panel", style)
	_wanted_status_label.text = "[b]%s[/b]\n%s" % [title, details]
