class_name UIEffects
extends RefCounted
## Shared UI styling, 9-patch vector fantasy plates, and micro-interaction animations.

const HOVER_SCALE := Vector2(1.035, 1.035)
const CARD_HOVER_SCALE := Vector2(1.03, 1.03)
const PRESS_SCALE := Vector2(0.965, 0.965)
const NORMAL_SCALE := Vector2.ONE
const HOVER_DURATION := 0.14
const TRANSITION_DURATION := 0.28

const CARD_NORMAL_BG := Color(0.047, 0.078, 0.165, 0.92)
const CARD_HOVER_BG := Color(0.086, 0.149, 0.294, 0.97)
const CARD_NORMAL_BORDER := Color(0.72, 0.56, 0.25, 0.9)
const CARD_HOVER_BORDER := Color(0.97, 0.83, 0.45, 1.0)
const CARD_SELECTED_BORDER := Color(0.28, 0.88, 0.80, 1.0)

static var _cached_button_styles: Dictionary = {}
static var _cached_hero_styles: Dictionary = {}
static var _cached_panel_style: StyleBoxTexture = null


## Connects hover, focus, click, and custom 9-patch fantasy plate styles to a button.
static func setup_button_hover(button: Button, is_hero: bool = false) -> void:
	if button == null:
		return

	if not button.get_meta("ui_fx_bound", false):
		button.set_meta("ui_fx_bound", true)
		_apply_fantasy_button_styles(button, is_hero)
		if is_hero:
			_attach_hero_ornaments(button)

		_sync_pivot(button)
		button.resized.connect(_sync_pivot.bind(button))
		button.mouse_entered.connect(func() -> void:
			_play_ui_sound("play_ui_hover")
			_animate_button_state(button, true, false)
		)
		button.mouse_exited.connect(func() -> void:
			_animate_button_state(button, button.has_focus(), false)
		)
		button.focus_entered.connect(func() -> void:
			_animate_button_state(button, true, false)
		)
		button.focus_exited.connect(func() -> void:
			_animate_button_state(button, button.is_hovered(), false)
		)
		button.button_down.connect(func() -> void:
			_animate_button_state(button, true, true)
		)
		button.button_up.connect(func() -> void:
			_animate_button_state(button, button.is_hovered() or button.has_focus(), false)
		)
		button.pressed.connect(func() -> void:
			_play_ui_sound("play_ui_click")
			_play_click_flash(button)
		)
	elif is_hero:
		_apply_fantasy_button_styles(button, true)
		_attach_hero_ornaments(button)


## Applies ornate vector framing and interactive animations to all buttons & panels in a tree.
static func setup_buttons_in_tree(root: Node) -> void:
	if root == null:
		return
	if root is PanelContainer and not (root is Control and root.get_meta("skip_ornate_panel", false)):
		apply_ornate_panel(root as PanelContainer)
	for child in root.get_children():
		if child is Button and not (child is OptionButton or child is CheckButton) and not child.flat:
			setup_button_hover(child)
		if child.get_child_count() > 0:
			setup_buttons_in_tree(child)


## Applies the handcrafted 9-patch royal-navy and gold cartouche border to a PanelContainer.
static func apply_ornate_panel(panel: PanelContainer) -> void:
	if panel == null or panel.has_theme_stylebox_override("panel"):
		return
	var style := _get_ornate_panel_style()
	if style != null:
		panel.add_theme_stylebox_override("panel", style)


## Connects hover, focus, and press scale + border highlight animations to a card PanelContainer.
static func setup_card_hover(card: PanelContainer, hit_button: Button) -> void:
	if card == null or hit_button == null:
		return

	card.set_meta("skip_ornate_panel", true)
	hit_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_sync_card_style(card, false, false)
	_sync_pivot(card)
	card.resized.connect(_sync_pivot.bind(card))

	hit_button.mouse_entered.connect(func() -> void:
		_play_ui_sound("play_ui_hover")
		_sync_card_style(card, true, bool(card.get_meta("selected", false)))
		_animate_control_scale(card, CARD_HOVER_SCALE)
	)
	hit_button.pressed.connect(func() -> void: _play_ui_sound("play_ui_click"))
	hit_button.mouse_exited.connect(func() -> void:
		var active := hit_button.has_focus()
		_sync_card_style(card, active, bool(card.get_meta("selected", false)))
		_animate_control_scale(card, CARD_HOVER_SCALE if active else NORMAL_SCALE)
	)
	hit_button.focus_entered.connect(func() -> void:
		_sync_card_style(card, true, bool(card.get_meta("selected", false)))
		_animate_control_scale(card, CARD_HOVER_SCALE)
	)
	hit_button.focus_exited.connect(func() -> void:
		var hovered := hit_button.is_hovered()
		_sync_card_style(card, hovered, bool(card.get_meta("selected", false)))
		_animate_control_scale(card, CARD_HOVER_SCALE if hovered else NORMAL_SCALE)
	)
	hit_button.button_down.connect(_animate_control_scale.bind(card, PRESS_SCALE))
	hit_button.button_up.connect(func() -> void:
		var active := hit_button.is_hovered() or hit_button.has_focus()
		_animate_control_scale(card, CARD_HOVER_SCALE if active else NORMAL_SCALE)
	)


## Marks a card as selected or unselected, updating its border highlight.
static func set_card_selected(card: PanelContainer, selected: bool, hit_button: Button = null) -> void:
	if card == null:
		return
	card.set_meta("selected", selected)
	var hovered := hit_button != null and (hit_button.is_hovered() or hit_button.has_focus())
	_sync_card_style(card, hovered, selected)


## Smoothly fades out `from_panel` and fades in `to_panel`, calling `on_finished` when done.
static func transition_panels(
	host: Node,
	from_panel: Control,
	to_panel: Control,
	on_finished: Callable = Callable()
) -> void:
	var tween := host.create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)

	if from_panel != null and from_panel.visible:
		tween.tween_property(from_panel, "modulate:a", 0.0, TRANSITION_DURATION * 0.72)
		tween.tween_callback(from_panel.hide)

	if to_panel != null:
		tween.tween_callback(func() -> void:
			_sync_pivot(to_panel)
			to_panel.modulate.a = 0.0
			to_panel.scale = Vector2(0.965, 0.965)
			to_panel.show()
		)
		tween.tween_property(to_panel, "modulate:a", 1.0, TRANSITION_DURATION)
		tween.parallel().tween_property(to_panel, "scale", NORMAL_SCALE, TRANSITION_DURATION)

	if on_finished.is_valid():
		tween.tween_callback(on_finished)


## Generates a crisp 2x Vector-SVG crest ornament texture from raw SVG markup.
static func make_svg_texture(svg_markup: String, svg_scale: float = 2.0) -> ImageTexture:
	var img := Image.new()
	if img.load_svg_from_string(svg_markup, svg_scale) == OK:
		return ImageTexture.create_from_image(img)
	return null


static func _apply_fantasy_button_styles(button: Button, is_hero: bool) -> void:
	var styles := _get_hero_button_styles() if is_hero else _get_standard_button_styles()
	for state_name: String in styles.keys():
		if not button.has_theme_stylebox_override(state_name):
			button.add_theme_stylebox_override(state_name, styles[state_name])


static func _attach_hero_ornaments(button: Button) -> void:
	if button.get_node_or_null("LeftDiamondPip") != null:
		return
	var pip_left := Label.new()
	pip_left.name = "LeftDiamondPip"
	pip_left.text = "◆"
	pip_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_left.add_theme_font_size_override("font_size", 11)
	pip_left.add_theme_color_override("font_color", Color(0.32, 0.88, 0.80, 0.85))
	pip_left.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	pip_left.offset_left = 18.0
	pip_left.offset_top = -10.0
	pip_left.offset_right = 34.0
	pip_left.offset_bottom = 10.0
	pip_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pip_left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pip_left.modulate.a = 0.0
	button.add_child(pip_left)

	var pip_right := Label.new()
	pip_right.name = "RightDiamondPip"
	pip_right.text = "◆"
	pip_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pip_right.add_theme_font_size_override("font_size", 11)
	pip_right.add_theme_color_override("font_color", Color(0.32, 0.88, 0.80, 0.85))
	pip_right.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	pip_right.offset_left = -34.0
	pip_right.offset_top = -10.0
	pip_right.offset_right = -18.0
	pip_right.offset_bottom = 10.0
	pip_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pip_right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pip_right.modulate.a = 0.0
	button.add_child(pip_right)


static func _animate_button_state(button: Button, highlighted: bool, pressed_down: bool) -> void:
	if button.disabled or not button.is_inside_tree():
		return
	var target_scale := PRESS_SCALE if pressed_down else (HOVER_SCALE if highlighted else NORMAL_SCALE)
	var target_tint := Color(1.06, 1.04, 1.0, 1.0) if (highlighted and not pressed_down) else Color.WHITE
	_sync_pivot(button)
	var tween := button.create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "scale", target_scale, HOVER_DURATION)
	tween.parallel().tween_property(button, "self_modulate", target_tint, HOVER_DURATION)

	var left_pip := button.get_node_or_null("LeftDiamondPip") as Control
	var right_pip := button.get_node_or_null("RightDiamondPip") as Control
	if left_pip != null and right_pip != null:
		var pip_alpha := 1.0 if highlighted else 0.0
		tween.parallel().tween_property(left_pip, "modulate:a", pip_alpha, HOVER_DURATION)
		tween.parallel().tween_property(right_pip, "modulate:a", pip_alpha, HOVER_DURATION)


static func _play_click_flash(button: Button) -> void:
	if button.disabled or not button.is_inside_tree():
		return
	var flash := button.create_tween()
	flash.tween_property(button, "self_modulate", Color(1.16, 1.12, 1.02, 1.0), 0.05)
	flash.tween_property(button, "self_modulate", Color(1.05, 1.03, 1.0, 1.0) if (button.is_hovered() or button.has_focus()) else Color.WHITE, 0.14)


static func _sync_pivot(control: Control) -> void:
	control.pivot_offset = control.size * 0.5


static func _animate_control_scale(control: Control, target_scale: Vector2) -> void:
	if not control.is_inside_tree():
		return
	_sync_pivot(control)
	var tween := control.create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", target_scale, HOVER_DURATION)


static func _get_standard_button_styles() -> Dictionary:
	if not _cached_button_styles.is_empty():
		return _cached_button_styles
	_cached_button_styles = {
		"normal": _build_button_stylebox("#122349", "#0A1328", "#B8903D", "#4D3B18", "", 22.0, 11.0),
		"hover": _build_button_stylebox("#1C356B", "#0E1B3A", "#F4D37B", "#8F6F2B", "#46D8C8", 22.0, 11.0),
		"focus": _build_button_stylebox("#193061", "#0C1834", "#F6D983", "#46D8C8", "#46D8C8", 22.0, 11.0),
		"pressed": _build_button_stylebox("#091124", "#060B18", "#CFA44B", "#5E481F", "", 22.0, 12.0),
		"disabled": _build_button_stylebox("#0E1422", "#090E18", "#4C4434", "#2B261E", "", 22.0, 11.0),
	}
	return _cached_button_styles


static func _get_hero_button_styles() -> Dictionary:
	if not _cached_hero_styles.is_empty():
		return _cached_hero_styles
	_cached_hero_styles = {
		"normal": _build_button_stylebox("#162B5A", "#0B152D", "#CDA44B", "#6A5222", "#357B79", 30.0, 13.0),
		"hover": _build_button_stylebox("#213E7C", "#102044", "#F8DA84", "#A48034", "#4AE0D0", 30.0, 13.0),
		"focus": _build_button_stylebox("#1D3870", "#0E1B3A", "#FAE090", "#46D8C8", "#4AE0D0", 30.0, 13.0),
		"pressed": _build_button_stylebox("#0A1328", "#070D1C", "#D4A94F", "#644E21", "#2A6B69", 30.0, 14.0),
		"disabled": _build_button_stylebox("#0E1422", "#090E18", "#4C4434", "#2B261E", "", 30.0, 13.0),
	}
	return _cached_hero_styles


static func _build_button_stylebox(
	top_fill: String,
	bot_fill: String,
	outer_border: String,
	inner_trim: String,
	rune_accent: String,
	pad_x: float,
	pad_y: float
) -> StyleBoxTexture:
	var accent_svg := ""
	if not rune_accent.is_empty():
		accent_svg = '<polygon points="10,24 13,20 16,24 13,28" fill="%s"/><polygon points="110,24 107,20 104,24 107,28" fill="%s"/>' % [rune_accent, rune_accent]
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="120" height="48" viewBox="0 0 120 48">
<defs>
<linearGradient id="bg" x1="0" y1="0" x2="0" y2="1">
<stop offset="0%%" stop-color="%s"/>
<stop offset="100%%" stop-color="%s"/>
</linearGradient>
</defs>
<polygon points="8,1 112,1 119,8 119,40 112,47 8,47 1,40 1,8" fill="url(#bg)" stroke="%s" stroke-width="1.8"/>
<polygon points="10,4.5 110,4.5 115.5,10 115.5,38 110,43.5 10,43.5 4.5,38 4.5,10" fill="none" stroke="%s" stroke-width="1"/>
<line x1="16" y1="2.2" x2="104" y2="2.2" stroke="#FFFFFF" stroke-opacity="0.12" stroke-width="1"/>
%s
</svg>""" % [top_fill, bot_fill, outer_border, inner_trim, accent_svg]
	var tex := make_svg_texture(svg, 2.0)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 22.0
	sb.texture_margin_top = 14.0
	sb.texture_margin_right = 22.0
	sb.texture_margin_bottom = 14.0
	sb.content_margin_left = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_right = pad_x
	sb.content_margin_bottom = pad_y
	return sb


static func _get_ornate_panel_style() -> StyleBoxTexture:
	if _cached_panel_style != null:
		return _cached_panel_style
	var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 160 160">
<defs>
<linearGradient id="pbg" x1="0" y1="0" x2="0" y2="1">
<stop offset="0%" stop-color="#0D1732" stop-opacity="0.93"/>
<stop offset="100%" stop-color="#060B18" stop-opacity="0.95"/>
</linearGradient>
</defs>
<polygon points="10,1 150,1 159,10 159,150 150,159 10,159 1,150 1,10" fill="url(#pbg)" stroke="#B89242" stroke-width="2"/>
<polygon points="13,5 147,5 155,13 155,147 147,155 13,155 5,147 5,13" fill="none" stroke="#5A451E" stroke-width="1"/>
<path d="M5,20 L5,13 L13,5 L20,5 M140,5 L147,5 L155,13 L155,20 M5,140 L5,147 L13,155 L20,155 M140,155 L147,155 L155,147 L155,140" fill="none" stroke="#F4D37B" stroke-width="1.6"/>
<circle cx="10" cy="10" r="1.5" fill="#46D8C8"/>
<circle cx="150" cy="10" r="1.5" fill="#46D8C8"/>
<circle cx="10" cy="150" r="1.5" fill="#46D8C8"/>
<circle cx="150" cy="150" r="1.5" fill="#46D8C8"/>
</svg>"""
	var tex := make_svg_texture(svg, 2.0)
	if tex == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = 24.0
	sb.texture_margin_top = 24.0
	sb.texture_margin_right = 24.0
	sb.texture_margin_bottom = 24.0
	sb.content_margin_left = 28.0
	sb.content_margin_top = 24.0
	sb.content_margin_right = 28.0
	sb.content_margin_bottom = 24.0
	_cached_panel_style = sb
	return _cached_panel_style


static func _sync_card_style(card: PanelContainer, hovered: bool, selected: bool) -> void:
	var style: StyleBoxFlat = null
	if card.has_theme_stylebox_override("panel"):
		style = card.get_theme_stylebox("panel") as StyleBoxFlat
	if style == null:
		style = StyleBoxFlat.new()
		style.corner_radius_top_left = 8
		style.corner_radius_top_right = 8
		style.corner_radius_bottom_right = 8
		style.corner_radius_bottom_left = 8
		style.border_width_left = 2
		style.border_width_top = 2
		style.border_width_right = 2
		style.border_width_bottom = 2
		style.content_margin_left = 18
		style.content_margin_top = 16
		style.content_margin_right = 18
		style.content_margin_bottom = 16
		card.add_theme_stylebox_override("panel", style)

	if style == null:
		return
	style.bg_color = CARD_HOVER_BG if (hovered or selected) else CARD_NORMAL_BG
	if selected:
		style.border_color = CARD_SELECTED_BORDER
	elif hovered:
		style.border_color = CARD_HOVER_BORDER
	else:
		style.border_color = CARD_NORMAL_BORDER
	style.shadow_color = Color(0.28, 0.88, 0.80, 0.22) if selected else (Color(0.95, 0.78, 0.34, 0.22) if hovered else Color(0.01, 0.02, 0.05, 0.6))
	style.shadow_size = 14 if (hovered or selected) else 8


static func _play_ui_sound(method_name: String) -> void:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var audio := (loop as SceneTree).root.get_node_or_null("AudioManager")
		if audio != null and audio.has_method(method_name):
			audio.call(method_name)
