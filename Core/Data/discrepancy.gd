class_name Discrepancy
extends Resource
## Model pojedynczej rozbieżności lub naruszenia wykrytego podczas odprawy granicznej.

enum DiscrepancyType {
	NONE,
	EXPIRED_PASSPORT,
	PHOTO_MISMATCH,
	PODMIENIONE_ZDJECIE,
	IDENTITY_MISMATCH,
	INVALID_VISA_OR_PURPOSE,
	FORGED_STAMP,
	WANTED_PERSON,
	SMUGGLING_CONTRABAND,
}

enum Severity {
	REJECT_ONLY,
	DETAIN_REQUIRED,
}

@export var type: DiscrepancyType = DiscrepancyType.NONE
@export var severity: Severity = Severity.REJECT_ONLY
@export var field_name: String = ""
@export var expected_value: String = ""
@export var observed_value: String = ""
@export var description: String = ""


static func create_entry(
	p_type: DiscrepancyType,
	p_severity: Severity,
	p_field_name: String,
	p_expected_value: String,
	p_observed_value: String,
	p_description: String
) -> Discrepancy:
	var item := Discrepancy.new()
	item.type = p_type
	item.severity = p_severity
	item.field_name = p_field_name
	item.expected_value = p_expected_value
	item.observed_value = p_observed_value
	item.description = p_description
	return item


func is_detainable() -> bool:
	return severity == Severity.DETAIN_REQUIRED


func get_type_name() -> String:
	match type:
		DiscrepancyType.NONE:
			return "BRAK"
		DiscrepancyType.EXPIRED_PASSPORT:
			return "PASZPORT_NIEWAZNY"
		DiscrepancyType.PHOTO_MISMATCH:
			return "NIEZGODNE_ZDJECIE"
		DiscrepancyType.PODMIENIONE_ZDJECIE:
			return "PODMIENIONE_ZDJECIE"
		DiscrepancyType.IDENTITY_MISMATCH:
			return "NIEZGODNOSC_DANYCH"
		DiscrepancyType.INVALID_VISA_OR_PURPOSE:
			return "BLEDNA_WIZA_LUB_CEL"
		DiscrepancyType.FORGED_STAMP:
			return "FALSZYWA_PIECZEC"
		DiscrepancyType.WANTED_PERSON:
			return "OSOBA_POSZUKIWANA"
		DiscrepancyType.SMUGGLING_CONTRABAND:
			return "PRZEMYT_KONTRABANDA"
	return "NIEZNANY"
