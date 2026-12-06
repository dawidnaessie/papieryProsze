extends Node
## Warstwa Logiki Gry (Autoload: GameManager).
## Zarządza maszyną stanów zmiany, czasem, oceną decyzji, łapówkami, punktacją i audytem.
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
signal bribe_offered(traveler: TravelerData, amount_pln: int, whisper_text: String)
signal bribe_accepted(traveler: TravelerData, amount_pln: int, total_dirty_cash: int)
signal bribe_caught_bonus(traveler: TravelerData, bonus_points: int)
signal decision_evaluated(is_correct: bool, reason: String, decision: PlayerDecision, data: TravelerData)
signal shift_ended(summary: ShiftSummary)

const SCORE_CORRECT: int = 100
const SCORE_WRONG: int = -50
const SCORE_BRIBE_CATCH_BONUS: int = 150

@export var default_shift_duration_sec: float = 240.0
@export var call_delay_sec: float = 0.25
@export var post_decision_delay_sec: float = 0.65
@export var bribe_trigger_delay_sec: float = 6.0

var current_state: ShiftState = ShiftState.IDLE
var current_traveler: TravelerData = null
var shift_queue: Array[TravelerData] = []
var current_index: int = -1

var score: int = 0
var correct_decisions: int = 0
var wrong_decisions: int = 0
var dirty_cash_pln: int = 0
var bribes_taken_count: int = 0
var bribers_caught_count: int = 0
var smugglers_caught_count: int = 0
var corruption_risk: int = 0
var caught_by_provocation: bool = false

var shift_duration_seconds: float = 240.0
var remaining_time_seconds: float = 240.0
var _shift_id: String = ""
var _decision_log: Array[Dictionary] = []
var _state_timer: float = -1.0
var _bribe_timer: float = -1.0
var _timer_emit_accum: float = 0.0
var _shift_active: bool = false

var _interrogate_count: int = 0
var _current_bribe_offered: bool = false
var _current_bribe_taken: bool = false


func _ready() -> void:
	InputRouter.req_next_traveler.connect(_on_req_next_traveler)
	InputRouter.req_accept.connect(_on_req_accept)
	InputRouter.req_reject.connect(_on_req_reject)
	InputRouter.req_alarm.connect(_on_req_alarm)
	InputRouter.req_interrogate.connect(_on_req_interrogate)
	InputRouter.req_accept_bribe.connect(_on_req_accept_bribe)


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

	if current_state == ShiftState.INSPECTING and _bribe_timer > 0.0:
		_bribe_timer -= delta
		if _bribe_timer <= 0.0:
			_bribe_timer = -1.0
			_trigger_bribe_offer()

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
	var cases := (
		CaseGenerator.generate_test_suite_5()
		if use_test_suite_5
		else CaseGenerator.generate_shift_cases(traveler_count, difficulty, seed_value)
	)
	start_custom_shift(cases, duration_sec)


func start_custom_shift(custom_cases: Array[TravelerData], duration_sec: float = -1.0) -> void:
	DocumentDispatcher.clear_traveler_documents()

	shift_queue = custom_cases.duplicate()
	current_index = -1
	current_traveler = null
	score = 0
	correct_decisions = 0
	wrong_decisions = 0
	dirty_cash_pln = 0
	bribes_taken_count = 0
	bribers_caught_count = 0
	smugglers_caught_count = 0
	corruption_risk = 0
	caught_by_provocation = false

	_decision_log.clear()
	_state_timer = -1.0
	_bribe_timer = -1.0
	_timer_emit_accum = 0.0
	_interrogate_count = 0
	_current_bribe_offered = false
	_current_bribe_taken = false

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
	_bribe_timer = -1.0
	current_traveler = null
	current_index = -1
	_current_bribe_offered = false
	_current_bribe_taken = false
	shift_queue.clear()
	DocumentDispatcher.clear_traveler_documents()
	_set_state(ShiftState.IDLE)


func is_current_bribe_offered() -> bool:
	return _current_bribe_offered


func is_current_bribe_taken() -> bool:
	return _current_bribe_taken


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
	var response := current_traveler.get_interrogation_response(_interrogate_count)
	_interrogate_count += 1
	interrogation_responded.emit(response, current_traveler)

	if current_traveler.can_bribe and not _current_bribe_offered:
		_bribe_timer = -1.0
		_trigger_bribe_offer()


func _on_req_accept_bribe() -> void:
	if current_state != ShiftState.INSPECTING or current_traveler == null:
		return
	if not _current_bribe_offered or _current_bribe_taken:
		return

	_current_bribe_taken = true
	dirty_cash_pln += current_traveler.bribe_amount_pln
	bribes_taken_count += 1
	corruption_risk += 1
	if current_traveler.is_undercover_provocation:
		caught_by_provocation = true

	bribe_accepted.emit(current_traveler, current_traveler.bribe_amount_pln, dirty_cash_pln)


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
	_interrogate_count = 0
	_current_bribe_offered = false
	_current_bribe_taken = false
	_bribe_timer = -1.0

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

	if current_traveler.can_bribe and bribe_trigger_delay_sec > 0.0:
		_bribe_timer = bribe_trigger_delay_sec


func _trigger_bribe_offer() -> void:
	if current_state != ShiftState.INSPECTING or current_traveler == null:
		return
	if not current_traveler.can_bribe or _current_bribe_offered:
		return
	_current_bribe_offered = true
	_bribe_timer = -1.0
	var whisper := current_traveler.bribe_whisper
	if whisper.is_empty():
		whisper = "Dogadamy się... tu jest mały prezent na kawę."
	bribe_offered.emit(current_traveler, current_traveler.bribe_amount_pln, whisper)


func _submit_decision(decision: PlayerDecision) -> void:
	if current_state != ShiftState.INSPECTING or current_traveler == null:
		return

	_bribe_timer = -1.0
	var expected_decision := _map_expected_to_player(current_traveler.expected_resolution)
	var is_correct := decision == expected_decision
	var bonus_pts := 0
	var reason := ""

	if _current_bribe_taken and decision == PlayerDecision.ACCEPT:
		# Gracz wziął łapówkę i wpuścił petenta: brak kary punktowej przy okienku, ryzyko audytu
		is_correct = true
		correct_decisions += 1
		reason = "Przyjęto łapówkę (%d zł) — wpuszczono podróżnego mimo uchybień." % current_traveler.bribe_amount_pln
	elif _current_bribe_offered and not _current_bribe_taken and decision == PlayerDecision.DETAIN:
		# Zgłoszenie próby przekupstwa przez ALARM daje premię za uczciwość +150 pkt!
		is_correct = true
		correct_decisions += 1
		bribers_caught_count += 1
		bonus_pts = SCORE_BRIBE_CATCH_BONUS
		score += SCORE_CORRECT + bonus_pts
		reason = "PREMIA ZA UCZCIWOŚĆ (+%d pkt)! Zatrzymano próbę przekupstwa." % (SCORE_CORRECT + bonus_pts)
		bribe_caught_bonus.emit(current_traveler, bonus_pts)
	else:
		if is_correct:
			correct_decisions += 1
			score += SCORE_CORRECT
		else:
			wrong_decisions += 1
			score += SCORE_WRONG
		reason = _build_evaluation_reason(is_correct, decision, expected_decision, current_traveler)

	if is_correct and decision == PlayerDecision.DETAIN and current_traveler.luggage != null and current_traveler.luggage.contains_contraband:
		smugglers_caught_count += 1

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
	_bribe_timer = -1.0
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
	summary.bribers_caught = bribers_caught_count
	summary.smugglers_caught = smugglers_caught_count
	summary.bribes_taken = bribes_taken_count
	summary.dirty_cash_pln = dirty_cash_pln
	summary.corruption_risk = corruption_risk
	summary.caught_by_provocation = caught_by_provocation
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
