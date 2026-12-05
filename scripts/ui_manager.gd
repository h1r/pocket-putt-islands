class_name UIManager
extends CanvasLayer
## Joyful, chunky toy-style UI with custom vector cartoon icons, zero-clutter HUD, and Family Roster picker.

signal start_game_requested(roster: Array[Dictionary])
signal next_step_requested
signal restart_hole_requested
signal home_requested
signal theme_cycle_requested
signal bumper_toggled_live
signal cam_nudge_requested(delta_yaw: float)

var _sound: SoundManager
var _start_overlay: Control
var _hud_root: Control
var _celebration_overlay: Control
var _victory_overlay: Control
var _turn_banner: PanelContainer
var _turn_banner_icon: IconBadge
var _turn_banner_label: Label

# Roster selection state
var _roster_choices: Array[Dictionary] = [
	{"id": "duck", "name": "Duck", "color": Color("#FFD43B"), "enabled": true, "bumpers": true},
	{"id": "frog", "name": "Frog", "color": Color("#49D46E"), "enabled": true, "bumpers": false},
	{"id": "dino", "name": "Dino", "color": Color("#2EC4B6"), "enabled": false, "bumpers": false},
]
var _card_buttons: Array[Button] = []
var _bumper_buttons: Array[Button] = []
var _bumper_icons: Array[IconBadge] = []

# Live HUD references
var _hud_player_icon: IconBadge
var _hud_player_name: Label
var _hud_shots_label: Label
var _hud_bumper_icon: IconBadge
var _hud_hole_label: Label
var _hud_star_icons: Array[IconBadge] = []
var _hud_theme_icon: IconBadge

# Celebration / Victory containers
var _celeb_icon: IconBadge
var _celeb_title: Label
var _celeb_sub: Label
var _celeb_stars: Array[IconBadge] = []
var _celeb_btn_label: Label

var _victory_list: VBoxContainer
var _victory_stars_label: Label


func setup(sound: SoundManager) -> void:
	_sound = sound
	_build_hud()
	_build_turn_banner()
	_build_start_overlay()
	_build_celebration_overlay()
	_build_victory_overlay()
	show_start_screen()


func _make_pill_style(bg: Color, border: Color, radius: int = 24, border_w: int = 4, shadow: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.05, 0.12, 0.22, 0.24)
	sb.shadow_size = shadow
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _style_button(btn: Button, bg: Color, border: Color, radius: int = 22) -> void:
	btn.add_theme_stylebox_override("normal", _make_pill_style(bg, border, radius, 4, 5))
	btn.add_theme_stylebox_override("hover", _make_pill_style(bg.lightened(0.08), border, radius, 4, 7))
	btn.add_theme_stylebox_override("pressed", _make_pill_style(bg.darkened(0.08), border, radius, 4, 2))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color("#1E293B"))
	btn.add_theme_color_override("font_hover_color", Color("#0F172A"))
	btn.add_theme_color_override("font_pressed_color", Color("#0F172A"))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _make_icon_btn(icon_name: String, primary: Color, bg: Color, border: Color, btn_size: Vector2) -> Dictionary:
	var btn := Button.new()
	btn.custom_minimum_size = btn_size
	_style_button(btn, bg, border, int(minf(btn_size.x, btn_size.y) * 0.45))
	var ic := IconBadge.new()
	ic.icon_name = icon_name
	ic.primary_color = primary
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 10
	ic.offset_top = 10
	ic.offset_right = -10
	ic.offset_bottom = -10
	btn.add_child(ic)
	return {"button": btn, "icon": ic}


# -------------------------------------------------------------------------
# IN-GAME HUD
# -------------------------------------------------------------------------
func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# Top Bar
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 18
	top_bar.offset_top = 16
	top_bar.offset_right = -18
	top_bar.offset_bottom = 90
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(top_bar)

	# TOP-LEFT: Active Player Badge + Shots + Live Bumper Toggle
	var player_panel := PanelContainer.new()
	player_panel.add_theme_stylebox_override("panel", _make_pill_style(Color("#FFFDF5"), Color("#F59E0B"), 28, 4, 6))
	top_bar.add_child(player_panel)

	var phb := HBoxContainer.new()
	phb.add_theme_constant_override("separation", 10)
	player_panel.add_child(phb)

	_hud_player_icon = IconBadge.new()
	_hud_player_icon.icon_name = "duck"
	_hud_player_icon.custom_minimum_size = Vector2(46, 46)
	phb.add_child(_hud_player_icon)

	var pvb := VBoxContainer.new()
	pvb.alignment = BoxContainer.ALIGNMENT_CENTER
	pvb.add_theme_constant_override("separation", 0)
	phb.add_child(pvb)

	_hud_player_name = Label.new()
	_hud_player_name.text = "Duck"
	_hud_player_name.add_theme_font_size_override("font_size", 20)
	_hud_player_name.add_theme_color_override("font_color", Color("#1E293B"))
	pvb.add_child(_hud_player_name)

	_hud_shots_label = Label.new()
	_hud_shots_label.text = "Shots: 0"
	_hud_shots_label.add_theme_font_size_override("font_size", 14)
	_hud_shots_label.add_theme_color_override("font_color", Color("#64748B"))
	pvb.add_child(_hud_shots_label)

	var b_obj := _make_icon_btn("bumper", Color("#F59E0B"), Color("#FEF3C7"), Color("#F59E0B"), Vector2(48, 48))
	var b_btn: Button = b_obj["button"]
	b_btn.tooltip_text = "Toggle Guardrail Bumpers"
	_hud_bumper_icon = b_obj["icon"]
	b_btn.pressed.connect(func() -> void:
		if _sound: _sound.play("click")
		bumper_toggled_live.emit()
	)
	phb.add_child(b_btn)

	# Spacer
	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp1)

	# TOP-CENTER: Hole & 3 Golden Stars
	var hole_panel := PanelContainer.new()
	hole_panel.add_theme_stylebox_override("panel", _make_pill_style(Color("#FFFDF5"), Color("#38BDF8"), 28, 4, 6))
	top_bar.add_child(hole_panel)

	var hhb := HBoxContainer.new()
	hhb.add_theme_constant_override("separation", 10)
	hhb.alignment = BoxContainer.ALIGNMENT_CENTER
	hole_panel.add_child(hhb)

	var flag_ic := IconBadge.new()
	flag_ic.icon_name = "flag"
	flag_ic.custom_minimum_size = Vector2(30, 30)
	hhb.add_child(flag_ic)

	_hud_hole_label = Label.new()
	_hud_hole_label.text = "1 / 3"
	_hud_hole_label.add_theme_font_size_override("font_size", 21)
	_hud_hole_label.add_theme_color_override("font_color", Color("#0F172A"))
	hhb.add_child(_hud_hole_label)

	_hud_star_icons.clear()
	for i in 3:
		var st := IconBadge.new()
		st.icon_name = "star"
		st.active = false
		st.custom_minimum_size = Vector2(32, 32)
		hhb.add_child(st)
		_hud_star_icons.append(st)

	# Spacer
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(sp2)

	# TOP-RIGHT: Theme (Sun/Sunset/Moon) + Restart + Home
	var right_box := HBoxContainer.new()
	right_box.add_theme_constant_override("separation", 10)
	top_bar.add_child(right_box)

	var t_obj := _make_icon_btn("sun", Color("#FFB703"), Color("#FFFDF5"), Color("#F59E0B"), Vector2(56, 56))
	_hud_theme_icon = t_obj["icon"]
	t_obj["button"].tooltip_text = "Switch Day / Sunset / Night"
	t_obj["button"].pressed.connect(func() -> void:
		if _sound: _sound.play("click")
		theme_cycle_requested.emit()
	)
	right_box.add_child(t_obj["button"])

	var r_obj := _make_icon_btn("replay", Color("#0EA5E9"), Color("#FFFDF5"), Color("#38BDF8"), Vector2(56, 56))
	r_obj["button"].tooltip_text = "Restart Turn"
	r_obj["button"].pressed.connect(func() -> void:
		if _sound: _sound.play("click")
		restart_hole_requested.emit()
	)
	right_box.add_child(r_obj["button"])

	var h_obj := _make_icon_btn("home", Color("#EF4444"), Color("#FFFDF5"), Color("#F87171"), Vector2(56, 56))
	h_obj["button"].tooltip_text = "Family Menu"
	h_obj["button"].pressed.connect(func() -> void:
		if _sound: _sound.play("click")
		home_requested.emit()
	)
	right_box.add_child(h_obj["button"])

	# BOTTOM CORNERS: Big Kid-Friendly Camera Rotate Buttons!
	var cam_l := _make_icon_btn("cam_left", Color("#0EA5E9"), Color(1.0, 0.99, 0.96, 0.92), Color("#38BDF8"), Vector2(64, 64))
	cam_l["button"].set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cam_l["button"].offset_left = 20
	cam_l["button"].offset_top = -84
	cam_l["button"].offset_right = 84
	cam_l["button"].offset_bottom = -20
	cam_l["button"].pressed.connect(func() -> void:
		if _sound: _sound.play("click", -6.0)
		cam_nudge_requested.emit(-0.45)
	)
	_hud_root.add_child(cam_l["button"])

	var cam_r := _make_icon_btn("cam_right", Color("#0EA5E9"), Color(1.0, 0.99, 0.96, 0.92), Color("#38BDF8"), Vector2(64, 64))
	cam_r["button"].set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cam_r["button"].offset_left = -84
	cam_r["button"].offset_top = -84
	cam_r["button"].offset_right = -20
	cam_r["button"].offset_bottom = -20
	cam_r["button"].pressed.connect(func() -> void:
		if _sound: _sound.play("click", -6.0)
		cam_nudge_requested.emit(0.45)
	)
	_hud_root.add_child(cam_r["button"])


func _build_turn_banner() -> void:
	_turn_banner = PanelContainer.new()
	_turn_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_turn_banner.offset_left = -155
	_turn_banner.offset_right = 155
	_turn_banner.offset_top = 104
	_turn_banner.offset_bottom = 172
	_turn_banner.add_theme_stylebox_override("panel", _make_pill_style(Color("#FFFDF5"), Color("#FFD43B"), 30, 5, 8))
	_turn_banner.visible = false
	_turn_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_turn_banner)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	_turn_banner.add_child(hb)

	_turn_banner_icon = IconBadge.new()
	_turn_banner_icon.custom_minimum_size = Vector2(44, 44)
	hb.add_child(_turn_banner_icon)

	_turn_banner_label = Label.new()
	_turn_banner_label.add_theme_font_size_override("font_size", 24)
	_turn_banner_label.add_theme_color_override("font_color", Color("#0F172A"))
	hb.add_child(_turn_banner_label)


# -------------------------------------------------------------------------
# START SCREEN (FAMILY ROSTER PICKER OVER LIVE 3D DIORAMA)
# -------------------------------------------------------------------------
func _build_start_overlay() -> void:
	_start_overlay = Control.new()
	_start_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_start_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.16, 0.28, 0.34)
	_start_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_pill_style(Color("#FFFDF5"), Color("#38BDF8"), 34, 6, 14))
	card.custom_minimum_size = Vector2(640, 0)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 18)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vb)

	var title := Label.new()
	title.text = "POCKET PUTT ISLANDS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color("#0F172A"))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Tap players to join! Toggle Fence for Bumper Mode."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 17)
	sub.add_theme_color_override("font_color", Color("#475569"))
	vb.add_child(sub)

	var cards_row := HBoxContainer.new()
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 18)
	vb.add_child(cards_row)

	_card_buttons.clear()
	_bumper_buttons.clear()
	_bumper_icons.clear()

	for i in _roster_choices.size():
		var col_vb := VBoxContainer.new()
		col_vb.add_theme_constant_override("separation", 8)
		col_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		cards_row.add_child(col_vb)

		var p_btn := Button.new()
		p_btn.custom_minimum_size = Vector2(168, 168)
		col_vb.add_child(p_btn)
		_card_buttons.append(p_btn)

		var p_inner := VBoxContainer.new()
		p_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		p_inner.alignment = BoxContainer.ALIGNMENT_CENTER
		p_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_btn.add_child(p_inner)

		var p_ic := IconBadge.new()
		p_ic.icon_name = _roster_choices[i]["id"]
		p_ic.custom_minimum_size = Vector2(96, 96)
		p_ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		p_inner.add_child(p_ic)

		var p_lbl := Label.new()
		p_lbl.text = _roster_choices[i]["name"]
		p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p_lbl.add_theme_font_size_override("font_size", 22)
		p_lbl.add_theme_color_override("font_color", Color("#1E293B"))
		p_inner.add_child(p_lbl)

		var idx := i
		p_btn.pressed.connect(func() -> void:
			if _sound: _sound.play("click")
			_toggle_player(idx)
		)

		# Per-player Bumper Guardrails toggle
		var b_btn := Button.new()
		b_btn.custom_minimum_size = Vector2(168, 44)
		col_vb.add_child(b_btn)
		_bumper_buttons.append(b_btn)

		var bhb := HBoxContainer.new()
		bhb.set_anchors_preset(Control.PRESET_FULL_RECT)
		bhb.alignment = BoxContainer.ALIGNMENT_CENTER
		bhb.add_theme_constant_override("separation", 8)
		bhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b_btn.add_child(bhb)

		var bic := IconBadge.new()
		bic.icon_name = "bumper"
		bic.custom_minimum_size = Vector2(26, 26)
		bhb.add_child(bic)
		_bumper_icons.append(bic)

		var blbl := Label.new()
		blbl.name = "Lbl"
		blbl.add_theme_font_size_override("font_size", 15)
		blbl.add_theme_color_override("font_color", Color("#1E293B"))
		bhb.add_child(blbl)

		b_btn.pressed.connect(func() -> void:
			if _sound: _sound.play("click")
			_roster_choices[idx]["bumpers"] = not _roster_choices[idx]["bumpers"]
			_refresh_roster_cards()
		)

	# Giant PLAY Button
	var play_btn := Button.new()
	play_btn.custom_minimum_size = Vector2(260, 72)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_button(play_btn, Color("#49D46E"), Color("#16A34A"), 32)
	vb.add_child(play_btn)

	var phb := HBoxContainer.new()
	phb.set_anchors_preset(Control.PRESET_FULL_RECT)
	phb.alignment = BoxContainer.ALIGNMENT_CENTER
	phb.add_theme_constant_override("separation", 12)
	phb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_btn.add_child(phb)

	var pic := IconBadge.new()
	pic.icon_name = "play"
	pic.primary_color = Color("#FFFFFF")
	pic.custom_minimum_size = Vector2(36, 36)
	phb.add_child(pic)

	var plbl := Label.new()
	plbl.text = "PLAY!"
	plbl.add_theme_font_size_override("font_size", 30)
	plbl.add_theme_color_override("font_color", Color("#FFFFFF"))
	phb.add_child(plbl)

	play_btn.pressed.connect(func() -> void:
		if _sound: _sound.play("star", -2.0, 0.0)
		var active_list: Array[Dictionary] = []
		for r in _roster_choices:
			if r["enabled"]:
				active_list.append(r.duplicate())
		start_game_requested.emit(active_list)
	)

	_refresh_roster_cards()


func _toggle_player(idx: int) -> void:
	var count := 0
	for r in _roster_choices:
		if r["enabled"]:
			count += 1
	if _roster_choices[idx]["enabled"] and count <= 1:
		return # Always keep at least 1 player selected
	_roster_choices[idx]["enabled"] = not _roster_choices[idx]["enabled"]
	_refresh_roster_cards()


func _refresh_roster_cards() -> void:
	for i in _roster_choices.size():
		var r := _roster_choices[i]
		var enabled: bool = r["enabled"]
		var col: Color = r["color"]
		var btn := _card_buttons[i]
		if enabled:
			_style_button(btn, col.lightened(0.62), col.darkened(0.15), 26)
			btn.modulate = Color(1, 1, 1, 1)
		else:
			_style_button(btn, Color("#F1F5F9"), Color("#CBD5E1"), 26)
			btn.modulate = Color(1, 1, 1, 0.55)

		var b_btn := _bumper_buttons[i]
		var b_on: bool = r["bumpers"]
		_bumper_icons[i].active = b_on
		var lbl := b_btn.find_child("Lbl", true, false) as Label
		if b_on:
			_style_button(b_btn, Color("#FEF3C7"), Color("#F59E0B"), 18)
			if lbl: lbl.text = "Bumpers ON"
		else:
			_style_button(b_btn, Color("#F1F5F9"), Color("#CBD5E1"), 18)
			if lbl: lbl.text = "Open Course"
		b_btn.modulate = Color(1, 1, 1, 1.0 if enabled else 0.45)


# -------------------------------------------------------------------------
# HOLE CLEAR CELEBRATION OVERLAY
# -------------------------------------------------------------------------
func _build_celebration_overlay() -> void:
	_celebration_overlay = Control.new()
	_celebration_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_celebration_overlay.visible = false
	add_child(_celebration_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_celebration_overlay.add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_pill_style(Color("#FFFDF5"), Color("#FFD43B"), 34, 6, 14))
	card.custom_minimum_size = Vector2(440, 0)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	_celeb_icon = IconBadge.new()
	_celeb_icon.custom_minimum_size = Vector2(92, 92)
	_celeb_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(_celeb_icon)

	_celeb_title = Label.new()
	_celeb_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_celeb_title.add_theme_font_size_override("font_size", 32)
	_celeb_title.add_theme_color_override("font_color", Color("#0F172A"))
	vb.add_child(_celeb_title)

	_celeb_sub = Label.new()
	_celeb_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_celeb_sub.add_theme_font_size_override("font_size", 20)
	_celeb_sub.add_theme_color_override("font_color", Color("#475569"))
	vb.add_child(_celeb_sub)

	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 12)
	vb.add_child(star_row)

	_celeb_stars.clear()
	for i in 3:
		var st := IconBadge.new()
		st.icon_name = "star"
		st.custom_minimum_size = Vector2(48, 48)
		star_row.add_child(st)
		_celeb_stars.append(st)

	var next_btn := Button.new()
	next_btn.custom_minimum_size = Vector2(230, 66)
	next_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_button(next_btn, Color("#38BDF8"), Color("#0284C7"), 28)
	vb.add_child(next_btn)

	_celeb_btn_label = Label.new()
	_celeb_btn_label.text = "NEXT!"
	_celeb_btn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_celeb_btn_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_celeb_btn_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_celeb_btn_label.add_theme_font_size_override("font_size", 26)
	_celeb_btn_label.add_theme_color_override("font_color", Color("#FFFFFF"))
	_celeb_btn_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next_btn.add_child(_celeb_btn_label)

	next_btn.pressed.connect(func() -> void:
		if _sound: _sound.play("click")
		next_step_requested.emit()
	)


# -------------------------------------------------------------------------
# FAMILY TROPHY / STAR JAR VICTORY SCREEN
# -------------------------------------------------------------------------
func _build_victory_overlay() -> void:
	_victory_overlay = Control.new()
	_victory_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.visible = false
	add_child(_victory_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.14, 0.26, 0.42)
	_victory_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_pill_style(Color("#FFFDF5"), Color("#FFD43B"), 34, 6, 14))
	card.custom_minimum_size = Vector2(520, 0)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var tr := IconBadge.new()
	tr.icon_name = "trophy"
	tr.custom_minimum_size = Vector2(88, 88)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(tr)

	var title := Label.new()
	title.text = "ISLAND CHAMPIONS!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#0F172A"))
	vb.add_child(title)

	_victory_stars_label = Label.new()
	_victory_stars_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_stars_label.add_theme_font_size_override("font_size", 22)
	_victory_stars_label.add_theme_color_override("font_color", Color("#D97706"))
	vb.add_child(_victory_stars_label)

	_victory_list = VBoxContainer.new()
	_victory_list.add_theme_constant_override("separation", 8)
	vb.add_child(_victory_list)

	var again_btn := Button.new()
	again_btn.custom_minimum_size = Vector2(250, 68)
	again_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_button(again_btn, Color("#49D46E"), Color("#16A34A"), 30)
	vb.add_child(again_btn)

	var albl := Label.new()
	albl.text = "PLAY AGAIN!"
	albl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	albl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	albl.set_anchors_preset(Control.PRESET_FULL_RECT)
	albl.add_theme_font_size_override("font_size", 26)
	albl.add_theme_color_override("font_color", Color("#FFFFFF"))
	albl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	again_btn.add_child(albl)

	again_btn.pressed.connect(func() -> void:
		if _sound: _sound.play("click")
		home_requested.emit()
	)


# -------------------------------------------------------------------------
# PUBLIC STATE UPDATES
# -------------------------------------------------------------------------
func show_start_screen() -> void:
	_start_overlay.visible = true
	_hud_root.visible = false
	_celebration_overlay.visible = false
	_victory_overlay.visible = false
	_turn_banner.visible = false


func show_gameplay_hud() -> void:
	_start_overlay.visible = false
	_hud_root.visible = true
	_celebration_overlay.visible = false
	_victory_overlay.visible = false


func update_hud(player: Dictionary, hole_idx: int, total_holes: int, shots: int, stars_mask: Array[bool]) -> void:
	_hud_player_icon.icon_name = player["id"]
	_hud_player_name.text = player["name"]
	_hud_shots_label.text = "Shots: %d" % shots
	_hud_bumper_icon.active = player["bumpers"]
	_hud_hole_label.text = "%d / %d" % [hole_idx + 1, total_holes]
	for i in 3:
		_hud_star_icons[i].active = stars_mask[i]


func update_theme_icon(theme_idx: int) -> void:
	match theme_idx:
		0: _hud_theme_icon.icon_name = "sun"
		1: _hud_theme_icon.icon_name = "sunset"
		_: _hud_theme_icon.icon_name = "moon"


func flash_turn_banner(player: Dictionary, subtitle: String = "") -> void:
	_turn_banner_icon.icon_name = player["id"]
	_turn_banner_label.text = "%s's Turn!" % player["name"] if subtitle.is_empty() else subtitle
	_turn_banner.visible = true
	_turn_banner.modulate.a = 0.0
	_turn_banner.scale = Vector2(0.85, 0.85)
	var tw := create_tween()
	tw.tween_property(_turn_banner, "modulate:a", 1.0, 0.22)
	tw.parallel().tween_property(_turn_banner, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.45)
	tw.tween_property(_turn_banner, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void: _turn_banner.visible = false)


func show_hole_celebration(player: Dictionary, shots: int, par: int, stars_count: int, next_label: String) -> void:
	_celeb_icon.icon_name = player["id"]
	var cheer := "HOLE IN ONE!!" if shots == 1 else ("AWESOME!" if shots <= par else "GREAT JOB!")
	_celeb_title.text = "%s — %s" % [player["name"], cheer]
	_celeb_sub.text = "%d %s" % [shots, "Shot" if shots == 1 else "Shots"]
	_celeb_btn_label.text = next_label
	for i in 3:
		_celeb_stars[i].active = i < stars_count
	_celebration_overlay.visible = true
	_celebration_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_celebration_overlay, "modulate:a", 1.0, 0.28)


func show_victory_screen(players: Array[Dictionary], family_stars: int, max_stars: int) -> void:
	_celebration_overlay.visible = false
	_hud_root.visible = false
	_victory_stars_label.text = "Family Star Jar: %d / %d Stars!" % [family_stars, max_stars]

	for c in _victory_list.get_children():
		c.queue_free()

	for p in players:
		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", _make_pill_style(p["color"].lightened(0.68), p["color"].darkened(0.1), 20, 3, 3))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row_panel.add_child(hb)

		var ic := IconBadge.new()
		ic.icon_name = p["id"]
		ic.custom_minimum_size = Vector2(42, 42)
		hb.add_child(ic)

		var nm := Label.new()
		nm.text = p["name"]
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 22)
		nm.add_theme_color_override("font_color", Color("#0F172A"))
		hb.add_child(nm)

		var sc := Label.new()
		sc.text = "%d Total Shots" % p["total_shots"]
		sc.add_theme_font_size_override("font_size", 20)
		sc.add_theme_color_override("font_color", Color("#334155"))
		hb.add_child(sc)

		_victory_list.add_child(row_panel)

	_victory_overlay.visible = true
