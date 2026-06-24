class_name SimulatorEngine
extends RefCounted

const TimeEngineScript = preload("res://scripts/time_engine.gd")
const StateEngineScript = preload("res://scripts/state_engine.gd")
const EventEngineScript = preload("res://scripts/event_engine.gd")

const DEFAULT_SCENARIO := {
	"id": "intro-ridge",
	"title": "风脊横切训练",
	"description": "在风载脊线与横切暴露中维持部署纪律，观察能见度、坡度和体能如何一起改变推进代价。",
	"goal": "在体能跌破 25 之前到达最后返程点。",
	"waypoints": ["出发点", "林线口", "风板带", "脊线观察点", "返程沟槽"],
	"role_name": "林越",
	"role_title": "山地训练领队",
	"role_brief": "你负责路线部署、节奏控制和撤退纪律。",
	"mission_tone": "先把风载脊线走成一条可复盘的路线。",
	"opening_line": "我们先稳住节奏，不用急着把窗口吃满。"
}

var scenario: Dictionary = DEFAULT_SCENARIO.duplicate(true)
var phase := "deployment"
var simulation_running := false
var simulation_finished := false
var retreat_committed := false
var retreat_reason := ""
var active_decision := {}
var last_decision_result := {}
var review_summary := {}
var event_log: PackedStringArray = PackedStringArray()
var deployment := {}
var setup_profile := {
	"theme_id": "ski-mountaineering",
	"equipment_ids": PackedStringArray(["axe", "crampons", "avalanche-kit"]),
	"route_analysis": {},
	"drawn_route_points": []
}

var time_engine = TimeEngineScript.new()
var state_engine = StateEngineScript.new()
var event_engine = EventEngineScript.new()

var state := {}

func _init() -> void:
	reset()

func reset() -> void:
	phase = "deployment"
	simulation_running = false
	simulation_finished = false
	retreat_committed = false
	retreat_reason = ""
	active_decision = {}
	last_decision_result = {}
	review_summary = {}
	time_engine.reset()
	state_engine.reset()
	event_engine.reset(state_engine)
	deployment = {
		"start_time": "05:30",
		"turn_around_time": "11:00",
		"estimated_duration_minutes": 300.0,
		"exit_rule": "一旦风险和体能同时偏离部署预估，立即转入下撤。",
		"commitment": "先部署，再推进，再收尾。"
	}
	event_log = PackedStringArray(["系统已就绪。", "等待开始本轮训练。"])
	_sync_state()

func _sync_state() -> void:
	state = state_engine.snapshot()
	state["time"] = time_engine.snapshot()

func set_scenario(next_scenario: Dictionary) -> void:
	scenario = next_scenario.duplicate(true)
	reset()
	append_log("场景切换为 %s。" % scenario.get("title", "未知场景"))

func apply_setup_configuration(config: Dictionary) -> void:
	setup_profile = {
		"theme_id": str(config.get("theme_id", "ski-mountaineering")),
		"equipment_ids": PackedStringArray(config.get("equipment_ids", PackedStringArray())),
		"route_analysis": config.get("route_analysis", {}),
		"drawn_route_points": config.get("drawn_route_points", [])
	}

	var theme_id := str(setup_profile.get("theme_id", "ski-mountaineering"))
	match theme_id:
		"climbing":
			state_engine.slope_angle = 41.0
			state_engine.visibility = 78.0
			state_engine.caution_bias = 58.0
			state_engine.wind_speed_kmh = 18.0
			state_engine.new_snow_cm = 8.0
			deployment["start_time"] = "04:45"
			deployment["turn_around_time"] = "12:30"
		"rescue":
			state_engine.slope_angle = 30.0
			state_engine.visibility = 62.0
			state_engine.caution_bias = 64.0
			state_engine.wind_speed_kmh = 22.0
			state_engine.new_snow_cm = 16.0
			deployment["start_time"] = "06:10"
			deployment["turn_around_time"] = "10:40"
		"ski-mountaineering":
			state_engine.slope_angle = 32.0
			state_engine.visibility = 70.0
			state_engine.caution_bias = 58.0
			state_engine.wind_speed_kmh = 28.0
			state_engine.new_snow_cm = 18.0
			deployment["start_time"] = "05:20"
			deployment["turn_around_time"] = "10:50"
		_:
			state_engine.slope_angle = 34.0
			state_engine.visibility = 72.0
			state_engine.caution_bias = 55.0
			state_engine.wind_speed_kmh = 30.0
			state_engine.new_snow_cm = 22.0
			deployment["start_time"] = "05:30"
			deployment["turn_around_time"] = "11:00"

	var equipment_ids: PackedStringArray = setup_profile.get("equipment_ids", PackedStringArray())
	if equipment_ids.has("avalanche-kit"):
		state_engine.focus = clampf(state_engine.focus + 6.0, 0.0, 100.0)
		state_engine.caution_bias = clampf(state_engine.caution_bias + 6.0, 0.0, 100.0)
	if equipment_ids.has("rope"):
		state_engine.risk_score = clampf(state_engine.risk_score - 3.0, 0.0, 100.0)
		state_engine.energy = clampf(state_engine.energy - 4.0, 0.0, 100.0)
	if equipment_ids.has("ice-screws"):
		state_engine.focus = clampf(state_engine.focus + 4.0, 0.0, 100.0)
		state_engine.energy = clampf(state_engine.energy - 2.0, 0.0, 100.0)
	if equipment_ids.has("radio"):
		state_engine.focus = clampf(state_engine.focus + 3.0, 0.0, 100.0)
		state_engine.visibility = clampf(state_engine.visibility + 4.0, 0.0, 100.0)
	if not equipment_ids.has("crampons"):
		state_engine.risk_score = clampf(state_engine.risk_score + 8.0, 0.0, 100.0)
	if not equipment_ids.has("axe"):
		state_engine.focus = clampf(state_engine.focus - 8.0, 0.0, 100.0)
		state_engine.risk_score = clampf(state_engine.risk_score + 6.0, 0.0, 100.0)

	var route_analysis: Dictionary = setup_profile.get("route_analysis", {})
	var hazard_crossings := int(route_analysis.get("hazard_crossings", 0))
	var hazard_exposure_ratio := float(route_analysis.get("hazard_exposure_ratio", 0.0))
	var exposure_seconds_estimate := float(route_analysis.get("exposure_seconds_estimate", 0.0))
	var mitigation_score := float(route_analysis.get("mitigation_score", 0.0))

	if hazard_crossings > 0 or hazard_exposure_ratio > 0.0:
		state_engine.risk_score = clampf(state_engine.risk_score + hazard_crossings * 6.0 + hazard_exposure_ratio * 18.0 - mitigation_score * 5.0, 0.0, 100.0)
		state_engine.focus = clampf(state_engine.focus - hazard_exposure_ratio * 12.0 + mitigation_score * 4.0, 0.0, 100.0)
		state_engine.wind_slab_signal = clampf(state_engine.wind_slab_signal + hazard_exposure_ratio * 14.0, 0.0, 100.0)
		state_engine.leeward_loading = clampf(state_engine.leeward_loading + hazard_exposure_ratio * 10.0, 0.0, 100.0)
		state_engine.caution_bias = clampf(state_engine.caution_bias + mitigation_score * 6.0 - hazard_crossings * 2.0, 0.0, 100.0)

	append_log("部署已写入：主题 %s，装备 %d 件，风险区穿越 %d 次，估计暴露 %.0f 秒。" % [
		theme_id,
		equipment_ids.size(),
		hazard_crossings,
		exposure_seconds_estimate
	])
	_sync_state()

func apply_web_bootstrap(data: Dictionary) -> void:
	reset()
	if data.has("scenario") and data["scenario"] is Dictionary:
		scenario = (data["scenario"] as Dictionary).duplicate(true)
	if data.has("params") and data["params"] is Dictionary:
		var params: Dictionary = data["params"]
		set_visibility(float(params.get("visibility", state_engine.visibility)))
		set_slope(float(params.get("slope_angle", state_engine.slope_angle)))
		set_caution(float(params.get("caution_bias", state_engine.caution_bias)))
	append_log("已同步网页部署参数。")
	_sync_state()

func confirm_deployment() -> void:
	if phase != "deployment":
		return
	phase = "observation"
	append_log("部署已锁定，进入观察阶段。")

func finish_observation() -> void:
	if phase != "observation":
		return
	phase = "traverse"
	state_engine.focus = clampf(state_engine.focus + 4.0, 0.0, 100.0)
	append_log("Observation 完成，进入推进阶段。")
	_sync_state()

func start() -> void:
	if simulation_finished:
		return
	if phase == "deployment":
		confirm_deployment()
	if phase == "observation":
		finish_observation()
	if phase == "review":
		return
	if phase == "decision":
		return
	simulation_running = true
	append_log("开始推进本轮训练。")

func pause() -> void:
	simulation_running = false
	append_log("训练已暂停，等待下一步。")

func step_once() -> void:
	if simulation_finished:
		return
	if phase == "deployment":
		confirm_deployment()
		return
	if phase == "observation":
		finish_observation()
		return
	if phase == "decision":
		return
	if phase == "retreat":
		advance_retreat(1.0)
		return
	advance_traverse(1.0)

func process_tick(delta: float) -> void:
	if not simulation_running:
		return
	match phase:
		"traverse":
			advance_traverse(delta)
		"retreat":
			advance_retreat(delta)

func advance_traverse(delta: float) -> void:
	time_engine.advance(delta, 0.45)
	state_engine.advance_traverse(delta)
	event_engine.apply_wind_slab_chain(state_engine, time_engine, event_log)

	if event_engine.should_offer_wind_slab_decision(state_engine, time_engine):
		simulation_running = false
		phase = "decision"
		active_decision = event_engine.build_wind_slab_decision(state_engine)
		append_log("Wind Slab 决策节点出现：你必须决定是否承认背风加载。")
		_sync_state()
		return

	if not retreat_committed and event_engine.should_commit_retreat(state_engine, time_engine):
		retreat_committed = true
		retreat_reason = event_engine.retreat_reason(state_engine)
		phase = "retreat"
		append_log("进入下撤阶段：%s" % retreat_reason)
		_sync_state()
		return

	if state_engine.route_progress >= 100.0 or state_engine.energy <= 0.0:
		enter_review()
		return

	_sync_state()

func advance_retreat(delta: float) -> void:
	time_engine.advance(delta * 1.2, 0.36)
	state_engine.advance_retreat(delta)
	event_engine.apply_wind_slab_chain(state_engine, time_engine, event_log, false)
	if state_engine.route_progress >= 100.0 or state_engine.energy <= 0.0:
		enter_review()
		return
	_sync_state()

func resolve_active_decision(choice_id: String) -> void:
	if phase != "decision":
		return
	last_decision_result = event_engine.apply_wind_slab_decision(state_engine, choice_id)
	append_log("已锁定决策：%s" % last_decision_result.get("choice", choice_id))
	append_log(str(last_decision_result.get("feedback", "")))
	active_decision = {}
	phase = "traverse"
	if event_engine.should_commit_retreat(state_engine, time_engine):
		retreat_committed = true
		retreat_reason = event_engine.retreat_reason(state_engine)
		phase = "retreat"
		append_log("决策后立即转入下撤：%s" % retreat_reason)
	_sync_state()

func enter_review() -> void:
	simulation_running = false
	simulation_finished = true
	phase = "review"
	review_summary = event_engine.build_wind_slab_review(state_engine, retreat_committed, retreat_reason, last_decision_result)
	append_log("本轮训练结束，进入复盘。")
	_sync_state()

func set_visibility(value: float) -> void:
	state_engine.visibility = value
	_sync_state()

func set_slope(value: float) -> void:
	state_engine.slope_angle = value
	_sync_state()

func set_caution(value: float) -> void:
	state_engine.caution_bias = value
	_sync_state()

func phase_label() -> String:
	match phase:
		"deployment":
			return "部署阶段"
		"observation":
			return "观察阶段"
		"decision":
			return "决策节点"
		"traverse":
			return "推进阶段"
		"retreat":
			return "下撤阶段"
		"review":
			return "复盘阶段"
		_:
			return "未知阶段"

func result_summary() -> String:
	if not simulation_finished:
		return "当前还没有最终结果。可以开始推进，或用单步推进观察每次状态变化。"
	var outcome := "稳定返回" if state_engine.route_progress >= 100.0 and state_engine.energy > 0.0 else "被动中止"
	return "%s。当前模拟风险 %.0f，体能余量 %.0f，Focus %.0f，Wind Slab 信号 %.0f。" % [
		outcome,
		state_engine.risk_score,
		state_engine.energy,
		state_engine.focus,
		state_engine.wind_slab_signal
	]

func payload() -> Dictionary:
	_sync_state()
	return {
		"scenario": scenario,
		"phase": phase,
		"running": simulation_running,
		"finished": simulation_finished,
		"retreat_committed": retreat_committed,
		"retreat_reason": retreat_reason,
		"active_decision": active_decision.duplicate(true),
		"last_decision_result": last_decision_result.duplicate(true),
		"review_summary": review_summary.duplicate(true),
		"deployment": deployment,
		"setup_profile": setup_profile,
		"state": state.duplicate(true),
		"event_log": event_log
	}

func append_log(message: String, keep_short := true) -> void:
	if keep_short and event_log.size() >= 7:
		event_log.remove_at(0)
	event_log.append(message)
