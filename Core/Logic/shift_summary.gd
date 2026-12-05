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
@export var decision_log: Array[Dictionary] = []


func compute_grade() -> String:
	if processed_count == 0:
		grade = "BRAK_DANYCH"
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
		"decision_log": decision_log.duplicate(true),
	}
