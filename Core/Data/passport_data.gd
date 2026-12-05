class_name PassportData
extends Resource
## Dane dokumentu paszportowego oraz wizy podróżnego.
## Używane zarówno przez wirtualne biurko (DESKTOP_KBM), jak i serializowane do JSON dla drukarki 80mm.

@export var document_number: String = ""
@export var country_code: String = ""
@export var issuing_authority: String = ""
@export var full_name: String = ""
@export var date_of_birth: String = ""
@export var sex: String = "M"
@export var issue_date: String = ""
@export var expiry_date: String = ""
@export var portrait_id: String = ""
@export var visa_type: String = ""
@export var declared_purpose: String = ""
@export var security_stamp_code: String = ""
@export var mrz_line_1: String = ""
@export var mrz_line_2: String = ""


func is_expired_on(reference_date: String) -> bool:
	if expiry_date.is_empty() or reference_date.is_empty():
		return true
	## Daty w formacie ISO (YYYY-MM-DD) zachowują poprawny porządek leksykograficzny.
	return expiry_date < reference_date


func generate_mrz() -> void:
	var sanitized_name := full_name.to_upper().replace(" ", "<")
	var line1_raw := "P<%s%s" % [country_code.substr(0, 3).to_upper(), sanitized_name]
	mrz_line_1 = _pad_mrz(line1_raw, 44)

	var doc_clean := document_number.replace("-", "").to_upper()
	var dob_clean := _date_to_yymmdd(date_of_birth)
	var exp_clean := _date_to_yymmdd(expiry_date)
	var line2_raw := "%s<%s%s%s%s" % [
		doc_clean,
		country_code.substr(0, 3).to_upper(),
		dob_clean,
		sex.substr(0, 1).to_upper(),
		exp_clean,
	]
	mrz_line_2 = _pad_mrz(line2_raw, 44)


func to_dict() -> Dictionary:
	return {
		"document_number": document_number,
		"country_code": country_code,
		"issuing_authority": issuing_authority,
		"full_name": full_name,
		"date_of_birth": date_of_birth,
		"sex": sex,
		"issue_date": issue_date,
		"expiry_date": expiry_date,
		"portrait_id": portrait_id,
		"visa_type": visa_type,
		"declared_purpose": declared_purpose,
		"security_stamp_code": security_stamp_code,
		"mrz_line_1": mrz_line_1,
		"mrz_line_2": mrz_line_2,
	}


func _pad_mrz(value: String, target_length: int) -> String:
	if value.length() >= target_length:
		return value.substr(0, target_length)
	return value + "<".repeat(target_length - value.length())


func _date_to_yymmdd(iso_date: String) -> String:
	var parts := iso_date.split("-")
	if parts.size() != 3:
		return "000000"
	return "%s%s%s" % [parts[0].right(2), parts[1], parts[2]]
