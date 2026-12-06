extends Control

const BackdropScript := preload("res://scripts/ui/menu_backdrop.gd")
const UIControls := preload("res://scripts/ui/ui_control_theme.gd")
const IconChips := preload("res://scripts/ui/icon_chip.gd")
const WebExitBridge := preload("res://scripts/ui/web_exit.gd")
const ABOUT_SCENE_PATH := "res://scenes/about.tscn"
const CODEX_SCENE_PATH := "res://scenes/codex.tscn"
const PANEL_TEXTURE := preload("res://assets/ui/panel_dark.webp")
var _ui_font: Font = ThemeDB.fallback_font
const ICON_LANTERN := preload("res://assets/icons/game_icons/ui_lantern.svg")
const ICON_WATCHTOWER := preload("res://assets/icons/game_icons/ui_watchtower.svg")
const ICON_SCROLL := preload("res://assets/icons/game_icons/ui_scroll.svg")
const TouchScroll := preload("res://scripts/ui/touch_scroll.gd")
const ICON_FEAST := preload("res://assets/icons/game_icons/ui_feast.svg")
const ICON_SHIELD := preload("res://assets/icons/game_icons/wpn_shield.svg")

const INK := Color("#081014")
const PAPER := Color("#e8d8b6")
const MUTED := Color("#a99778")
const GOLD := Color("#d8a548")
const GOLD_DIM := Color("#8f6c32")
const VERMILION := Color("#8f3326")
const VERMILION_LIGHT := Color("#a94333")
const PANEL_FILL := Color(0.055, 0.070, 0.070, 0.92)

var _i18n_labels: Array[Dictionary] = []
var _start_button: Button
var _settings_button: Button
var _about_button: Button
var _language_button: Button
var _menu_codex_button: Button
var _tutorial_button: Button
var _quit_button: Button
var _autosave_value: Label
var _last_saved_value: Label
var _runs_value: Label
var _best_value: Label
var _language_value: Label
var _settings_overlay: Control
var _settings_panel: PanelContainer
var _bgm_slider: HSlider
var _bgm_value: Label
var _sfx_slider: HSlider
var _sfx_value: Label
var _fullscreen_toggle: CheckButton
var _fps_option: OptionButton
var _vsync_toggle: CheckButton
var _touch_hud_toggle: CheckButton
var _touch_hud_auto_hide_toggle: CheckButton
var _renderer_option: OptionButton
var _orientation_option: OptionButton
var _settings_close_button: Button
var _renderer_status: Label
var _renderer_restart_button: Button
var _settings_note: Label
var _language_option: OptionButton
var _difficulty_option: OptionButton
var _back_button: Button
var _controls_overlay: Control
var _controls_hint: Label
var _controls_reset: Button
var _controls_close: Button
var _controls_title: Label
var _controls_settings_button: Button
var _controls_done: Button
var _tutorial_overlay: TutorialOverlay
var _web_exit_notice: Control
var _web_exit_title: Label
var _web_exit_body: Label
var _web_exit_reload_button: Button
var _web_exit_repo_button: Button
var _web_exit_dismiss_button: Button
var _about_overlay: Control
var _about_cache: Control
var _about_prewarm_timer: Timer
var _codex_overlay: Control
var _codex_cache: Control
var _codex_prewarm_timer: Timer
var _codex_visual_warming := false
var _codex_visual_warmed := false
var _codex_visual_warm_generation := 0
var _codex_open := false
var _binding_labels: Dictionary = {}
var _capture_action := ""
var web_platform_override := -1
var _compact_layout := false
var _portrait_layout := false
var _portrait_menu_scroll: ScrollContainer
var _portrait_menu_stack: VBoxContainer
var _compact_menu_grid: GridContainer
var _compact_menu_scroll: ScrollContainer
var _settings_column: VBoxContainer
var _settings_grow: Control


func _ready() -> void:
	if _open_scripted_debug_case():
		return
	InputSetup.ensure_defaults()
	_build_theme()
	_build_backdrop()
	_build_header()
	_build_menu()
	_build_watch_panel()
	_build_footer()
	_build_portrait_menu_scroll()
	_build_compact_menu_grid()
	_build_settings_overlay()
	_build_controls_overlay()
	_build_tutorial_overlay()
	_build_web_exit_overlay()
	_sync_settings_controls()
	_connect_signals()
	_refresh_texts()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	_disable_web_page_scrolling()
	_update_stats()
	_install_autosave_timer()
	SaveSystem.autosave({"last_mode": "menu"})
	AudioBus.resume_bgm()
	_start_button.grab_focus()
	_schedule_overlay_prewarm()


func _apply_responsive_layout(size_override: Vector2 = Vector2.ZERO, viewport_override: Vector2 = Vector2.ZERO) -> void:
	if not is_instance_valid(_start_button) or not _start_button.is_inside_tree():
		return
	var viewport_size := viewport_override if viewport_override.x > 0.0 and viewport_override.y > 0.0 else get_viewport_rect().size
	var size := size_override if size_override.x > 0.0 and size_override.y > 0.0 else UILayout.screen_size(viewport_size)
	if UILayout.is_compact_landscape(size):
		_apply_compact_landscape_layout(viewport_size, size)
		return
	_compact_layout = false
	$Tagline.visible = true
	$TitleRule.visible = true
	if is_instance_valid(_compact_menu_grid):
		_compact_menu_grid.visible = false
		_compact_menu_scroll.visible = false
	var portrait := size.y > size.x
	if not portrait:
		_portrait_layout = false
		if is_instance_valid(_portrait_menu_scroll):
			_portrait_menu_scroll.visible = false
			var desktop_buttons := _menu_buttons()
			for button in desktop_buttons:
				if button.get_parent() != self:
					button.get_parent().remove_child(button)
					add_child(button)
		UILayout.scale_theme_fonts(self, 1.0)
		$BrandMark.visible = true
		$WatchPanel.visible = true
		$Build.visible = true
		$Hint.visible = true
		$Era.custom_minimum_size = Vector2.ZERO
		$Tagline.custom_minimum_size = Vector2.ZERO
		$Title.add_theme_font_size_override("font_size", 94)
		$TitleShadow.add_theme_font_size_override("font_size", 94)
		$Era.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		$Tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UILayout.place($Seal, 96.0, 110.0, 60.0, 84.0)
		UILayout.place($TitleShadow, 178.0, 92.0, 1024.0, 64.0)
		UILayout.place($Title, 174.0, 88.0, 1024.0, 64.0)
		UILayout.place($Era, 180.0, 208.0, 1024.0, 64.0)
		UILayout.place($Tagline, 182.0, 242.0, 1024.0, 64.0)
		$TitleRule.position = Vector2(181.0, 286.0)
		$TitleRule.size = Vector2(402.0, 1.0)
		UILayout.place($BrandMark, 506.0, 294.0, 160.0, 20.0)
		var normal_buttons := _menu_buttons()
		for index in range(normal_buttons.size()):
			var button := normal_buttons[index]
			UILayout.place(button, 180.0, 300.0 + index * 46.0, 320.0, 44.0)
			button.custom_minimum_size = Vector2(320.0, 48.0)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UILayout.place($Hint, 182.0, 644.0, 600.0, 24.0, 0.0, 1.0)
		UILayout.place($Build, 1000.0, 674.0, 180.0, 20.0, 1.0, 1.0)
		if is_instance_valid(_settings_panel):
			_settings_grow.visible = true
			_settings_grow.custom_minimum_size = Vector2.ZERO
			UILayout.place(_settings_panel, 340.0, 40.0, 600.0, 640.0, 0.5, 0.0)
			_settings_panel.custom_minimum_size = Vector2(600.0, 640.0)
			_settings_close_button.custom_minimum_size = Vector2(42.0, 38.0)
			_renderer_option.custom_minimum_size = Vector2(206.0, 36.0)
			_orientation_option.custom_minimum_size = Vector2(206.0, 36.0)
			_settings_column.add_theme_constant_override("separation", 8)
			for row_node in _settings_column.get_children():
				if row_node is HBoxContainer:
					(row_node as HBoxContainer).custom_minimum_size.y = 40.0
					(row_node as HBoxContainer).add_theme_constant_override("separation", 16)
			for option in [
				_fps_option, _renderer_option, _orientation_option, _language_option, _difficulty_option
			]:
				option.custom_minimum_size = Vector2(206.0, 36.0)
			for slider in [_bgm_slider, _sfx_slider]:
				slider.custom_minimum_size.y = 0.0
			for toggle in [_fullscreen_toggle, _vsync_toggle, _touch_hud_toggle, _touch_hud_auto_hide_toggle]:
				toggle.custom_minimum_size.y = 0.0
			_renderer_restart_button.custom_minimum_size.y = 34.0
		_controls_settings_button.custom_minimum_size = Vector2(220.0, 48.0)
		_back_button.custom_minimum_size = Vector2(236.0, 48.0)
		_apply_controls_responsive_layout(viewport_size, size, Vector4.ZERO, 1.0, false)
		return
	_portrait_layout = true
	var scale := UILayout.display_scale(viewport_size, size)
	var safe_insets := _read_safe_area_insets(viewport_size, size)
	UILayout.scale_theme_fonts(self, 1.0 / scale)
	var safe_width := safe_insets.x + safe_insets.z
	var width_css := minf(440.0, maxf(220.0, size.x - 32.0 - safe_width))
	var left := UILayout.display_units((size.x - width_css) * 0.5, scale)
	var width := UILayout.display_units(width_css, scale)
	var top := UILayout.display_units(safe_insets.y + 8.0, scale)
	# Keep a single readable column in portrait; the right-side status panel disappears.
	var title_group_css := minf(172.0, size.x - 36.0)
	var title_group_left := UILayout.display_units((size.x - title_group_css) * 0.5, scale)
	UILayout.place($Seal, title_group_left, top, UILayout.display_units(38.0, scale), UILayout.display_units(48.0, scale))
	UILayout.place($TitleShadow, title_group_left + UILayout.display_units(48.0, scale), top, UILayout.display_units(230.0, scale), UILayout.display_units(52.0, scale))
	UILayout.place($Title, title_group_left + UILayout.display_units(44.0, scale), top - UILayout.display_units(4.0, scale), UILayout.display_units(230.0, scale), UILayout.display_units(52.0, scale))
	$Title.add_theme_font_size_override("font_size", maxi(52, roundi(58.0 / scale)))
	$TitleShadow.add_theme_font_size_override("font_size", maxi(52, roundi(58.0 / scale)))
	$Era.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	$Tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	$Era.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	$Tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UILayout.place($Era, left, top + UILayout.display_units(56.0, scale), width, UILayout.display_units(28.0, scale))
	UILayout.place($Tagline, left, top + UILayout.display_units(84.0, scale), width, UILayout.display_units(48.0, scale))
	$TitleRule.position = Vector2(left, top + UILayout.display_units(134.0, scale))
	$TitleRule.size = Vector2(width, UILayout.display_units(1.0, scale))
	$BrandMark.visible = false
	$WatchPanel.visible = false
	var buttons := _menu_buttons()
	var scroll_top := top + UILayout.display_units(146.0, scale)
	var footer_height := UILayout.display_units(8.0 + safe_insets.w, scale)
	_portrait_menu_scroll.offset_left = UILayout.display_units(safe_insets.x, scale) + left
	_portrait_menu_scroll.offset_right = -(UILayout.display_units(safe_insets.z, scale) + left)
	_portrait_menu_scroll.offset_top = scroll_top
	_portrait_menu_scroll.offset_bottom = -footer_height
	_portrait_menu_scroll.visible = true
	_portrait_menu_scroll.scroll_vertical = 0
	for button in buttons:
		button.visible = true
		if button.get_parent() != _portrait_menu_stack:
			if button.get_parent() != null:
				button.get_parent().remove_child(button)
			_portrait_menu_stack.add_child(button)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0.0, UILayout.display_units(62.0, scale))
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_font_size_override("font_size", maxi(26, roundi(28.0 / scale)))
	_portrait_menu_stack.add_theme_constant_override("separation", int(UILayout.display_units(2.0, scale)))
	_portrait_menu_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_portrait_menu_stack.alignment = BoxContainer.ALIGNMENT_CENTER
	var hint_h := UILayout.display_units(28.0, scale)
	UILayout.place($Hint, left, 720.0 - hint_h - UILayout.display_units(8.0 + safe_insets.w, scale), width, hint_h, 0.0, 1.0)
	$Hint.visible = false
	UILayout.place($Build, left, 720.0 - UILayout.display_units(42.0 + safe_insets.w, scale), width, UILayout.display_units(24.0, scale), 0.0, 1.0)
	$Build.visible = false
	$Era.add_theme_font_size_override("font_size", maxi(25, roundi(27.0 / scale)))
	$Tagline.add_theme_font_size_override("font_size", maxi(22, roundi(22.0 / scale)))
	$Hint.add_theme_font_size_override("font_size", maxi(18, roundi(20.0 / scale)))
	$Era.custom_minimum_size.y = UILayout.display_units(30.0, scale)
	$Tagline.custom_minimum_size.y = UILayout.display_units(48.0, scale)
	$Hint.custom_minimum_size.y = UILayout.display_units(32.0, scale)
	$Build.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if is_instance_valid(_settings_panel):
		var panel_left := UILayout.display_units(12.0 + safe_insets.x, scale)
		var panel_width := viewport_size.x - UILayout.display_units(24.0 + safe_width, scale)
		var safe_top := UILayout.display_units(safe_insets.y, scale)
		var safe_bottom := UILayout.display_units(safe_insets.w, scale)
		var max_panel_height := viewport_size.y - safe_top - safe_bottom - UILayout.display_units(24.0, scale)
		_settings_grow.visible = false
		_settings_grow.custom_minimum_size = Vector2.ZERO
		# VBoxContainer reports an unreliable minimum before wrapped labels have
		# their final width. Reserve a measured phone-height content panel instead
		# of shrinking to that transient minimum (which can clip every setting row).
		var panel_height := minf(max_panel_height, UILayout.display_units(430.0, scale))
		var panel_top := safe_top + maxf(UILayout.display_units(12.0, scale), (viewport_size.y - safe_top - safe_bottom - panel_height) * 0.5)
		var panel_size := Vector2(panel_width, panel_height)
		UILayout.place(_settings_panel, panel_left, panel_top, panel_size.x, panel_size.y)
		_settings_panel.custom_minimum_size = panel_size
		_settings_close_button.custom_minimum_size = Vector2(UILayout.display_units(42.0, scale), UILayout.display_units(42.0, scale))
		_renderer_option.custom_minimum_size.x = UILayout.display_units(180.0, scale)
		_orientation_option.custom_minimum_size = Vector2(UILayout.display_units(180.0, scale), UILayout.display_units(38.0, scale))
	_apply_controls_responsive_layout(viewport_size, size, safe_insets, scale, true)


func _apply_compact_landscape_layout(viewport_size: Vector2, screen_size: Vector2) -> void:
	_compact_layout = true
	_portrait_layout = false
	var scale := UILayout.display_scale(viewport_size, screen_size)
	var safe := _read_safe_area_insets(viewport_size, screen_size)
	UILayout.scale_theme_fonts(self, 1.0 / scale)
	if is_instance_valid(_portrait_menu_scroll):
		_portrait_menu_scroll.visible = false
	$BrandMark.visible = false
	$WatchPanel.visible = false
	$Build.visible = false
	$Hint.visible = false
	$Era.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	$Tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	$Era.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	$Tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	$Title.add_theme_font_size_override("font_size", maxi(42, roundi(58.0 / scale)))
	$TitleShadow.add_theme_font_size_override("font_size", maxi(42, roundi(58.0 / scale)))
	$Era.add_theme_font_size_override("font_size", maxi(16, roundi(16.0 / scale)))
	$Tagline.add_theme_font_size_override("font_size", maxi(15, roundi(15.0 / scale)))
	var left := UILayout.display_units(16.0 + safe.x, scale)
	var top := UILayout.display_units(14.0 + safe.y, scale)
	var title_group_css := clampf(screen_size.x * 0.38, 240.0, 360.0)
	var title_group := UILayout.display_units(title_group_css, scale)
	var seal_w := UILayout.display_units(44.0, scale)
	var seal_h := UILayout.display_units(62.0, scale)
	var title_x := left + seal_w + UILayout.display_units(10.0, scale)
	UILayout.place($Seal, left, top, seal_w, seal_h)
	UILayout.place(
		$TitleShadow,
		title_x,
		top - UILayout.display_units(3.0, scale),
		title_group - seal_w,
		UILayout.display_units(64.0, scale)
	)
	UILayout.place(
		$Title,
		title_x - UILayout.display_units(2.0, scale),
		top - UILayout.display_units(5.0, scale),
		title_group - seal_w,
		UILayout.display_units(64.0, scale)
	)
	UILayout.place(
		$Era,
		left,
		top + UILayout.display_units(72.0, scale),
		title_group,
		UILayout.display_units(28.0, scale)
	)
	UILayout.place(
		$Tagline,
		left,
		top + UILayout.display_units(100.0, scale),
		title_group,
		UILayout.display_units(46.0, scale)
	)
	UILayout.place(
		$TitleRule,
		left,
		top + UILayout.display_units(150.0, scale),
		title_group,
		UILayout.display_units(1.0, scale)
	)
	$Era.custom_minimum_size.y = UILayout.display_units(28.0, scale)
	$Tagline.custom_minimum_size.y = UILayout.display_units(46.0, scale)

	_compact_menu_grid.visible = true
	_compact_menu_grid.columns = 2
	_compact_menu_grid.add_theme_constant_override("h_separation", roundi(UILayout.display_units(8.0, scale)))
	_compact_menu_grid.add_theme_constant_override("v_separation", roundi(UILayout.display_units(8.0, scale)))
	var buttons := _menu_buttons()
	for button in buttons:
		if button.get_parent() != _compact_menu_grid:
			if button.get_parent() != null:
				button.get_parent().remove_child(button)
			_compact_menu_grid.add_child(button)
		button.visible = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.custom_minimum_size = Vector2(
			0.0,
			UILayout.display_units(44.0, scale)
		)
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_font_size_override("font_size", maxi(15, roundi(16.0 / scale)))
	for index in range(buttons.size()):
		var button := buttons[index]
		button.focus_neighbor_left = NodePath("")
		button.focus_neighbor_right = NodePath("")
		button.focus_neighbor_top = NodePath("")
		button.focus_neighbor_bottom = NodePath("")
		var column := index % 2
		if column > 0:
			button.focus_neighbor_left = button.get_path_to(buttons[index - 1])
		if column == 0 and index + 1 < buttons.size():
			button.focus_neighbor_right = button.get_path_to(buttons[index + 1])
		if index >= 2:
			button.focus_neighbor_top = button.get_path_to(buttons[index - 2])
		if index + 2 < buttons.size():
			button.focus_neighbor_bottom = button.get_path_to(buttons[index + 2])
		if column == 0 and index == buttons.size() - 1:
			button.focus_neighbor_right = button.get_path_to(buttons[0])
	var grid_left := left + title_group + UILayout.display_units(20.0, scale)
	var grid_right := viewport_size.x - UILayout.display_units(16.0 + safe.z, scale)
	var grid_width := maxf(1.0, grid_right - grid_left)
	var grid_available_top := top + UILayout.display_units(8.0, scale)
	var grid_bottom := viewport_size.y - UILayout.display_units(12.0 + safe.w, scale)
	var grid_rows := ceili(float(buttons.size()) / 2.0)
	var row_height_css := 44.0
	var row_gap_css := 8.0
	var grid_content_height := UILayout.display_units(
		float(grid_rows) * row_height_css + float(maxi(0, grid_rows - 1)) * row_gap_css,
		scale
	)
	var grid_top := grid_available_top + maxf(
		0.0,
		(grid_bottom - grid_available_top - grid_content_height) * 0.5
	)
	var stacked := screen_size.x - safe.x - safe.z < 655.0 or screen_size.y < 300.0
	_compact_menu_scroll.visible = stacked
	if stacked:
		var right := viewport_size.x - UILayout.display_units(16.0 + safe.z, scale)
		var width := maxf(1.0, right - left)
		var unit := 1.0 / scale
		$Title.add_theme_font_size_override("font_size", roundi(35.0 * unit))
		$TitleShadow.add_theme_font_size_override("font_size", roundi(35.0 * unit))
		$Tagline.visible = false
		$TitleRule.visible = false
		UILayout.place($Seal, left, top, 28.0 * unit, 42.0 * unit)
		UILayout.place($Title, left + 37.0 * unit, top, width - 37.0 * unit, 41.0 * unit)
		UILayout.place($TitleShadow, left + 38.0 * unit, top + unit, width - 38.0 * unit, 41.0 * unit)
		UILayout.place($Era, left, top + 43.0 * unit, width, 26.0 * unit)
		var scroll_top := top + 75.0 * unit
		UILayout.place(_compact_menu_scroll, left, scroll_top, width, maxf(1.0, grid_bottom - scroll_top))
		if _compact_menu_grid.get_parent() != _compact_menu_scroll:
			_compact_menu_grid.reparent(_compact_menu_scroll, false)
		_compact_menu_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		$Tagline.visible = true
		$TitleRule.visible = true
		if _compact_menu_grid.get_parent() != self:
			_compact_menu_grid.reparent(self, false)
		UILayout.place(_compact_menu_grid, grid_left, grid_top, grid_width, maxf(1.0, grid_content_height))
	_apply_compact_settings_layout(viewport_size, screen_size, safe, scale)
	_apply_controls_responsive_layout(viewport_size, screen_size, safe, scale, true)


func _apply_compact_settings_layout(
	viewport_size: Vector2,
	screen_size: Vector2,
	safe: Vector4,
	scale: float
) -> void:
	if not is_instance_valid(_settings_panel):
		return
	var panel_width := minf(screen_size.x - safe.x - safe.z - 24.0, 760.0)
	var panel_height := screen_size.y - safe.y - safe.w - 20.0
	var panel_size := Vector2(
		UILayout.display_units(panel_width, scale),
		UILayout.display_units(panel_height, scale)
	)
	var panel_left := UILayout.display_units((screen_size.x - panel_width) * 0.5 + safe.x, scale)
	var panel_top := UILayout.display_units(safe.y + 10.0, scale)
	UILayout.place(_settings_panel, panel_left, panel_top, panel_size.x, panel_size.y)
	_settings_panel.custom_minimum_size = panel_size
	_settings_grow.visible = false
	_settings_grow.custom_minimum_size = Vector2.ZERO
	_settings_close_button.custom_minimum_size = Vector2(
		UILayout.display_units(44.0, scale),
		UILayout.display_units(44.0, scale)
	)
	_settings_column.add_theme_constant_override("separation", roundi(UILayout.display_units(6.0, scale)))
	for row_node in _settings_column.get_children():
		if row_node is HBoxContainer:
			(row_node as HBoxContainer).custom_minimum_size.y = UILayout.display_units(42.0, scale)
			(row_node as HBoxContainer).add_theme_constant_override(
				"separation", roundi(UILayout.display_units(8.0, scale))
			)
	for option in [
		_fps_option, _renderer_option, _orientation_option, _language_option, _difficulty_option
	]:
		option.custom_minimum_size = Vector2(
			UILayout.display_units(170.0, scale),
			UILayout.display_units(40.0, scale)
		)
	for slider in [_bgm_slider, _sfx_slider]:
		slider.custom_minimum_size.y = UILayout.display_units(40.0, scale)
	for toggle in [_fullscreen_toggle, _vsync_toggle, _touch_hud_toggle, _touch_hud_auto_hide_toggle]:
		toggle.custom_minimum_size.y = UILayout.display_units(38.0, scale)
	_renderer_restart_button.custom_minimum_size.y = UILayout.display_units(40.0, scale)
	_controls_settings_button.custom_minimum_size = Vector2(
		UILayout.display_units(180.0, scale),
		UILayout.display_units(44.0, scale)
	)
	_back_button.custom_minimum_size = Vector2(
		UILayout.display_units(180.0, scale),
		UILayout.display_units(44.0, scale)
	)


func _build_portrait_menu_scroll() -> void:
	_portrait_menu_scroll = ScrollContainer.new()
	_portrait_menu_scroll.name = "PortraitMenuScroll"
	_portrait_menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_portrait_menu_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_portrait_menu_scroll.follow_focus = true
	_portrait_menu_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	TouchScroll.enable(_portrait_menu_scroll)
	_portrait_menu_scroll.z_index = 1
	_portrait_menu_scroll.visible = false
	_portrait_menu_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_portrait_menu_scroll)
	_portrait_menu_stack = VBoxContainer.new()
	_portrait_menu_stack.name = "PortraitMenuButtons"
	_portrait_menu_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_portrait_menu_scroll.add_child(_portrait_menu_stack)


func _build_compact_menu_grid() -> void:
	_compact_menu_scroll = ScrollContainer.new()
	_compact_menu_scroll.name = "CompactMenuScroll"
	_compact_menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_compact_menu_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_compact_menu_scroll.follow_focus = true
	_compact_menu_scroll.visible = false
	TouchScroll.enable(_compact_menu_scroll)
	add_child(_compact_menu_scroll)
	_compact_menu_grid = GridContainer.new()
	_compact_menu_grid.name = "CompactMenuGrid"
	_compact_menu_grid.columns = 2
	_compact_menu_grid.visible = false
	_compact_menu_grid.z_index = 2
	_compact_menu_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_compact_menu_grid)


func _apply_controls_responsive_layout(
	viewport_size: Vector2,
	screen_size: Vector2,
	safe_insets: Vector4,
	scale: float,
	portrait: bool
) -> void:
	if not is_instance_valid(_controls_overlay):
		return
	var panel := _controls_overlay.find_child("ControlsPanel", true, false) as PanelContainer
	var rows := _controls_overlay.find_child("ControlsRows", true, false) as VBoxContainer
	var scroll := _controls_overlay.find_child("ControlsScroll", true, false) as ScrollContainer
	if panel == null or rows == null:
		return
	if portrait:
		var left := UILayout.display_units(12.0 + safe_insets.x, scale)
		var right := UILayout.display_units(12.0 + safe_insets.z, scale)
		var top := UILayout.display_units(12.0 + safe_insets.y, scale)
		var bottom := UILayout.display_units(12.0 + safe_insets.w, scale)
		var panel_size := Vector2(
			maxf(1.0, viewport_size.x - left - right),
			maxf(1.0, viewport_size.y - top - bottom)
		)
		UILayout.place(panel, left, top, panel_size.x, panel_size.y)
		panel.custom_minimum_size = panel_size
		_controls_close.custom_minimum_size = Vector2(
			UILayout.display_units(44.0, scale), UILayout.display_units(44.0, scale)
		)
		_controls_title.add_theme_font_size_override("font_size", maxi(22, roundi(26.0 / scale)))
		_controls_hint.custom_minimum_size.y = UILayout.display_units(52.0, scale)
		_controls_hint.add_theme_font_size_override("font_size", maxi(14, roundi(14.0 / scale)))
		rows.add_theme_constant_override("separation", roundi(6.0 * scale))
		for action in InputSetup.ORDER:
			var row := rows.find_child("Row_%s" % action, true, false) as HBoxContainer
			var action_label := row.find_child("Label_%s" % action, true, false) as Label
			var binding_label := row.find_child("Binding_%s" % action, true, false) as Label
			var rebind := row.find_child("Rebind_%s" % action, true, false) as Button
			row.add_theme_constant_override("separation", roundi(4.0 * scale))
			row.custom_minimum_size.y = UILayout.display_units(44.0, scale)
			action_label.custom_minimum_size = Vector2(0.0, UILayout.display_units(44.0, scale))
			action_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			action_label.add_theme_font_size_override("font_size", maxi(14, roundi(15.0 / scale)))
			binding_label.custom_minimum_size = Vector2(
				UILayout.display_units(72.0, scale), UILayout.display_units(44.0, scale)
			)
			binding_label.add_theme_font_size_override("font_size", maxi(14, roundi(15.0 / scale)))
			rebind.custom_minimum_size = Vector2(
				UILayout.display_units(96.0, scale), UILayout.display_units(48.0, scale)
			)
			rebind.add_theme_font_size_override("font_size", maxi(13, roundi(13.0 / scale)))
		_controls_reset.custom_minimum_size = Vector2(0.0, UILayout.display_units(46.0, scale))
		_controls_done.custom_minimum_size = Vector2(0.0, UILayout.display_units(46.0, scale))
		_controls_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_controls_done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if scroll != null:
			scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
			TouchScroll.enable(scroll)
	else:
		UILayout.place(panel, 300.0, 46.0, 680.0, 628.0, 0.5, 0.0)
		panel.custom_minimum_size = Vector2(680.0, 628.0)
		_controls_close.custom_minimum_size = Vector2(42.0, 38.0)
		_controls_hint.custom_minimum_size = Vector2(0.0, 40.0)
		rows.add_theme_constant_override("separation", 6)
		for action in InputSetup.ORDER:
			var row := rows.find_child("Row_%s" % action, true, false) as HBoxContainer
			row.add_theme_constant_override("separation", 10)
			row.custom_minimum_size.y = 0.0
			var action_label := row.find_child("Label_%s" % action, true, false) as Label
			action_label.custom_minimum_size = Vector2(220.0, 30.0)
			var binding_label := row.find_child("Binding_%s" % action, true, false) as Label
			binding_label.custom_minimum_size = Vector2(190.0, 30.0)
			var rebind := row.find_child("Rebind_%s" % action, true, false) as Button
			rebind.custom_minimum_size = Vector2(110.0, 32.0)
		_controls_reset.custom_minimum_size = Vector2(220.0, 46.0)
		_controls_done.custom_minimum_size = Vector2(236.0, 46.0)
		_controls_reset.size_flags_horizontal = Control.SIZE_FILL
		_controls_done.size_flags_horizontal = Control.SIZE_FILL


func _read_safe_area_insets(_viewport_size: Vector2, _screen_size: Vector2) -> Vector4:
	return UILayout.safe_area_insets()


func _show_scrollbar_on_touch(scroll: ScrollContainer) -> void:
	# Touch and Web layouts keep more settings rows behind a scroll container.
	# A permanently visible bar makes the hidden rows discoverable instead of
	# relying on an invisible swipe gesture.
	if GameSettings.is_web_platform() or DisplayServer.is_touchscreen_available():
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS


func _disable_web_page_scrolling() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("(function(){document.documentElement.style.overflow='hidden';document.documentElement.style.overscrollBehavior='none';document.body.style.overflow='hidden';document.body.style.overscrollBehavior='none';var canvas=document.querySelector('canvas');if(canvas)canvas.style.touchAction='none';})();", true)


func open_settings() -> void:
	if _settings_overlay.visible:
		return
	_settings_overlay.visible = true
	for button in [_start_button, _menu_codex_button, _tutorial_button, _settings_button, _about_button, _language_button, _quit_button]:
		button.focus_mode = Control.FOCUS_NONE
	_sync_settings_controls()
	_bgm_slider.grab_focus()
	SaveSystem.autosave({"last_mode": "settings"})


func close_settings() -> void:
	if not _settings_overlay.visible:
		return
	if _controls_overlay.visible:
		close_controls()
	_settings_overlay.visible = false
	for button in [_start_button, _menu_codex_button, _tutorial_button, _settings_button, _about_button, _language_button, _quit_button]:
		button.focus_mode = Control.FOCUS_ALL
	_settings_button.grab_focus()
	SaveSystem.autosave({"last_mode": "menu"})


func _unhandled_input(event: InputEvent) -> void:
	if not _capture_action.is_empty():
		return
	if is_instance_valid(_tutorial_overlay) and _tutorial_overlay.visible:
		return
	if OS.is_debug_build() and event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_F3:
			get_viewport().set_input_as_handled()
			get_tree().change_scene_to_file("res://scenes/debug/debug_hub.tscn")
			return
	if event.is_action_pressed("ui_cancel") and _web_exit_notice.visible:
		hide_web_exit_notice()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _controls_overlay.visible:
		close_controls()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _settings_overlay.visible:
		close_settings()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_codex") and not _settings_overlay.visible:
		_on_codex_pressed()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		SaveSystem.autosave({"last_mode": "menu"})
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		var mode := "menu"
		if is_instance_valid(_settings_overlay) and _settings_overlay.visible:
			mode = "settings"
		SaveSystem.autosave({"last_mode": mode})


func _exit_tree() -> void:
	_cancel_codex_visual_warm()
	AudioBus.pause_about_bgm()
	if is_instance_valid(_about_cache):
		_about_cache.queue_free()
	if is_instance_valid(_codex_cache):
		_codex_cache.queue_free()
	_about_cache = null
	_codex_cache = null
	_about_overlay = null
	_codex_overlay = null
	_about_prewarm_timer = null
	_codex_prewarm_timer = null


func _build_theme() -> void:
	var menu_theme := Theme.new()
	menu_theme.default_font = _ui_font
	menu_theme.default_font_size = 20
	UIControls.install(menu_theme)
	theme = menu_theme


func _build_backdrop() -> void:
	var backdrop := BackdropScript.new()
	backdrop.name = "Backdrop"
	# Web 端保留动态背景，改用降频重绘控制开销；reduced_motion 只留给无障碍需求。
	backdrop.configure_web_mode(
		WebExitBridge.is_web_platform(web_platform_override) or GameSettings.is_web_platform()
	)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_header() -> void:
	var seal := Panel.new()
	seal.name = "Seal"
	UILayout.place(seal, 96.0, 110.0, 60.0, 84.0)
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.add_theme_stylebox_override("panel", _flat_box(VERMILION, GOLD, 1, 2))
	add_child(seal)

	var seal_text := _make_label("SealText", "永\n昌", 20, PAPER)
	seal_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	seal_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal_text.add_theme_constant_override("line_spacing", -6)
	seal.add_child(seal_text)
	seal_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title_shadow := _label("TitleShadow", "守望", Vector2(178.0, 92.0), 94, Color(0.0, 0.0, 0.0, 0.62))
	title_shadow.add_theme_constant_override("outline_size", 8)
	title_shadow.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02, 0.48))

	var title := _label("Title", "守望", Vector2(174.0, 88.0), 94, GOLD)
	title.add_theme_constant_override("outline_size", 6)
	title.add_theme_color_override("font_outline_color", Color("#160d08"))

	var era := _label("Era", "", Vector2(180.0, 208.0), 21, Color("#fff0d6"))
	era.add_theme_constant_override("outline_size", 8)
	era.add_theme_color_override("font_outline_color", Color("#080d12"))
	_register_label(era, "app.era")
	var tagline := _label("Tagline", "", Vector2(182.0, 242.0), 19, Color("#fff2dc"))
	tagline.add_theme_constant_override("outline_size", 8)
	tagline.add_theme_color_override("font_outline_color", Color("#080d12"))
	_register_label(tagline, "app.tagline")

	var rule := ColorRect.new()
	rule.name = "TitleRule"
	UILayout.place(rule, 181.0, 286.0, 402.0, 1.0)
	rule.color = Color(GOLD, 0.42)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)

	var brand_mark := _label("BrandMark", "2026 · OSGJ", Vector2(506.0, 294.0), 12, Color(MUTED, 0.62))
	UILayout.place(brand_mark, 506.0, 294.0, 160.0, 20.0)


func _build_menu() -> void:
	# 七个入口仍完整落在页脚上方；教程可在首次守夜后随时重播。
	var button_y := 300.0
	var step := 46.0
	_start_button = _make_button("StartButton", "menu.start", true)
	UILayout.place(_start_button, 180.0, button_y, 320.0, 44.0)
	add_child(_start_button)
	_start_button.pressed.connect(_on_start_pressed)

	_menu_codex_button = _make_button("MenuCodexButton", "menu.codex")
	UILayout.place(_menu_codex_button, 180.0, button_y + step, 320.0, 44.0)
	add_child(_menu_codex_button)
	_menu_codex_button.pressed.connect(_on_codex_pressed)

	_tutorial_button = _make_button("TutorialButton", "menu.tutorial")
	UILayout.place(_tutorial_button, 180.0, button_y + step * 2.0, 320.0, 44.0)
	add_child(_tutorial_button)
	_tutorial_button.pressed.connect(_on_tutorial_pressed)

	_settings_button = _make_button("SettingsButton", "menu.settings")
	UILayout.place(_settings_button, 180.0, button_y + step * 3.0, 320.0, 44.0)
	add_child(_settings_button)
	_settings_button.pressed.connect(open_settings)

	_about_button = _make_button("AboutButton", "menu.about")
	UILayout.place(_about_button, 180.0, button_y + step * 4.0, 320.0, 44.0)
	add_child(_about_button)
	_about_button.pressed.connect(_on_about_pressed)

	_language_button = _make_button("LanguageButton", "menu.language")
	UILayout.place(_language_button, 180.0, button_y + step * 5.0, 320.0, 44.0)
	add_child(_language_button)
	_language_button.pressed.connect(_on_language_pressed)

	_quit_button = _make_button("QuitButton", "menu.quit")
	UILayout.place(_quit_button, 180.0, button_y + step * 6.0, 320.0, 44.0)
	add_child(_quit_button)
	_quit_button.pressed.connect(_on_quit_pressed)



func _open_scripted_debug_case() -> bool:
	if not OS.has_feature("web") or not OS.is_debug_build() or get_parent() != get_tree().root:
		return false
	var case_id := str(JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('debug_case') || ''", true)).strip_edges()
	if case_id.is_empty():
		return false
	call_deferred("_open_scripted_debug_case_deferred", case_id)
	return true


func _open_scripted_debug_case_deferred(case_id: String) -> void:
	var debug_scene := load("res://scenes/debug/component_state_lab.tscn") as PackedScene
	if debug_scene == null:
		return
	var lab := debug_scene.instantiate()
	lab.set("initial_case", case_id)
	get_tree().root.add_child(lab)
	get_tree().current_scene = lab
	queue_free()


func _menu_buttons() -> Array[Button]:
	return [_start_button, _menu_codex_button, _tutorial_button, _settings_button, _about_button, _language_button, _quit_button]


func _build_watch_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "WatchPanel"
	UILayout.place(panel, 792.0, 128.0, 400.0, 470.0, 1.0, 0.0)
	panel.add_theme_stylebox_override("panel", _panel_texture_box(30))
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	margin.add_child(column)

	var heading := HBoxContainer.new()
	column.add_child(heading)
	_register_label(_make_label("PanelTitle", "", 27, GOLD), "panel.title")
	heading.add_child(_i18n_labels[-1]["node"])
	var heading_spacer := Control.new()
	heading_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(heading_spacer)
	var small_seal := _make_label("PanelSeal", "永昌", 13, Color(VERMILION_LIGHT, 0.95))
	small_seal.add_theme_constant_override("outline_size", 1)
	small_seal.add_theme_color_override("font_outline_color", Color(GOLD, 0.45))
	heading.add_child(small_seal)

	column.add_child(_rule())

	_autosave_value = _stat_row(column, "panel.autosave", "AutosaveValue")
	_last_saved_value = _stat_row(column, "panel.last_saved", "LastSavedValue")
	_runs_value = _stat_row(column, "panel.runs", "RunsValue")
	_best_value = _stat_row(column, "panel.best", "BestValue")
	_language_value = _stat_row(column, "panel.language", "LanguageValue")

	column.add_child(_rule())
	_register_label(_make_label("MusicHeading", "", 15, MUTED), "panel.music")
	column.add_child(_i18n_labels[-1]["node"])

	var music_title := _make_label("MusicTitle", "Samurai Nights · Majadroid", 22, PAPER)
	column.add_child(music_title)

	_build_night_anchors(column)

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(grow)

	_register_label(_make_label("PanelQuote", "", 16, Color(GOLD, 0.78)), "panel.quote")
	_i18n_labels[-1]["node"].autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_i18n_labels[-1]["node"])

	var version_row := HBoxContainer.new()
	column.add_child(version_row)
	var game_version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	var version := _make_label(
		"Version",
		Locale.t("panel.version").format({"version": game_version}),
		12,
		Color(MUTED, 0.54)
	)
	version_row.add_child(version)
	var version_spacer := Control.new()
	version_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version_row.add_child(version_spacer)
	var autosave_note := _make_label("AutosaveNote", "●", 12, Color(GOLD, 0.72))
	version_row.add_child(autosave_note)


func _build_night_anchors(parent: VBoxContainer) -> void:
	var row := HFlowContainer.new()
	row.name = "NightAnchors"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 2)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	var anchors := [
		{"name": "AnchorLantern", "key": "anchor.lantern", "icon": ICON_LANTERN},
		{"name": "AnchorWatchtower", "key": "anchor.watchtower", "icon": ICON_WATCHTOWER},
		{"name": "AnchorShield", "key": "anchor.shield", "icon": ICON_SHIELD},
		{"name": "AnchorFeast", "key": "anchor.feast", "icon": ICON_FEAST},
		{"name": "AnchorScroll", "key": "anchor.scroll", "icon": ICON_SCROLL},
	]
	for spec in anchors:
		var key := str(spec["key"])
		var chip: Dictionary = IconChips.make_inline(
			spec["icon"] as Texture2D,
			Locale.t(key),
			18
		)
		var chip_root: Control = chip["root"]
		chip_root.name = str(spec["name"])
		row.add_child(chip_root)
		_register_label(chip["label"] as Label, key)


func _build_footer() -> void:
	var hint := _label("Hint", "", Vector2(182.0, 644.0), 14, Color(MUTED, 0.70))
	UILayout.place(hint, 182.0, 644.0, 600.0, 24.0, 0.0, 1.0)
	_register_label(hint, "menu.hint")
	var build := _label("Build", "YONGCHANG · 1558", Vector2(1000.0, 674.0), 12, Color(MUTED, 0.46))
	build.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UILayout.place(build, 1000.0, 674.0, 180.0, 20.0, 1.0, 1.0)


func _build_settings_overlay() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.name = "SettingsOverlay"
	_settings_overlay.visible = false
	_settings_overlay.z_index = 20
	add_child(_settings_overlay)
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.015, 0.025, 0.030, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_settings_panel = PanelContainer.new()
	_settings_panel.name = "SettingsPanel"
	UILayout.place(_settings_panel, 340.0, 40.0, 600.0, 640.0, 0.5, 0.0)
	_settings_panel.custom_minimum_size = Vector2(600.0, 640.0)
	_settings_panel.add_theme_stylebox_override("panel", _panel_texture_box(28))
	_settings_overlay.add_child(_settings_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	_settings_panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	_register_label(_make_label("SettingsTitle", "", 30, GOLD), "settings.title")
	header.add_child(_i18n_labels[-1]["node"])
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_spacer)
	_settings_close_button = _make_text_button("CloseButton", "×", 30, Vector2(42.0, 38.0))
	_settings_close_button.pressed.connect(close_settings)
	header.add_child(_settings_close_button)

	column.add_child(_rule())

	var settings_scroll := ScrollContainer.new()
	settings_scroll.name = "SettingsScroll"
	settings_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	settings_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	settings_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	TouchScroll.enable(settings_scroll)
	_show_scrollbar_on_touch(settings_scroll)
	column.add_child(settings_scroll)

	var settings_rows := VBoxContainer.new()
	settings_rows.name = "SettingsRows"
	settings_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_rows.add_theme_constant_override("separation", 8)
	settings_scroll.add_child(settings_rows)

	var bgm_row := HBoxContainer.new()
	bgm_row.add_theme_constant_override("separation", 12)
	_bgm_slider = _make_slider(GameSettings.bgm_volume)
	_bgm_slider.name = "BgmSlider"
	_bgm_slider.value_changed.connect(_on_bgm_changed)
	_bgm_slider.drag_ended.connect(_on_slider_drag_ended)
	bgm_row.add_child(_bgm_slider)
	_bgm_value = _make_label("BgmValue", "", 15, MUTED)
	_bgm_value.custom_minimum_size = Vector2(54.0, 0.0)
	_bgm_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bgm_row.add_child(_bgm_value)
	_setting_row(settings_rows, "settings.bgm", bgm_row)

	var sfx_row := HBoxContainer.new()
	sfx_row.add_theme_constant_override("separation", 12)
	_sfx_slider = _make_slider(GameSettings.sfx_volume)
	_sfx_slider.name = "SfxSlider"
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_sfx_slider.drag_ended.connect(_on_slider_drag_ended)
	sfx_row.add_child(_sfx_slider)
	_sfx_value = _make_label("SfxValue", "", 15, MUTED)
	_sfx_value.custom_minimum_size = Vector2(54.0, 0.0)
	_sfx_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sfx_row.add_child(_sfx_value)
	_setting_row(settings_rows, "settings.sfx", sfx_row)

	_fullscreen_toggle = CheckButton.new()
	_fullscreen_toggle.name = "FullscreenToggle"
	_fullscreen_toggle.button_pressed = GameSettings.fullscreen
	_fullscreen_toggle.add_theme_font_size_override("font_size", 17)
	_fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	_setting_row(settings_rows, "settings.fullscreen", _fullscreen_toggle)

	_fps_option = OptionButton.new()
	_fps_option.name = "FpsLimitOption"
	_fps_option.custom_minimum_size = Vector2(206.0, 36.0)
	for limit in GameSettings.FPS_LIMITS:
		_fps_option.add_item(_fps_option_text(int(limit)))
	_fps_option.item_selected.connect(_on_fps_selected)
	UIControls.apply_option(_fps_option)
	_setting_row(settings_rows, "settings.fps", _fps_option)

	_vsync_toggle = CheckButton.new()
	_vsync_toggle.name = "VsyncToggle"
	_vsync_toggle.add_theme_font_size_override("font_size", 17)
	_vsync_toggle.toggled.connect(_on_vsync_toggled)
	_setting_row(settings_rows, "settings.vsync", _vsync_toggle)

	_touch_hud_toggle = CheckButton.new()
	_touch_hud_toggle.name = "TouchHudToggle"
	_touch_hud_toggle.add_theme_font_size_override("font_size", 17)
	_touch_hud_toggle.toggled.connect(_on_touch_hud_toggled)
	_setting_row(settings_rows, "settings.touch_hud", _touch_hud_toggle)

	_touch_hud_auto_hide_toggle = CheckButton.new()
	_touch_hud_auto_hide_toggle.name = "TouchHudAutoHideToggle"
	_touch_hud_auto_hide_toggle.add_theme_font_size_override("font_size", 17)
	_touch_hud_auto_hide_toggle.toggled.connect(_on_touch_hud_auto_hide_toggled)
	_setting_row(settings_rows, "settings.touch_hud_gamepad_hide", _touch_hud_auto_hide_toggle)

	_renderer_option = OptionButton.new()
	_renderer_option.name = "RendererOption"
	_renderer_option.custom_minimum_size = Vector2(206.0, 36.0)
	_sync_renderer_option_items()
	_renderer_option.item_selected.connect(_on_renderer_selected)
	UIControls.apply_option(_renderer_option)
	_setting_row(settings_rows, "settings.renderer", _renderer_option)

	var renderer_status_row := HBoxContainer.new()
	renderer_status_row.name = "RendererStatusRow"
	renderer_status_row.add_theme_constant_override("separation", 12)
	_renderer_status = _make_label("RendererStatus", "", 13, Color(MUTED, 0.80))
	_renderer_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_renderer_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	renderer_status_row.add_child(_renderer_status)
	_renderer_restart_button = _make_text_button(
		"RestartRendererButton",
		"",
		14,
		Vector2(132.0, 34.0)
	)
	_renderer_restart_button.pressed.connect(_on_restart_renderer_pressed)
	renderer_status_row.add_child(_renderer_restart_button)
	settings_rows.add_child(renderer_status_row)

	_orientation_option = OptionButton.new()
	_orientation_option.name = "WebOrientationOption"
	_orientation_option.add_item(Locale.t("settings.orientation_portrait"))
	_orientation_option.add_item(Locale.t("settings.orientation_landscape"))
	_orientation_option.item_selected.connect(_on_web_orientation_selected)
	# Expose orientation preference on every Web build. Touch detection can arrive late
	# in embedded WebViews, and screen orientation locking remains best effort.
	_orientation_option.visible = GameSettings.is_web_platform()
	UIControls.apply_option(_orientation_option)
	_setting_row(settings_rows, "settings.orientation", _orientation_option)
	settings_rows.get_child(settings_rows.get_child_count() - 1).visible = _orientation_option.visible

	_language_option = OptionButton.new()
	_language_option.name = "LanguageOption"
	_language_option.custom_minimum_size = Vector2(206.0, 36.0)
	_language_option.add_item("中文", 0)
	_language_option.add_item("English", 1)
	_language_option.item_selected.connect(_on_language_selected)
	UIControls.apply_option(_language_option)
	_setting_row(settings_rows, "settings.language", _language_option)

	_difficulty_option = OptionButton.new()
	_difficulty_option.name = "DifficultyOption"
	_difficulty_option.custom_minimum_size = Vector2(206.0, 36.0)
	for code in GameSettings.DIFFICULTY_CODES:
		_difficulty_option.add_item(Locale.t("settings.difficulty.%s" % code))
	_difficulty_option.item_selected.connect(_on_difficulty_selected)
	UIControls.apply_option(_difficulty_option)
	_setting_row(settings_rows, "settings.difficulty", _difficulty_option)

	settings_rows.add_child(_rule())
	_settings_note = _make_label("SettingsNote", "", 12, Color(MUTED, 0.54))
	_settings_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_settings_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_register_label(_settings_note, "settings.note")
	settings_rows.add_child(_settings_note)
	_settings_column = settings_rows
	var grow := Control.new()
	_settings_grow = grow
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_rows.add_child(grow)

	var back_row := HBoxContainer.new()
	back_row.add_theme_constant_override("separation", 12)
	column.add_child(back_row)
	var controls_button := _make_button("ControlsButton", "settings.controls")
	controls_button.custom_minimum_size = Vector2(220.0, 48.0)
	controls_button.pressed.connect(open_controls)
	back_row.add_child(controls_button)
	_controls_settings_button = controls_button
	var back_spacer := Control.new()
	back_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_row.add_child(back_spacer)
	_back_button = _make_button("BackButton", "settings.back", true)
	_back_button.custom_minimum_size = Vector2(236.0, 48.0)
	_back_button.pressed.connect(close_settings)
	back_row.add_child(_back_button)


func _build_controls_overlay() -> void:
	_controls_overlay = Control.new()
	_controls_overlay.name = "ControlsOverlay"
	_controls_overlay.visible = false
	_controls_overlay.z_index = 30
	add_child(_controls_overlay)
	_controls_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.015, 0.025, 0.030, 0.90)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_controls_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.name = "ControlsPanel"
	UILayout.place(panel, 300.0, 46.0, 680.0, 628.0, 0.5, 0.0)
	panel.custom_minimum_size = Vector2(680.0, 628.0)
	panel.add_theme_stylebox_override("panel", _panel_texture_box(28))
	_controls_overlay.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	_controls_title = _make_label("ControlsTitle", "", 30, GOLD)
	header.add_child(_controls_title)
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_spacer)
	_controls_close = _make_text_button("ControlsCloseButton", "×", 30, Vector2(42.0, 38.0))
	_controls_close.pressed.connect(close_controls)
	header.add_child(_controls_close)

	column.add_child(_rule())

	_controls_hint = _make_label("ControlsHint", "", 14, Color(MUTED, 0.92))
	_controls_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controls_hint.custom_minimum_size = Vector2(0.0, 40.0)
	column.add_child(_controls_hint)

	var scroll := ScrollContainer.new()
	scroll.name = "ControlsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.enable(scroll)
	_show_scrollbar_on_touch(scroll)
	column.add_child(scroll)

	var rows := VBoxContainer.new()
	rows.name = "ControlsRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	scroll.add_child(rows)

	for action in InputSetup.ORDER:
		var row := HBoxContainer.new()
		row.name = "Row_%s" % action
		row.add_theme_constant_override("separation", 10)
		rows.add_child(row)
		var action_label := _make_label("Label_%s" % action, "", 16, PAPER)
		action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_label.custom_minimum_size = Vector2(220.0, 30.0)
		row.add_child(action_label)
		var binding_label := _make_label("Binding_%s" % action, "—", 16, GOLD)
		binding_label.custom_minimum_size = Vector2(190.0, 30.0)
		binding_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(binding_label)
		_binding_labels[action] = binding_label
		var rebind := _make_text_button("Rebind_%s" % action, "", 14, Vector2(110.0, 32.0))
		rebind.name = "Rebind_%s" % action
		rebind.set_meta("action", action)
		rebind.pressed.connect(_begin_capture.bind(action))
		row.add_child(rebind)

	column.add_child(_rule())

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	column.add_child(footer)
	_controls_reset = _make_button("ControlsResetButton", "controls.reset")
	_controls_reset.custom_minimum_size = Vector2(220.0, 46.0)
	_controls_reset.pressed.connect(_on_reset_bindings)
	footer.add_child(_controls_reset)
	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_spacer)
	var done := _make_button("ControlsDoneButton", "controls.done", true)
	done.custom_minimum_size = Vector2(236.0, 46.0)
	done.pressed.connect(close_controls)
	footer.add_child(done)
	_controls_done = done


func _build_tutorial_overlay() -> void:
	_tutorial_overlay = TutorialOverlay.new()
	_tutorial_overlay.z_index = 40
	add_child(_tutorial_overlay)
	_tutorial_overlay.closed.connect(_on_tutorial_closed)
	_tutorial_overlay.replay_prologue_requested.connect(_on_tutorial_replay_prologue)


func _build_web_exit_overlay() -> void:
	_web_exit_notice = Control.new()
	_web_exit_notice.name = "WebExitNotice"
	_web_exit_notice.visible = false
	_web_exit_notice.z_index = 50
	add_child(_web_exit_notice)
	_web_exit_notice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.015, 0.025, 0.030, 0.92)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_web_exit_notice.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.name = "WebExitPanel"
	UILayout.place(panel, 330.0, 148.0, 620.0, 424.0, 0.5, 0.0)
	panel.add_theme_stylebox_override("panel", _panel_texture_box(30))
	_web_exit_notice.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)

	_web_exit_title = _make_label("WebExitTitle", "", 30, GOLD)
	column.add_child(_web_exit_title)
	_web_exit_body = _make_label("WebExitBody", "", 16, Color(PAPER, 0.92))
	_web_exit_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_web_exit_body.custom_minimum_size = Vector2(0.0, 92.0)
	column.add_child(_web_exit_body)
	column.add_child(_rule())

	_web_exit_reload_button = _make_button("WebExitReloadButton", "web_exit.reload")
	_web_exit_reload_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_web_exit_reload_button.pressed.connect(_on_web_reload_pressed)
	column.add_child(_web_exit_reload_button)

	_web_exit_repo_button = _make_button("WebExitRepositoryButton", "web_exit.repository")
	_web_exit_repo_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_web_exit_repo_button.pressed.connect(_on_web_repository_pressed)
	column.add_child(_web_exit_repo_button)

	_web_exit_dismiss_button = _make_button("WebExitDismissButton", "web_exit.dismiss", true)
	_web_exit_dismiss_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_web_exit_dismiss_button.pressed.connect(hide_web_exit_notice)
	column.add_child(_web_exit_dismiss_button)


func _on_tutorial_pressed() -> void:
	for button in [_start_button, _menu_codex_button, _tutorial_button, _settings_button, _about_button, _language_button, _quit_button]:
		button.focus_mode = Control.FOCUS_NONE
	_tutorial_overlay.open(false, true)


func _on_tutorial_replay_prologue() -> void:
	SaveSystem.autosave({"last_mode": "prologue"})
	get_tree().change_scene_to_file("res://scenes/prologue.tscn")


func _on_tutorial_closed(_skipped: bool) -> void:
	SaveSystem.complete_tutorial()
	for button in [_start_button, _menu_codex_button, _tutorial_button, _settings_button, _about_button, _language_button, _quit_button]:
		button.focus_mode = Control.FOCUS_ALL
	_tutorial_button.grab_focus()


func open_controls() -> void:
	if _controls_overlay.visible:
		return
	_end_capture()
	_controls_overlay.visible = true
	_apply_responsive_layout()
	_refresh_controls_texts()
	SaveSystem.autosave({"last_mode": "controls"})


func close_controls() -> void:
	if not _controls_overlay.visible:
		return
	_end_capture()
	_controls_overlay.visible = false
	AudioBus.play_back()
	if is_instance_valid(_back_button):
		_back_button.grab_focus()


func _begin_capture(action: String) -> void:
	_capture_action = action
	_controls_hint.text = Locale.t("controls.press_key", {"action": Locale.t("control.%s" % action)})
	_controls_hint.add_theme_color_override("font_color", GOLD)


func _end_capture() -> void:
	_capture_action = ""
	_refresh_controls_texts()


func _input(event: InputEvent) -> void:
	if _capture_action.is_empty():
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		var code := int(key_event.physical_keycode)
		if code <= 0:
			code = int(key_event.keycode)
		if code == KEY_ESCAPE:
			_end_capture()
			get_viewport().set_input_as_handled()
			return
		_apply_capture(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if not mouse_event.pressed:
			return
		if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			_end_capture()
			get_viewport().set_input_as_handled()
			return
		_apply_capture(event)
		get_viewport().set_input_as_handled()


func _apply_capture(event: InputEvent) -> void:
	var token := InputSetup.token_from_event(event)
	if token.is_empty():
		return
	var conflict := InputSetup.conflict_for(_capture_action, token)
	if not conflict.is_empty():
		_controls_hint.text = Locale.t("controls.conflict", {"action": Locale.t("control.%s" % conflict)})
		_controls_hint.add_theme_color_override("font_color", VERMILION_LIGHT)
		return
	GameSettings.set_binding(_capture_action, token)
	_end_capture()


func _on_reset_bindings() -> void:
	GameSettings.reset_bindings()
	_end_capture()
	_controls_hint.text = Locale.t("controls.reset_done")
	_controls_hint.add_theme_color_override("font_color", GOLD)


func _refresh_controls_texts() -> void:
	if not is_instance_valid(_controls_overlay):
		return
	_controls_title.text = Locale.t("controls.title")
	_controls_close.text = "×"
	_controls_reset.text = Locale.t("controls.reset")
	_controls_hint.text = Locale.t("controls.hint")
	_controls_hint.add_theme_color_override("font_color", Color(MUTED, 0.92))
	var rows := _controls_overlay.find_child("ControlsRows", true, false) as VBoxContainer
	if rows != null:
		for action in InputSetup.ORDER:
			var label := rows.find_child("Label_%s" % action, true, false) as Label
			if label != null:
				label.text = Locale.t("control.%s" % action)
			var rebind := rows.find_child("Rebind_%s" % action, true, false) as Button
			if rebind != null:
				rebind.text = Locale.t("controls.rebind")
			var binding := _binding_labels.get(action, null) as Label
			if binding != null:
				binding.text = InputSetup.describe(action)


func _connect_signals() -> void:
	Locale.language_changed.connect(_on_language_changed)
	SaveSystem.saved.connect(_update_stats)


func _install_autosave_timer() -> void:
	var timer := Timer.new()
	timer.name = "AutosaveTimer"
	timer.wait_time = 20.0
	timer.autostart = true
	timer.timeout.connect(_on_autosave_timeout)
	add_child(timer)


func _on_start_pressed() -> void:
	if not bool(SaveSystem.data.get("prologue_seen", false)):
		SaveSystem.autosave({"last_mode": "prologue"})
		get_tree().change_scene_to_file("res://scenes/prologue.tscn")
		return
	SaveSystem.autosave({"last_mode": "select"})
	get_tree().change_scene_to_file("res://scenes/character_select.tscn")


func _on_language_pressed() -> void:
	Locale.toggle_language()
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_about_pressed() -> void:
	_open_about_overlay()


func _open_about_overlay() -> void:
	_cancel_codex_visual_warm()
	if is_instance_valid(_about_cache):
		_about_overlay = _about_cache
		_hide_menu_for_overlay()
		get_tree().root.move_child(_about_cache, -1)
		_about_cache.activate()
		return
	SaveSystem.autosave({"last_mode": "about"})
	var overlay := (load(ABOUT_SCENE_PATH) as PackedScene).instantiate()
	overlay.overlay_mode = true
	overlay.cache_on_close = true
	overlay.defer_content = true
	overlay.closed.connect(_close_about_overlay)
	_about_cache = overlay
	_about_overlay = overlay
	_hide_menu_for_overlay()
	get_tree().root.add_child(overlay)


func _hide_menu_for_overlay() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func _restore_menu_after_overlay() -> void:
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	if is_instance_valid(_start_button):
		_start_button.grab_focus()


func _schedule_overlay_prewarm() -> void:
	if not is_inside_tree() or is_instance_valid(_about_cache) or is_instance_valid(_about_prewarm_timer):
		return
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.45
	timer.timeout.connect(_prewarm_about_overlay)
	add_child(timer)
	_about_prewarm_timer = timer
	timer.start()


func _prewarm_about_overlay() -> void:
	_about_prewarm_timer = null
	if not is_inside_tree() or is_instance_valid(_about_cache):
		return
	var overlay := (load(ABOUT_SCENE_PATH) as PackedScene).instantiate()
	overlay.overlay_mode = true
	overlay.prewarm_mode = true
	overlay.defer_content = true
	overlay.cache_on_close = true
	overlay.visible = false
	overlay.process_mode = Node.PROCESS_MODE_DISABLED
	overlay.closed.connect(_close_about_overlay)
	_about_cache = overlay
	_about_overlay = overlay
	var menu_index := get_index()
	get_tree().root.add_child(overlay)
	get_tree().root.move_child(overlay, menu_index)
	call_deferred("_schedule_codex_prewarm")


func _close_about_overlay() -> void:
	_about_overlay = null
	_restore_menu_after_overlay()
	_schedule_codex_prewarm()
	_resume_codex_visual_warm()


func _on_codex_pressed() -> void:
	SaveSystem.autosave({"last_mode": "codex"})
	_open_codex_overlay()


func _open_codex_overlay() -> void:
	_cancel_codex_visual_warm()
	if is_instance_valid(_codex_cache):
		_codex_overlay = _codex_cache
		_codex_open = true
		_hide_menu_for_overlay()
		get_tree().root.move_child(_codex_cache, -1)
		_codex_cache.activate_overlay()
		return
	var overlay := (load(CODEX_SCENE_PATH) as PackedScene).instantiate()
	overlay.embedded = true
	overlay.defer_page_build = true
	overlay.cache_on_close = true
	overlay.z_index = 80
	overlay.closed.connect(_close_codex_overlay)
	_codex_cache = overlay
	_codex_overlay = overlay
	_codex_open = true
	_hide_menu_for_overlay()
	get_tree().root.add_child(overlay)


func _schedule_codex_prewarm() -> void:
	if not is_inside_tree() or is_instance_valid(_codex_cache) or is_instance_valid(_codex_prewarm_timer):
		return
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.18
	timer.timeout.connect(_prewarm_codex_overlay)
	add_child(timer)
	_codex_prewarm_timer = timer
	timer.start()


func _prewarm_codex_overlay() -> void:
	_codex_prewarm_timer = null
	if not is_inside_tree() or is_instance_valid(_codex_cache):
		return
	var overlay := (load(CODEX_SCENE_PATH) as PackedScene).instantiate()
	overlay.embedded = true
	overlay.defer_page_build = true
	overlay.cache_on_close = true
	overlay.z_index = 80
	overlay.visible = false
	overlay.process_mode = Node.PROCESS_MODE_DISABLED
	overlay.closed.connect(_close_codex_overlay)
	_codex_cache = overlay
	_codex_overlay = overlay
	_codex_visual_warmed = false
	var menu_index := get_index()
	get_tree().root.add_child(overlay)
	get_tree().root.move_child(overlay, menu_index)
	if DisplayServer.get_name() != "headless":
		call_deferred("_warm_codex_visual", _codex_visual_warm_generation)


func _close_codex_overlay() -> void:
	_codex_open = false
	_codex_overlay = null
	_restore_menu_after_overlay()


func _warm_codex_visual(generation: int) -> void:
	if not _codex_visual_warm_is_valid(generation):
		return
	_codex_visual_warming = true
	_codex_visual_warmed = false
	var overlay := _codex_cache
	var overlay_z := overlay.z_index
	overlay.z_index = -100
	overlay.visible = true
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var warm_tabs := ["cards", "upgrades", "equipment", "weapons", "enemies", "maps", "history"]
	for tab_id in warm_tabs:
		if not _codex_visual_warm_is_valid(generation):
			return
		overlay.call("select_tab", tab_id)
		overlay.call("_materialize_visible_cards")
		await get_tree().process_frame
		await get_tree().process_frame
	if not _codex_visual_warm_is_valid(generation):
		return
	overlay.call("select_tab", "cards")
	await get_tree().process_frame
	overlay.visible = false
	overlay.z_index = overlay_z
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_codex_visual_warming = false
	_codex_visual_warmed = true
	if is_instance_valid(_start_button) and visible:
		_start_button.grab_focus()


func _codex_visual_warm_is_valid(generation: int) -> bool:
	return (
		generation == _codex_visual_warm_generation
		and is_inside_tree()
		and visible
		and not _codex_open
		and is_instance_valid(_codex_cache)
	)


func _cancel_codex_visual_warm() -> void:
	_codex_visual_warm_generation += 1
	if not _codex_visual_warming:
		return
	_codex_visual_warming = false
	if _codex_open or not is_instance_valid(_codex_cache):
		return
	_codex_cache.visible = false
	_codex_cache.z_index = 80
	_codex_cache.mouse_filter = Control.MOUSE_FILTER_STOP


func _resume_codex_visual_warm() -> void:
	if (
		DisplayServer.get_name() == "headless"
		or _codex_visual_warmed
		or _codex_visual_warming
		or not is_instance_valid(_codex_cache)
		or _codex_open
	):
		return
	call_deferred("_warm_codex_visual", _codex_visual_warm_generation)


func quit_route() -> String:
	return "web" if WebExitBridge.is_web_platform(web_platform_override) else "native"


func _on_quit_pressed() -> void:
	SaveSystem.autosave({"last_mode": "menu"})
	if quit_route() == "web":
		WebExitBridge.request_close()
		show_web_exit_notice()
		return
	get_tree().quit()


func show_web_exit_notice() -> void:
	_web_exit_notice.visible = true
	_refresh_web_exit_texts()
	_web_exit_dismiss_button.grab_focus()
	SaveSystem.autosave({"last_mode": "menu"})


func hide_web_exit_notice() -> void:
	if not is_instance_valid(_web_exit_notice):
		return
	_web_exit_notice.visible = false
	if is_instance_valid(_quit_button):
		_quit_button.grab_focus()


func _on_web_reload_pressed() -> void:
	SaveSystem.autosave({"last_mode": "menu"})
	if not WebExitBridge.reload_page():
		get_tree().reload_current_scene()


func _on_web_repository_pressed() -> void:
	if not OS.has_feature("baidu_h5") and not ProjectMeta.repo_url.is_empty():
		OS.shell_open(ProjectMeta.repo_url)


func _refresh_web_exit_texts() -> void:
	if not is_instance_valid(_web_exit_notice):
		return
	_web_exit_title.text = Locale.t("web_exit.title")
	_web_exit_body.text = Locale.t("web_exit.body")
	_web_exit_reload_button.text = Locale.t("web_exit.reload")
	_web_exit_repo_button.text = Locale.t("web_exit.repository")
	_web_exit_repo_button.disabled = OS.has_feature("baidu_h5") or ProjectMeta.repo_url.is_empty()
	_web_exit_dismiss_button.text = Locale.t("web_exit.dismiss")


func _on_language_changed(_code: String) -> void:
	if is_instance_valid(_about_cache) and bool(_about_cache.prewarm_mode):
		_about_cache.queue_free()
		_about_cache = null
		_about_overlay = null
		_schedule_overlay_prewarm()
	_refresh_texts()
	_update_stats()
	_sync_settings_controls()


func _on_language_selected(index: int) -> void:
	Locale.set_language("zh" if index == 0 else "en")
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_difficulty_selected(index: int) -> void:
	if index < 0 or index >= GameSettings.DIFFICULTY_CODES.size():
		return
	GameSettings.set_difficulty(str(GameSettings.DIFFICULTY_CODES[index]))
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_bgm_changed(value: float) -> void:
	_bgm_value.text = "%d%%" % int(round(value * 100.0))
	GameSettings.set_bgm_volume(value, false)


func _on_sfx_changed(value: float) -> void:
	_sfx_value.text = "%d%%" % int(round(value * 100.0))
	GameSettings.set_sfx_volume(value, false)


func _on_slider_drag_ended(_value_changed: bool) -> void:
	GameSettings.save_settings()
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_fullscreen_toggled(enabled: bool) -> void:
	GameSettings.set_fullscreen(enabled)
	_sync_settings_controls()
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_fps_selected(index: int) -> void:
	if index < 0 or index >= GameSettings.FPS_LIMITS.size():
		return
	GameSettings.set_fps_limit(int(GameSettings.FPS_LIMITS[index]))
	_sync_settings_controls()
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_vsync_toggled(enabled: bool) -> void:
	GameSettings.set_vsync(enabled)
	_sync_settings_controls()
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_touch_hud_toggled(enabled: bool) -> void:
	GameSettings.set_touch_hud_enabled(enabled)
	_sync_settings_controls()
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_touch_hud_auto_hide_toggled(enabled: bool) -> void:
	GameSettings.set_touch_hud_auto_hide_with_gamepad(enabled)
	_sync_settings_controls()
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_renderer_selected(index: int) -> void:
	var mode := _renderer_mode_at(index)
	if mode.is_empty():
		return
	GameSettings.set_renderer_mode(mode)
	_update_renderer_status()
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_web_orientation_selected(index: int) -> void:
	GameSettings.set_web_orientation("portrait" if index == 0 else "landscape")
	SaveSystem.autosave({"settings": GameSettings.to_dict()})


func _on_restart_renderer_pressed() -> void:
	if GameSettings.restart_with_renderer():
		return
	_renderer_status.text = Locale.t("settings.renderer_restart_failed")
	_renderer_status.add_theme_color_override("font_color", Color(VERMILION_LIGHT, 0.95))


func _on_autosave_timeout() -> void:
	SaveSystem.autosave({"last_mode": "settings" if _settings_overlay.visible else "menu"})
	_update_stats()


func _refresh_texts() -> void:
	for entry in _i18n_labels:
		var label: Label = entry["node"]
		if is_instance_valid(label):
			label.text = Locale.t(str(entry["key"]))
	_start_button.text = Locale.t("menu.continue" if SaveSystem.has_progress() else "menu.start")
	_settings_button.text = Locale.t("menu.settings")
	_about_button.text = Locale.t("menu.about")
	_language_button.text = Locale.t("menu.language", {"name": Locale.language_name()})
	_menu_codex_button.text = Locale.t("menu.codex")
	_tutorial_button.text = Locale.t("menu.tutorial")
	_quit_button.text = Locale.t("menu.quit_web" if quit_route() == "web" else "menu.quit")
	_back_button.text = Locale.t("settings.back")
	if is_instance_valid(_controls_settings_button):
		_controls_settings_button.text = Locale.t("settings.controls")
	if is_instance_valid(_controls_done):
		_controls_done.text = Locale.t("controls.done")
	if is_instance_valid(_orientation_option):
		_orientation_option.set_item_text(0, Locale.t("settings.orientation_portrait"))
		_orientation_option.set_item_text(1, Locale.t("settings.orientation_landscape"))
	if is_instance_valid(_difficulty_option):
		for index in range(GameSettings.DIFFICULTY_CODES.size()):
			_difficulty_option.set_item_text(
				index, Locale.t("settings.difficulty.%s" % str(GameSettings.DIFFICULTY_CODES[index]))
			)
	_refresh_controls_texts()
	_refresh_settings_note()
	_fullscreen_toggle.text = Locale.t("settings.on" if GameSettings.fullscreen else "settings.off")
	for index in range(GameSettings.FPS_LIMITS.size()):
		_fps_option.set_item_text(index, _fps_option_text(int(GameSettings.FPS_LIMITS[index])))
	_vsync_toggle.text = Locale.t("settings.on" if GameSettings.vsync else "settings.off")
	_touch_hud_toggle.text = Locale.t(
		"settings.on" if GameSettings.touch_hud_enabled else "settings.off"
	)
	if is_instance_valid(_touch_hud_auto_hide_toggle):
		_touch_hud_auto_hide_toggle.text = Locale.t(
			"settings.on" if GameSettings.touch_hud_auto_hide_with_gamepad else "settings.off"
		)
	_renderer_restart_button.text = Locale.t("settings.renderer_restart")
	_refresh_renderer_texts()
	_update_renderer_status()
	_refresh_web_exit_texts()


func _sync_settings_controls() -> void:
	_bgm_slider.set_value_no_signal(GameSettings.bgm_volume)
	_bgm_value.text = "%d%%" % int(round(GameSettings.bgm_volume * 100.0))
	_sfx_slider.set_value_no_signal(GameSettings.sfx_volume)
	_sfx_value.text = "%d%%" % int(round(GameSettings.sfx_volume * 100.0))
	_fullscreen_toggle.set_pressed_no_signal(GameSettings.fullscreen)
	_fullscreen_toggle.text = Locale.t("settings.on" if GameSettings.fullscreen else "settings.off")
	var fps_index := GameSettings.FPS_LIMITS.find(GameSettings.fps_limit)
	_fps_option.selected = fps_index if fps_index >= 0 else GameSettings.FPS_LIMITS.find(GameSettings.DEFAULT_FPS_LIMIT)
	_vsync_toggle.set_pressed_no_signal(GameSettings.vsync)
	_vsync_toggle.text = Locale.t("settings.on" if GameSettings.vsync else "settings.off")
	_touch_hud_toggle.set_pressed_no_signal(GameSettings.touch_hud_enabled)
	_touch_hud_toggle.text = Locale.t(
		"settings.on" if GameSettings.touch_hud_enabled else "settings.off"
	)
	if is_instance_valid(_touch_hud_auto_hide_toggle):
		_touch_hud_auto_hide_toggle.set_pressed_no_signal(
			GameSettings.touch_hud_auto_hide_with_gamepad
		)
		_touch_hud_auto_hide_toggle.text = Locale.t(
			"settings.on" if GameSettings.touch_hud_auto_hide_with_gamepad else "settings.off"
		)
	_sync_renderer_option_items()
	var renderer_index := _renderer_mode_index(GameSettings.renderer_mode)
	_renderer_option.selected = renderer_index if renderer_index >= 0 else 0
	_refresh_renderer_texts()
	_update_renderer_status()
	_refresh_settings_note()
	if is_instance_valid(_orientation_option):
		_orientation_option.select(0 if GameSettings.web_orientation == "portrait" else 1)
	_language_option.selected = 0 if Locale.current == "zh" else 1
	if is_instance_valid(_difficulty_option):
		var difficulty_index := GameSettings.DIFFICULTY_CODES.find(GameSettings.difficulty)
		_difficulty_option.selected = difficulty_index if difficulty_index >= 0 else GameSettings.DIFFICULTY_CODES.find(GameSettings.DEFAULT_DIFFICULTY)


func _update_stats() -> void:
	if not is_instance_valid(_autosave_value):
		return
	_autosave_value.text = Locale.t("panel.enabled")
	var stamp := SaveSystem.last_saved_text()
	_last_saved_value.text = stamp if not stamp.is_empty() else Locale.t("common.never")
	_runs_value.text = str(int(SaveSystem.data.get("runs", 0)))
	_best_value.text = str(int(SaveSystem.data.get("total_merit", 0)))
	_language_value.text = Locale.language_name()
	_start_button.text = Locale.t("menu.continue" if SaveSystem.has_progress() else "menu.start")


func _register_label(label: Label, key: String) -> Label:
	_i18n_labels.append({"node": label, "key": key})
	label.text = Locale.t(key)
	return label


func _stat_row(parent: VBoxContainer, key: String, value_name: String) -> Label:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, 24.0)
	var caption := _make_label("%sLabel" % value_name, "", 14, MUTED)
	caption.custom_minimum_size = Vector2(112.0, 0.0)
	_register_label(caption, key)
	row.add_child(caption)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var value := _make_label(value_name, "", 15, PAPER)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	parent.add_child(row)
	return value


func _setting_row(parent: VBoxContainer, key: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, 40.0)
	row.add_theme_constant_override("separation", 16)
	var safe_key := key.replace(".", "_")
	var caption := _make_label("%sSettingLabel" % safe_key, "", 16, Color(PAPER, 0.86))
	caption.custom_minimum_size = Vector2(140.0, 0.0)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_register_label(caption, key)
	row.add_child(caption)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	parent.add_child(row)


func _label(node_name: String, text: String, position: Vector2, font_size: int, color: Color) -> Label:
	var label := _make_label(node_name, text, font_size, color)
	UILayout.place(label, position.x, position.y, 1024.0, 64.0)
	add_child(label)
	return label


func _make_label(node_name: String, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.add_theme_font_override("font", _ui_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_button(node_name: String, key: String, primary: bool = false) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = Locale.t(key)
	button.custom_minimum_size = Vector2(320.0, 48.0)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_override("font", _ui_font)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", Color("#fff0cf"))
	button.add_theme_color_override("font_pressed_color", Color("#f4dfb2"))
	button.add_theme_color_override("font_focus_color", Color("#fff0cf"))

	if primary:
		UIControls.apply_primary(button)
	return button


func _make_text_button(node_name: String, text: String, font_size: int, minimum: Vector2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = minimum
	button.add_theme_font_override("font", _ui_font)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color(MUTED, 0.9))
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_stylebox_override("normal", _flat_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0))
	button.add_theme_stylebox_override("hover", _flat_box(Color(GOLD, 0.08), Color(GOLD, 0.45), 1))
	button.add_theme_stylebox_override("pressed", _flat_box(Color(GOLD, 0.14), Color(GOLD, 0.65), 1))
	return button


func _make_slider(value: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = value
	slider.custom_minimum_size = Vector2(300.0, 28.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return slider


func _renderer_option_text(mode: String) -> String:
	if GameSettings.is_web_platform() and mode == GameSettings.RENDERER_VULKAN:
		return Locale.t("settings.renderer_vulkan_web")
	if mode == GameSettings.RENDERER_AUTO:
		var detected := (
			GameSettings.RENDERER_VULKAN
			if GameSettings.vulkan_supported()
			else GameSettings.RENDERER_OPENGL
		)
		return Locale.t("settings.renderer_auto", {"name": _renderer_display_name(detected)})
	return _renderer_display_name(mode)


func _renderer_display_name(renderer: String) -> String:
	match renderer:
		GameSettings.RENDERER_VULKAN:
			return "Vulkan"
		GameSettings.RENDERER_OPENGL:
			if GameSettings.is_web_platform():
				return Locale.t("settings.renderer_webgl")
			return "OpenGL"
		_:
			return Locale.t("settings.renderer_unknown")


func _sync_renderer_option_items() -> void:
	if not is_instance_valid(_renderer_option):
		return
	var modes := GameSettings.renderer_modes_for_ui()
	var matches := modes.size() == _renderer_option.item_count
	if matches:
		for index in range(modes.size()):
			if _renderer_mode_at(index) != str(modes[index]):
				matches = false
				break
	if matches:
		return
	_renderer_option.clear()
	for mode in modes:
		var index := _renderer_option.item_count
		_renderer_option.add_item(_renderer_option_text(str(mode)))
		_renderer_option.set_item_metadata(index, str(mode))


func _renderer_mode_at(index: int) -> String:
	if not is_instance_valid(_renderer_option):
		return ""
	if index < 0 or index >= _renderer_option.item_count:
		return ""
	var mode: Variant = _renderer_option.get_item_metadata(index)
	return "" if mode == null else str(mode)


func _renderer_mode_index(mode: String) -> int:
	if not is_instance_valid(_renderer_option):
		return -1
	for index in range(_renderer_option.item_count):
		if _renderer_mode_at(index) == mode:
			return index
	return -1


func _refresh_renderer_texts() -> void:
	if not is_instance_valid(_renderer_option):
		return
	var vulkan_available := GameSettings.vulkan_supported()
	for index in range(_renderer_option.item_count):
		var mode := _renderer_mode_at(index)
		_renderer_option.set_item_text(index, _renderer_option_text(mode))
		_renderer_option.set_item_disabled(
			index,
			mode == GameSettings.RENDERER_VULKAN and not vulkan_available
		)


func _refresh_settings_note() -> void:
	if not is_instance_valid(_settings_note):
		return
	var text := Locale.t(
		"settings.note_web" if GameSettings.is_web_platform() else "settings.note"
	)
	if GameSettings.is_web_platform() and not GameSettings.webgl_renderer().is_empty():
		text += "\n" + Locale.t(
			"settings.webgl_renderer",
			{"renderer": GameSettings.webgl_renderer()}
		)
	_settings_note.text = text


func _update_renderer_status() -> void:
	if not is_instance_valid(_renderer_status):
		return
	var selected := _renderer_display_name(GameSettings.resolved_renderer())
	var active := _renderer_display_name(GameSettings.active_renderer())
	if active == Locale.t("settings.renderer_unknown"):
		active = selected
	var requires_restart := GameSettings.renderer_requires_restart()
	_renderer_restart_button.visible = requires_restart
	if requires_restart:
		_renderer_status.text = Locale.t(
			"settings.renderer_restart_required",
			{"selected": selected, "active": active}
		)
		_renderer_status.add_theme_color_override("font_color", Color(GOLD, 0.92))
		return
	if GameSettings.is_web_platform():
		_renderer_status.text = Locale.t("settings.renderer_active", {"name": active})
	elif not GameSettings.vulkan_supported():
		_renderer_status.text = Locale.t(
			"settings.renderer_fallback",
			{"active": active}
		)
	else:
		_renderer_status.text = Locale.t("settings.renderer_active", {"name": active})
	_renderer_status.add_theme_color_override("font_color", Color(MUTED, 0.80))


func _fps_option_text(limit: int) -> String:
	if limit <= 0:
		return Locale.t("settings.fps_unlimited")
	return "%d FPS" % limit


func _rule() -> ColorRect:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0.0, 1.0)
	line.color = Color(GOLD, 0.30)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _flat_box(fill: Color, border: Color, width: int, left_width: int = -1, radius: int = 2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	if left_width >= 0:
		box.border_width_left = left_width
		box.border_width_top = width
		box.border_width_right = width
		box.border_width_bottom = width
	else:
		box.border_width_left = width
		box.border_width_top = width
		box.border_width_right = width
		box.border_width_bottom = width
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.content_margin_left = 22.0
	box.content_margin_right = 18.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


func _panel_texture_box(content_margin: int) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = PANEL_TEXTURE
	box.texture_margin_left = 28.0
	box.texture_margin_top = 28.0
	box.texture_margin_right = 28.0
	box.texture_margin_bottom = 28.0
	box.content_margin_left = float(content_margin)
	box.content_margin_top = float(content_margin)
	box.content_margin_right = float(content_margin)
	box.content_margin_bottom = float(content_margin)
	return box
