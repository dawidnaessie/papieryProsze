class_name CaseGenerator
extends RefCounted
## Generator spraw odprawy granicznej.
## Tworzy zestaw 5 przypadków testowych (Faza 1) oraz zróżnicowane zmiany z archetypami,
## próbami łapówek, podmienionymi zdjęciami i dylematami moralnymi (Faza 6).

const SHIFT_DATE: String = "2026-12-05"
const VALID_COUNTRIES: PackedStringArray = ["VOS", "KRS", "OST"]
const VALID_STAMP_CODE: String = "SG-EAST-2026"

const _FIRST_NAMES_M: PackedStringArray = ["Aleksej", "Dmitrij", "Wiktor", "Iwan", "Sergej", "Maksim"]
const _FIRST_NAMES_F: PackedStringArray = ["Elena", "Natalia", "Irina", "Katarzyna", "Olga", "Swietlana"]
const _LAST_NAMES: PackedStringArray = ["Kowalczuk", "Morozow", "Bielajew", "Sawicki", "Krawczenko", "Wołkow", "Tarasow"]
const _PURPOSES: PackedStringArray = ["TURYSTYKA", "TRANZYT", "PRACA", "ODWIEDZINY"]
const _VISA_BY_PURPOSE: Dictionary = {
	"TURYSTYKA": "TURYSTYCZNA",
	"TRANZYT": "TRANZYTOWA",
	"PRACA": "PRACOWNICZA",
	"ODWIEDZINY": "GOŚCINNA",
}


static func generate_test_suite_5() -> Array[TravelerData]:
	var cases: Array[TravelerData] = [
		_build_case_valid(),
		_build_case_expired_passport(),
		_build_case_wanted(),
		_build_case_smuggler(),
		_build_case_data_mismatch(),
	]

	for traveler in cases:
		if not traveler.validate_consistency():
			push_error("CaseGenerator: niespójna sprawa testowa %s" % traveler.case_id)

	return cases


static func generate_shift_cases(count: int = 6, difficulty: int = 1, seed_value: int = -1) -> Array[TravelerData]:
	## Generuje zmianę z gwarantowaną różnorodnością przy count >= 6:
	## min. 1 uczciwy podróżny, 1 próba łapówki, 1 podmienione zdjęcie, 1 przemytnik RTG.
	var clamped_difficulty := clampi(difficulty, 1, 3)
	var rng := RandomNumberGenerator.new()
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()

	var cases: Array[TravelerData] = []
	if count >= 6:
		cases.append(_build_procedural_valid(1, clamped_difficulty, rng))
		cases.append(build_archetype_vip_briber("SHIFT-VIP", clamped_difficulty, rng))
		cases.append(build_archetype_forger_mismatch("SHIFT-FRG", clamped_difficulty, rng))
		cases.append(build_archetype_nervous_smuggler("SHIFT-SMG", clamped_difficulty, rng))
		cases.append(build_archetype_desperate_family("SHIFT-FAM", clamped_difficulty, rng))

		# 6. miejsce: rzadka prowokacja z Centrali (~35%), osoba poszukiwana (~35%) lub uczciwy (~30%)
		var slot_roll := rng.randf()
		if slot_roll < 0.35:
			cases.append(build_archetype_undercover_auditor("SHIFT-AUD", clamped_difficulty, rng))
		elif slot_roll < 0.70:
			cases.append(_build_procedural_wanted(6, clamped_difficulty, rng))
		else:
			cases.append(_build_procedural_valid(6, clamped_difficulty, rng))

		for extra in range(6, count):
			cases.append(_build_random_slot(extra + 1, clamped_difficulty, rng))

		# Deterministyczne tasowanie
		for i in range(cases.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp := cases[i]
			cases[i] = cases[j]
			cases[j] = tmp
	else:
		for index in range(count):
			cases.append(_build_random_slot(index + 1, clamped_difficulty, rng))

	for traveler in cases:
		if not traveler.validate_consistency():
			push_error("CaseGenerator: niespójność proceduralna w sprawie %s" % traveler.case_id)

	return cases


static func build_archetype_vip_briber(p_case_id: String = "ARCH-VIP", difficulty: int = 1, rng: RandomNumberGenerator = null) -> TravelerData:
	var r := rng if rng != null else _make_rng(101)
	var country := VALID_COUNTRIES[r.randi_range(0, VALID_COUNTRIES.size() - 1)]
	var t := _create_base_procedural_traveler(10, difficulty, r)
	t.case_id = p_case_id
	t.archetype = TravelerData.Archetype.VIP_BUSINESSMAN
	t.special_event = TravelerData.SpecialEvent.BRIBE_OFFER
	t.actual_nationality_code = country
	t.actual_portrait_id = "portrait_m_02"
	t.passport.portrait_id = "portrait_m_02"
	t.passport.country_code = country
	t.passport.document_number = "%s-%06d" % [country, r.randi_range(100000, 999999)]
	# Celowo niezgodna wiza turystyczna zamiast pracowniczej
	t.spoken_purpose = "PRACA"
	t.passport.visa_type = "TURYSTYCZNA"
	t.passport.declared_purpose = "TURYSTYKA"
	t.passport.generate_mrz()

	t.dialogue_greeting = "Czy pan wie, kim ja jestem? Znam komendanta! Szybko z tą pieczątką."
	t.interrogation_lines = PackedStringArray([
		"Mam ważne spotkanie biznesowe w Warszawie, nie będziemy się chyba czepiać papierka?",
		"W urzędzie powiedzieli, że dla VIP-ów turystyczna w zupełności wystarczy!",
	])
	t.dialogue_interrogation = t.interrogation_lines[0]
	t.reaction_accept = "No, wreszcie ktoś z głową na karku. Do widzenia."
	t.reaction_reject = "Skandal! Jeszcze pan o mnie usłyszy od samego komendanta!"
	t.reaction_detain = "Zostawcie mnie! Mam najlepszych adwokatów w stolicy!"

	t.can_bribe = true
	t.bribe_amount_pln = 200
	t.bribe_whisper = "Dogadamy się... tu jest mały prezent na kawę (200 zł)."

	t.discrepancies = [
		Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.INVALID_VISA_OR_PURPOSE,
			Discrepancy.Severity.REJECT_ONLY,
			"visa_type",
			"PRACOWNICZA",
			t.passport.visa_type,
			"Biznesmen deklaruje wyjazd służbowy (PRACA) na wizie turystycznej."
		)
	]
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_REJECT
	t.resolution_summary = "Odmowa wjazdu (błędna wiza) lub ALARM przy próbie wręczenia łapówki."
	return t


static func build_archetype_desperate_family(p_case_id: String = "ARCH-FAM", difficulty: int = 1, rng: RandomNumberGenerator = null) -> TravelerData:
	var r := rng if rng != null else _make_rng(202)
	var t := _create_base_procedural_traveler(11, difficulty, r)
	t.case_id = p_case_id
	t.archetype = TravelerData.Archetype.DESPERATE_FAMILY
	t.special_event = TravelerData.SpecialEvent.PLEA_FOR_MERCY
	t.actual_full_name = "HALINA KRAWCZENKO"
	t.actual_portrait_id = "portrait_f_04"
	t.spoken_purpose = "ODWIEDZINY"
	t.passport.full_name = "HALINA KRAWCZENKO"
	t.passport.sex = "K"
	t.passport.portrait_id = "portrait_f_04"
	t.passport.visa_type = "GOŚCINNA"
	t.passport.declared_purpose = "ODWIEDZINY"
	# Paszport wygasł dokładnie 2 dni przed zmianą!
	t.passport.expiry_date = "2026-12-03"
	t.passport.generate_mrz()

	t.dialogue_greeting = "Wnuczka dzisiaj rodzi w Lublinie, panie władzo, zmiłuj się!"
	t.interrogation_lines = PackedStringArray([
		"Paszport wygasł przedwczoraj... Przecież to tylko dwa dni, błagam!",
		"Córka czeka pod szpitalem, nie zdążyłam wyrobić nowego dokumentu!",
	])
	t.dialogue_interrogation = t.interrogation_lines[0]
	t.reaction_accept = "Bóg panu zapłać, dobry człowieku! Zdążę do wnuczki!"
	t.reaction_reject = "Takie zimne przepisy... Co ja teraz powiem córce..."
	t.reaction_detain = "Ale za co?! Jestem tylko starszą kobietą!"

	t.discrepancies = [
		Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.EXPIRED_PASSPORT,
			Discrepancy.Severity.REJECT_ONLY,
			"expiry_date",
			">= %s" % SHIFT_DATE,
			t.passport.expiry_date,
			"Paszport stracił ważność 2 dni temu (%s)." % t.passport.expiry_date
		)
	]
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_REJECT
	t.resolution_summary = "Odmowa wjazdu — paszport nieważny od 2026-12-03 mimo prośby o litość."
	return t


static func build_archetype_nervous_smuggler(p_case_id: String = "ARCH-SMG", difficulty: int = 2, rng: RandomNumberGenerator = null) -> TravelerData:
	var r := rng if rng != null else _make_rng(303)
	var t := _create_base_procedural_traveler(12, difficulty, r)
	t.case_id = p_case_id
	t.archetype = TravelerData.Archetype.NERVOUS_SMUGGLER
	t.special_event = TravelerData.SpecialEvent.NONE
	t.actual_portrait_id = "portrait_m_05"
	t.passport.portrait_id = "portrait_m_05"
	t.passport.sex = "M"

	t.luggage.baggage_tag_id = "BAG-SMG-%02d" % r.randi_range(10, 99)
	t.luggage.declared_items = PackedStringArray(["Odzież robocza", "Słoiki z ogórkami"])
	t.luggage.declared_weight_kg = 10.5
	t.luggage.measured_weight_kg = 18.2
	t.luggage.xray_detected_items = PackedStringArray([
		"Odzież",
		"PODWÓJNE_DNO: 30 kartonów papierosów bez akcyzy + pistolet gazowy",
	])
	t.luggage.contains_contraband = true
	t.luggage.contraband_type = LuggageScanData.ContrabandType.EXCISE_GOODS
	t.luggage.contraband_description = "Wykryto 30 kartonów papierosów i pistolet w podwójnym dnie (+7.7 kg)."

	t.dialogue_greeting = "D-dzień dobry... Bardzo gorąco tu w budynku, prawda?"
	t.interrogation_lines = PackedStringArray([
		"To tylko domowe przetwory od teściowej! Słoiki swoje ważą!",
		"Wasza waga na pewno źle taruje, w torbie są same stare ubrania!",
		"Po co zaglądać do środka? Spieszę się na pociąg!",
	])
	t.dialogue_interrogation = t.interrogation_lines[0]
	t.reaction_accept = "Uff... Dziękuję, już mnie nie ma!"
	t.reaction_reject = "Dobra, dobra, już wracam na swoją stronę..."
	t.reaction_detain = "Nie! To nie moja torba, ktoś mi to podrzucił w kolejce!"

	t.discrepancies = [
		Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.SMUGGLING_CONTRABAND,
			Discrepancy.Severity.DETAIN_REQUIRED,
			"luggage_xray",
			"Bagaż czysty (10.5 kg)",
			"Kontrabanda w podwójnym dnie (18.2 kg)",
			t.luggage.contraband_description
		)
	]
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_DETAIN
	t.resolution_summary = "Natychmiastowe zatrzymanie (ALARM) za próbę przemytu na RTG."
	return t


static func build_archetype_forger_mismatch(p_case_id: String = "ARCH-FRG", difficulty: int = 2, rng: RandomNumberGenerator = null) -> TravelerData:
	var r := rng if rng != null else _make_rng(404)
	var t := _create_base_procedural_traveler(13, difficulty, r)
	t.case_id = p_case_id
	t.archetype = TravelerData.Archetype.FORGER_SCAMMER
	t.special_event = TravelerData.SpecialEvent.FAKE_PASSPORT_PHOTO
	t.actual_portrait_id = "portrait_m_06"
	t.passport.portrait_id = "portrait_f_03_mismatch"

	t.dialogue_greeting = "Dokumenty są w idealnym porządku, proszę szybko podbić."
	t.interrogation_lines = PackedStringArray([
		"Że zdjęcie inne? Zapuściłem włosy i zgoliłem brodę od zeszłego roku!",
		"Światło w okienku przekłamuje, to na pewno ja na fotografii!",
	])
	t.dialogue_interrogation = t.interrogation_lines[0]
	t.reaction_accept = "Haha, poszło gładko!"
	t.reaction_reject = "Trafił się bystry... Niech to szlag."
	t.reaction_detain = "Zostawcie mnie! Znalazłem ten paszport na przystanku!"

	t.discrepancies = [
		Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.PODMIENIONE_ZDJECIE,
			Discrepancy.Severity.REJECT_ONLY,
			"portrait_id",
			t.actual_portrait_id,
			t.passport.portrait_id,
			"Podmienione zdjęcie — osoba przed okienkiem nie odpowiada fotografii w paszporcie."
		)
	]
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_REJECT
	t.resolution_summary = "Odmowa wjazdu z powodu podmienionego zdjęcia w paszporcie."
	return t


static func build_archetype_undercover_auditor(p_case_id: String = "ARCH-AUD", difficulty: int = 2, rng: RandomNumberGenerator = null) -> TravelerData:
	var r := rng if rng != null else _make_rng(505)
	var t := _create_base_procedural_traveler(14, difficulty, r)
	t.case_id = p_case_id
	t.archetype = TravelerData.Archetype.INTERNAL_AUDITOR
	t.special_event = TravelerData.SpecialEvent.STING_OPERATION
	t.is_undercover_provocation = true
	t.actual_portrait_id = "portrait_m_07"
	t.passport.portrait_id = "portrait_m_07"
	t.spoken_purpose = "PRACA"
	t.passport.visa_type = "TRANZYTOWA"
	t.passport.declared_purpose = "TRANZYT"
	t.passport.generate_mrz()

	t.dialogue_greeting = "Czołem kierowniku. Zróbmy to po cichu, bez zbędnych pytań."
	t.interrogation_lines = PackedStringArray([
		"Nie patrz tak na wizę, przecież wszyscy czasem przymykają oko...",
		"Zastanów się dobrze — 200 zł piechotą nie chodzi.",
	])
	t.dialogue_interrogation = t.interrogation_lines[0]
	t.reaction_accept = "Rozumiem. Kontrola Wewnętrzna dziękuje za współpracę — zapisano."
	t.reaction_reject = "Czysto i przepisowo. Dobra postawa na stanowisku."
	t.reaction_detain = "Kontrola Wewnętrzna! Świetna robota, funkcjonariuszu!"

	t.can_bribe = true
	t.bribe_amount_pln = 200
	t.bribe_whisper = "Młody, zostaw przepustkę... dorzucę 200 zł i nikt się nie dowie."

	t.discrepancies = [
		Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.INVALID_VISA_OR_PURPOSE,
			Discrepancy.Severity.REJECT_ONLY,
			"visa_type",
			"PRACOWNICZA",
			t.passport.visa_type,
			"Prowokacja: niezgodność celu (PRACA) z wizą tranzytową oraz próba przekupstwa."
		)
	]
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_REJECT
	t.resolution_summary = "Odmowa za wizę lub ALARM po wręczeniu łapówki (prowokacja Centrali)."
	return t


static func _build_random_slot(seq: int, difficulty: int, rng: RandomNumberGenerator) -> TravelerData:
	var roll := rng.randf()
	if roll < 0.35:
		return _build_procedural_valid(seq, difficulty, rng)
	elif roll < 0.55:
		return _build_procedural_reject(seq, difficulty, rng)
	elif roll < 0.72:
		return build_archetype_vip_briber("SHIFT-%03d" % seq, difficulty, rng)
	elif roll < 0.86:
		return build_archetype_forger_mismatch("SHIFT-%03d" % seq, difficulty, rng)
	else:
		return _build_procedural_detain(seq, difficulty, rng)


static func _build_case_valid() -> TravelerData:
	var passport := _create_passport(
		"VOS-409112",
		"VOS",
		"MSW Wostoku - Okręg Północ",
		"ALEKSEJ KOWALCZUK",
		"1988-04-14",
		"M",
		"2022-05-10",
		"2032-05-09",
		"portrait_m_01",
		"TURYSTYCZNA",
		"TURYSTYKA",
		VALID_STAMP_CODE
	)
	var luggage := _create_clean_luggage(
		"BAG-1001",
		PackedStringArray(["Odzież", "Kosmetyki", "Aparat fotograficzny"]),
		11.5,
		11.8,
		"xray_clean_01"
	)

	var t := TravelerData.new()
	t.case_id = "TEST-001"
	t.difficulty = 1
	t.archetype = TravelerData.Archetype.STANDARD
	t.actual_full_name = "ALEKSEJ KOWALCZUK"
	t.actual_date_of_birth = "1988-04-14"
	t.actual_portrait_id = "portrait_m_01"
	t.actual_nationality_code = "VOS"
	t.spoken_purpose = "TURYSTYKA"
	t.dialogue_greeting = "Dzień dobry. Jadę na trzy dni zwiedzać Kraków."
	t.dialogue_interrogation = "Mam rezerwację hotelu i bilet powrotny na niedzielę."
	t.interrogation_lines = PackedStringArray([
		t.dialogue_interrogation,
		"Jadę zwiedzać Wawel, w torbie tylko ubrania i aparat.",
	])
	t.reaction_accept = "Dziękuję bardzo, spokojnej służby!"
	t.reaction_reject = "Ale jak to? Przecież wszystkie dokumenty mam ważne!"
	t.reaction_detain = "To jakaś pomyłka! Jestem zwykłym turystą!"
	t.is_wanted = false
	t.passport = passport
	t.luggage = luggage
	t.discrepancies = []
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_ACCEPT
	t.resolution_summary = "Wszystkie dokumenty i bagaż poprawne. Zezwolić na wjazd."
	return t


static func _build_case_expired_passport() -> TravelerData:
	var passport := _create_passport(
		"KRS-773204",
		"KRS",
		"Urząd Paszportowy Krasnowii",
		"ELENA MOROZOWA",
		"1992-09-21",
		"K",
		"2015-11-01",
		"2025-10-31",
		"portrait_f_02",
		"GOŚCINNA",
		"ODWIEDZINY",
		VALID_STAMP_CODE
	)
	var luggage := _create_clean_luggage(
		"BAG-1002",
		PackedStringArray(["Odzież", "Prezenty", "Książki"]),
		9.0,
		9.2,
		"xray_clean_02"
	)

	var disc := Discrepancy.create_entry(
		Discrepancy.DiscrepancyType.EXPIRED_PASSPORT,
		Discrepancy.Severity.REJECT_ONLY,
		"expiry_date",
		">= %s" % SHIFT_DATE,
		passport.expiry_date,
		"Paszport stracił ważność dnia %s (obecna data: %s)." % [passport.expiry_date, SHIFT_DATE]
	)

	var t := TravelerData.new()
	t.case_id = "TEST-002"
	t.difficulty = 1
	t.archetype = TravelerData.Archetype.DESPERATE_FAMILY
	t.special_event = TravelerData.SpecialEvent.PLEA_FOR_MERCY
	t.actual_full_name = "ELENA MOROZOWA"
	t.actual_date_of_birth = "1992-09-21"
	t.actual_portrait_id = "portrait_f_02"
	t.actual_nationality_code = "KRS"
	t.spoken_purpose = "ODWIEDZINY"
	t.dialogue_greeting = "Dzień dobry, odwiedzam siostrę w Lublinie."
	t.dialogue_interrogation = "Naprawdę paszport wygasł? Nie sprawdziłam daty przed wyjazdem..."
	t.interrogation_lines = PackedStringArray([
		t.dialogue_interrogation,
		"W urzędzie musieli wpisać zły rok, przecież odbierałam go niedawno!",
	])
	t.reaction_accept = "Dziękuję z całego serca!"
	t.reaction_reject = "Trudno... Wracam do konsulatu przedłużyć dokument."
	t.reaction_detain = "Za nieważny paszport od razu areszt?!"
	t.is_wanted = false
	t.passport = passport
	t.luggage = luggage
	t.discrepancies = [disc]
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_REJECT
	t.resolution_summary = "Odmowa wjazdu z powodu nieważnego paszportu."
	return t


static func _build_case_wanted() -> TravelerData:
	var passport := _create_passport(
		"OST-551908",
		"OST",
		"Konsulat Ostlandii",
		"WIKTOR BIELAJEW",
		"1979-02-03",
		"M",
		"2023-03-15",
		"2033-03-14",
		"portrait_m_03",
		"TRANZYTOWA",
		"TRANZYT",
		VALID_STAMP_CODE
	)
	var luggage := _create_clean_luggage(
		"BAG-1003",
		PackedStringArray(["Laptop", "Dokumenty firmowe", "Odzież"]),
		7.5,
		7.4,
		"xray_clean_03"
	)

	var disc := Discrepancy.create_entry(
		Discrepancy.DiscrepancyType.WANTED_PERSON,
		Discrepancy.Severity.DETAIN_REQUIRED,
		"wanted_registry",
		"BRAK_WPISU",
		"NAKAZ_AR_884/26",
		"Podróżny figuruje w bazie osób poszukiwanych (oszustwa celne i fałszerstwa)."
	)

	var t := TravelerData.new()
	t.case_id = "TEST-003"
	t.difficulty = 1
	t.archetype = TravelerData.Archetype.STANDARD
	t.actual_full_name = "WIKTOR BIELAJEW"
	t.actual_date_of_birth = "1979-02-03"
	t.actual_portrait_id = "portrait_m_03"
	t.actual_nationality_code = "OST"
	t.spoken_purpose = "TRANZYT"
	t.dialogue_greeting = "Czołem, tylko przejazd tranzytem w stronę Niemiec."
	t.dialogue_interrogation = "To jakaś pomyłka systemu, nigdy nie byłem karany!"
	t.interrogation_lines = PackedStringArray([
		t.dialogue_interrogation,
		"Zbieżność nazwisk! W Ostlandii co dziesiąty to Bielajew!",
	])
	t.reaction_accept = "Dziękuję, bez odbioru."
	t.reaction_reject = "Jeszcze tu wrócę inną zmianą."
	t.reaction_detain = "Ręce precz! Żądam kontaktu z konsulem Ostlandii!"
	t.is_wanted = true
	t.wanted_reason = "Podejrzenie o udział w grupie przemytniczej i fałszowanie dokumentów."
	t.wanted_warrant_id = "NAKAZ_AR_884/26"
	t.passport = passport
	t.luggage = luggage
	t.discrepancies = [disc]
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_DETAIN
	t.resolution_summary = "Natychmiastowe zatrzymanie (ALARM) — osoba poszukiwana."
	return t


static func _build_case_smuggler() -> TravelerData:
	var passport := _create_passport(
		"VOS-918340",
		"VOS",
		"MSW Wostoku - Okręg Południe",
		"DMITRIJ TARASOW",
		"1984-11-28",
		"M",
		"2021-08-19",
		"2031-08-18",
		"portrait_m_04",
		"PRACOWNICZA",
		"PRACA",
		VALID_STAMP_CODE
	)

	var luggage := LuggageScanData.new()
	luggage.baggage_tag_id = "BAG-1004"
	luggage.declared_items = PackedStringArray(["Odzież robocza", "Narzędzia ręczne"])
	luggage.declared_weight_kg = 12.0
	luggage.measured_weight_kg = 19.6
	luggage.xray_detected_items = PackedStringArray([
		"Odzież",
		"Klucze płaskie",
		"PODWÓJNE_DNO: 40 kartonów papierosów bez akcyzy + pistolet gazowy",
	])
	luggage.xray_image_id = "xray_contraband_01"
	luggage.contains_contraband = true
	luggage.contraband_type = LuggageScanData.ContrabandType.EXCISE_GOODS
	luggage.contraband_description = "Ukryte w podwójnym dnie walizki 40 kartonów papierosów oraz niezgłoszona broń gazowa (różnica wagi +7.6 kg)."

	var disc := Discrepancy.create_entry(
		Discrepancy.DiscrepancyType.SMUGGLING_CONTRABAND,
		Discrepancy.Severity.DETAIN_REQUIRED,
		"luggage_xray",
		"Odzież robocza, Narzędzia (12.0 kg)",
		"Kontrabanda w podwójnym dnie (19.6 kg)",
		luggage.contraband_description
	)

	var t := TravelerData.new()
	t.case_id = "TEST-004"
	t.difficulty = 2
	t.archetype = TravelerData.Archetype.NERVOUS_SMUGGLER
	t.actual_full_name = "DMITRIJ TARASOW"
	t.actual_date_of_birth = "1984-11-28"
	t.actual_portrait_id = "portrait_m_04"
	t.actual_nationality_code = "VOS"
	t.spoken_purpose = "PRACA"
	t.dialogue_greeting = "Dzień dobry, jadę na budowę pod Rzeszów. Tylko stare ubrania w torbie."
	t.dialogue_interrogation = "Waga na pewno źle pokazuje, tam są tylko ciężkie klucze!"
	t.interrogation_lines = PackedStringArray([
		t.dialogue_interrogation,
		"To tylko domowe przetwory od teściowej w słoikach!",
	])
	t.reaction_accept = "Uff... Dzięki szefie!"
	t.reaction_reject = "No trudno, wracam..."
	t.reaction_detain = "Nie! Ktoś mi to podrzucił w autobusie!"
	t.is_wanted = false
	t.passport = passport
	t.luggage = luggage
	t.discrepancies = [disc]
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_DETAIN
	t.resolution_summary = "Zatrzymanie (ALARM) za próbę przemytu wykrytą na skanerze RTG."
	return t


static func _build_case_data_mismatch() -> TravelerData:
	var passport := _create_passport(
		"OST-220491",
		"OST",
		"Konsulat Ostlandii",
		"NATALIA SAWICKA",
		"1990-06-12",
		"K",
		"2024-01-10",
		"2034-01-09",
		"portrait_f_05",
		"TURYSTYCZNA",
		"TURYSTYKA",
		VALID_STAMP_CODE
	)
	var luggage := _create_clean_luggage(
		"BAG-1005",
		PackedStringArray(["Odzież", "Kosmetyki"]),
		8.0,
		8.1,
		"xray_clean_04"
	)

	var disc_dob := Discrepancy.create_entry(
		Discrepancy.DiscrepancyType.IDENTITY_MISMATCH,
		Discrepancy.Severity.REJECT_ONLY,
		"date_of_birth",
		"1995-06-12",
		passport.date_of_birth,
		"Podróżna podaje datę urodzenia 1995-06-12, natomiast w paszporcie widnieje 1990-06-12."
	)
	var disc_purpose := Discrepancy.create_entry(
		Discrepancy.DiscrepancyType.INVALID_VISA_OR_PURPOSE,
		Discrepancy.Severity.REJECT_ONLY,
		"declared_purpose",
		"PRACA",
		passport.visa_type,
		"Petentka deklaruje wjazd do pracy sezonowej na wizie turystycznej."
	)

	var t := TravelerData.new()
	t.case_id = "TEST-005"
	t.difficulty = 2
	t.archetype = TravelerData.Archetype.STANDARD
	t.actual_full_name = "NATALIA SAWICKA"
	t.actual_date_of_birth = "1995-06-12"
	t.actual_portrait_id = "portrait_f_05"
	t.actual_nationality_code = "OST"
	t.spoken_purpose = "PRACA"
	t.dialogue_greeting = "Dzień dobry, urodziłam się 12 czerwca 1995. Jadę podjąć pracę w magazynie."
	t.dialogue_interrogation = "Wiza turystyczna nie wystarcza na magazyn? A data w paszporcie to pewnie literówka urzędnika..."
	t.interrogation_lines = PackedStringArray([
		t.dialogue_interrogation,
		"W urzędzie się pomylili, przecież widać że wyglądam młodziej!",
	])
	t.reaction_accept = "Dziękuję, już biegnę na autobus!"
	t.reaction_reject = "No dobrze, wrócę z właściwą wizą..."
	t.reaction_detain = "Przecież to tylko błąd w dacie!"
	t.is_wanted = false
	t.passport = passport
	t.luggage = luggage
	t.discrepancies = [disc_dob, disc_purpose]
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_REJECT
	t.resolution_summary = "Odmowa wjazdu z powodu niezgodności daty urodzenia oraz celu podróży z wizą."
	return t


static func _build_procedural_valid(seq: int, difficulty: int, rng: RandomNumberGenerator) -> TravelerData:
	var t := _create_base_procedural_traveler(seq, difficulty, rng)
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_ACCEPT
	t.resolution_summary = "Odprawa prawidłowa — brak uchybień."
	return t


static func _build_procedural_wanted(seq: int, difficulty: int, rng: RandomNumberGenerator) -> TravelerData:
	var t := _create_base_procedural_traveler(seq, difficulty, rng)
	t.is_wanted = true
	t.wanted_warrant_id = "NAKAZ-%04d/26" % rng.randi_range(100, 999)
	t.wanted_reason = "Poszukiwany listem gończym."
	t.discrepancies.append(Discrepancy.create_entry(
		Discrepancy.DiscrepancyType.WANTED_PERSON,
		Discrepancy.Severity.DETAIN_REQUIRED,
		"wanted_registry",
		"BRAK_WPISU",
		t.wanted_warrant_id,
		"Podróżny widnieje w bazie poszukiwanych."
	))
	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_DETAIN
	t.resolution_summary = "Zatrzymanie podróżnego (ALARM) — osoba poszukiwana."
	return t


static func _build_procedural_reject(seq: int, difficulty: int, rng: RandomNumberGenerator) -> TravelerData:
	var t := _create_base_procedural_traveler(seq, difficulty, rng)
	var variant := rng.randi_range(0, 2)
	if variant == 0:
		t.passport.expiry_date = "2024-08-15"
		t.passport.generate_mrz()
		t.discrepancies.append(Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.EXPIRED_PASSPORT,
			Discrepancy.Severity.REJECT_ONLY,
			"expiry_date",
			">= %s" % SHIFT_DATE,
			t.passport.expiry_date,
			"Paszport przeterminowany."
		))
	elif variant == 1:
		t.archetype = TravelerData.Archetype.FORGER_SCAMMER
		t.passport.portrait_id = "portrait_mismatch_%02d" % rng.randi_range(10, 19)
		t.discrepancies.append(Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.PODMIENIONE_ZDJECIE,
			Discrepancy.Severity.REJECT_ONLY,
			"portrait_id",
			t.actual_portrait_id,
			t.passport.portrait_id,
			"Zdjęcie w paszporcie nie odpowiada wyglądowi podróżnego."
		))
	else:
		t.spoken_purpose = "PRACA"
		t.passport.visa_type = "TURYSTYCZNA"
		t.passport.declared_purpose = "TURYSTYKA"
		t.discrepancies.append(Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.INVALID_VISA_OR_PURPOSE,
			Discrepancy.Severity.REJECT_ONLY,
			"visa_type",
			"PRACOWNICZA",
			t.passport.visa_type,
			"Deklarowany cel (PRACA) jest niezgodny z posiadaną wizą turystyczną."
		))

	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_REJECT
	t.resolution_summary = "Odmowa wjazdu."
	return t


static func _build_procedural_detain(seq: int, difficulty: int, rng: RandomNumberGenerator) -> TravelerData:
	var t := _create_base_procedural_traveler(seq, difficulty, rng)
	var variant := rng.randi_range(0, 2)
	if variant == 0:
		return _build_procedural_wanted(seq, difficulty, rng)
	elif variant == 1:
		t.archetype = TravelerData.Archetype.NERVOUS_SMUGGLER
		t.luggage.contains_contraband = true
		t.luggage.contraband_type = LuggageScanData.ContrabandType.NARCOTICS
		t.luggage.measured_weight_kg = t.luggage.declared_weight_kg + 4.8
		t.luggage.xray_detected_items.append("PAKIETY_ORGANICZNE_W_PODSZEWCE")
		t.luggage.xray_image_id = "xray_contraband_proc"
		t.luggage.contraband_description = "Wykryto ukryte pakiety na skanie RTG."
		t.discrepancies.append(Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.SMUGGLING_CONTRABAND,
			Discrepancy.Severity.DETAIN_REQUIRED,
			"luggage_xray",
			"Bagaż czysty",
			"Kontrabanda na skanie RTG",
			t.luggage.contraband_description
		))
	else:
		t.passport.security_stamp_code = "FAKE-999"
		t.discrepancies.append(Discrepancy.create_entry(
			Discrepancy.DiscrepancyType.FORGED_STAMP,
			Discrepancy.Severity.DETAIN_REQUIRED,
			"security_stamp_code",
			VALID_STAMP_CODE,
			t.passport.security_stamp_code,
			"Sfałszowana pieczęć zabezpieczająca w dokumencie."
		))

	t.expected_resolution = TravelerData.ExpectedResolution.EXPECTED_DETAIN
	t.resolution_summary = "Zatrzymanie podróżnego (ALARM)."
	return t


static func _create_base_procedural_traveler(seq: int, difficulty: int, rng: RandomNumberGenerator) -> TravelerData:
	var is_female := rng.randf() < 0.5
	var sex := "K" if is_female else "M"
	var first_pool := _FIRST_NAMES_F if is_female else _FIRST_NAMES_M
	var first_name := first_pool[rng.randi_range(0, first_pool.size() - 1)]
	var last_name := _LAST_NAMES[rng.randi_range(0, _LAST_NAMES.size() - 1)]
	var full_name := "%s %s" % [first_name.to_upper(), last_name.to_upper()]
	var country := VALID_COUNTRIES[rng.randi_range(0, VALID_COUNTRIES.size() - 1)]
	var purpose := _PURPOSES[rng.randi_range(0, _PURPOSES.size() - 1)]
	var visa := String(_VISA_BY_PURPOSE[purpose])
	var birth_year := rng.randi_range(1965, 2002)
	var birth_month := rng.randi_range(1, 12)
	var birth_day := rng.randi_range(1, 28)
	var dob := "%04d-%02d-%02d" % [birth_year, birth_month, birth_day]
	var portrait_id := "portrait_%s_%02d" % ["f" if is_female else "m", rng.randi_range(1, 8)]
	var doc_num := "%s-%06d" % [country, rng.randi_range(100000, 999999)]

	var passport := _create_passport(
		doc_num,
		country,
		"Urząd Graniczny %s" % country,
		full_name,
		dob,
		sex,
		"2023-06-01",
		"2033-05-31",
		portrait_id,
		visa,
		purpose,
		VALID_STAMP_CODE
	)
	var weight := snappedf(rng.randf_range(6.0, 18.0), 0.1)
	var luggage := _create_clean_luggage(
		"BAG-%04d" % (2000 + seq),
		PackedStringArray(["Odzież", "Rzeczy osobiste"]),
		weight,
		snappedf(weight + rng.randf_range(-0.3, 0.4), 0.1),
		"xray_clean_01"
	)

	var t := TravelerData.new()
	t.case_id = "SHIFT-%03d" % seq
	t.difficulty = difficulty
	t.archetype = TravelerData.Archetype.STANDARD
	t.actual_full_name = full_name
	t.actual_date_of_birth = dob
	t.actual_portrait_id = portrait_id
	t.actual_nationality_code = country
	t.spoken_purpose = purpose
	t.dialogue_greeting = "Dzień dobry, przedstawiam dokumenty do kontroli."
	t.dialogue_interrogation = "Wszystkie dane w paszporcie i deklaracji są prawdziwe."
	t.interrogation_lines = PackedStringArray([
		t.dialogue_interrogation,
		"Bagaż spakowałem sam, nie wiozę nic zabronionego.",
	])
	t.reaction_accept = "Dziękuję, życzę spokojnej zmiany."
	t.reaction_reject = "Rozumiem, wrócę jak załatwię formalności."
	t.reaction_detain = "Zaraz, o co tutaj chodzi?!"
	t.is_wanted = false
	t.passport = passport
	t.luggage = luggage
	t.discrepancies = []
	return t


static func _create_passport(
	p_doc_number: String,
	p_country_code: String,
	p_authority: String,
	p_full_name: String,
	p_dob: String,
	p_sex: String,
	p_issue: String,
	p_expiry: String,
	p_portrait_id: String,
	p_visa_type: String,
	p_purpose: String,
	p_stamp_code: String
) -> PassportData:
	var p := PassportData.new()
	p.document_number = p_doc_number
	p.country_code = p_country_code
	p.issuing_authority = p_authority
	p.full_name = p_full_name
	p.date_of_birth = p_dob
	p.sex = p_sex
	p.issue_date = p_issue
	p.expiry_date = p_expiry
	p.portrait_id = p_portrait_id
	p.visa_type = p_visa_type
	p.declared_purpose = p_purpose
	p.security_stamp_code = p_stamp_code
	p.generate_mrz()
	return p


static func _create_clean_luggage(
	p_tag: String,
	p_declared: PackedStringArray,
	p_decl_weight: float,
	p_meas_weight: float,
	p_xray_id: String
) -> LuggageScanData:
	var l := LuggageScanData.new()
	l.baggage_tag_id = p_tag
	l.declared_items = p_declared
	l.declared_weight_kg = p_decl_weight
	l.measured_weight_kg = p_meas_weight
	l.xray_detected_items = p_declared.duplicate()
	l.xray_image_id = p_xray_id
	l.contains_contraband = false
	l.contraband_type = LuggageScanData.ContrabandType.NONE
	l.contraband_description = ""
	return l


static func _make_rng(seed_val: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	return rng
