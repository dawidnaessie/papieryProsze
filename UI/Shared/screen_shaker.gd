class_name ScreenShaker
extends Node
## Prosty, niezależny kontroler drgań ekranu (Screen Shake) dla wybranego węzła Control.

@export var target_control: Control = null

var _intensity: float = 0.0
var _duration: float = 0.0
var _elapsed: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	if target_control == null and get_parent() is Control:
		target_control = get_parent() as Control


func shake(intensity: float = 5.0, duration: float = 0.18) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_intensity = maxf(_intensity, intensity)
	_duration = maxf(_duration - _elapsed, duration)
	_elapsed = 0.0


func _process(delta: float) -> void:
	if target_control == null or not is_instance_valid(target_control):
		return
	if _duration <= 0.0:
		return

	_elapsed += delta
	if _elapsed >= _duration:
		_duration = 0.0
		_intensity = 0.0
		target_control.position = Vector2.ZERO
		return

	var falloff := 1.0 - (_elapsed / _duration)
	var amp := _intensity * falloff
	target_control.position = Vector2(
		roundf(_rng.randf_range(-amp, amp)),
		roundf(_rng.randf_range(-amp, amp))
	)
