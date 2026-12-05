extends Control
## Scena testowa Fazy 1 — weryfikacja modeli Resource oraz CaseGenerator.
## Uruchom w edytorze Godot 4 przez F6 (Run Current Scene).

@onready var _output_label: RichTextLabel = $OutputLabel


func _ready() -> void:
	var lines: PackedStringArray = PackedStringArray()
	var passed := 0
	var failed := 0

	lines.append("[b]=== TEST FAZY 1: Core/Data ===[/b]")
	lines.append("")

	var test_cases := CaseGenerator.generate_test_suite_5()
	if test_cases.size() == 5:
		passed += 1
		lines.append("[color=green][PASS][/color] Wygenerowano dokładnie 5 przypadków testowych.")
	else:
		failed += 1
		lines.append("[color=red][FAIL][/color] Oczekiwano 5 przypadków, otrzymano: %d" % test_cases.size())

	var expected_order: Array[TravelerData.ExpectedResolution] = [
		TravelerData.ExpectedResolution.EXPECTED_ACCEPT,
		TravelerData.ExpectedResolution.EXPECTED_REJECT,
		TravelerData.ExpectedResolution.EXPECTED_DETAIN,
		TravelerData.ExpectedResolution.EXPECTED_DETAIN,
		TravelerData.ExpectedResolution.EXPECTED_REJECT,
	]

	for i in range(test_cases.size()):
		var traveler := test_cases[i]
		var consistent := traveler.validate_consistency()
		var order_ok := traveler.expected_resolution == expected_order[i]

		if consistent and order_ok:
			passed += 1
			lines.append("[color=green][PASS][/color] %s | %s | %s" % [
				traveler.case_id,
				traveler.actual_full_name,
				traveler.get_expected_resolution_label(),
			])
		else:
			failed += 1
			lines.append("[color=red][FAIL][/color] %s | spójność=%s | oczekiwano=%s" % [
				traveler.case_id,
				str(consistent),
				traveler.get_expected_resolution_label(),
			])

		lines.append("    Paszport: %s (%s), ważny do %s, MRZ1: %s" % [
			traveler.passport.document_number,
			traveler.passport.country_code,
			traveler.passport.expiry_date,
			traveler.passport.mrz_line_1.substr(0, 24) + "...",
		])
		lines.append("    Bagaż: %s | deklar=%.1f kg, pomiar=%.1f kg | kontrabanda=%s" % [
			traveler.luggage.baggage_tag_id,
			traveler.luggage.declared_weight_kg,
			traveler.luggage.measured_weight_kg,
			str(traveler.luggage.contains_contraband),
		])
		for disc in traveler.discrepancies:
			lines.append("    Rozbieżność [%s]: %s" % [disc.get_type_name(), disc.description])

	# Weryfikacja daty wygaśnięcia paszportu dla TEST-001 i TEST-002
	if not test_cases[0].passport.is_expired_on(CaseGenerator.SHIFT_DATE) and test_cases[1].passport.is_expired_on(CaseGenerator.SHIFT_DATE):
		passed += 1
		lines.append("[color=green][PASS][/color] Logika is_expired_on() poprawna dla TEST-001 i TEST-002.")
	else:
		failed += 1
		lines.append("[color=red][FAIL][/color] Błędna ocena ważności paszportu w is_expired_on().")

	# Weryfikacja generatora proceduralnego (determinizm przy stałym seedzie)
	var shift_a := CaseGenerator.generate_shift_cases(6, 2, 12345)
	var shift_b := CaseGenerator.generate_shift_cases(6, 2, 12345)
	var deterministic_ok := shift_a.size() == 6 and shift_b.size() == 6
	for j in range(shift_a.size()):
		if not shift_a[j].validate_consistency():
			deterministic_ok = false
		if shift_a[j].actual_full_name != shift_b[j].actual_full_name or shift_a[j].expected_resolution != shift_b[j].expected_resolution:
			deterministic_ok = false

	if deterministic_ok:
		passed += 1
		lines.append("[color=green][PASS][/color] Generator proceduralny (6 spraw, seed=12345) jest deterministyczny i spójny.")
	else:
		failed += 1
		lines.append("[color=red][FAIL][/color] Błąd determinizmu lub spójności generatora proceduralnego.")

	lines.append("")
	lines.append("[b]Podsumowanie: %d zaliczonych, %d niezaliczonych.[/b]" % [passed, failed])

	var report := "\n".join(lines)
	_output_label.text = report
	print(report.replace("[b]", "").replace("[/b]", "").replace("[color=green]", "").replace("[color=red]", "").replace("[/color]", ""))

	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if failed == 0 else 1)
