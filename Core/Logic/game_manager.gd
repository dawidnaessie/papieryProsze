extends Node
## Warstwa Logiki Gry (Autoload: GameManager).
## Zarządza maszyną stanów zmiany, czasem, oceną decyzji i punktacją.
## Nie odwołuje się do żadnych węzłów UI ani sprzętu — komunikuje się wyłącznie
## przez InputRouter, DocumentDispatcher i własne sygnały domenowe.

enum ShiftState {
	IDLE,
	CALLING_NEXT,
	INSPECTING,
	DECISION_MADE,
	SHIFT_SUMMARY,
}

enum PlayerDecision {
	ACCEPT,
	REJECT,
	DETAIN,
}

signal state_changed(old_state: ShiftState, new_state: ShiftState)
signal shift_started(total_travelers: int, duration_seconds: float)
signal shift_timer_updated(remaining_seconds: float, total_seconds: float)
signal calling_next_traveler(index_one_based: int, total_travelers: int)
signal traveler_arrived(data: TravelerData)
signal interrogation_responded(response_text: String, data: TravelerData)
signal decision_evaluated(is_correct: bool, reason: String, decision: PlayerDecision, data: TravelerData)
signal shift_ended(summary: ShiftSummary)

const SCORE_CORRECT: int = 100
const SCORE_WRONG: int = -50

@export var default_shift_duration_sec: float = 240.0
@export var call_delay_sec: float = 0.25
@export var post_decision_delay_sec: float = 0.65

var current_state: ShiftState = ShiftState.IDLE
var current_traveler: TravelerData = null
var shift_queue: Array[TravelerData] = []
var current_index: int = -1

var score: int = 0
var correct_decisions: int = 0
var wrong_decisions: int = 0
var shift_duration_seconds: float = 240.0
var remaining_time_seconds: float = 240.0
var _shift_id: String = ""
var _decision_log: Array[Dictionary] = []
var _state_timer: float = -1.0
var _timer_emit_accum: float = 0.0
var _shift_active: bool = false


func _ready() -> void:
	InputRouter.req_next_traveler.connect(_on_req_next_traveler)
	InputRouter.req_accept.connect(_on_req_accept)
	InputRouter.req_reject.connect(_on_req_reject)
	InputRouter.req_alarm.connect(_on_req_alarm)
	InputRouter.req_interrogate.connect(_on_req_interrogate)


func _process(delta: float) -> void:
	if not _shift_active:
		return

	if current_state != ShiftState.SHIFT_SUMMARY and shift_duration_seconds > 0.0:
		remaining_time_seconds = maxf(0.0, remaining_time_seconds - delta)
		_timer_emit_accum += delta
		if _timer_emit_accum >= 0.1 or remaining_time_seconds <= 0.0:
			_timer_emit_accum = 0.0
			shift_timer_updated.emit(remaining_time_seconds, shift_duration_seconds)

		if remaining_time_seconds <= 0.0:
			_finish_shift(true)
			return

	if _state_timer > 0.0:
		_state_timer -= delta
		if _state_timer <= 0.0:
			_state_timer = -1.0
			_on_state_timer_elapsed()


func start_shift(
	use_test_suite_5: bool = false,
	difficulty: int = 1,
	seed_value: int = -1,
	duration_sec: float = -1.0,
	traveler_count: int = 6
) -> void:
	DocumentDispatcher.clear_traveler_documents()

	if use_test_suite_5:
		shift_queue = CaseGenerator.generate_test_suite_5()
	else:
		shift_queue = CaseGenerator.generate_shift_cases(traveler_count, difficulty, seed_value)

	current_index = -1
	current_traveler = null
	score = 0
	correct_decisions = 0
	wrong_decisions = 0
	_decision_log.clear()
	_state_timer = -1.0
	_timer_emit_accum = 0.0

	shift_duration_seconds = default_shift_duration_sec if duration_sec < 0.0 else duration_sec
	remaining_time_seconds = shift_duration_seconds
	_shift_id = "ZM-%d" % Time.get_unix_time_from_system()
	_shift_active = true

	_set_state(ShiftState.IDLE)
	shift_started.emit(shift_queue.size(), shift_duration_seconds)
	if shift_duration_seconds > 0.0:
		shift_timer_updated.emit(remaining_time_seconds, shift_duration_seconds)


func reset_to_idle() -> void:
	_shift_active = false
	_state_timer = -1.0
	current_traveler = null
	current_index = -1
	shift_queue.clear()
	DocumentDispatcher.clear_traveler_documents()
	_set_state(ShiftState.IDLE)


func get_state_name(state: ShiftState = current_state) -> String:
	match state:
		ShiftState.IDLE:
			return "IDLE"
		ShiftState.CALLING_NEXT:
			return "CALLING_NEXT"
		ShiftState.INSPECTING:
			return "INSPECTING"
		ShiftState.DECISION_MADE:
			return "DECISION_MADE"
		ShiftState.SHIFT_SUMMARY:
			return "SHIFT_SUMMARY"
	return "UNKNOWN"


func get_decision_name(decision: PlayerDecision) -> String:
	match decision:
		PlayerDecision.ACCEPT:
			return "ACCEPT"
		PlayerDecision.REJECT:
			return "REJECT"
		PlayerDecision.DETAIN:
			return "DETAIN"
	return "UNKNOWN"


func get_processed_count() -> int:
	return _decision_log.size()


func get_total_travelers() -> int:
	return shift_queue.size()


func _on_req_next_traveler() -> void:
	if not _shift_active:
		return

	if current_state == ShiftState.DECISION_MADE:
		_state_timer = -1.0
		if current_index + 1 >= shift_queue.size():
			_finish_shift(false)
			return
		_begin_calling_next()
		return

	if current_state == ShiftState.IDLE:
		if current_index + 1 >= shift_queue.size():
			_finish_shift(false)
			return
		_begin_calling_next()


func _on_req_interrogate() -> void:
	if current_state != ShiftState.INSPECTING or current_traveler == null:
		return
	interrogation_responded.emit(current_traveler.dialogue_interrogation, current_traveler)


func _on_req_accept() -> void:
	_submit_decision(PlayerDecision.ACCEPT)


func _on_req_reject() -> void:
	_submit_decision(PlayerDecision.REJECT)


func _on_req_alarm() -> void:
	_submit_decision(PlayerDecision.DETAIN)


func _begin_calling_next() -> void:
	DocumentDispatcher.clear_traveler_documents()
	current_index += 1
	current_traveler = shift_queue[current_index]
	_set_state(ShiftState.CALLING_NEXT)
	calling_next_traveler.emit(current_index + 1, shift_queue.size())

	if call_delay_sec <= 0.0:
		_enter_inspecting()
	else:
		_state_timer = call_delay_sec


func _enter_inspecting() -> void:
	if current_traveler == null:
		return
	_set_state(ShiftState.INSPECTING)
	DocumentDispatcher.dispatch_traveler_documents(current_traveler)
	traveler_arrived.emit(current_traveler)


func _submit_decision(decision: PlayerDecision) -> void:
	if current_state != ShiftState.INSPECTING or current_traveler == null:
		return

	var expected_decision := _map_expected_to_player(current_traveler.expected_resolution)
	var is_correct := decision == expected_decision
	var reason := _build_evaluation_reason(is_correct, decision, expected_decision, current_traveler)

	if is_correct:
		correct_decisions += 1
		score += SCORE_CORRECT
	else:
		wrong_decisions += 1
		score += SCORE_WRONG

	_decision_log.append({
		"case_id": current_traveler.case_id,
		"traveler_name": current_traveler.actual_full_name,
		"expected": get_decision_name(expected_decision),
		"player_decision": get_decision_name(decision),
		"is_correct": is_correct,
		"reason": reason,
	})

	_set_state(ShiftState.DECISION_MADE)
	decision_evaluated.emit(is_correct, reason, decision, current_traveler)

	if post_decision_delay_sec <= 0.0:
		_advance_after_decision()
	else:
		_state_timer = post_decision_delay_sec


func _on_state_timer_elapsed() -> void:
	match current_state:
		ShiftState.CALLING_NEXT:
			_enter_inspecting()
		ShiftState.DECISION_MADE:
			_advance_after_decision()


func _advance_after_decision() -> void:
	DocumentDispatcher.clear_traveler_documents()
	if current_index + 1 >= shift_queue.size():
		_finish_shift(false)
	else:
		current_traveler = null
		_set_state(ShiftState.IDLE)


func _finish_shift(timed_out: bool) -> void:
	_shift_active = false
	_state_timer = -1.0
	current_traveler = null
	DocumentDispatcher.clear_traveler_documents()
	_set_state(ShiftState.SHIFT_SUMMARY)

	var summary := ShiftSummary.new()
	summary.shift_id = _shift_id
	summary.total_travelers = shift_queue.size()
	summary.processed_count = _decision_log.size()
	summary.correct_decisions = correct_decisions
	summary.wrong_decisions = wrong_decisions
	summary.score = score
	summary.time_limit_seconds = shift_duration_seconds
	summary.elapsed_seconds = (
		shift_duration_seconds - remaining_time_seconds
		if shift_duration_seconds > 0.0
		else 0.0
	)
	summary.ended_by_timeout = timed_out
	summary.decision_log = _decision_log.duplicate(true)
	summary.compute_grade()

	DocumentDispatcher.dispatch_shift_summary(summary)
	shift_ended.emit(summary)


func _set_state(new_state: ShiftState) -> void:
	if current_state == new_state:
		return
	var old_state := current_state
	current_state = new_state
	state_changed.emit(old_state, new_state)


func _map_expected_to_player(expected: TravelerData.ExpectedResolution) -> PlayerDecision:
	match expected:
		TravelerData.ExpectedResolution.EXPECTED_ACCEPT:
			return PlayerDecision.ACCEPT
		TravelerData.ExpectedResolution.EXPECTED_REJECT:
			return PlayerDecision.REJECT
		TravelerData.ExpectedResolution.EXPECTED_DETAIN:
			return PlayerDecision.DETAIN
	return PlayerDecision.REJECT


func _build_evaluation_reason(
	is_correct: bool,
	decision: PlayerDecision,
	expected: PlayerDecision,
	traveler: TravelerData
) -> String:
	if is_correct:
		return "Poprawna decyzja (%s): %s" % [get_decision_name(decision), traveler.resolution_summary]

	var details: PackedStringArray = PackedStringArray()
	for disc in traveler.discrepancies:
		details.append(disc.description)

	var detail_text := "; ".join(details) if not details.is_empty() else "Brak uchybień w dokumentach i bagażu."
	return "Błąd! Wybrano %s zamiast %s. Powód: %s" % [
		get_decision_name(decision),
		get_decision_name(expected),
		detail_text,
	]
