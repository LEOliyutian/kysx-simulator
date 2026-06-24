class_name TimeEngine
extends RefCounted

var elapsed_seconds := 0.0
var elapsed_minutes := 0.0
var time_pressure := 24.0

func reset() -> void:
	elapsed_seconds = 0.0
	elapsed_minutes = 0.0
	time_pressure = 24.0

func advance(delta: float, pressure_rate: float) -> void:
	elapsed_seconds += delta
	elapsed_minutes = elapsed_seconds / 60.0
	time_pressure = clampf(time_pressure + delta * pressure_rate, 0.0, 100.0)

func snapshot() -> Dictionary:
	return {
		"elapsed_seconds": elapsed_seconds,
		"elapsed_minutes": elapsed_minutes,
		"time_pressure": time_pressure
	}
