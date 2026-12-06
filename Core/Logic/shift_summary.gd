class_name ShiftSummary
extends Resource
## Podsumowanie zakończonej zmiany celnika (używane przez UI oraz ThermalPrinterAdapter).

@export var shift_id: String = ""
@export var total_travelers: int = 0
@export var processed_count: int = 0
@export var correct_decisions: int = 0
@export var wrong_decisions: int = 0
@export var score: int = 0
@export var elapsed_seconds: float = 0.0
@export var time_limit_seconds: float = 0.0
@export var ended_by_timeout: bool = false
@export var grade: String = ""

@export_group("Korupcja i osiągnięcia")
@export var bribers_caught: int = 0
@export var smugglers_caught: int = 0
@export var bribes_taken: int = 0
@export var dirty_cash_pln: int = 0
@export var corruption_risk: int = 0
@export var caught_by_provocation: bool = false
@export var audit_triggered: bool = false
@export var audit_result: String = "BRAK_ZARZUTOW"
@export var rank_title: String = ""

@export var decision_log: Array[Dictionary] = []


func compute_grade() -> String:
	if processed_count == 0:
		grade = "BRAK_DANYCH"
		rank_title = "NOWICJUSZ"
		audit_triggered = false
		audit_result = "BRAK_ZARZUTOW"
		return grade

	var accuracy := float(correct_decisions) / float(maxi(total_travelers, 1))
	if ended_by_timeout and processed_count < total_travelers:
		if accuracy >= 0.8 and processed_count >= total_travelers - 1:
			grade = "DOBRA"
		else:
			grade = "PRZEKROCZONO_CZAS"
	elif accuracy >= 0.99:
		grade = "WZOROWA"
	elif accuracy >= 0.75:
		grade = "DOBRA"
	elif accuracy >= 0.50:
		grade = "WYMAGA_POPRAWY"
	else:
		grade = "NAGANA"

	# Audyt Kontroli Wewnętrznej i rangi końcowe
	if caught_by_provocation:
		audit_triggered = true
		audit_result = "WPADKA KONTROLI WEWNĘTRZNEJ!"
		grade = "DYSCYPLINARKA"
		rank_title = "ARESZTOWANY (CBA)"
	elif bribes_taken >= 2:
		audit_triggered = true
		audit_result = "ZATRZYMANY PRZEZ CBA / KORUPCJA!"
		grade = "KORUPCJA"
		rank_title = "ARESZTOWANY (CBA)"
	elif bribes_taken == 1:
		audit_triggered = false
		audit_result = "PODEJRZENIE KORUPCYJNE"
		rank_title = "ŚLISKI CELNIK"
	elif bribers_caught >= 1 and wrong_decisions == 0:
		audit_triggered = false
		audit_result = "WZOROWA UCZCIWOŚĆ"
		rank_title = "NIEPRZEKUPNY"
	elif grade == "WZOROWA":
		audit_triggered = false
		audit_result = "BRAK_ZARZUTOW"
		rank_title = "ŻELAZNY STRAŻNIK"
	elif grade == "DOBRA":
		audit_triggered = false
		audit_result = "BRAK_ZARZUTOW"
		rank_title = "DYPLOMATYCZNY"
	else:
		audit_triggered = false
		audit_result = "BRAK_ZARZUTOW"
		rank_title = "SŁUŻBISTA NA PRÓBIE"

	return grade


func to_dict() -> Dictionary:
	return {
		"shift_id": shift_id,
		"total_travelers": total_travelers,
		"processed_count": processed_count,
		"correct_decisions": correct_decisions,
		"wrong_decisions": wrong_decisions,
		"score": score,
		"elapsed_seconds": snappedf(elapsed_seconds, 0.1),
		"time_limit_seconds": snappedf(time_limit_seconds, 0.1),
		"ended_by_timeout": ended_by_timeout,
		"grade": grade,
		"rank_title": rank_title,
		"bribers_caught": bribers_caught,
		"smugglers_caught": smugglers_caught,
		"bribes_taken": bribes_taken,
		"dirty_cash_pln": dirty_cash_pln,
		"corruption_risk": corruption_risk,
		"audit_triggered": audit_triggered,
		"audit_result": audit_result,
		"decision_log": decision_log.duplicate(true),
	}
