class_name LuggageScanData
extends Resource
## Wynik kontroli celnej bagażu: deklaracja pisemna podróżnego, pomiar wagi oraz podgląd RTG.

enum ContrabandType {
	NONE,
	EXCISE_GOODS,
	WEAPONS,
	NARCOTICS,
	UNDECLARED_CASH,
	FORGED_DOCUMENTS,
}

@export var baggage_tag_id: String = ""
@export var declared_items: PackedStringArray = PackedStringArray()
@export var declared_weight_kg: float = 0.0
@export var measured_weight_kg: float = 0.0
@export var xray_detected_items: PackedStringArray = PackedStringArray()
@export var xray_image_id: String = ""
@export var contains_contraband: bool = false
@export var contraband_type: ContrabandType = ContrabandType.NONE
@export var contraband_description: String = ""


func get_weight_delta_kg() -> float:
	return absf(measured_weight_kg - declared_weight_kg)


func has_weight_discrepancy(tolerance_kg: float = 1.5) -> bool:
	return get_weight_delta_kg() > tolerance_kg


func get_contraband_label() -> String:
	match contraband_type:
		ContrabandType.NONE:
			return "CZYSTY"
		ContrabandType.EXCISE_GOODS:
			return "TOWARY_AKCYZOWE"
		ContrabandType.WEAPONS:
			return "BRON_AMUNICJA"
		ContrabandType.NARCOTICS:
			return "NARKOTYKI"
		ContrabandType.UNDECLARED_CASH:
			return "NIEZGLOSZONA_GOTOWKA"
		ContrabandType.FORGED_DOCUMENTS:
			return "FALSZYWE_DOKUMENTY"
	return "INNE"


func to_dict() -> Dictionary:
	return {
		"baggage_tag_id": baggage_tag_id,
		"declared_items": Array(declared_items),
		"declared_weight_kg": declared_weight_kg,
		"measured_weight_kg": measured_weight_kg,
		"xray_detected_items": Array(xray_detected_items),
		"xray_image_id": xray_image_id,
		"contains_contraband": contains_contraband,
		"contraband_type": get_contraband_label(),
		"contraband_description": contraband_description,
	}
