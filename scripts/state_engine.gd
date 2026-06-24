class_name StateEngine
extends RefCounted

var route_progress := 0.0
var energy := 100.0
var focus := 72.0
var visibility := 72.0
var slope_angle := 34.0
var risk_score := 28.0
var caution_bias := 55.0
var wind_speed_kmh := 30.0
var new_snow_cm := 22.0
var wind_slab_signal := 18.0
var leeward_loading := 12.0

func reset() -> void:
	route_progress = 0.0
	energy = 100.0
	focus = 72.0
	visibility = 72.0
	slope_angle = 34.0
	risk_score = 28.0
	caution_bias = 55.0
	wind_speed_kmh = 30.0
	new_snow_cm = 22.0
	wind_slab_signal = 18.0
	leeward_loading = 12.0

func progress_rate() -> float:
	return maxf(4.0, (visibility / 30.0) + (caution_bias / 20.0) - (slope_angle / 35.0))

func energy_drain_rate() -> float:
	return 3.0 + (slope_angle / 18.0) + ((100.0 - visibility) / 28.0)

func focus_drain_rate() -> float:
	return 1.4 + ((100.0 - visibility) / 42.0) + ((100.0 - caution_bias) / 80.0)

func risk_delta_rate() -> float:
	return ((slope_angle - 28.0) / 10.0) + ((100.0 - caution_bias) / 40.0) - (visibility / 80.0)

func advance_traverse(delta: float) -> void:
	route_progress = min(route_progress + delta * progress_rate(), 100.0)
	energy = max(energy - delta * energy_drain_rate(), 0.0)
	focus = max(focus - delta * focus_drain_rate(), 0.0)
	risk_score = clampf(risk_score + delta * risk_delta_rate(), 0.0, 100.0)

func advance_retreat(delta: float) -> void:
	route_progress = min(route_progress + delta * max(progress_rate() * 0.65, 2.0), 100.0)
	energy = max(energy - delta * max(energy_drain_rate() * 0.72, 1.8), 0.0)
	focus = max(focus - delta * 0.8, 0.0)
	risk_score = clampf(risk_score - delta * 1.4, 0.0, 100.0)

func snapshot() -> Dictionary:
	return {
		"route": {
			"progress": route_progress
		},
		"participant": {
			"energy": energy,
			"focus": focus
		},
		"world": {
			"visibility": visibility,
			"slope_angle": slope_angle,
			"risk_score": risk_score,
			"wind_speed_kmh": wind_speed_kmh,
			"new_snow_cm": new_snow_cm,
			"wind_slab_signal": wind_slab_signal,
			"leeward_loading": leeward_loading
		},
		"pressure": {
			"caution_bias": caution_bias
		}
	}
