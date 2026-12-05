class_name GolfBall
extends RigidBody3D
## Rolling crystal marble housing a gyro-stabilized Blender animal character (Duck, Frog, or Dino).

signal ball_stopped
signal fell_in_water
signal cup_entered

const BALL_RADIUS := 0.34
const STOP_SPEED := 0.16
const STOP_TIME := 0.30

var last_safe_pos: Vector3 = Vector3.ZERO
var is_moving: bool = false
var is_in_cup: bool = false
var is_rescuing: bool = false
var is_splashing: bool = false
var bumper_assist: bool = false
var cup_position: Vector3 = Vector3.ZERO

var _stop_timer: float = 0.0
var _water_y: float = -3.2
var _character_pivot: Node3D
var _character_holder: Node3D
var _outer_shell: MeshInstance3D
var _shell_mat: StandardMaterial3D
var _shadow_blob: MeshInstance3D
var _trail_particles: CPUParticles3D
var _burst_particles: CPUParticles3D
var _facing_angle: float = 0.0
var _bounce_squash: float = 0.0
var _sound: SoundManager


func _ready() -> void:
	mass = 1.0
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = false
	linear_damp = 0.62
	angular_damp = 0.85

	var phys := PhysicsMaterial.new()
	phys.bounce = 0.56
	phys.friction = 0.42
	physics_material_override = phys

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	col.shape = sphere
	add_child(col)

	# Outer glossy crystal bubble shell that visibly rolls with subtle highlight bands
	_outer_shell = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = BALL_RADIUS
	sm.height = BALL_RADIUS * 2.0
	sm.radial_segments = 28
	sm.rings = 16
	_outer_shell.mesh = sm
	_shell_mat = StandardMaterial3D.new()
	_shell_mat.albedo_color = Color(1.0, 0.96, 0.82, 0.28)
	_shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shell_mat.roughness = 0.06
	_shell_mat.metallic = 0.12
	_shell_mat.clearcoat_enabled = true
	_shell_mat.clearcoat = 1.0
	_shell_mat.clearcoat_roughness = 0.04
	_shell_mat.rim_enabled = true
	_shell_mat.rim = 0.7
	_shell_mat.rim_tint = 0.45
	_outer_shell.material_override = _shell_mat
	_outer_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_outer_shell)

	# Gyro-stabilized inner character pivot (top_level so it doesn't tumble upside-down!)
	_character_pivot = Node3D.new()
	_character_pivot.top_level = true
	add_child(_character_pivot)

	_character_holder = Node3D.new()
	_character_pivot.add_child(_character_holder)

	# Crisp drop-shadow blob underneath ball (huge visual readability boost on jumps!)
	_shadow_blob = MeshInstance3D.new()
	_shadow_blob.top_level = true
	var disc := CylinderMesh.new()
	disc.top_radius = BALL_RADIUS * 0.92
	disc.bottom_radius = BALL_RADIUS * 0.92
	disc.height = 0.015
	disc.radial_segments = 20
	_shadow_blob.mesh = disc
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.05, 0.14, 0.08, 0.34)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_blob.material_override = smat
	_shadow_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_blob)

	# WebGL2-safe sparkling movement trail
	_trail_particles = CPUParticles3D.new()
	_trail_particles.top_level = true
	_trail_particles.amount = 24
	_trail_particles.lifetime = 0.42
	_trail_particles.emitting = false
	_trail_particles.local_coords = false
	var pm := SphereMesh.new()
	pm.radius = 0.08
	pm.height = 0.16
	pm.radial_segments = 8
	pm.rings = 6
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("#FFF9D6")
	pmat.emission_enabled = true
	pmat.emission = Color("#FFE680")
	pmat.emission_energy_multiplier = 1.4
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.material = pmat
	_trail_particles.mesh = pm
	_trail_particles.direction = Vector3(0, 1, 0)
	_trail_particles.spread = 45.0
	_trail_particles.initial_velocity_min = 0.4
	_trail_particles.initial_velocity_max = 1.1
	_trail_particles.gravity = Vector3(0, -1.2, 0)
	_trail_particles.scale_amount_min = 0.5
	_trail_particles.scale_amount_max = 1.15
	add_child(_trail_particles)

	# One-shot puff / splash / sparkle emitter
	_burst_particles = CPUParticles3D.new()
	_burst_particles.top_level = true
	_burst_particles.one_shot = true
	_burst_particles.explosiveness = 0.92
	_burst_particles.amount = 18
	_burst_particles.lifetime = 0.55
	_burst_particles.emitting = false
	var bm := SphereMesh.new()
	bm.radius = 0.09
	bm.height = 0.18
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#FFFFFF")
	bmat.emission_enabled = true
	bmat.emission = Color("#FFF59D")
	bmat.emission_energy_multiplier = 1.5
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = bmat
	_burst_particles.mesh = bm
	_burst_particles.direction = Vector3(0, 1, 0)
	_burst_particles.spread = 75.0
	_burst_particles.initial_velocity_min = 2.0
	_burst_particles.initial_velocity_max = 5.0
	_burst_particles.gravity = Vector3(0, -9.8, 0)
	add_child(_burst_particles)


func setup(sound: SoundManager) -> void:
	_sound = sound


func set_character(char_id: String, tint_color: Color) -> void:
	for child in _character_holder.get_children():
		child.queue_free()
	var path := "res://assets/models/char_%s.glb" % char_id
	if ResourceLoader.exists(path):
		var packed: PackedScene = load(path)
		var inst := packed.instantiate()
		inst.scale = Vector3.ONE * 0.92
		_character_holder.add_child(inst)
	_shell_mat.albedo_color = Color(tint_color.r, tint_color.g, tint_color.b, 0.24)
	_shell_mat.emission_enabled = true
	_shell_mat.emission = tint_color
	_shell_mat.emission_energy_multiplier = 0.14


func place_at(pos: Vector3) -> void:
	freeze = false
	is_in_cup = false
	is_rescuing = false
	is_splashing = false
	is_moving = false
	_stop_timer = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_position = pos
	last_safe_pos = pos
	_character_pivot.global_position = pos
	_trail_particles.emitting = false


func shoot(impulse: Vector3) -> void:
	if is_in_cup or is_rescuing or is_splashing:
		return
	last_safe_pos = global_position
	is_moving = true
	_stop_timer = 0.0
	freeze = false
	apply_central_impulse(impulse)
	_bounce_squash = 0.35
	_facing_angle = atan2(impulse.x, impulse.z) + PI
	spawn_burst(global_position, Color("#FFF7C2"))
	if _sound:
		_sound.play("putt", -2.0, 0.08)


func apply_bouncy_bump(from_pos: Vector3, strength: float = 9.5) -> void:
	var dir := global_position - from_pos
	dir.y = 0.0
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	linear_velocity = dir * strength + Vector3(0, 2.2, 0)
	_bounce_squash = 0.45
	is_moving = true
	_stop_timer = 0.0
	spawn_burst(global_position, Color("#FF7B89"))
	if _sound:
		_sound.play("boing", -2.0, 0.09)


func apply_boost(boost_vel: Vector3) -> void:
	linear_velocity = boost_vel
	_bounce_squash = 0.4
	is_moving = true
	_stop_timer = 0.0
	spawn_burst(global_position, Color("#7CF5FF"))
	if _sound:
		_sound.play("boost", -2.5, 0.04)


func spawn_burst(pos: Vector3, col: Color) -> void:
	_burst_particles.global_position = pos
	var mat := _burst_particles.mesh.material as StandardMaterial3D
	if mat:
		mat.albedo_color = col
		mat.emission = col
	_burst_particles.restart()
	_burst_particles.emitting = true


func trigger_mercy_rescue() -> void:
	if is_in_cup or is_rescuing:
		return
	is_rescuing = true
	is_moving = true
	freeze = true
	if _sound:
		_sound.play("magic_rescue", -1.5, 0.0)
	var start := global_position
	var mid := (start + cup_position) * 0.5 + Vector3(0, 3.2, 0)
	var target := cup_position + Vector3(0, 0.12, 0)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var a := start.lerp(mid, t)
		var b := mid.lerp(target, t)
		global_position = a.lerp(b, t)
		_character_holder.rotation.y = t * TAU * 2.0
		_trail_particles.emitting = true
		_trail_particles.global_position = global_position
	, 0.0, 1.0, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_character_holder.rotation.y = 0.0
		is_rescuing = false
		_complete_cup_drop()
	)


func _physics_process(delta: float) -> void:
	# Keep inner animal upright and delightfully responsive to movement
	_character_pivot.global_position = global_position
	var hvel := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var hspeed := hvel.length()
	if hspeed > 0.35:
		var target_yaw := atan2(hvel.x, hvel.z) + PI
		_facing_angle = lerp_angle(_facing_angle, target_yaw, minf(1.0, delta * 9.0))
	_character_pivot.rotation.y = _facing_angle

	# Cute lean-in & happy hop/squash animation
	_bounce_squash = maxf(0.0, _bounce_squash - delta * 2.6)
	var lean := clampf(hspeed * 0.035, 0.0, 0.28)
	_character_holder.rotation.x = lerpf(_character_holder.rotation.x, -lean, minf(1.0, delta * 10.0))
	var sq := 1.0 + sin(_bounce_squash * PI) * 0.22
	_character_holder.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq))

	# Update ground shadow blob via quick downward raycast
	_update_shadow_blob()

	# Trail sparks when rolling fast
	_trail_particles.global_position = global_position
	_trail_particles.emitting = (hspeed > 3.6 and not is_in_cup) or is_rescuing

	if is_in_cup or is_rescuing or is_splashing:
		return

	# Check water fall
	if global_position.y < _water_y:
		_handle_water_splash()
		return

	# Check cup capture & friendly rim magnetism
	var to_cup := cup_position - global_position
	var flat_dist := Vector2(to_cup.x, to_cup.z).length()
	var dy := absf(global_position.y - (cup_position.y + BALL_RADIUS))
	var magnet_r := 1.15 if bumper_assist else 0.65
	var capture_r := 0.56 if bumper_assist else 0.42
	var capture_max_speed := 7.2 if bumper_assist else 5.2

	if dy < 0.75:
		if flat_dist < magnet_r and hspeed < capture_max_speed + 2.0:
			var pull_dir := Vector3(to_cup.x, 0.0, to_cup.z).normalized()
			var pull_strength := (14.5 if bumper_assist else 7.5) * (1.0 - flat_dist / magnet_r)
			apply_central_force(pull_dir * pull_strength)
		if flat_dist < capture_r and hspeed < capture_max_speed:
			_complete_cup_drop()
			return

	# Gentle low-speed braking so kids never wait 8 seconds for a crawling ball
	if is_moving:
		if hspeed < 0.85 and absf(linear_velocity.y) < 0.25:
			linear_velocity *= maxf(0.0, 1.0 - delta * 3.8)
		if linear_velocity.length() < STOP_SPEED and absf(linear_velocity.y) < 0.15:
			_stop_timer += delta
			if _stop_timer >= STOP_TIME:
				linear_velocity = Vector3.ZERO
				angular_velocity = Vector3.ZERO
				is_moving = false
				ball_stopped.emit()
		else:
			_stop_timer = 0.0


func _update_shadow_blob() -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3(0, -10.0, 0))
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty() or is_in_cup:
		_shadow_blob.visible = false
	else:
		_shadow_blob.visible = true
		var hit_pos: Vector3 = hit.position
		var height := maxf(0.0, global_position.y - BALL_RADIUS - hit_pos.y)
		_shadow_blob.global_position = hit_pos + Vector3(0, 0.025, 0)
		var sc := clampf(1.0 - height * 0.14, 0.35, 1.05)
		_shadow_blob.scale = Vector3(sc, 1.0, sc)


func _handle_water_splash() -> void:
	is_splashing = true
	freeze = true
	spawn_burst(global_position + Vector3(0, 0.5, 0), Color("#7CE8FF"))
	if _sound:
		_sound.play("splash", -1.5, 0.08)
	fell_in_water.emit()
	await get_tree().create_timer(0.60).timeout
	if is_instance_valid(self):
		place_at(last_safe_pos + Vector3(0, 0.35, 0))
		_bounce_squash = 0.38
		ball_stopped.emit()


func _complete_cup_drop() -> void:
	if is_in_cup:
		return
	is_in_cup = true
	is_moving = false
	freeze = true
	_trail_particles.emitting = false
	var target := cup_position + Vector3(0, 0.06, 0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", target, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	spawn_burst(cup_position + Vector3(0, 0.4, 0), Color("#FFD43B"))
	cup_entered.emit()
