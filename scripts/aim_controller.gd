class_name AimController
extends Node3D
## Kid-friendly slingshot drag-to-aim + glowing 3D chevron arrow + bounce preview dots + smooth diorama camera.

signal shot_fired(impulse: Vector3)

const MAX_POWER := 16.5
const MIN_DRAG_PX := 20.0
const MAX_DRAG_PX := 190.0
const AIM_GRAB_RADIUS_PX := 235.0

var can_aim: bool = false
var _ball: GolfBall
var _camera: Camera3D
var _cam_pivot: Node3D
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.58
var _cam_dist: float = 11.2
var _target_focus: Vector3 = Vector3.ZERO

var _mode: int = 0 # 0=idle, 1=aiming, 2=orbiting
var _drag_start: Vector2 = Vector2.ZERO
var _drag_current: Vector2 = Vector2.ZERO
var _orbit_last: Vector2 = Vector2.ZERO
var _aim_dir: Vector3 = Vector3.FORWARD
var _aim_power: float = 0.0

var _aim_visual_root: Node3D
var _arrow_segments: Array[MeshInstance3D] = []
var _arrow_head: MeshInstance3D
var _arrow_mat: StandardMaterial3D
var _bounce_dots: Array[MeshInstance3D] = []
var _ready_ring: MeshInstance3D
var _time: float = 0.0


func _ready() -> void:
	_cam_pivot = Node3D.new()
	add_child(_cam_pivot)

	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.near = 0.2
	_camera.far = 260.0
	_camera.current = true
	_cam_pivot.add_child(_camera)

	_build_aim_visuals()


func setup(ball: GolfBall) -> void:
	_ball = ball
	_target_focus = ball.global_position


func reset_camera(yaw: float, focus_pos: Vector3) -> void:
	_cam_yaw = yaw
	_cam_pitch = -0.58
	_cam_dist = 11.2
	_target_focus = focus_pos
	_cam_pivot.global_position = focus_pos
	_apply_camera_transform()


func nudge_orbit(delta_yaw: float) -> void:
	_cam_yaw += delta_yaw


func _build_aim_visuals() -> void:
	_aim_visual_root = Node3D.new()
	_aim_visual_root.visible = false
	add_child(_aim_visual_root)

	_arrow_mat = StandardMaterial3D.new()
	_arrow_mat.albedo_color = Color("#49D46E")
	_arrow_mat.emission_enabled = true
	_arrow_mat.emission = Color("#49D46E")
	_arrow_mat.emission_energy_multiplier = 1.15
	_arrow_mat.roughness = 0.2
	_arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# 6 chunky glowing arrow segments
	for i in 6:
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.09, 0.34)
		seg.mesh = bm
		seg.material_override = _arrow_mat
		_aim_visual_root.add_child(seg)
		_arrow_segments.append(seg)

	# Glossy cone arrowhead
	_arrow_head = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.01
	cm.bottom_radius = 0.32
	cm.height = 0.52
	cm.radial_segments = 16
	_arrow_head.mesh = cm
	_arrow_head.rotation.x = -PI * 0.5
	_arrow_head.material_override = _arrow_mat
	_aim_visual_root.add_child(_arrow_head)

	# Bank-shot bounce preview dots (white glowing pearls)
	var dot_mat := StandardMaterial3D.new()
	dot_mat.albedo_color = Color("#FFFFFF")
	dot_mat.emission_enabled = true
	dot_mat.emission = Color("#FFF9DB")
	dot_mat.emission_energy_multiplier = 1.3
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 8:
		var dot := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.095 - i * 0.005
		sm.height = sm.radius * 2.0
		dot.mesh = sm
		dot.material_override = dot_mat
		dot.visible = false
		add_child(dot)
		_bounce_dots.append(dot)

	# Friendly pulsing ring around ball when it's ready to putt
	_ready_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.48
	tm.outer_radius = 0.58
	tm.rings = 24
	tm.ring_segments = 12
	_ready_ring.mesh = tm
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.emission_enabled = true
	rmat.emission = Color("#FFFFFF")
	rmat.emission_energy_multiplier = 0.9
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ready_ring.material_override = rmat
	add_child(_ready_ring)


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(_ball):
		return

	# Mouse wheel zoom on desktop
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 0.8, 7.2, 16.5)
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 0.8, 7.2, 16.5)
			return

		# Right-click always orbits camera
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_mode = 2
				_orbit_last = mb.position
			elif _mode == 2:
				_mode = 0
			return

		# Left-click or emulated touch press
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_pointer_down(mb.position)
			else:
				_on_pointer_up()
			return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _mode == 1:
			_drag_current = mm.position
			_update_aim_from_drag()
		elif _mode == 2:
			var d := mm.position - _orbit_last
			_orbit_last = mm.position
			_cam_yaw -= d.x * 0.007
			_cam_pitch = clampf(_cam_pitch - d.y * 0.005, -1.05, -0.32)


func _on_pointer_down(screen_pos: Vector2) -> void:
	if can_aim:
		var ball_screen := _camera.unproject_position(_ball.global_position)
		if screen_pos.distance_to(ball_screen) <= AIM_GRAB_RADIUS_PX:
			_mode = 1
			_drag_start = screen_pos
			_drag_current = screen_pos
			_aim_power = 0.0
			return
	_mode = 2
	_orbit_last = screen_pos


func _on_pointer_up() -> void:
	if _mode == 1:
		if _aim_power > 0.05 and can_aim:
			can_aim = false
			shot_fired.emit(_aim_dir * (_aim_power * MAX_POWER))
		_hide_aim_visuals()
	_mode = 0


func _update_aim_from_drag() -> void:
	var drag := _drag_start - _drag_current # Pull back like a slingshot -> shoot forward!
	var px_len := drag.length()
	if px_len < MIN_DRAG_PX:
		_aim_power = 0.0
		_hide_aim_visuals()
		return

	_aim_power = clampf((px_len - MIN_DRAG_PX) / (MAX_DRAG_PX - MIN_DRAG_PX), 0.05, 1.0)
	# Project screen pull vector into camera-aligned horizontal XZ plane
	var cam_fwd := -_camera.global_transform.basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized()
	var cam_right := _camera.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()

	var screen_dir := drag.normalized()
	# Pulling down on screen (+Y in drag_current => -Y in drag) shoots forward (+cam_fwd)
	_aim_dir = (cam_right * screen_dir.x + cam_fwd * (-screen_dir.y)).normalized()

	_update_arrow_visuals()


func _update_arrow_visuals() -> void:
	_aim_visual_root.visible = true
	var origin := _ball.global_position
	var yaw := atan2(_aim_dir.x, _aim_dir.z)

	# Smooth Green -> Sunny Yellow -> Coral Red color gradient
	var col: Color
	if _aim_power < 0.5:
		col = Color("#39D353").lerp(Color("#FFD43B"), _aim_power * 2.0)
	else:
		col = Color("#FFD43B").lerp(Color("#FF4F5E"), (_aim_power - 0.5) * 2.0)
	_arrow_mat.albedo_color = col
	_arrow_mat.emission = col

	var total_len := 1.0 + _aim_power * 3.1
	var active_segs := maxi(2, int(ceil(_aim_power * _arrow_segments.size())))
	for i in _arrow_segments.size():
		var seg := _arrow_segments[i]
		if i < active_segs:
			seg.visible = true
			var t := float(i + 1) / float(active_segs + 1)
			seg.global_position = origin + _aim_dir * (0.45 + t * total_len) + Vector3(0, 0.06, 0)
			seg.rotation = Vector3(0, yaw, 0)
			var w := 0.85 + 0.35 * _aim_power
			seg.scale = Vector3(w, 1.0, 1.0)
		else:
			seg.visible = false

	_arrow_head.global_position = origin + _aim_dir * (0.68 + total_len) + Vector3(0, 0.06, 0)
	_arrow_head.rotation = Vector3(-PI * 0.5, yaw, 0)

	# Raycast bank-shot preview dots (lets 6yo line up awesome trick shots!)
	var space := get_world_3d().direct_space_state
	var cur_pos := origin + Vector3(0, 0.05, 0)
	var cur_dir := _aim_dir
	var step_dist := 0.72 + _aim_power * 0.45
	var remaining := step_dist * _bounce_dots.size()
	var traveled := 0.55

	for i in _bounce_dots.size():
		var dot := _bounce_dots[i]
		var q := PhysicsRayQueryParameters3D.create(cur_pos, cur_pos + cur_dir * step_dist)
		q.exclude = [_ball.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit.position
			var n: Vector3 = hit.normal
			n.y = 0.0
			if n.length_squared() > 0.01:
				n = n.normalized()
				cur_pos = hp + n * 0.28
				cur_dir = cur_dir.bounce(n).normalized()
			else:
				cur_pos = hp + cur_dir * step_dist
		else:
			cur_pos = cur_pos + cur_dir * step_dist
		traveled += step_dist
		dot.visible = traveled <= remaining + 0.8
		dot.global_position = cur_pos + Vector3(0, 0.06, 0)


func _hide_aim_visuals() -> void:
	_aim_visual_root.visible = false
	for d in _bounce_dots:
		d.visible = false


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_ball):
		return

	# Smoothly track the ball
	var desired := _ball.global_position + Vector3(0, 0.4, 0)
	_target_focus = _target_focus.lerp(desired, minf(1.0, delta * 6.5))
	_cam_pivot.global_position = _target_focus
	_apply_camera_transform()

	# Pulsing white ready ring around ball so kids immediately know when it's their turn to drag!
	_ready_ring.visible = can_aim and _mode != 1
	if _ready_ring.visible:
		_ready_ring.global_position = _ball.global_position + Vector3(0, -0.24, 0)
		var pulse := 1.0 + sin(_time * 4.2) * 0.14
		_ready_ring.scale = Vector3(pulse, 1.0, pulse)


func _apply_camera_transform() -> void:
	_cam_pivot.rotation = Vector3(_cam_pitch, _cam_yaw, 0.0)
	_camera.position = Vector3(0.0, 0.0, _cam_dist)
	_camera.look_at(_cam_pivot.global_position, Vector3.UP)
