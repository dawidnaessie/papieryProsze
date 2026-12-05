class_name TravelerData
extends Resource
## Pełny pakiet danych pojedynczego podróżnego podchodzącego do odprawy granicznej.
## Łączy stan faktyczny petenta, jego paszport, skan bagażu oraz listę rozbieżności
## z jednoznacznym oczekiwanym rozstrzygnięciem.

enum ExpectedResolution {
	EXPECTED_ACCEPT,
	EXPECTED_REJECT,
	EXPECTED_DETAIN,
}

@export var case_id: String = ""
@export_range(1, 3) var difficulty: int = 1

@export_group("Stan faktyczny podróżnego")
@export var actual_full_name: String = ""
@export var actual_date_of_birth: String = ""
@export var actual_portrait_id: String = ""
@export var actual_nationality_code: String = ""
@export var spoken_purpose: String = ""
@export var dialogue_greeting: String = ""
@export var dialogue_interrogation: String = ""

@export_group("Rejestr bezpieczeństwa")
@export var is_wanted: bool = false
@export var wanted_reason: String = ""
@export var wanted_warrant_id: String = ""

@export_group("Dokumenty i bagaż")
@export var passport: PassportData = null
@export var luggage: LuggageScanData = null

@export_group("Rozstrzygnięcie")
@export var discrepancies: Array[Discrepancy] = []
@export var expected_resolution: ExpectedResolution = ExpectedResolution.EXPECTED_ACCEPT
@export var resolution_summary: String = ""


func validate_consistency() -> bool:
	## Sprawdza niezmiennik domenowy: każda sprawa musi posiadać paszport, bagaż
	## oraz spójne przypisanie rozbieżności do jednego jednoznacznego rozwiązania.
	if case_id.is_empty() or passport == null or luggage == null:
		return false

	var has_detainable := false
	for item in discrepancies:
		if item == null or item.type == Discrepancy.DiscrepancyType.NONE:
			return false
		if item.is_detainable():
			has_detainable = true

	match expected_resolution:
		ExpectedResolution.EXPECTED_ACCEPT:
			return discrepancies.is_empty() and not is_wanted and not luggage.contains_contraband
		ExpectedResolution.EXPECTED_REJECT:
			return (not discrepancies.is_empty()) and (not has_detainable) and (not is_wanted) and (not luggage.contains_contraband)
		ExpectedResolution.EXPECTED_DETAIN:
			return (not discrepancies.is_empty()) and (has_detainable or is_wanted or luggage.contains_contraband)

	return false


func get_expected_resolution_label() -> String:
	match expected_resolution:
		ExpectedResolution.EXPECTED_ACCEPT:
			return "EXPECTED_ACCEPT"
		ExpectedResolution.EXPECTED_REJECT:
			return "EXPECTED_REJECT"
		ExpectedResolution.EXPECTED_DETAIN:
			return "EXPECTED_DETAIN"
	return "UNKNOWN"


func to_summary_dict() -> Dictionary:
	var disc_list: Array[Dictionary] = []
	for item in discrepancies:
		disc_list.append({
			"type": item.get_type_name(),
			"severity": "DETAIN" if item.is_detainable() else "REJECT",
			"field": item.field_name,
			"description": item.description,
		})
	return {
		"case_id": case_id,
		"difficulty": difficulty,
		"actual_full_name": actual_full_name,
		"is_wanted": is_wanted,
		"expected_resolution": get_expected_resolution_label(),
		"resolution_summary": resolution_summary,
		"passport": passport.to_dict() if passport != null else {},
		"luggage": luggage.to_dict() if luggage != null else {},
		"discrepancies": disc_list,
	}
