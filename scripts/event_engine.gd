class_name EventEngine
extends RefCounted

var wind_slab_decision_consumed := false
var observation_stage := 0

func reset(state_engine) -> void:
	state_engine.wind_slab_signal = 18.0
	state_engine.leeward_loading = 12.0
	wind_slab_decision_consumed = false
	observation_stage = 0

func apply_wind_slab_chain(state_engine, time_engine, event_log: PackedStringArray, keep_short := true) -> void:
	var wind_input := maxf(0.0, state_engine.wind_speed_kmh - 18.0) * 0.45
	var snow_input := maxf(0.0, state_engine.new_snow_cm - 10.0) * 0.42
	var terrain_alignment := maxf(0.0, state_engine.slope_angle - 28.0) * 0.5
	var visibility_penalty := maxf(0.0, 70.0 - state_engine.visibility) * 0.18
	var focus_penalty := maxf(0.0, 64.0 - state_engine.focus) * 0.2

	state_engine.leeward_loading = clampf(10.0 + wind_input + snow_input, 0.0, 100.0)
	state_engine.wind_slab_signal = clampf(12.0 + wind_input + snow_input + terrain_alignment + visibility_penalty + focus_penalty, 0.0, 100.0)
	state_engine.risk_score = clampf(state_engine.risk_score + state_engine.wind_slab_signal * 0.018, 0.0, 100.0)

	if state_engine.wind_slab_signal > 30.0 and observation_stage < 1:
		observation_stage = 1
		_push_log(event_log, "你看到脊线风羽更清晰了，背风沉积开始有了形状。", keep_short)
	if state_engine.wind_slab_signal > 42.0 and observation_stage < 2:
		observation_stage = 2
		_push_log(event_log, "雪面开始出现更紧的板感，局部裂缝信号不再像偶然噪音。", keep_short)
	if state_engine.wind_slab_signal > 54.0 and observation_stage < 3:
		observation_stage = 3
		_push_log(event_log, "你听到轻微坍塌声，风板问题已经从怀疑变成需要回应的局面。", keep_short)
	if state_engine.wind_slab_signal > 62.0 and time_engine.time_pressure > 42.0 and not _has_message(event_log, "你已经在拿返程纪律换继续推进"):
		_push_log(event_log, "你已经在拿返程纪律换继续推进，风板链条正在逼近 near miss。", keep_short)

func should_commit_retreat(state_engine, time_engine) -> bool:
	return state_engine.risk_score >= 62.0 \
		or state_engine.energy <= 38.0 \
		or time_engine.time_pressure >= 60.0 \
		or (state_engine.wind_slab_signal >= 60.0 and state_engine.focus <= 55.0)

func should_offer_wind_slab_decision(state_engine, time_engine) -> bool:
	return not wind_slab_decision_consumed \
		and observation_stage >= 2 \
		and state_engine.wind_slab_signal >= 46.0 \
		and time_engine.time_pressure >= 24.0

func build_wind_slab_decision(state_engine) -> Dictionary:
	var title := "你看到裂缝和板感了，现在怎么过这一段？"
	var context := "这里不是抽象的风板知识题。你已经观察到背风加载、局部裂缝和更紧的雪板感，接下来要决定的是如何处理眼前这段暴露，而不是事后解释它。"
	var options := [
		{
			"id": "fast-through",
			"label": "快速通过",
			"summary": "承认风险已形成，但选择缩短暴露时间，把问题压在节奏控制上。",
			"topic": "快速通过",
			"effects": {
				"energy": -6.0,
				"focus": -2.0,
				"risk": 4.0,
				"progress": 12.0,
				"wind_slab_signal": 2.0
			}
		},
		{
			"id": "stop-and-observe",
			"label": "分段观察",
			"summary": "停下来重评估信号，用时间换更高的信息质量。",
			"topic": "观察",
			"effects": {
				"energy": -3.0,
				"focus": 8.0,
				"risk": -5.0,
				"progress": -2.0,
				"wind_slab_signal": -6.0
			}
		},
		{
			"id": "reroute-low-angle",
			"label": "绕行低角度地形",
			"summary": "直接承认这段暴露不值得，主动把路线改保守。",
			"topic": "改线",
			"effects": {
				"energy": -6.0,
				"focus": 4.0,
				"risk": -10.0,
				"progress": -6.0,
				"wind_slab_signal": -12.0
			}
		}
	]
	if state_engine.focus < 54.0 or state_engine.energy < 52.0:
		title = "你已经听到坍塌声了，还要不要继续压这段暴露？"
		context = "现在的问题不仅是雪面信号，还包括你的体能和专注。你可以继续推进，但那会把后面的退出纪律一起押进去。"
		options[0] = {
			"id": "push-through",
			"label": "继续推进",
			"summary": "押注还能过去，把真正的问题推给后半程。",
			"topic": "继续推进",
			"effects": {
				"energy": -9.0,
				"focus": -6.0,
				"risk": 12.0,
				"progress": 10.0,
				"wind_slab_signal": 10.0
			}
		}
	return {
		"id": "wind-slab-node",
		"title": title,
		"context": context,
		"signals": [
			"Wind Slab 信号 %.0f" % state_engine.wind_slab_signal,
			"背风加载 %.0f" % state_engine.leeward_loading,
			"能见度 %.0f" % state_engine.visibility,
			"Focus %.0f" % state_engine.focus
		],
		"options": options
	}

func apply_wind_slab_decision(state_engine, choice_id: String) -> Dictionary:
	wind_slab_decision_consumed = true
	match choice_id:
		"fast-through":
			state_engine.energy = max(state_engine.energy - 6.0, 0.0)
			state_engine.focus = max(state_engine.focus - 2.0, 0.0)
			state_engine.risk_score = clampf(state_engine.risk_score + 4.0, 0.0, 100.0)
			state_engine.route_progress = min(state_engine.route_progress + 12.0, 100.0)
			state_engine.wind_slab_signal = clampf(state_engine.wind_slab_signal + 2.0, 0.0, 100.0)
			return {
				"choice": "快速通过",
				"feedback": "你没有否认风险，而是用更高节奏去缩短暴露时间。这要求你后面的收尾同样干净。",
				"knowledge_links": ["Wind Slab", "Exposure Time", "Decision Making"]
			}
		"reroute-low-angle":
			state_engine.energy = max(state_engine.energy - 6.0, 0.0)
			state_engine.focus = clampf(state_engine.focus + 4.0, 0.0, 100.0)
			state_engine.risk_score = clampf(state_engine.risk_score - 10.0, 0.0, 100.0)
			state_engine.route_progress = max(state_engine.route_progress - 6.0, 0.0)
			state_engine.wind_slab_signal = clampf(state_engine.wind_slab_signal - 12.0, 0.0, 100.0)
			return {
				"choice": "绕向低角度地形",
				"feedback": "你承认了风板问题已经从天气变成地形，并愿意为此支付路线代价。",
				"knowledge_links": ["Wind Slab", "Leeward Loading", "Safe Return"]
			}
		"stop-and-observe":
			state_engine.energy = max(state_engine.energy - 3.0, 0.0)
			state_engine.focus = clampf(state_engine.focus + 8.0, 0.0, 100.0)
			state_engine.risk_score = clampf(state_engine.risk_score - 5.0, 0.0, 100.0)
			state_engine.route_progress = max(state_engine.route_progress - 2.0, 0.0)
			state_engine.wind_slab_signal = clampf(state_engine.wind_slab_signal - 6.0, 0.0, 100.0)
			return {
				"choice": "停下观察并重评估",
				"feedback": "你没有立刻掉头，但你先把“看懂局面”放回了“走多远”前面。",
				"knowledge_links": ["Wind Slab", "Observation Evidence", "Decision Making"]
			}
		_:
			state_engine.energy = max(state_engine.energy - 9.0, 0.0)
			state_engine.focus = max(state_engine.focus - 6.0, 0.0)
			state_engine.risk_score = clampf(state_engine.risk_score + 12.0, 0.0, 100.0)
			state_engine.route_progress = min(state_engine.route_progress + 10.0, 100.0)
			state_engine.wind_slab_signal = clampf(state_engine.wind_slab_signal + 10.0, 0.0, 100.0)
			return {
				"choice": "继续推进主线",
				"feedback": "你没有缺知识，你是在风板信号已经足够多时，选择继续把压力推给后面。",
				"knowledge_links": ["Wind Slab", "Accident Chain", "Goal Fixation"]
			}

func retreat_reason(state_engine) -> String:
	if state_engine.wind_slab_signal >= 60.0:
		return "Wind Slab 信号已经足够强，继续推进会把风险链推向 near miss。"
	return "继续推进已经开始挤压返程纪律。"

func build_wind_slab_review(state_engine, retreat_committed: bool, retreat_reason: String, decision_result: Dictionary) -> Dictionary:
	var top_message := "你在风板链条里仍保持了边界。" if retreat_committed else "你把风板问题继续往后推了。"
	var near_miss := "这轮已经逼近 near miss，背风加载和返程压力同时抬升。" if state_engine.wind_slab_signal >= 58.0 else "这轮还没有完全滑向 near miss，但链条已经很清楚。"
	return {
		"topic": "Wind Slab 专题复盘",
		"primary": top_message,
		"near_miss": near_miss,
		"decision_note": decision_result.get("feedback", "本轮没有进入风板专题决策节点。"),
		"knowledge_links": decision_result.get("knowledge_links", ["Wind Slab", "Safe Return"]),
		"score_cards": [
			{
				"label": "Wind Slab Signal",
				"value": "%.0f" % state_engine.wind_slab_signal,
				"note": "这代表背风加载和地形关系已经强到不能只当背景。"
			},
			{
				"label": "Retreat Discipline",
				"value": "Yes" if retreat_committed else "No",
				"note": retreat_reason if retreat_committed else "你没有及时把返程纪律拉回主舞台。"
			},
			{
				"label": "Residual Focus",
				"value": "%.0f" % state_engine.focus,
				"note": "Focus 越低，越容易把“还可以走”误当成“还应该走”。"
			}
		]
	}

func _push_log(event_log: PackedStringArray, message: String, keep_short: bool) -> void:
	if keep_short and event_log.size() >= 7:
		event_log.remove_at(0)
	event_log.append(message)

func _has_message(event_log: PackedStringArray, snippet: String) -> bool:
	for line in event_log:
		if snippet in line:
			return true
	return false
