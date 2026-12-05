extends Node3D
## Pocket Putt Islands — Main Game Controller
## Coordinates pass-and-play family roster, 3 floating-island dioramas, mercy rescue, themes, and celebratory polish.

const TOTAL_HOLES := 3
const MERCY_RESCUE_SHOTS := 7

var _sound: SoundManager
var _course: CourseBuilder
var _ball: GolfBall
var _aim: AimController
var _ui: UIManager

var _players: Array[Dictionary] = []
var _current_hole: int = 0
var _current_player_idx: int = 0
var _current_shots: int = 0
var _hole_stars: Array[bool] = [false, false, false]
var _family_total_stars: int = 0
var _in_menu: bool = true
var _menu_orbit_angle: float = 0.0


func _ready() -> void:
	_sound = SoundManager.new()
	add_child(_sound)

	_course = CourseBuilder.new()
	add_child(_course)
	_course.setup(_sound)
	_course.star_collected.connect(_on_star_collected)

	_ball = GolfBall.new()
	add_child(_ball)
	_ball.setup(_sound)
	_ball.ball_stopped.connect(_on_ball_stopped)
	_ball.cup_entered.connect(_on_cup_entered)

	_aim = AimController.new()
	add_child(_aim)
	_aim.setup(_ball)
	_aim.shot_fired.connect(_on_shot_fired)

	_ui = UIManager.new()
	add_child(_ui)
	_ui.setup(_sound)
	_ui.start_game_requested.connect(_on_start_game)
	_ui.next_step_requested.connect(_on_next_step)
	_ui.restart_hole_requested.connect(_on_restart_turn)
	_ui.home_requested.connect(_on_go_home)
	_ui.theme_cycle_requested.connect(_on_cycle_theme)
	_ui.bumper_toggled_live.connect(_on_toggle_bumpers_live)
	_ui.cam_nudge_requested.connect(func(dy: float) -> void: _aim.nudge_orbit(dy))

	# Show live sunlit Hole 1 diorama gently orbiting behind the Family Menu!
	_enter_menu_preview()


func _enter_menu_preview() -> void:
	_in_menu = true
	_aim.can_aim = false
	_course.load_hole(0, true)
	_ball.set_character("duck", Color("#FFD43B"))
	_ball.place_at(_course.tee_position)
	_ball.cup_position = _course.cup_position
	_aim.reset_camera(-0.35, Vector3(2.2, 0.2, 0.2))
	_ui.show_start_screen()


func _process(delta: float) -> void:
	if _in_menu:
		_menu_orbit_angle += delta * 0.16
		_aim.nudge_orbit(delta * 0.16)


func _on_start_game(roster: Array[Dictionary]) -> void:
	_in_menu = false
	_players.clear()
	for p in roster:
		p["total_shots"] = 0
		_players.append(p)
	_current_hole = 0
	_current_player_idx = 0
	_family_total_stars = 0
	_ui.show_gameplay_hud()
	_start_player_turn()


func _start_player_turn() -> void:
	var p := _players[_current_player_idx]
	_current_shots = 0
	_hole_stars = [false, false, false]

	_course.load_hole(_current_hole, p["bumpers"])
	_ball.set_character(p["id"], p["color"])
	_ball.bumper_assist = p["bumpers"]
	_ball.cup_position = _course.cup_position
	_ball.place_at(_course.tee_position)

	_aim.reset_camera(_course.default_cam_yaw, _course.tee_position)
	_aim.can_aim = true

	_ui.show_gameplay_hud()
	_ui.update_hud(p, _current_hole, TOTAL_HOLES, _current_shots, _hole_stars)
	_ui.flash_turn_banner(p)


func _on_shot_fired(impulse: Vector3) -> void:
	_current_shots += 1
	var p := _players[_current_player_idx]
	_ui.update_hud(p, _current_hole, TOTAL_HOLES, _current_shots, _hole_stars)
	_ball.shoot(impulse)


func _on_ball_stopped() -> void:
	if _in_menu or _ball.is_in_cup or _ball.is_rescuing:
		return
	# Kind-hearted Mercy Rescue after 7 strokes so nobody ever gets stuck!
	if _current_shots >= MERCY_RESCUE_SHOTS:
		var p := _players[_current_player_idx]
		_ui.flash_turn_banner(p, "Magic Magnet Rescue!")
		_ball.trigger_mercy_rescue()
		return
	_aim.can_aim = true


func _on_star_collected(star_idx: int) -> void:
	if star_idx >= 0 and star_idx < 3:
		_hole_stars[star_idx] = true
		var p := _players[_current_player_idx]
		_ui.update_hud(p, _current_hole, TOTAL_HOLES, _current_shots, _hole_stars)


func _on_cup_entered() -> void:
	_aim.can_aim = false
	_course.celebrate_cup()
	_sound.play("win_fanfare", -1.5, 0.0)

	var p := _players[_current_player_idx]
	p["total_shots"] += _current_shots

	var stars_count := 0
	for s in _hole_stars:
		if s:
			stars_count += 1
	_family_total_stars += stars_count

	var next_label := "NEXT PLAYER!"
	if _current_player_idx + 1 >= _players.size():
		if _current_hole + 1 < TOTAL_HOLES:
			next_label = "NEXT ISLAND!"
		else:
			next_label = "TROPHY!"

	await get_tree().create_timer(0.85).timeout
	if not _in_menu:
		_ui.show_hole_celebration(p, _current_shots, _course.hole_par, stars_count, next_label)


func _on_next_step() -> void:
	_current_player_idx += 1
	if _current_player_idx >= _players.size():
		_current_player_idx = 0
		_current_hole += 1
		if _current_hole >= TOTAL_HOLES:
			var max_stars := TOTAL_HOLES * _players.size() * 3
			_sound.play("win_fanfare", -1.0, 0.0)
			_ui.show_victory_screen(_players, _family_total_stars, max_stars)
			return
	_start_player_turn()


func _on_restart_turn() -> void:
	if not _in_menu:
		_start_player_turn()


func _on_go_home() -> void:
	_enter_menu_preview()


func _on_cycle_theme() -> void:
	var next_theme := (_course.get_theme() + 1) % 3
	_course.apply_theme(next_theme)
	_ui.update_theme_icon(next_theme)


func _on_toggle_bumpers_live() -> void:
	if _in_menu or _players.is_empty():
		return
	var p := _players[_current_player_idx]
	p["bumpers"] = not p["bumpers"]
	_ball.bumper_assist = p["bumpers"]
	_course.set_bumper_mode(p["bumpers"])
	_ui.update_hud(p, _current_hole, TOTAL_HOLES, _current_shots, _hole_stars)
