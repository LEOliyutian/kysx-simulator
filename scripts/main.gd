extends Control

const SimulatorEngineScript = preload("res://scripts/sim_engine.gd")

var engine = SimulatorEngineScript.new()
var climber_sprite: Texture2D
var web_bootstrap_applied := false
var web_bootstrap_poll_time := 0.0

var shell: BoxContainer
var canvas_panel: PanelContainer
var stats_panel: PanelContainer
var world_map: Control
var world_stage_overlay: Control
var world_map_container: MarginContainer
var title_label: Label
var description_label: Label
var goal_label: Label
var role_label: Label
var role_quote_label: Label
var mission_badge_label: Label
var top_hud_bar: PanelContainer
var top_hud_label: RichTextLabel
var phase_value_label: Label
var progress_value_label: Label
var risk_value_label: Label
var energy_value_label: Label
var visibility_value_label: Label
var slope_value_label: Label
var caution_value_label: Label
var route_visual: ProgressBar
var summary_label: RichTextLabel
var log_label: RichTextLabel
var result_label: RichTextLabel
var waypoint_list: VBoxContainer
var start_button: Button
var pause_button: Button
var step_button: Button
var reset_button: Button
var decision_primary_button: Button
var decision_secondary_button: Button
var decision_tertiary_button: Button
var scenario_select: OptionButton
var visibility_slider: HSlider
var slope_slider: HSlider
var caution_slider: HSlider
var dock_phase_label: Label
var dock_status_label: Label
var base_theme: Theme
var map_zoom := 1.0
var map_offset := Vector2.ZERO
var map_dragging := false
var map_drag_origin := Vector2.ZERO
var map_offset_origin := Vector2.ZERO
var setup_overlay: Control
var setup_title_label: Label
var setup_description_label: Label
var setup_content: VBoxContainer
var setup_back_button: Button
var setup_next_button: Button
var setup_start_button: Button
var route_planner_map: Control
var route_reference_left: Control
var route_reference_right: Control
var setup_progress_label: Label
var setup_hint_label: Label
var event_overlay: Control
var event_title_label: Label
var event_body_label: RichTextLabel
var current_setup_step := 0
var setup_completed := false
var selected_setup_scenario_id := "ski-mountaineering"
var selected_equipment_ids: PackedStringArray = PackedStringArray(["skis", "skins", "ski-crampons", "avalanche-kit"])
var drawn_route_points: Array[Vector2] = []
var route_drag_index := -1
var route_analysis := {
	"hazard_crossings": 0,
	"hazard_exposure_ratio": 0.0,
	"exposure_seconds_estimate": 0.0,
	"mitigation_score": 0.0,
	"summary": "尚未规划路线。"
}

const SETUP_STEPS := ["主题选择", "装备选择", "路线规划"]
const EQUIPMENT_OPTIONS := [
	{"id": "skis", "title": "滑雪板", "note": "Ski mountaineering 的核心移动平台。"},
	{"id": "skins", "title": "雪皮", "note": "用于上升时获得抓地与效率。"},
	{"id": "ski-crampons", "title": "板爪", "note": "给滑雪板使用的冰爪，用于硬雪侧坡与风板表层。"},
	{"id": "avalanche-kit", "title": "雪崩三件套", "note": "Beacon、Probe、Shovel，风板训练的基础生存与搜救装备。"},
	{"id": "axe", "title": "冰镐", "note": "在上升、横切和制动时提供额外保障。"},
	{"id": "crampons", "title": "冰爪", "note": "脱板步行与硬雪、冰面通过时更可靠。"},
	{"id": "rope", "title": "绳索", "note": "用于暴露地形、队伍组织和复杂收尾。"},
	{"id": "helmet", "title": "头盔", "note": "基础防护项。"},
	{"id": "radio", "title": "通信设备", "note": "提高观察同步、协作与撤退组织效率。"}
]
const ROUTE_LANDMARKS := [
	{"label": "营地", "x": 0.12, "y": 0.8},
	{"label": "冰碛台地", "x": 0.28, "y": 0.62},
	{"label": "雪碗", "x": 0.44, "y": 0.55},
	{"label": "岩肋", "x": 0.55, "y": 0.42},
	{"label": "山脊", "x": 0.71, "y": 0.3},
	{"label": "退出沟", "x": 0.83, "y": 0.46}
]

const HAZARD_ZONES := {
	"ski-mountaineering": [
		{
			"id": "loaded_bowl",
			"label": "背风加载雪碗",
			"points": [
				Vector2(0.28, 0.58),
				Vector2(0.43, 0.47),
				Vector2(0.58, 0.5),
				Vector2(0.48, 0.68),
				Vector2(0.31, 0.68)
			]
		},
		{
			"id": "late_exit_gully",
			"label": "过晚退出沟",
			"points": [
				Vector2(0.63, 0.38),
				Vector2(0.77, 0.29),
				Vector2(0.88, 0.39),
				Vector2(0.79, 0.54),
				Vector2(0.64, 0.49)
			]
		}
	],
	"climbing": [
		{
			"id": "serac_fall_line",
			"label": "冰塔坠落线",
			"points": [
				Vector2(0.42, 0.46),
				Vector2(0.56, 0.31),
				Vector2(0.65, 0.38),
				Vector2(0.52, 0.56)
			]
		}
	],
	"rescue": [
		{
			"id": "secondary_slide_path",
			"label": "二次滑移路径",
			"points": [
				Vector2(0.36, 0.54),
				Vector2(0.54, 0.42),
				Vector2(0.67, 0.5),
				Vector2(0.5, 0.64)
			]
		}
	]
}

func _ready() -> void:
	if FileAccess.file_exists("res://assets/climber_hd2d.png"):
		var image := Image.new()
		if image.load("res://assets/climber_hd2d.png") == OK:
			climber_sprite = ImageTexture.create_from_image(image)
	_setup_theme()
	_build_ui()
	_seed_scenarios()
	_apply_initial_state()
	_try_apply_web_bootstrap()
	_post_to_web("simulator_ready", engine.payload())

func _process(delta: float) -> void:
	if engine.simulation_running:
		engine.process_tick(delta)
		if engine.simulation_finished:
			_post_state_changed("finish")
		_refresh_ui()
	if OS.has_feature("web") and not web_bootstrap_applied and web_bootstrap_poll_time < 10.0:
		web_bootstrap_poll_time += delta
		_try_apply_web_bootstrap()

func _build_ui() -> void:
	theme = base_theme

	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("1a1a1f")
	add_child(background)

	var page := MarginContainer.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("margin_left", 18)
	page.add_theme_constant_override("margin_top", 14)
	page.add_theme_constant_override("margin_right", 18)
	page.add_theme_constant_override("margin_bottom", 14)
	add_child(page)

	var content_wrap := MarginContainer.new()
	content_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content_wrap.add_theme_constant_override("margin_bottom", 92)
	page.add_child(content_wrap)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_wrap.add_child(root)

	var header := PanelContainer.new()
	header.custom_minimum_size = Vector2(0, 96)
	root.add_child(header)

	var header_margin := MarginContainer.new()
	header_margin.add_theme_constant_override("margin_left", 18)
	header_margin.add_theme_constant_override("margin_top", 14)
	header_margin.add_theme_constant_override("margin_right", 18)
	header_margin.add_theme_constant_override("margin_bottom", 14)
	header.add_child(header_margin)

	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 10)
	header_margin.add_child(header_box)

	var eyebrow := Label.new()
	eyebrow.text = "Mountain Decision Simulator / Godot Runtime"
	eyebrow.add_theme_color_override("font_color", Color("d6b169"))
	header_box.add_child(eyebrow)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 30)
	header_box.add_child(title_label)

	description_label = Label.new()
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.add_theme_color_override("font_color", Color("c6d7e8"))
	header_box.add_child(description_label)

	goal_label = Label.new()
	goal_label.add_theme_color_override("font_color", Color("f5d173"))
	header_box.add_child(goal_label)

	role_label = Label.new()
	role_label.add_theme_color_override("font_color", Color("c6d7e8"))
	header_box.add_child(role_label)

	role_quote_label = Label.new()
	role_quote_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	role_quote_label.add_theme_color_override("font_color", Color("8fc6ff"))
	header_box.add_child(role_quote_label)

	mission_badge_label = Label.new()
	mission_badge_label.add_theme_color_override("font_color", Color("f2dcc0"))
	header_box.add_child(mission_badge_label)

	top_hud_bar = PanelContainer.new()
	top_hud_bar.custom_minimum_size = Vector2(0, 52)
	root.add_child(top_hud_bar)

	var hud_margin := MarginContainer.new()
	hud_margin.add_theme_constant_override("margin_left", 18)
	hud_margin.add_theme_constant_override("margin_top", 10)
	hud_margin.add_theme_constant_override("margin_right", 18)
	hud_margin.add_theme_constant_override("margin_bottom", 10)
	top_hud_bar.add_child(hud_margin)

	top_hud_label = RichTextLabel.new()
	top_hud_label.bbcode_enabled = true
	top_hud_label.fit_content = true
	top_hud_label.scroll_active = false
	hud_margin.add_child(top_hud_label)

	var hud_phase_row := HBoxContainer.new()
	hud_phase_row.add_theme_constant_override("separation", 12)
	header_box.add_child(hud_phase_row)

	phase_value_label = Label.new()
	phase_value_label.add_theme_font_size_override("font_size", 22)
	hud_phase_row.add_child(phase_value_label)

	progress_value_label = Label.new()
	progress_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress_value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_value_label.add_theme_color_override("font_color", Color("c8b082"))
	hud_phase_row.add_child(progress_value_label)

	route_visual = ProgressBar.new()
	route_visual.max_value = 100.0
	route_visual.show_percentage = false
	route_visual.custom_minimum_size = Vector2(0, 16)
	header_box.add_child(route_visual)

	shell = VBoxContainer.new()
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_theme_constant_override("separation", 18)
	root.add_child(shell)

	canvas_panel = PanelContainer.new()
	canvas_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(canvas_panel)

	var canvas_margin := MarginContainer.new()
	canvas_margin.add_theme_constant_override("margin_left", 16)
	canvas_margin.add_theme_constant_override("margin_top", 16)
	canvas_margin.add_theme_constant_override("margin_right", 16)
	canvas_margin.add_theme_constant_override("margin_bottom", 16)
	canvas_panel.add_child(canvas_margin)

	var canvas_box := VBoxContainer.new()
	canvas_box.add_theme_constant_override("separation", 14)
	canvas_margin.add_child(canvas_box)

	var map_panel := PanelContainer.new()
	map_panel.custom_minimum_size = Vector2(0, 300)
	canvas_box.add_child(map_panel)

	world_map_container = MarginContainer.new()
	world_map_container.add_theme_constant_override("margin_left", 14)
	world_map_container.add_theme_constant_override("margin_top", 14)
	world_map_container.add_theme_constant_override("margin_right", 14)
	world_map_container.add_theme_constant_override("margin_bottom", 14)
	map_panel.add_child(world_map_container)

	var world_stage := Control.new()
	world_stage.custom_minimum_size = Vector2(0, 160)
	world_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	world_map_container.add_child(world_stage)

	world_map = Control.new()
	world_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_map.clip_contents = true
	world_map.mouse_filter = Control.MOUSE_FILTER_STOP
	world_map.draw.connect(_draw_world_map)
	world_map.gui_input.connect(_on_world_map_gui_input)
	world_stage.add_child(world_map)

	world_stage_overlay = Control.new()
	world_stage_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world_stage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world_stage_overlay.draw.connect(_draw_world_stage_overlay)
	world_stage.add_child(world_stage_overlay)

	summary_label = RichTextLabel.new()
	summary_label.bbcode_enabled = true
	summary_label.fit_content = true
	summary_label.scroll_active = false
	summary_label.custom_minimum_size = Vector2(0, 88)
	canvas_box.add_child(summary_label)

	var waypoints_panel := PanelContainer.new()
	waypoints_panel.custom_minimum_size = Vector2(0, 92)
	canvas_box.add_child(waypoints_panel)

	var waypoints_margin := MarginContainer.new()
	waypoints_margin.add_theme_constant_override("margin_left", 16)
	waypoints_margin.add_theme_constant_override("margin_top", 14)
	waypoints_margin.add_theme_constant_override("margin_right", 16)
	waypoints_margin.add_theme_constant_override("margin_bottom", 14)
	waypoints_panel.add_child(waypoints_margin)

	waypoint_list = VBoxContainer.new()
	waypoint_list.add_theme_constant_override("separation", 8)
	waypoints_margin.add_child(waypoint_list)

	stats_panel = PanelContainer.new()
	stats_panel.custom_minimum_size = Vector2(0, 0)
	stats_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(stats_panel)

	var stats_margin := MarginContainer.new()
	stats_margin.add_theme_constant_override("margin_left", 16)
	stats_margin.add_theme_constant_override("margin_top", 16)
	stats_margin.add_theme_constant_override("margin_right", 16)
	stats_margin.add_theme_constant_override("margin_bottom", 16)
	stats_panel.add_child(stats_margin)

	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 14)
	stats_margin.add_child(stats_box)

	var scenario_label := Label.new()
	scenario_label.text = "复盘与记录"
	stats_box.add_child(scenario_label)

	scenario_select = OptionButton.new()
	scenario_select.item_selected.connect(_on_scenario_selected)
	scenario_select.visible = false
	stats_box.add_child(scenario_select)

	risk_value_label = _add_stat_row(stats_box, "风险压力")
	energy_value_label = _add_stat_row(stats_box, "体能余量")
	visibility_value_label = _add_stat_row(stats_box, "观察质量")
	slope_value_label = _add_stat_row(stats_box, "坡度压力")
	caution_value_label = _add_stat_row(stats_box, "纪律阈值")

	visibility_slider = _add_slider_row(stats_box, "能见度", 10.0, 100.0, 72.0, _on_visibility_changed)
	slope_slider = _add_slider_row(stats_box, "坡度", 20.0, 50.0, 34.0, _on_slope_changed)
	caution_slider = _add_slider_row(stats_box, "保守偏置", 0.0, 100.0, 55.0, _on_caution_changed)
	visibility_slider.visible = false
	slope_slider.visible = false
	caution_slider.visible = false

	result_label = RichTextLabel.new()
	result_label.bbcode_enabled = true
	result_label.fit_content = true
	result_label.scroll_active = false
	result_label.custom_minimum_size = Vector2(0, 96)
	stats_box.add_child(result_label)

	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.fit_content = true
	log_label.scroll_active = true
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_box.add_child(log_label)

	var action_dock := PanelContainer.new()
	action_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	action_dock.offset_top = -74
	action_dock.offset_left = 0
	action_dock.offset_right = 0
	action_dock.offset_bottom = 0
	page.add_child(action_dock)

	var dock_margin := MarginContainer.new()
	dock_margin.add_theme_constant_override("margin_left", 18)
	dock_margin.add_theme_constant_override("margin_top", 10)
	dock_margin.add_theme_constant_override("margin_right", 18)
	dock_margin.add_theme_constant_override("margin_bottom", 10)
	action_dock.add_child(dock_margin)

	var dock_row := HBoxContainer.new()
	dock_row.add_theme_constant_override("separation", 10)
	dock_margin.add_child(dock_row)

	var dock_info := VBoxContainer.new()
	dock_info.custom_minimum_size = Vector2(280, 0)
	dock_info.add_theme_constant_override("separation", 4)
	dock_row.add_child(dock_info)

	dock_phase_label = Label.new()
	dock_phase_label.add_theme_font_size_override("font_size", 22)
	dock_info.add_child(dock_phase_label)

	dock_status_label = Label.new()
	dock_status_label.add_theme_color_override("font_color", Color("8fc6ff"))
	dock_info.add_child(dock_status_label)

	var dock_spacer := Control.new()
	dock_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_row.add_child(dock_spacer)

	start_button = Button.new()
	start_button.text = "继续推进"
	start_button.pressed.connect(_on_start_pressed)
	dock_row.add_child(start_button)

	pause_button = Button.new()
	pause_button.text = "暂停"
	pause_button.pressed.connect(_on_pause_pressed)
	dock_row.add_child(pause_button)

	step_button = Button.new()
	step_button.text = "缓慢推进"
	step_button.pressed.connect(_on_step_pressed)
	dock_row.add_child(step_button)

	reset_button = Button.new()
	reset_button.text = "重置本轮"
	reset_button.pressed.connect(_on_reset_pressed)
	dock_row.add_child(reset_button)

	decision_primary_button = Button.new()
	decision_primary_button.visible = false
	decision_primary_button.pressed.connect(func() -> void: _on_decision_pressed(0))
	dock_row.add_child(decision_primary_button)

	decision_secondary_button = Button.new()
	decision_secondary_button.visible = false
	decision_secondary_button.pressed.connect(func() -> void: _on_decision_pressed(1))
	dock_row.add_child(decision_secondary_button)

	decision_tertiary_button = Button.new()
	decision_tertiary_button.visible = false
	decision_tertiary_button.pressed.connect(func() -> void: _on_decision_pressed(2))
	dock_row.add_child(decision_tertiary_button)

	_build_setup_overlay(page)
	_build_event_overlay(page)

func _build_setup_overlay(page: MarginContainer) -> void:
	setup_overlay = Control.new()
	setup_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_child(setup_overlay)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.1, 0.08, 0.06, 0.94)
	setup_overlay.add_child(veil)

	var frame := PanelContainer.new()
	frame.anchor_left = 0.04
	frame.anchor_top = 0.04
	frame.anchor_right = 0.96
	frame.anchor_bottom = 0.96
	frame.offset_left = 0
	frame.offset_top = 0
	frame.offset_right = 0
	frame.offset_bottom = 0
	setup_overlay.add_child(frame)

	var frame_margin := MarginContainer.new()
	frame_margin.add_theme_constant_override("margin_left", 28)
	frame_margin.add_theme_constant_override("margin_top", 24)
	frame_margin.add_theme_constant_override("margin_right", 28)
	frame_margin.add_theme_constant_override("margin_bottom", 24)
	frame.add_child(frame_margin)

	var frame_box := VBoxContainer.new()
	frame_box.add_theme_constant_override("separation", 18)
	frame_margin.add_child(frame_box)

	setup_title_label = Label.new()
	setup_title_label.add_theme_font_size_override("font_size", 28)
	frame_box.add_child(setup_title_label)

	setup_progress_label = Label.new()
	setup_progress_label.add_theme_color_override("font_color", Color("cfa96a"))
	frame_box.add_child(setup_progress_label)

	setup_description_label = Label.new()
	setup_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	setup_description_label.add_theme_color_override("font_color", Color("eadfca"))
	frame_box.add_child(setup_description_label)

	setup_hint_label = Label.new()
	setup_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	setup_hint_label.add_theme_color_override("font_color", Color("a8b4b0"))
	frame_box.add_child(setup_hint_label)

	setup_content = VBoxContainer.new()
	setup_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	setup_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	setup_content.add_theme_constant_override("separation", 12)
	frame_box.add_child(setup_content)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	footer.custom_minimum_size = Vector2(0, 52)
	frame_box.add_child(footer)

	setup_back_button = Button.new()
	setup_back_button.text = "上一步"
	setup_back_button.pressed.connect(_on_setup_back_pressed)
	footer.add_child(setup_back_button)

	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_spacer)

	setup_next_button = Button.new()
	setup_next_button.text = "下一步"
	setup_next_button.pressed.connect(_on_setup_next_pressed)
	footer.add_child(setup_next_button)

	setup_start_button = Button.new()
	setup_start_button.text = "进入模拟"
	setup_start_button.visible = false
	setup_start_button.pressed.connect(_on_setup_start_pressed)
	footer.add_child(setup_start_button)

func _build_event_overlay(page: MarginContainer) -> void:
	event_overlay = Control.new()
	event_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	event_overlay.visible = false
	page.add_child(event_overlay)

	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.06, 0.04, 0.03, 0.72)
	event_overlay.add_child(veil)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(0, 0)
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.position = Vector2(-360, -160)
	event_overlay.add_child(frame)

	var frame_margin := MarginContainer.new()
	frame_margin.add_theme_constant_override("margin_left", 24)
	frame_margin.add_theme_constant_override("margin_top", 20)
	frame_margin.add_theme_constant_override("margin_right", 24)
	frame_margin.add_theme_constant_override("margin_bottom", 20)
	frame.add_child(frame_margin)

	var frame_box := VBoxContainer.new()
	frame_box.add_theme_constant_override("separation", 12)
	frame_margin.add_child(frame_box)

	event_title_label = Label.new()
	event_title_label.add_theme_font_size_override("font_size", 26)
	frame_box.add_child(event_title_label)

	event_body_label = RichTextLabel.new()
	event_body_label.bbcode_enabled = true
	event_body_label.fit_content = true
	event_body_label.scroll_active = false
	event_body_label.custom_minimum_size = Vector2(0, 170)
	frame_box.add_child(event_body_label)

func _add_stat_row(parent: VBoxContainer, label_text: String) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)

	var value := Label.new()
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_color_override("font_color", Color("f6f8fb"))
	row.add_child(value)
	return value

func _add_slider_row(parent: VBoxContainer, label_text: String, min_value: float, max_value: float, value: float, on_change: Callable) -> HSlider:
	var label := Label.new()
	label.text = label_text
	parent.add_child(label)

	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = 1.0
	slider.value = value
	slider.value_changed.connect(on_change)
	parent.add_child(slider)
	return slider

func _seed_scenarios() -> void:
	var scenarios := [
		{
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
		},
		{
			"id": "storm-exit",
			"title": "风暴撤离窗口",
			"description": "快速逼近的天气前缘迫使队伍在下降中不断权衡速度、稳定性和返程纪律。",
			"goal": "穿过退出沟槽时把风险维持在 70 以下。",
			"waypoints": ["营地", "白雾平台", "檐口门槛", "退出扇面"],
			"role_name": "林越",
			"role_title": "山地训练领队",
			"role_brief": "你依然负责最后收尾，只是任务变成了带队主动撤离。",
			"mission_tone": "天气正在接管局面，你要让下降节奏先于恐慌。",
			"opening_line": "从这一段开始，回程比主目标更值钱。"
		},
		{
			"id": "rescue-window",
			"title": "救援窗口压缩",
			"description": "同伴响应延迟压缩了你的判断窗口，任何不必要的移动都会放大后续收尾代价。",
			"goal": "在 90 分钟内完成，并把体能保留在 40 以上。",
			"waypoints": ["信标确认", "堆积路径", "探测网格", "安全降落点"],
			"role_name": "林越",
			"role_title": "山地训练领队",
			"role_brief": "你既是判断者，也是最后必须把局面收束的人。",
			"mission_tone": "每一步无效移动都会偷走后面真正需要的时间。",
			"opening_line": "别让多余动作偷走后面的二十分钟。"
		}
	]

	for entry in scenarios:
		scenario_select.add_item(entry["title"], scenario_select.item_count)
		scenario_select.set_item_metadata(scenario_select.item_count - 1, entry)

func _apply_initial_state() -> void:
	engine.reset()
	map_zoom = 1.0
	map_offset = Vector2.ZERO
	map_dragging = false
	current_setup_step = 0
	drawn_route_points = _default_route_control_points()
	route_drag_index = -1
	route_analysis = _empty_route_analysis()
	_refresh_ui()

func _refresh_ui() -> void:
	title_label.text = engine.scenario.get("title", "Simulator")
	description_label.text = engine.scenario.get("description", "")
	goal_label.text = "训练目标：%s" % engine.scenario.get("goal", "")
	role_label.text = "%s · %s" % [engine.scenario.get("role_title", "山地训练领队"), engine.scenario.get("role_name", "林越")]
	role_quote_label.text = "\"%s\"" % engine.scenario.get("opening_line", "")
	mission_badge_label.text = "任务语境：%s" % engine.scenario.get("mission_tone", "")
	phase_value_label.text = engine.phase_label()
	progress_value_label.text = "路线推进 %.0f%% / %.0f秒" % [engine.state.route.progress, engine.state.time.elapsed_seconds]
	dock_phase_label.text = engine.phase_label()
	dock_status_label.text = "风险 %.0f / 体能 %.0f / 路线 %.0f%%" % [engine.state.world.risk_score, engine.state.participant.energy, engine.state.route.progress]
	risk_value_label.text = "%.0f / 100" % engine.state.world.risk_score
	energy_value_label.text = "%.0f%%" % engine.state.participant.energy
	visibility_value_label.text = "%.0f%%" % engine.state.world.visibility
	slope_value_label.text = "%.0f°" % engine.state.world.slope_angle
	caution_value_label.text = "%.0f%%" % engine.state.pressure.caution_bias
	route_visual.value = engine.state.route.progress
	visibility_slider.value = engine.state.world.visibility
	slope_slider.value = engine.state.world.slope_angle
	caution_slider.value = engine.state.pressure.caution_bias
	start_button.disabled = engine.simulation_running or engine.simulation_finished
	pause_button.disabled = not engine.simulation_running
	step_button.disabled = engine.simulation_finished
	_update_decision_buttons()
	_render_summary()
	_render_waypoints()
	_render_result()
	_render_log()
	_render_event_overlay()
	_render_setup_step()
	world_map.queue_redraw()
	world_stage_overlay.queue_redraw()

	top_hud_label.text = "[b]天气[/b] 风 %.0fkm/h  |  [b]新雪[/b] %.0fcm  |  [b]时间压力[/b] %.0f  |  [b]体能[/b] %.0f  |  [b]Focus[/b] %.0f" % [
		engine.state.world.wind_speed_kmh,
		engine.state.world.new_snow_cm,
		engine.state.time.time_pressure,
		engine.state.participant.energy,
		engine.state.participant.focus
	]

	stats_panel.visible = setup_completed and engine.phase == "review"
	log_label.visible = engine.phase == "review"
	result_label.visible = engine.phase == "review"
	summary_label.custom_minimum_size = Vector2(0, 116 if engine.phase != "review" else 144)

func _render_event_overlay() -> void:
	if event_overlay == null:
		return
	var in_event: bool = engine.phase == "decision"
	event_overlay.visible = in_event
	if not in_event:
		return

	event_title_label.text = str(engine.active_decision.get("title", "事件节点"))
	var text := "[color=#d7b06a]观察打断了推进。[/color]\n\n"
	text += "%s\n\n" % str(engine.active_decision.get("context", ""))
	var signals: Array = engine.active_decision.get("signals", [])
	if not signals.is_empty():
		text += "[b]你看到的信号[/b]\n"
		for signal_text in signals:
			text += "- %s\n" % str(signal_text)
	text += "\n现在要决定的是：你是继续把压力推给后面，还是现在就为信息和安全付代价。"
	event_body_label.text = text

func _render_setup_step() -> void:
	if setup_overlay == null:
		return

	setup_overlay.visible = engine.phase == "deployment" or current_setup_step < SETUP_STEPS.size()
	if engine.phase != "deployment" and current_setup_step >= SETUP_STEPS.size():
		setup_overlay.visible = false
		return

	for child in setup_content.get_children():
		child.queue_free()

	var compact := _is_compact_layout()
	setup_title_label.add_theme_font_size_override("font_size", 22 if compact else 28)
	setup_progress_label.add_theme_font_size_override("font_size", 14 if compact else 18)
	setup_description_label.add_theme_font_size_override("font_size", 15 if compact else 18)
	setup_hint_label.add_theme_font_size_override("font_size", 13 if compact else 16)

	setup_title_label.text = "训练准备 · %s" % SETUP_STEPS[current_setup_step]
	setup_progress_label.text = "Phase 1 / 3" if current_setup_step == 0 else "Phase %d / 3" % (current_setup_step + 1)
	setup_back_button.disabled = current_setup_step == 0
	setup_next_button.visible = current_setup_step < SETUP_STEPS.size() - 1
	setup_start_button.visible = current_setup_step == SETUP_STEPS.size() - 1

	match current_setup_step:
		0:
			setup_description_label.text = "先选训练方向。这里决定你这一轮要承受的世界压力类型，而不是只换一个标题。"
			setup_hint_label.text = "登山滑雪看上升线、滑降线与雪面风险窗口，攀登看推进与保护纪律，救援看时间压缩与协作收尾。"
			_render_setup_theme_step()
		1:
			setup_description_label.text = "再选装备。你带什么，会改变信息、纪律、速度和容错，而不是简单加属性。"
			setup_hint_label.text = "建议至少保留基础行进装备；不同主题会放大某些装备缺失的代价。"
			_render_setup_equipment_step()
		2:
			setup_description_label.text = "最后做路线规划。在二维地形图和参考观察之间确定你的上升线与退出线。"
			setup_hint_label.text = "直接在高程图上画线。系统会拿你的路径与当前场景的内置标准路线比较，并估计偏离程度。"
			_render_setup_route_step()

func _render_setup_theme_step() -> void:
	var width := get_viewport_rect().size.x
	var compact := _is_compact_layout()
	var hero := PanelContainer.new()
	setup_content.add_child(hero)

	var hero_margin := MarginContainer.new()
	hero_margin.add_theme_constant_override("margin_left", 14 if compact else 18)
	hero_margin.add_theme_constant_override("margin_top", 12 if compact else 16)
	hero_margin.add_theme_constant_override("margin_right", 14 if compact else 18)
	hero_margin.add_theme_constant_override("margin_bottom", 12 if compact else 16)
	hero.add_child(hero_margin)

	var hero_text := Label.new()
	hero_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_text.add_theme_font_size_override("font_size", 14 if compact else 17)
	hero_text.text = "选择今天的训练方向。这里不是模式菜单，而是决定你接下来会面对什么样的山地问题。"
	hero_margin.add_child(hero_text)

	var grid := GridContainer.new()
	grid.columns = 3 if width >= 1120.0 else 2 if width >= 760.0 else 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	setup_content.add_child(grid)

	var themes := [
		{
			"id": "ski-mountaineering",
			"title": "登山滑雪",
			"note": "训练上升线选择\n滑降退出线\n风板暴露与雪面判断"
		},
		{
			"id": "climbing",
			"title": "攀登",
			"note": "训练推进节奏\n保护配置\n上升与收尾判断"
		},
		{
			"id": "rescue",
			"title": "救援",
			"note": "训练窗口压缩\n协作同步\n返程与响应管理"
		}
	]

	for theme_item in themes:
		var card := Button.new()
		card.custom_minimum_size = Vector2(0, 98 if width >= 1120.0 else 112 if compact else 148)
		var selected: bool = selected_setup_scenario_id == theme_item["id"]
		var marker := "已选定" if selected else "训练方向"
		card.text = "%s\n%s\n\n%s" % [marker, theme_item["title"], theme_item["note"]]
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.clip_text = false
		card.add_theme_font_size_override("font_size", 14 if compact else 16)
		if selected:
			card.add_theme_color_override("font_color", Color("fff0cf"))
			card.add_theme_stylebox_override("normal", _button_style(Color("b18642"), Color("5c3f22"), Color("f3d59a")))
		else:
			card.add_theme_stylebox_override("normal", _button_style(Color("5e4a30"), Color("30251c"), Color("9b825f")))
			card.add_theme_stylebox_override("hover", _button_style(Color("87633a"), Color("3d2d1f"), Color("d9b985")))
		card.pressed.connect(func(theme_id := String(theme_item["id"])) -> void:
			selected_setup_scenario_id = theme_id
			match theme_id:
				"ski-mountaineering":
					scenario_select.select(0)
				"climbing":
					scenario_select.select(1)
				"rescue":
					scenario_select.select(2)
			drawn_route_points = []
			route_analysis = _empty_route_analysis()
			_on_scenario_selected(scenario_select.selected)
		)
		grid.add_child(card)

	var selected_note := Label.new()
	selected_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selected_note.add_theme_color_override("font_color", Color("ccb790"))
	selected_note.add_theme_font_size_override("font_size", 13 if compact else 15)
	selected_note.text = "当前选择：%s" % (
		"登山滑雪" if selected_setup_scenario_id == "ski-mountaineering"
		else "攀登" if selected_setup_scenario_id == "climbing"
		else "救援"
	)
	setup_content.add_child(selected_note)

func _render_setup_equipment_step() -> void:
	var width := get_viewport_rect().size.x
	var compact := _is_compact_layout()
	var intro := Label.new()
	intro.text = "当前配置会直接写入本轮部署。装备越少，速度未必更快，可能只是把后果推迟。"
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 14 if compact else 16)
	setup_content.add_child(intro)

	var grid := GridContainer.new()
	grid.columns = 4 if width >= 1180.0 else 3 if width >= 900.0 else 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	setup_content.add_child(grid)

	for option in EQUIPMENT_OPTIONS:
		var card := Button.new()
		card.custom_minimum_size = Vector2(0, 56 if compact else 68)
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		card.clip_text = false
		card.add_theme_font_size_override("font_size", 13 if compact else 15)
		card.tooltip_text = str(option["note"])
		card.toggle_mode = true
		card.button_pressed = selected_equipment_ids.has(option["id"])
		card.text = "%s%s" % [
			"[已选] " if selected_equipment_ids.has(option["id"]) else "",
			option["title"]
		]
		card.toggled.connect(func(pressed: bool, option_id := String(option["id"]), title := String(option["title"])) -> void:
			if pressed and not selected_equipment_ids.has(option_id):
				selected_equipment_ids.append(option_id)
			elif not pressed and selected_equipment_ids.has(option_id):
				selected_equipment_ids.remove_at(selected_equipment_ids.find(option_id))
			_render_setup_step()
		)
		grid.add_child(card)

	var summary := RichTextLabel.new()
	summary.bbcode_enabled = true
	summary.fit_content = true
	summary.scroll_active = false
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_color_override("font_color", Color("ccb790"))
	summary.add_theme_font_size_override("normal_font_size", 13 if compact else 15)
	summary.text = "[b]当前装备[/b]\n%s" % ", ".join(selected_equipment_ids)
	setup_content.add_child(summary)

func _render_setup_route_step() -> void:
	var width := get_viewport_rect().size.x
	var compact := _is_compact_layout()
	var stack_route := width < 980.0
	var planner_shell: BoxContainer = VBoxContainer.new() if stack_route else HBoxContainer.new()
	planner_shell.add_theme_constant_override("separation", 12)
	setup_content.add_child(planner_shell)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 10)
	planner_shell.add_child(left_col)

	var route_header := HBoxContainer.new()
	route_header.add_theme_constant_override("separation", 12)
	left_col.add_child(route_header)

	var route_note := Label.new()
	route_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	route_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	route_note.add_theme_font_size_override("font_size", 13 if compact else 15)
	route_note.text = "在中文等高线俯视图上拖动控制点规划路线。系统会自动把点连成线，并保留给运行阶段使用。"
	route_header.add_child(route_note)

	var route_badge := Label.new()
	route_badge.text = "穿越 %d 次 / 暴露 %.0fs" % [
		int(route_analysis.get("hazard_crossings", 0)),
		float(route_analysis.get("exposure_seconds_estimate", 0.0))
	]
	route_badge.add_theme_color_override("font_color", Color("d7b06a"))
	route_badge.add_theme_font_size_override("font_size", 13 if compact else 15)
	route_header.add_child(route_badge)

	route_planner_map = Control.new()
	route_planner_map.custom_minimum_size = Vector2(0, 200 if compact else 280)
	route_planner_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	route_planner_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	route_planner_map.draw.connect(_draw_setup_route_map)
	route_planner_map.gui_input.connect(_on_setup_route_map_input)
	left_col.add_child(route_planner_map)

	var analysis_label := Label.new()
	analysis_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	analysis_label.add_theme_color_override("font_color", Color("ccb790"))
	analysis_label.add_theme_font_size_override("font_size", 12 if compact else 14)
	analysis_label.text = "路线分析：%s" % str(route_analysis.get("summary", "尚未规划路线。"))
	left_col.add_child(analysis_label)

	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(0, 0) if stack_route else Vector2(220, 0)
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	planner_shell.add_child(right_col)

	var ref_title := Label.new()
	ref_title.text = "参考照片"
	ref_title.add_theme_font_size_override("font_size", 13 if compact else 15)
	right_col.add_child(ref_title)

	route_reference_left = Control.new()
	route_reference_left.custom_minimum_size = Vector2(0, 76 if compact else 108)
	route_reference_left.draw.connect(func() -> void: _draw_route_reference(route_reference_left, "ridge-wind"))
	right_col.add_child(route_reference_left)

	route_reference_right = Control.new()
	route_reference_right.custom_minimum_size = Vector2(0, 76 if compact else 108)
	route_reference_right.draw.connect(func() -> void: _draw_route_reference(route_reference_right, "exit-gully"))
	right_col.add_child(route_reference_right)

func _draw_setup_route_map() -> void:
	if route_planner_map == null:
		return
	var rect := route_planner_map.get_rect()
	_draw_contour_map(route_planner_map, rect.size, true)

	for zone in _get_hazard_zones():
		var polygon := PackedVector2Array()
		for point in zone.get("points", []):
			polygon.append(Vector2(rect.size.x * point.x, rect.size.y * point.y))
		route_planner_map.draw_colored_polygon(polygon, Color(0.83, 0.42, 0.35, 0.22))
		if base_theme.default_font != null and polygon.size() > 0:
			route_planner_map.draw_string(base_theme.default_font, polygon[0] + Vector2(8, -6), str(zone.get("label", "Hazard")), HORIZONTAL_ALIGNMENT_LEFT, 140, 14, Color("f1d3c1"))

	if drawn_route_points.size() >= 2:
		for i in range(drawn_route_points.size() - 1):
			route_planner_map.draw_line(drawn_route_points[i], drawn_route_points[i + 1], Color("efc77a"), 4.0)
		for i in range(drawn_route_points.size()):
			var point_color := Color("fff4d8") if i == route_drag_index else Color("efc77a")
			route_planner_map.draw_circle(drawn_route_points[i], 8.0, point_color)
			route_planner_map.draw_circle(drawn_route_points[i], 14.0, Color(point_color, 0.14))

	for landmark in ROUTE_LANDMARKS:
		var pos := Vector2(rect.size.x * landmark["x"], rect.size.y * landmark["y"])
		var node_color := Color("f3e2b9")
		route_planner_map.draw_circle(pos, 10.0, node_color)
		route_planner_map.draw_circle(pos, 16.0, Color(node_color, 0.16))
		if base_theme.default_font != null:
			route_planner_map.draw_string(base_theme.default_font, pos + Vector2(14, -8), landmark["label"], HORIZONTAL_ALIGNMENT_LEFT, 120, 16, Color("f5ead7"))

func _on_setup_route_map_input(event: InputEvent) -> void:
	if route_planner_map == null:
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed:
			route_drag_index = _nearest_route_point_index(click.position)
			if route_drag_index == -1:
				drawn_route_points.append(click.position)
				route_drag_index = drawn_route_points.size() - 1
			route_analysis = _analyze_drawn_route(route_planner_map.get_rect().size)
			route_planner_map.queue_redraw()
		elif click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
			route_drag_index = -1
			route_analysis = _analyze_drawn_route(route_planner_map.get_rect().size)
			_render_setup_step()
		elif click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
			drawn_route_points = _default_route_control_points()
			route_drag_index = -1
			route_analysis = _empty_route_analysis()
			_render_setup_step()
	elif event is InputEventMouseMotion and route_drag_index >= 0:
		var motion := event as InputEventMouseMotion
		drawn_route_points[route_drag_index] = motion.position.clamp(Vector2(24, 24), route_planner_map.get_rect().size - Vector2(24, 24))
		route_analysis = _analyze_drawn_route(route_planner_map.get_rect().size)
		route_planner_map.queue_redraw()

func _default_route_control_points() -> Array[Vector2]:
	return [
		Vector2(72, 300),
		Vector2(148, 252),
		Vector2(228, 220),
		Vector2(320, 182),
		Vector2(426, 142),
		Vector2(548, 116)
	]

func _nearest_route_point_index(position: Vector2) -> int:
	for index in range(drawn_route_points.size()):
		if drawn_route_points[index].distance_to(position) <= 16.0:
			return index
	return -1

func _draw_route_reference(target: Control, mode: String) -> void:
	if target == null:
		return
	var rect := target.get_rect()
	target.draw_rect(Rect2(Vector2.ZERO, rect.size), Color("2a231d"), true)
	target.draw_rect(Rect2(Vector2.ZERO, rect.size), Color("8c7350"), false, 1.0)
	if mode == "ridge-wind":
		var sky := PackedVector2Array([
			Vector2(0, 0), Vector2(rect.size.x, 0), Vector2(rect.size.x, rect.size.y * 0.48), Vector2(0, rect.size.y * 0.42)
		])
		target.draw_colored_polygon(sky, Color(0.72, 0.76, 0.8, 0.9))
		var ridge := PackedVector2Array([
			Vector2(0, rect.size.y * 0.82), Vector2(rect.size.x * 0.24, rect.size.y * 0.52),
			Vector2(rect.size.x * 0.46, rect.size.y * 0.62), Vector2(rect.size.x * 0.68, rect.size.y * 0.44),
			Vector2(rect.size.x, rect.size.y * 0.58), Vector2(rect.size.x, rect.size.y), Vector2(0, rect.size.y)
		])
		target.draw_colored_polygon(ridge, Color("5b5045"))
		target.draw_line(Vector2(rect.size.x * 0.56, rect.size.y * 0.3), Vector2(rect.size.x * 0.68, rect.size.y * 0.18), Color("f1e1bf"), 3.0)
		target.draw_line(Vector2(rect.size.x * 0.6, rect.size.y * 0.34), Vector2(rect.size.x * 0.74, rect.size.y * 0.24), Color("f1e1bf"), 2.0)
	else:
		var gully := PackedVector2Array([
			Vector2(0, rect.size.y * 0.9), Vector2(rect.size.x * 0.18, rect.size.y * 0.72),
			Vector2(rect.size.x * 0.34, rect.size.y * 0.64), Vector2(rect.size.x * 0.48, rect.size.y * 0.42),
			Vector2(rect.size.x * 0.72, rect.size.y * 0.5), Vector2(rect.size.x, rect.size.y * 0.32),
			Vector2(rect.size.x, rect.size.y), Vector2(0, rect.size.y)
		])
		target.draw_colored_polygon(gully, Color("685647"))
		target.draw_rect(Rect2(Vector2(rect.size.x * 0.62, rect.size.y * 0.26), Vector2(rect.size.x * 0.12, rect.size.y * 0.22)), Color(0.92, 0.86, 0.74, 0.2), true)
	if base_theme.default_font != null:
		var caption := "风羽 / 背风沉积" if mode == "ridge-wind" else "退出沟槽 / 过晚横切"
		target.draw_string(base_theme.default_font, Vector2(12, rect.size.y - 12), caption, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24, 14, Color("f3e2c8"))

func _empty_route_analysis() -> Dictionary:
	return {
		"hazard_crossings": 0,
		"hazard_exposure_ratio": 0.0,
		"exposure_seconds_estimate": 0.0,
		"mitigation_score": 0.0,
		"summary": "尚未规划路线。"
	}

func _get_hazard_zones() -> Array:
	return HAZARD_ZONES.get(selected_setup_scenario_id, HAZARD_ZONES["ski-mountaineering"])

func _analyze_drawn_route(rect_size: Vector2) -> Dictionary:
	if drawn_route_points.size() < 2:
		return _empty_route_analysis()

	var total_length := 0.0
	var exposed_length := 0.0
	var hazard_crossings := 0
	var in_hazard_last := false

	for index in range(drawn_route_points.size() - 1):
		var from: Vector2 = drawn_route_points[index]
		var to: Vector2 = drawn_route_points[index + 1]
		var segment_length := from.distance_to(to)
		total_length += segment_length

		var midpoint := from.lerp(to, 0.5)
		var in_hazard := _point_in_any_hazard(midpoint, rect_size)
		if in_hazard:
			exposed_length += segment_length
		if in_hazard and not in_hazard_last:
			hazard_crossings += 1
		in_hazard_last = in_hazard

	var hazard_exposure_ratio := 0.0 if total_length <= 0.0 else exposed_length / total_length
	var mitigation_score := _route_mitigation_score()
	var exposure_seconds_estimate := exposed_length * 0.7 * (1.12 - mitigation_score * 0.22)
	var summary := _route_analysis_summary(hazard_crossings, hazard_exposure_ratio, exposure_seconds_estimate, mitigation_score)

	return {
		"hazard_crossings": hazard_crossings,
		"hazard_exposure_ratio": hazard_exposure_ratio,
		"exposure_seconds_estimate": exposure_seconds_estimate,
		"mitigation_score": mitigation_score,
		"summary": summary
	}

func _point_in_any_hazard(point: Vector2, rect_size: Vector2) -> bool:
	for zone in _get_hazard_zones():
		var polygon: Array[Vector2] = []
		for p in zone.get("points", []):
			polygon.append(Vector2(rect_size.x * p.x, rect_size.y * p.y))
		if Geometry2D.is_point_in_polygon(point, PackedVector2Array(polygon)):
			return true
	return false

func _route_mitigation_score() -> float:
	var score := 0.0
	if selected_equipment_ids.has("avalanche-kit"):
		score += 0.4
	if selected_equipment_ids.has("radio"):
		score += 0.22
	if selected_equipment_ids.has("rope"):
		score += 0.18
	if selected_equipment_ids.has("ice-screws"):
		score += 0.08
	return clampf(score, 0.0, 1.0)

func _route_analysis_summary(hazard_crossings: int, hazard_exposure_ratio: float, exposure_seconds_estimate: float, mitigation_score: float) -> String:
	var exposure_percent := hazard_exposure_ratio * 100.0
	if hazard_crossings == 0:
		return "这条线基本绕开了主要高风险区，重点变成效率和退出时机。"
	if mitigation_score >= 0.55:
		return "你选择穿越高风险区，但携带了一定对策。关键不在对错，而在你要承受约 %.0f%% 的暴露比例，估计暴露 %.0f 秒。" % [exposure_percent, exposure_seconds_estimate]
	return "这条线会主动进入高风险区 %d 次，暴露比例约 %.0f%%。如果没有更明确对策，这会把问题留给后半程。" % [hazard_crossings, exposure_percent]

func _on_setup_back_pressed() -> void:
	current_setup_step = max(current_setup_step - 1, 0)
	_render_setup_step()

func _on_setup_next_pressed() -> void:
	current_setup_step = min(current_setup_step + 1, SETUP_STEPS.size() - 1)
	_render_setup_step()

func _on_setup_start_pressed() -> void:
	var normalized_route := _normalized_route_points(route_planner_map.get_rect().size) if route_planner_map != null else []
	engine.apply_setup_configuration({
		"theme_id": selected_setup_scenario_id,
		"equipment_ids": selected_equipment_ids,
		"route_analysis": route_analysis,
		"drawn_route_points": normalized_route
	})
	engine.confirm_deployment()
	engine.finish_observation()
	engine.start()
	setup_completed = true
	current_setup_step = SETUP_STEPS.size()
	setup_overlay.visible = false
	_post_state_changed("setup_complete")
	_refresh_ui()

func _render_summary() -> void:
	var text := "[b]当前处境[/b]\n"
	if engine.phase == "decision":
		text += "[color=#f5d173][b]%s[/b][/color]\n" % engine.active_decision.get("title", "决策节点")
		text += "%s\n\n" % engine.active_decision.get("context", "")
		var signals: Array = engine.active_decision.get("signals", [])
		for signal_text in signals:
			text += "- %s\n" % str(signal_text)
	else:
		text += "队伍正在按规划路线自动推进，地图才是主舞台。你此刻做的不是菜单管理，而是在等待地形、风和观察信号把真正的问题推到你面前。\n\n"
		text += "当前推进状态：\n"
		text += "- 信息拖拽：%.0f\n" % (100.0 - engine.state.world.visibility)
		text += "- 坡度压力：%.0f\n" % engine.state.world.slope_angle
		text += "- 纪律阈值：%.0f\n" % engine.state.pressure.caution_bias
		text += "- 体能余量：%.0f\n" % engine.state.participant.energy
		text += "- 风板信号：%.0f" % engine.state.world.wind_slab_signal
		text += "\n\n当前阶段：%s" % engine.phase_label()
		text += "\n任务语境：%s" % engine.scenario.get("mission_tone", "")
		if engine.phase == "review" and not engine.review_summary.is_empty():
			text += "\n\n[color=#f5d173][b]%s[/b][/color]" % engine.review_summary.get("topic", "专题复盘")
			text += "\n%s" % engine.review_summary.get("primary", "")
			text += "\n%s" % engine.review_summary.get("near_miss", "")
			text += "\n决策解释：%s" % engine.review_summary.get("decision_note", "")
		text += "\n\n地图可拖动和缩放；真正的选择会由事件弹窗打断推进时出现。"
	summary_label.text = text

func _render_waypoints() -> void:
	for child in waypoint_list.get_children():
		child.queue_free()

	var waypoints: Array = engine.scenario.get("waypoints", [])
	var active_index := int(floor((engine.state.route.progress / 100.0) * max(waypoints.size() - 1, 0)))
	for index in range(waypoints.size()):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		waypoint_list.add_child(row)

		var chip := ColorRect.new()
		chip.custom_minimum_size = Vector2(12, 12)
		chip.color = Color("f5d173") if index <= active_index else Color("27415c")
		row.add_child(chip)

		var label := Label.new()
		label.text = "%d. %s" % [index + 1, str(waypoints[index])]
		label.add_theme_color_override("font_color", Color("f6f8fb") if index <= active_index else Color("86a2bf"))
		row.add_child(label)

func _render_result() -> void:
	var text := "[b]本轮结果[/b]\n"
	text += engine.result_summary()
	if engine.phase == "review" and not engine.review_summary.is_empty():
		text += "\n\n[b]%s[/b]\n" % engine.review_summary.get("topic", "专题复盘")
		var cards: Array = engine.review_summary.get("score_cards", [])
		for card in cards:
			text += "- %s: %s (%s)\n" % [card.get("label", ""), card.get("value", ""), card.get("note", "")]
		var links: Array = engine.review_summary.get("knowledge_links", [])
		if not links.is_empty():
			text += "\n知识回链：%s" % ", ".join(PackedStringArray(links))
	result_label.text = text

func _render_log() -> void:
	var text := "[b]事件日志[/b]\n"
	for line in engine.event_log:
		text += "- %s\n" % line
	log_label.text = text

func _phase_label() -> String:
	return engine.phase_label()

func _setup_theme() -> void:
	base_theme = Theme.new()
	var font_path := "res://fonts/noto-sc/NotoSansCJKsc-Regular.otf"
	if ResourceLoader.exists(font_path):
		var font_resource: Resource = load(font_path)
		if font_resource is FontFile:
			var font := font_resource as FontFile
			font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			base_theme.default_font = font
			base_theme.default_font_size = 18

	base_theme.set_color("font_color", "Label", Color("efe4d2"))
	base_theme.set_color("font_color", "Button", Color("f6ead5"))
	base_theme.set_color("font_focus_color", "Button", Color("fff4e3"))
	base_theme.set_color("font_pressed_color", "Button", Color("fff4e3"))
	base_theme.set_color("font_hover_color", "Button", Color("fff4e3"))
	base_theme.set_color("font_color", "RichTextLabel", Color("efe4d2"))
	base_theme.set_color("font_color", "ProgressBar", Color("f7ecd8"))
	base_theme.set_stylebox("panel", "PanelContainer", _panel_style(Color("4b3e33"), Color("241f1b"), Color("8d7352"), 10))
	base_theme.set_stylebox("normal", "Button", _button_style(Color("8e6a34"), Color("473222"), Color("e0c086")))
	base_theme.set_stylebox("hover", "Button", _button_style(Color("a87d3b"), Color("543826"), Color("f1d59f")))
	base_theme.set_stylebox("pressed", "Button", _button_style(Color("6f512b"), Color("3a281b"), Color("d1b178")))
	base_theme.set_stylebox("disabled", "Button", _button_style(Color("41382f"), Color("27211c"), Color("6f645a")))
	base_theme.set_stylebox("normal", "OptionButton", _input_style())
	base_theme.set_stylebox("normal", "ProgressBar", _progress_background())
	base_theme.set_stylebox("fill", "ProgressBar", _progress_fill())
	base_theme.set_stylebox("slider", "HSlider", _slider_track())
	base_theme.set_stylebox("grabber_area", "HSlider", StyleBoxEmpty.new())
	base_theme.set_stylebox("grabber_area_highlight", "HSlider", StyleBoxEmpty.new())
	base_theme.set_icon("grabber", "HSlider", _make_slider_grabber(Color("f0d090")))
	base_theme.set_icon("grabber_highlight", "HSlider", _make_slider_grabber(Color("fff1cb")))
	base_theme.set_icon("grabber_disabled", "HSlider", _make_slider_grabber(Color("586979")))

func _panel_style(top_color: Color, bottom_color: Color, border_color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bottom_color.lerp(top_color, 0.28)
	style.border_color = border_color
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.shadow_color = Color(0, 0, 0, 0.14)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	return style

func _button_style(top_color: Color, bottom_color: Color, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bottom_color.lerp(top_color, 0.4)
	style.border_color = border_color
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	style.shadow_color = Color(0, 0, 0, 0.08)
	style.shadow_size = 2
	style.shadow_offset = Vector2(0, 1)
	return style

func _input_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("2b2621")
	style.border_color = Color("7c6850")
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style

func _progress_background() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("2a241f")
	style.border_color = Color("75624a")
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	return style

func _progress_fill() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("b58a48")
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 2
	style.content_margin_right = 2
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	return style

func _slider_track() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("352c24")
	style.border_color = Color("7f6a52")
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 999
	style.corner_radius_top_right = 999
	style.corner_radius_bottom_left = 999
	style.corner_radius_bottom_right = 999
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _make_slider_grabber(color: Color) -> ImageTexture:
	var image := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for x in range(20):
		for y in range(20):
			var distance := Vector2(x - 10, y - 10).length()
			if distance <= 7.2:
				image.set_pixel(x, y, color)
			elif distance <= 9.0:
				image.set_pixel(x, y, Color(color, 0.18))
	return ImageTexture.create_from_image(image)

func _draw_world_map() -> void:
	if world_map == null:
		return

	var rect := world_map.get_rect()
	_draw_contour_map(world_map, rect.size, false)

	var route_points := _world_route_points(rect.size)
	if route_points.size() < 2:
		return

	for i in range(route_points.size() - 1):
		world_map.draw_line(route_points[i], route_points[i + 1], Color("7f8e6f"), 4.0)

	for zone in _world_hazard_polygons(rect.size):
		world_map.draw_colored_polygon(zone, Color(0.82, 0.4, 0.35, 0.18))

	for landmark in ROUTE_LANDMARKS:
		var pos := _map_point(Vector2(rect.size.x * landmark["x"], rect.size.y * landmark["y"]), rect.size)
		world_map.draw_circle(pos, 8.0, Color("f0cb77"))
		if base_theme.default_font != null:
			world_map.draw_string(base_theme.default_font, pos + Vector2(12, -6), landmark["label"], HORIZONTAL_ALIGNMENT_LEFT, 100, 15, Color("f5ead7"))

	var marker := _route_progress_position(route_points, engine.state.route.progress)
	_draw_pixel_climber(marker)

func _draw_world_stage_overlay() -> void:
	if world_stage_overlay == null:
		return

	var rect := world_stage_overlay.get_rect()
	world_stage_overlay.draw_rect(Rect2(Vector2.ZERO, rect.size), Color(0.0, 0.0, 0.0, 0.0), false)
	world_stage_overlay.draw_rect(Rect2(Vector2(0, 0), Vector2(rect.size.x, rect.size.y * 0.16)), Color(0.12, 0.09, 0.07, 0.28), true)
	world_stage_overlay.draw_rect(Rect2(Vector2(0, rect.size.y * 0.84), Vector2(rect.size.x, rect.size.y * 0.16)), Color(0.12, 0.09, 0.07, 0.18), true)
	world_stage_overlay.draw_rect(Rect2(Vector2(rect.size.x * 0.018, rect.size.y * 0.028), Vector2(rect.size.x * 0.28, 36)), Color(0.17, 0.13, 0.1, 0.58), true)
	world_stage_overlay.draw_rect(Rect2(Vector2(rect.size.x * 0.7, rect.size.y * 0.028), Vector2(rect.size.x * 0.23, 36)), Color(0.17, 0.13, 0.1, 0.58), true)

	if base_theme.default_font != null:
		world_stage_overlay.draw_string(base_theme.default_font, Vector2(rect.size.x * 0.08, 28), engine.scenario.get("role_name", "林越"), HORIZONTAL_ALIGNMENT_LEFT, 170, 16, Color("f7efe1"))
		world_stage_overlay.draw_string(base_theme.default_font, Vector2(rect.size.x * 0.08, 48), engine.scenario.get("role_title", "山地训练领队"), HORIZONTAL_ALIGNMENT_LEFT, 220, 13, Color("c8b082"))
		world_stage_overlay.draw_string(base_theme.default_font, Vector2(rect.size.x * 0.72, 28), "地图推进", HORIZONTAL_ALIGNMENT_LEFT, 180, 13, Color("d9bf98"))
		world_stage_overlay.draw_string(base_theme.default_font, Vector2(rect.size.x * 0.62, 48), engine.phase_label(), HORIZONTAL_ALIGNMENT_LEFT, 180, 18, Color("fff4e0"))

func _draw_contour_map(target: Control, size: Vector2, planner_mode: bool) -> void:
	target.draw_rect(Rect2(Vector2.ZERO, size), Color("241f1b"), true)
	var border_rect := Rect2(Vector2.ZERO, size)
	target.draw_rect(border_rect, Color("8c7350"), false, 2.0)

	var glacier := PackedVector2Array([
		Vector2(size.x * 0.47, size.y * 0.14),
		Vector2(size.x * 0.57, size.y * 0.19),
		Vector2(size.x * 0.61, size.y * 0.34),
		Vector2(size.x * 0.57, size.y * 0.58),
		Vector2(size.x * 0.51, size.y * 0.77),
		Vector2(size.x * 0.44, size.y * 0.63),
		Vector2(size.x * 0.43, size.y * 0.34)
	])
	target.draw_colored_polygon(glacier, Color(0.83, 0.88, 0.93, 0.13 if planner_mode else 0.1))

	var shaded_basin := PackedVector2Array([
		Vector2(size.x * 0.24, size.y * 0.52),
		Vector2(size.x * 0.34, size.y * 0.44),
		Vector2(size.x * 0.5, size.y * 0.46),
		Vector2(size.x * 0.59, size.y * 0.56),
		Vector2(size.x * 0.53, size.y * 0.69),
		Vector2(size.x * 0.31, size.y * 0.68)
	])
	target.draw_colored_polygon(shaded_basin, Color(0.45, 0.44, 0.33, 0.12))

	var cell_size := 22.0
	var cols := int(ceil(size.x / cell_size))
	var rows := int(ceil(size.y / cell_size))
	var contour_levels := [0.18, 0.28, 0.38, 0.48, 0.58, 0.68, 0.78, 0.88]
	for level in contour_levels:
		var level_color := Color(0.96, 0.91, 0.82, 0.11 if int(level * 100.0) % 20 == 18 else 0.06)
		var thickness := 1.5 if abs(fposmod(level * 100.0, 20.0)) < 0.1 else 1.0
		for y in range(rows):
			for x in range(cols):
				var p0 := Vector2(x * cell_size, y * cell_size)
				var p1 := Vector2((x + 1) * cell_size, y * cell_size)
				var p2 := Vector2((x + 1) * cell_size, (y + 1) * cell_size)
				var p3 := Vector2(x * cell_size, (y + 1) * cell_size)
				var n0 := Vector2(p0.x / size.x, p0.y / size.y)
				var n1 := Vector2(p1.x / size.x, p1.y / size.y)
				var n2 := Vector2(p2.x / size.x, p2.y / size.y)
				var n3 := Vector2(p3.x / size.x, p3.y / size.y)
				var v0 := _terrain_height(n0)
				var v1 := _terrain_height(n1)
				var v2 := _terrain_height(n2)
				var v3 := _terrain_height(n3)
				var points := _marching_square_segments(level, p0, p1, p2, p3, v0, v1, v2, v3)
				for pair in points:
					target.draw_line(pair[0], pair[1], level_color, thickness)

	var ridge_line := PackedVector2Array([
		Vector2(size.x * 0.44, size.y * 0.78),
		Vector2(size.x * 0.48, size.y * 0.62),
		Vector2(size.x * 0.52, size.y * 0.48),
		Vector2(size.x * 0.57, size.y * 0.33),
		Vector2(size.x * 0.62, size.y * 0.18)
	])
	target.draw_polyline(ridge_line, Color(0.98, 0.88, 0.7, 0.18), 2.0)

	for x in range(0, int(size.x), 124):
		target.draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.015), 1.0)
	for y in range(0, int(size.y), 96):
		target.draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.015), 1.0)

	if base_theme.default_font != null:
		target.draw_string(base_theme.default_font, Vector2(18, 24), "北", HORIZONTAL_ALIGNMENT_LEFT, 40, 16, Color("f0e2c2"))
		target.draw_line(Vector2(22, 52), Vector2(22, 30), Color("f0e2c2"), 2.0)
		target.draw_line(Vector2(22, 30), Vector2(18, 36), Color("f0e2c2"), 2.0)
		target.draw_line(Vector2(22, 30), Vector2(26, 36), Color("f0e2c2"), 2.0)

func _world_route_points(rect_size: Vector2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var raw_points: Array = engine.setup_profile.get("drawn_route_points", [])
	if raw_points.is_empty():
		raw_points = _normalized_route_points(route_planner_map.get_rect().size) if route_planner_map != null else []
	for point in raw_points:
		var p: Vector2 = point
		result.append(_map_point(Vector2(rect_size.x * p.x, rect_size.y * p.y), rect_size))
	return result

func _world_hazard_polygons(rect_size: Vector2) -> Array[PackedVector2Array]:
	var output: Array[PackedVector2Array] = []
	for zone in _get_hazard_zones():
		var polygon := PackedVector2Array()
		for point in zone.get("points", []):
			var p: Vector2 = point
			polygon.append(_map_point(Vector2(rect_size.x * p.x, rect_size.y * p.y), rect_size))
		output.append(polygon)
	return output

func _route_progress_position(points: Array[Vector2], progress: float) -> Vector2:
	if points.size() == 0:
		return Vector2.ZERO
	if points.size() == 1:
		return points[0]
	var segment_span: float = 100.0 / float(max(points.size() - 1, 1))
	var active_index := int(floor((progress / 100.0) * max(points.size() - 1, 0)))
	var pointer: Vector2 = points[min(active_index, points.size() - 1)]
	var next_pointer: Vector2 = points[min(active_index + 1, points.size() - 1)]
	var t: float = fmod(progress, segment_span) / segment_span
	return pointer.lerp(next_pointer, clampf(t, 0.0, 1.0))

func _draw_pixel_climber(pos: Vector2) -> void:
	var bob := sin(engine.state.time.elapsed_seconds * 0.08) * 2.0
	var draw_pos := pos + Vector2(0, bob)
	if climber_sprite != null:
		world_map.draw_circle(draw_pos + Vector2(0, 5), 12.0, Color(0.0, 0.0, 0.0, 0.18))
		world_map.draw_texture_rect(climber_sprite, Rect2(draw_pos + Vector2(-18, -30), Vector2(36, 36)), false)
	else:
		world_map.draw_circle(draw_pos + Vector2(0, 4), 10.0, Color(0.0, 0.0, 0.0, 0.18))
		world_map.draw_rect(Rect2(draw_pos + Vector2(-4, -14), Vector2(8, 10)), Color("2f2a25"), true)
		world_map.draw_rect(Rect2(draw_pos + Vector2(-5, -6), Vector2(10, 8)), Color("4d4438"), true)
		world_map.draw_rect(Rect2(draw_pos + Vector2(-2, -18), Vector2(4, 4)), Color("f5e7c9"), true)

func _map_point(pos: Vector2, rect_size: Vector2) -> Vector2:
	var center: Vector2 = rect_size * 0.5
	return center + (pos - center) * map_zoom + map_offset

func _normalized_route_points(rect_size: Vector2) -> Array:
	var points: Array = []
	if rect_size.x <= 0 or rect_size.y <= 0:
		return points
	for point in drawn_route_points:
		var p: Vector2 = point
		points.append(Vector2(p.x / rect_size.x, p.y / rect_size.y))
	return points

func _on_world_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT:
			map_dragging = mouse_button.pressed
			map_drag_origin = mouse_button.position
			map_offset_origin = map_offset
		elif mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP and mouse_button.pressed:
			map_zoom = clamp(map_zoom + 0.08, 0.72, 1.8)
			world_map.queue_redraw()
		elif mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse_button.pressed:
			map_zoom = clamp(map_zoom - 0.08, 0.72, 1.8)
			world_map.queue_redraw()
	elif event is InputEventMouseMotion and map_dragging:
		var motion := event as InputEventMouseMotion
		map_offset = map_offset_origin + (motion.position - map_drag_origin)
		world_map.queue_redraw()

func _is_compact_layout() -> bool:
	var viewport_size := get_viewport_rect().size
	return viewport_size.x <= 1180.0 or viewport_size.y <= 780.0

func _terrain_height(uv: Vector2) -> float:
	var summit := exp(-pow((uv.x - 0.6) / 0.2, 2.0) - pow((uv.y - 0.24) / 0.14, 2.0))
	var shoulder := 0.82 * exp(-pow((uv.x - 0.46) / 0.24, 2.0) - pow((uv.y - 0.44) / 0.19, 2.0))
	var south_ridge := 0.46 * exp(-pow((uv.x - 0.54) / 0.08, 2.0) - pow((uv.y - 0.58) / 0.2, 2.0))
	var west_rib := 0.22 * exp(-pow((uv.x - 0.32) / 0.16, 2.0) - pow((uv.y - 0.5) / 0.16, 2.0))
	var east_rib := 0.18 * exp(-pow((uv.x - 0.78) / 0.16, 2.0) - pow((uv.y - 0.44) / 0.2, 2.0))
	var glacier_gully := 0.34 * exp(-pow((uv.x - 0.5) / 0.09, 2.0) - pow((uv.y - 0.48) / 0.28, 2.0))
	var exit_gully := 0.19 * exp(-pow((uv.x - 0.78) / 0.1, 2.0) - pow((uv.y - 0.47) / 0.12, 2.0))
	var bowl_cut := 0.24 * exp(-pow((uv.x - 0.38) / 0.16, 2.0) - pow((uv.y - 0.58) / 0.12, 2.0))
	var apron_tilt := 0.22 * (1.0 - uv.y)
	var terrain := summit + shoulder + south_ridge + west_rib + east_rib + apron_tilt - glacier_gully - exit_gully - bowl_cut
	return clampf(terrain, 0.0, 1.0)

func _marching_square_segments(level: float, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, v0: float, v1: float, v2: float, v3: float) -> Array:
	var intersections: Array = []
	_collect_contour_intersection(intersections, level, p0, p1, v0, v1)
	_collect_contour_intersection(intersections, level, p1, p2, v1, v2)
	_collect_contour_intersection(intersections, level, p2, p3, v2, v3)
	_collect_contour_intersection(intersections, level, p3, p0, v3, v0)
	var segments: Array = []
	if intersections.size() == 2:
		segments.append([intersections[0], intersections[1]])
	elif intersections.size() == 4:
		segments.append([intersections[0], intersections[1]])
		segments.append([intersections[2], intersections[3]])
	return segments

func _collect_contour_intersection(store: Array, level: float, a: Vector2, b: Vector2, va: float, vb: float) -> void:
	if is_equal_approx(va, vb):
		return
	var crosses := (va < level and vb > level) or (va > level and vb < level)
	if not crosses:
		return
	var t := (level - va) / (vb - va)
	store.append(a.lerp(b, clampf(t, 0.0, 1.0)))

func _on_start_pressed() -> void:
	engine.start()
	_post_state_changed("start")
	_refresh_ui()

func _on_pause_pressed() -> void:
	engine.pause()
	_post_state_changed("pause")
	_refresh_ui()

func _on_step_pressed() -> void:
	engine.step_once()
	_post_state_changed("step")
	_refresh_ui()

func _on_decision_pressed(index: int) -> void:
	if engine.phase != "decision":
		return
	var options: Array = engine.active_decision.get("options", [])
	if index < 0 or index >= options.size():
		return
	var option: Dictionary = options[index]
	engine.resolve_active_decision(str(option.get("id", "")))
	_post_state_changed("decision")
	_refresh_ui()

func _on_reset_pressed() -> void:
	_apply_initial_state()
	engine.append_log("本轮训练已重置。")
	_post_state_changed("reset")

func _on_visibility_changed(value: float) -> void:
	engine.set_visibility(value)
	engine.append_log("能见度调整到 %.0f。" % value, false)
	_post_state_changed("param_visibility")
	_refresh_ui()

func _on_slope_changed(value: float) -> void:
	engine.set_slope(value)
	engine.append_log("坡度调整到 %.0f。" % value, false)
	_post_state_changed("param_slope")
	_refresh_ui()

func _on_caution_changed(value: float) -> void:
	engine.set_caution(value)
	engine.append_log("保守偏置调整到 %.0f。" % value, false)
	_post_state_changed("param_caution")
	_refresh_ui()

func _on_scenario_selected(index: int) -> void:
	var selected: Variant = scenario_select.get_item_metadata(index)
	if selected is Dictionary:
		engine.set_scenario((selected as Dictionary).duplicate(true))
		map_zoom = 1.0
		map_offset = Vector2.ZERO
		map_dragging = false
		setup_completed = false
		current_setup_step = min(current_setup_step, SETUP_STEPS.size() - 1)
		_refresh_ui()
		_post_state_changed("scenario_change")

func _build_payload() -> Dictionary:
	return engine.payload()

func _post_state_changed(action: String) -> void:
	_post_to_web("simulator_state", {
		"action": action,
		"payload": _build_payload()
	})

func _try_apply_web_bootstrap() -> void:
	if not OS.has_feature("web"):
		return
	var raw: Variant = JavaScriptBridge.eval("JSON.stringify(window.konyuSimulatorBootstrap || null)", true)
	if raw == null:
		return
	var text := str(raw)
	if text == "" or text == "null":
		return
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		web_bootstrap_applied = true
		var data := parsed as Dictionary
		_apply_web_bootstrap(data)

func _apply_web_bootstrap(data: Dictionary) -> void:
	engine.apply_web_bootstrap(data)
	map_zoom = 1.0
	map_offset = Vector2.ZERO
	map_dragging = false
	_refresh_ui()
	_post_to_web("bootstrap_applied", engine.payload())

func _update_decision_buttons() -> void:
	var buttons := [decision_primary_button, decision_secondary_button, decision_tertiary_button]
	var options: Array = engine.active_decision.get("options", [])
	for index in range(buttons.size()):
		var button: Button = buttons[index]
		if engine.phase == "decision" and index < options.size():
			var option: Dictionary = options[index]
			button.visible = true
			button.text = str(option.get("label", "选择"))
			button.tooltip_text = str(option.get("summary", ""))
		else:
			button.visible = false

func _post_to_web(event_name: String, payload: Dictionary) -> void:
	if not OS.has_feature("web"):
		return
	var message := {
		"source": "godot-simulator",
		"type": event_name,
		"payload": payload
	}
	var js := "window.parent.postMessage(%s, window.location.origin);" % JSON.stringify(message)
	JavaScriptBridge.eval(js, false)
