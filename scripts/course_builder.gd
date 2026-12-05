class_name CourseBuilder
extends Node3D
## Builds the living ocean/sky diorama and 3 handcrafted floating-island holes from Blender .glb assets.

signal star_collected(star_index: int)

const THEME_DAY := 0
const THEME_SUNSET := 1
const THEME_NIGHT := 2

var tee_position: Vector3 = Vector3.ZERO
var cup_position: Vector3 = Vector3.ZERO
var hole_par: int = 3
var hole_name: String = ""
var default_cam_yaw: float = 0.0

var _sound: SoundManager
var _env_root: Node3D
var _hole_root: Node3D
var _bumper_rails_root: Node3D
var _world_env: WorldEnvironment
var _sun_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _water_mat: ShaderMaterial
var _grass_mat: ShaderMaterial
var _wood_mat: StandardMaterial3D
var _bumper_wood_mat: StandardMaterial3D
var _bridge_mat: StandardMaterial3D
var _boost_mat: ShaderMaterial

var _clouds: Array[Dictionary] = []
var _boats: Array[Dictionary] = []
var _spinning_stars: Array[Node3D] = []
var _windmill_blades: Node3D = null
var _lighthouse_beam: Node3D = null
var _cup_confetti: CPUParticles3D = null
var _cup_beacon_ring: MeshInstance3D = null
var _pin_sound_cooldown: float = 0.0
var _bumper_enabled: bool = false
var _current_theme: int = THEME_DAY
var _time: float = 0.0
var _model_cache: Dictionary = {}


func setup(sound: SoundManager) -> void:
	_sound = sound
	_create_shared_materials()
	_build_environment()
	apply_theme(THEME_DAY)


func _create_shared_materials() -> void:
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = load("res://shaders/fairway_grass.gdshader")

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = load("res://shaders/stylized_water.gdshader")

	_boost_mat = ShaderMaterial.new()
	_boost_mat.shader = load("res://shaders/boost_pad.gdshader")

	_wood_mat = StandardMaterial3D.new()
	_wood_mat.albedo_color = Color("#AF6B36")
	_wood_mat.roughness = 0.48
	_wood_mat.clearcoat_enabled = true
	_wood_mat.clearcoat = 0.20

	_bumper_wood_mat = StandardMaterial3D.new()
	_bumper_wood_mat.albedo_color = Color("#FFB732")
	_bumper_wood_mat.roughness = 0.30
	_bumper_wood_mat.clearcoat_enabled = true
	_bumper_wood_mat.clearcoat = 0.55
	_bumper_wood_mat.emission_enabled = true
	_bumper_wood_mat.emission = Color("#FFAE19")
	_bumper_wood_mat.emission_energy_multiplier = 0.16

	_bridge_mat = StandardMaterial3D.new()
	_bridge_mat.albedo_color = Color("#B57442")
	_bridge_mat.roughness = 0.52
	_bridge_mat.clearcoat_enabled = true
	_bridge_mat.clearcoat = 0.15


func _load_model(model_name: String) -> Node3D:
	var path := "res://assets/models/%s.glb" % model_name
	if not _model_cache.has(path):
		if ResourceLoader.exists(path):
			_model_cache[path] = load(path)
		else:
			return Node3D.new()
	var packed: PackedScene = _model_cache[path]
	return packed.instantiate()


func _build_environment() -> void:
	_env_root = Node3D.new()
	add_child(_env_root)

	# Sky & Post-Processing Environment
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#5A90C4")
	env.ambient_light_energy = 0.40
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.86
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_strength = 0.50
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.40
	env.fog_enabled = true
	env.fog_density = 0.0024
	env.fog_sky_affect = 0.30
	_world_env.environment = env
	_env_root.add_child(_world_env)

	# Key Golden Sunlight
	_sun_light = DirectionalLight3D.new()
	_sun_light.rotation_degrees = Vector3(-48, 38, 0)
	_sun_light.shadow_enabled = true
	_sun_light.shadow_blur = 1.6
	_sun_light.shadow_bias = 0.04
	_sun_light.directional_shadow_max_distance = 55.0
	_env_root.add_child(_sun_light)

	# Soft Sky Bounce Fill Light (keeps shadows vibrant, never muddy black!)
	_fill_light = DirectionalLight3D.new()
	_fill_light.rotation_degrees = Vector3(32, -140, 0)
	_fill_light.shadow_enabled = false
	_fill_light.light_energy = 0.42
	_env_root.add_child(_fill_light)

	# Shimmering Stylized Ocean far below the floating island
	var ocean := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(220, 220)
	pm.subdivide_width = 56
	pm.subdivide_depth = 56
	ocean.mesh = pm
	ocean.material_override = _water_mat
	ocean.position = Vector3(0, -6.8, 0)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_env_root.add_child(ocean)

	# Fluffy drifting clouds around the diorama
	var cloud_specs := [
		Vector3(-22, 6.5, -18), Vector3(24, 8.0, -24), Vector3(-28, 5.0, 12),
		Vector3(26, 7.2, 16), Vector3(-10, 9.5, -34), Vector3(14, 6.0, 28),
		Vector3(-2, 10.2, 32)
	]
	for i in cloud_specs.size():
		var c := _load_model("cloud_puff")
		c.position = cloud_specs[i]
		c.scale = Vector3.ONE * randf_range(2.2, 3.6)
		c.rotation.y = randf_range(0.0, TAU)
		_env_root.add_child(c)
		_clouds.append({
			"node": c,
			"base_pos": cloud_specs[i],
			"speed": randf_range(0.28, 0.58),
			"phase": randf_range(0.0, TAU)
		})

	# Cute toy sailboats bobbing on the turquoise ocean below
	var boat_specs := [
		{"center": Vector3(-18, -6.55, 10), "radius": 9.0, "speed": 0.11, "phase": 0.0},
		{"center": Vector3(22, -6.55, -14), "radius": 11.0, "speed": -0.09, "phase": 2.1},
		{"center": Vector3(-8, -6.55, -24), "radius": 8.0, "speed": 0.13, "phase": 4.2},
	]
	for spec in boat_specs:
		var b := _load_model("sailboat")
		b.scale = Vector3.ONE * 1.45
		_env_root.add_child(b)
		spec["node"] = b
		_boats.append(spec)


func apply_theme(theme_idx: int) -> void:
	_current_theme = theme_idx % 3
	var env := _world_env.environment
	var sky_mat := env.sky.sky_material as ProceduralSkyMaterial

	match _current_theme:
		THEME_DAY:
			sky_mat.sky_top_color = Color("#1B7ED8")
			sky_mat.sky_horizon_color = Color("#7CCDF5")
			sky_mat.ground_horizon_color = Color("#5BB6E6")
			sky_mat.ground_bottom_color = Color("#1B63A6")
			sky_mat.energy_multiplier = 0.82
			_sun_light.light_color = Color("#FFF2CF")
			_sun_light.light_energy = 0.92
			_sun_light.rotation_degrees = Vector3(-48, 38, 0)
			_fill_light.light_color = Color("#78C2FF")
			_fill_light.light_energy = 0.24
			env.ambient_light_color = Color("#639CD1")
			env.ambient_light_energy = 0.42
			env.tonemap_exposure = 0.86
			env.fog_light_color = Color("#86D2F5")
			_water_mat.set_shader_parameter("shallow_color", Color("#0B87B0"))
			_water_mat.set_shader_parameter("deep_color", Color("#084182"))
		THEME_SUNSET:
			sky_mat.sky_top_color = Color("#3F357D")
			sky_mat.sky_horizon_color = Color("#F5855B")
			sky_mat.ground_horizon_color = Color("#E89B6D")
			sky_mat.ground_bottom_color = Color("#633159")
			sky_mat.energy_multiplier = 0.90
			_sun_light.light_color = Color("#FFAF63")
			_sun_light.light_energy = 1.02
			_sun_light.rotation_degrees = Vector3(-30, 56, 0)
			_fill_light.light_color = Color("#A47CE0")
			_fill_light.light_energy = 0.34
			env.ambient_light_color = Color("#8C6796")
			env.ambient_light_energy = 0.42
			env.tonemap_exposure = 0.88
			env.fog_light_color = Color("#F29C74")
			_water_mat.set_shader_parameter("shallow_color", Color("#1C7D9E"))
			_water_mat.set_shader_parameter("deep_color", Color("#1E2C66"))
		THEME_NIGHT:
			sky_mat.sky_top_color = Color("#0D1530")
			sky_mat.sky_horizon_color = Color("#23396B")
			sky_mat.ground_horizon_color = Color("#1B2D57")
			sky_mat.ground_bottom_color = Color("#090F24")
			sky_mat.energy_multiplier = 0.95
			_sun_light.light_color = Color("#A8CCFF")
			_sun_light.light_energy = 0.88
			_sun_light.rotation_degrees = Vector3(-42, -32, 0)
			_fill_light.light_color = Color("#6E88FF")
			_fill_light.light_energy = 0.44
			env.ambient_light_color = Color("#2F4582")
			env.ambient_light_energy = 0.52
			env.tonemap_exposure = 0.96
			env.fog_light_color = Color("#1F3360")
			_water_mat.set_shader_parameter("shallow_color", Color("#11547A"))
			_water_mat.set_shader_parameter("deep_color", Color("#081C3E"))


func get_theme() -> int:
	return _current_theme


func set_bumper_mode(enabled: bool) -> void:
	_bumper_enabled = enabled
	if not is_instance_valid(_bumper_rails_root):
		return
	for child in _bumper_rails_root.get_children():
		if child is StaticBody3D:
			for sub in child.get_children():
				if sub is CollisionShape3D:
					sub.set_deferred("disabled", not enabled)
		var tw := create_tween()
		if enabled:
			child.visible = true
			tw.tween_property(child, "scale:y", 1.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			tw.tween_property(child, "scale:y", 0.01, 0.2).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(func() -> void:
				if is_instance_valid(child) and not _bumper_enabled:
					child.visible = false
			)


func celebrate_cup() -> void:
	if is_instance_valid(_cup_confetti):
		_cup_confetti.restart()
		_cup_confetti.emitting = true


func load_hole(hole_index: int, bumper_on: bool) -> void:
	if is_instance_valid(_hole_root):
		_hole_root.queue_free()
	_spinning_stars.clear()
	_windmill_blades = null
	_lighthouse_beam = null
	_cup_confetti = null
	_cup_beacon_ring = null

	_hole_root = Node3D.new()
	add_child(_hole_root)
	_bumper_rails_root = Node3D.new()
	_hole_root.add_child(_bumper_rails_root)

	match hole_index:
		0:
			_build_hole_1()
		1:
			_build_hole_2()
		_:
			_build_hole_3()

	_place_cup_and_flag(cup_position)
	set_bumper_mode(bumper_on)


# -------------------------------------------------------------------------
# HOLE 1: SUNNY MEADOW & BOWLING ALLEY
# -------------------------------------------------------------------------
func _build_hole_1() -> void:
	hole_name = "Sunny Meadow"
	hole_par = 3
	tee_position = Vector3(0.0, 0.36, 4.3)
	cup_position = Vector3(8.5, 0.0, -2.2)
	default_cam_yaw = -0.32

	# L-shaped manicured fairway slabs
	_add_fairway_box(Vector3(0.0, -0.25, 0.25), Vector3(6.4, 0.5, 10.5))
	_add_fairway_box(Vector3(6.85, -0.25, -2.2), Vector3(7.3, 0.5, 5.6))

	# Sculpted floating island rocky undersides
	_add_island_skirt(Vector3(-0.2, -0.22, 0.6), Vector3(4.3, 2.3, 5.9))
	_add_island_skirt(Vector3(6.6, -0.22, -2.1), Vector3(4.8, 2.2, 3.8))

	# Outer warm wood border rails
	_add_wall(Vector3(0.0, 0.28, 5.45), Vector3(6.6, 0.56, 0.34))   # South behind tee
	_add_wall(Vector3(3.15, 0.28, 3.05), Vector3(0.34, 0.56, 4.9))  # East tee side
	_add_wall(Vector3(3.6, 0.28, -4.95), Vector3(13.8, 0.56, 0.34)) # Long North wall
	_add_wall(Vector3(10.45, 0.28, -2.2), Vector3(0.34, 0.56, 5.7)) # Far East behind cup
	_add_wall(Vector3(6.85, 0.28, 0.55), Vector3(7.3, 0.56, 0.34))  # South green wall
	_add_wall(Vector3(-3.15, 0.28, 2.4), Vector3(0.34, 0.56, 6.2))  # West lower wall

	# Open scenic cliff overlook on West-North edge (closed in 4yo Bumper Mode!)
	_add_bumper_rail(Vector3(-3.15, 0.30, -2.85), Vector3(0.30, 0.60, 4.3))
	# Extra helpful angled bank-bumper in Bumper Mode at the corner!
	_add_bumper_rail(Vector3(-2.35, 0.30, -4.15), Vector3(2.2, 0.60, 0.28), Vector3(0, PI * 0.25, 0))

	# 5 Physics Bowling Pins in a triangle — pure kid joy on Shot 1!
	var pin_coords := [
		Vector3(-0.7, 0.02, -0.2),
		Vector3(-1.35, 0.02, -0.9), Vector3(-0.05, 0.02, -0.9),
		Vector3(-1.85, 0.02, -1.65), Vector3(-0.7, 0.02, -1.65),
	]
	for p in pin_coords:
		_add_bowling_pin(p)

	# Bouncy Toadstool Mushrooms
	_add_mushroom(Vector3(2.3, 0.0, -3.5), 1.0)
	_add_mushroom(Vector3(5.3, 0.0, -0.6), 0.92)

	# 3 Golden Collectible Stars
	_add_star(Vector3(0.0, 0.58, 1.5), 0)
	_add_star(Vector3(2.5, 0.58, -1.9), 1)
	_add_star(Vector3(6.1, 0.58, -2.4), 2)

	# Lush Storybook Scenery around perimeter
	_add_prop("pine_tree", Vector3(-3.9, -0.1, 4.8), Vector3.ONE * 1.15, 0.4)
	_add_prop("round_tree", Vector3(-3.9, -0.1, 1.6), Vector3.ONE * 1.1, 1.2)
	_add_prop("pine_tree", Vector3(4.1, -0.1, 4.9), Vector3.ONE * 1.05, 2.0)
	_add_prop("round_tree", Vector3(11.3, -0.1, -4.8), Vector3.ONE * 1.25, 0.8)
	_add_prop("pine_tree", Vector3(11.2, -0.1, 0.6), Vector3.ONE * 1.0, 1.7)
	_add_prop("bush_flowers", Vector3(3.8, -0.05, 1.5), Vector3.ONE * 1.1, 0.5)
	_add_prop("bush_flowers", Vector3(-2.6, -0.05, -5.6), Vector3.ONE * 1.2, 2.3)
	_add_prop("bush_flowers", Vector3(7.4, -0.05, -5.6), Vector3.ONE * 1.15, 1.1)
	_add_prop("rock_cluster", Vector3(4.2, -0.1, -5.7), Vector3.ONE * 1.25, 0.3)
	_add_prop("rock_cluster", Vector3(11.1, -0.1, -2.0), Vector3.ONE * 1.05, 2.1)


# -------------------------------------------------------------------------
# HOLE 2: WINDMILL BRIDGE & MUSHROOM GARDEN
# -------------------------------------------------------------------------
func _build_hole_2() -> void:
	hole_name = "Windmill Hill"
	hole_par = 3
	tee_position = Vector3(0.0, 0.36, 8.2)
	cup_position = Vector3(0.0, 0.0, -9.8)
	default_cam_yaw = 0.22

	# South Tee Island
	_add_fairway_box(Vector3(0.0, -0.25, 6.5), Vector3(6.4, 0.5, 6.2))
	_add_island_skirt(Vector3(0.0, -0.22, 6.6), Vector3(4.3, 2.1, 4.2))

	# Smooth Arch Wooden Bridge (up-ramp, flat peak, down-ramp)
	var ramp_len := sqrt(3.2 * 3.2 + 1.05 * 1.05)
	var ramp_ang := atan2(1.05, 3.2)
	_add_bridge_slab(Vector3(0.0, 0.26, 2.0), Vector3(3.5, 0.36, ramp_len + 0.15), Vector3(ramp_ang, 0, 0))
	_add_bridge_slab(Vector3(0.0, 0.84, -0.5), Vector3(3.5, 0.36, 2.2), Vector3.ZERO)
	_add_bridge_slab(Vector3(0.0, 0.26, -3.0), Vector3(3.5, 0.36, ramp_len + 0.15), Vector3(-ramp_ang, 0, 0))

	# North Windmill Garden Island
	_add_fairway_box(Vector3(0.0, -0.25, -8.2), Vector3(9.6, 0.5, 7.6))
	_add_island_skirt(Vector3(0.0, -0.22, -8.2), Vector3(6.0, 2.6, 5.0))

	# Outer borders (South Tee & North Green)
	_add_wall(Vector3(0.0, 0.28, 9.55), Vector3(6.6, 0.56, 0.34))
	_add_wall(Vector3(-3.15, 0.28, 6.5), Vector3(0.34, 0.56, 6.3))
	_add_wall(Vector3(3.15, 0.28, 6.5), Vector3(0.34, 0.56, 6.3))
	_add_wall(Vector3(-2.45, 0.28, 3.45), Vector3(1.6, 0.56, 0.34))
	_add_wall(Vector3(2.45, 0.28, 3.45), Vector3(1.6, 0.56, 0.34))

	_add_wall(Vector3(0.0, 0.28, -11.95), Vector3(9.8, 0.56, 0.34))
	_add_wall(Vector3(-4.75, 0.28, -8.2), Vector3(0.34, 0.56, 7.7))
	_add_wall(Vector3(4.75, 0.28, -8.2), Vector3(0.34, 0.56, 7.7))
	_add_wall(Vector3(-3.25, 0.28, -4.45), Vector3(3.2, 0.56, 0.34))
	_add_wall(Vector3(3.25, 0.28, -4.45), Vector3(3.2, 0.56, 0.34))

	# Bridge Side Guardrails (Pop up in Bumper Mode so 4-year-olds glide straight over!)
	_add_bumper_rail(Vector3(-1.72, 0.72, 2.0), Vector3(0.26, 0.62, ramp_len + 0.1), Vector3(ramp_ang, 0, 0))
	_add_bumper_rail(Vector3(1.72, 0.72, 2.0), Vector3(0.26, 0.62, ramp_len + 0.1), Vector3(ramp_ang, 0, 0))
	_add_bumper_rail(Vector3(-1.72, 1.32, -0.5), Vector3(0.26, 0.62, 2.2))
	_add_bumper_rail(Vector3(1.72, 1.32, -0.5), Vector3(0.26, 0.62, 2.2))
	_add_bumper_rail(Vector3(-1.72, 0.72, -3.0), Vector3(0.26, 0.62, ramp_len + 0.1), Vector3(-ramp_ang, 0, 0))
	_add_bumper_rail(Vector3(1.72, 0.72, -3.0), Vector3(0.26, 0.62, ramp_len + 0.1), Vector3(-ramp_ang, 0, 0))

	# Storybook Dutch Windmill + Spinning Blades overlooking the green!
	var mill := _add_prop("windmill", Vector3(-3.5, 0.0, -7.2), Vector3.ONE * 1.15, 0.55)
	_windmill_blades = _load_model("windmill_blades")
	# Axle sits at Blender (0, 0.95, 2.90) -> Godot (0, 2.90, -0.95), plus hub offset forward along -Z
	_windmill_blades.position = Vector3(0.0, 2.90, -1.25)
	mill.add_child(_windmill_blades)

	# Mushroom garden bumpers framing the approach
	_add_mushroom(Vector3(-1.55, 0.0, -7.1), 0.95)
	_add_mushroom(Vector3(1.65, 0.0, -7.1), 0.95)
	_add_mushroom(Vector3(2.9, 0.0, -9.8), 0.85)

	# 3 Golden Collectible Stars
	_add_star(Vector3(0.0, 1.56, -0.5), 0)
	_add_star(Vector3(2.8, 0.58, -7.0), 1)
	_add_star(Vector3(0.0, 0.58, -8.0), 2)

	# Scenery
	_add_prop("round_tree", Vector3(-4.1, -0.1, 7.2), Vector3.ONE * 1.15, 0.7)
	_add_prop("pine_tree", Vector3(4.1, -0.1, 7.6), Vector3.ONE * 1.15, 1.5)
	_add_prop("pine_tree", Vector3(5.6, -0.1, -10.8), Vector3.ONE * 1.25, 0.3)
	_add_prop("round_tree", Vector3(-5.6, -0.1, -10.6), Vector3.ONE * 1.2, 2.2)
	_add_prop("bush_flowers", Vector3(3.6, -0.05, -5.2), Vector3.ONE * 1.15, 0.4)
	_add_prop("bush_flowers", Vector3(-3.8, -0.05, -10.4), Vector3.ONE * 1.25, 1.8)
	_add_prop("rock_cluster", Vector3(5.6, -0.1, -6.2), Vector3.ONE * 1.2, 1.0)


# -------------------------------------------------------------------------
# HOLE 3: LIGHTHOUSE LEAP & RAINBOW BOOST
# -------------------------------------------------------------------------
func _build_hole_3() -> void:
	hole_name = "Lighthouse Leap"
	hole_par = 4
	tee_position = Vector3(0.0, 0.36, 8.2)
	cup_position = Vector3(0.0, 0.0, -7.8)
	default_cam_yaw = -0.25

	# Launch Tee Island
	_add_fairway_box(Vector3(0.0, -0.25, 6.2), Vector3(7.0, 0.5, 6.0))
	_add_island_skirt(Vector3(0.0, -0.22, 6.2), Vector3(4.6, 2.2, 4.1))

	# Small Rainbow Launch Kicker Ramp (helps ball clear the sky gap cleanly!)
	_add_bridge_slab(Vector3(0.0, 0.06, 3.05), Vector3(2.8, 0.25, 1.3), Vector3(0.24, 0, 0))
	_add_boost_pad(Vector3(0.0, 0.03, 4.55), Vector3(2.6, 0.08, 2.4), Vector3(0.0, 4.8, -14.8))

	# Safe Scenic Wooden Side-Bridge on the right so gentle rollers NEVER get stuck!
	_add_bridge_slab(Vector3(3.2, -0.12, 2.1), Vector3(2.2, 0.26, 2.8), Vector3.ZERO)

	# Grand Lighthouse Trophy Island
	_add_fairway_box(Vector3(0.0, -0.25, -4.4), Vector3(10.8, 0.5, 10.6))
	_add_island_skirt(Vector3(0.0, -0.22, -4.4), Vector3(6.8, 2.9, 6.6))

	# Outer borders
	_add_wall(Vector3(0.0, 0.28, 9.15), Vector3(7.2, 0.56, 0.34))
	_add_wall(Vector3(-3.45, 0.28, 6.2), Vector3(0.34, 0.56, 6.1))
	_add_wall(Vector3(3.45, 0.28, 6.9), Vector3(0.34, 0.56, 4.7))

	_add_wall(Vector3(0.0, 0.28, -9.65), Vector3(11.0, 0.56, 0.34))
	_add_wall(Vector3(-5.35, 0.28, -4.4), Vector3(0.34, 0.56, 10.7))
	_add_wall(Vector3(5.35, 0.28, -4.4), Vector3(0.34, 0.56, 10.7))

	# Bumper Mode guardrails across the jump gap + side bridge so 4yo can't fall!
	_add_bumper_rail(Vector3(4.32, 0.30, 2.1), Vector3(0.26, 0.60, 2.8))
	_add_bumper_rail(Vector3(2.08, 0.30, 2.1), Vector3(0.26, 0.60, 2.8))
	_add_bumper_rail(Vector3(-3.55, 0.30, 0.85), Vector3(3.8, 0.60, 0.26))
	_add_bumper_rail(Vector3(-2.45, 0.30, 3.25), Vector3(2.2, 0.60, 0.26))

	# Towering Candy-Striped Coastal Lighthouse + Rotating Warm Beacon!
	var lh := _add_prop("lighthouse", Vector3(-4.1, 0.0, -7.8), Vector3.ONE * 1.15, 0.4)
	_lighthouse_beam = Node3D.new()
	_lighthouse_beam.position = Vector3(0.0, 4.6, 0.0)
	var spot := SpotLight3D.new()
	spot.light_color = Color("#FFE37A")
	spot.light_energy = 7.0
	spot.spot_range = 18.0
	spot.spot_angle = 26.0
	spot.rotation_degrees = Vector3(-16, 0, 0)
	_lighthouse_beam.add_child(spot)
	lh.add_child(_lighthouse_beam)

	# Pinball Toadstool Triangle + Bonus Bowling Pins!
	_add_mushroom(Vector3(-1.95, 0.0, -3.3), 0.95)
	_add_mushroom(Vector3(1.95, 0.0, -3.3), 0.95)
	_add_mushroom(Vector3(0.0, 0.0, -5.2), 0.90)

	_add_bowling_pin(Vector3(3.6, 0.02, -2.3))
	_add_bowling_pin(Vector3(3.15, 0.02, -3.0))
	_add_bowling_pin(Vector3(4.05, 0.02, -3.0))

	# 3 Golden Collectible Stars (including one right in the rainbow jump arc!)
	_add_star(Vector3(0.0, 1.38, 1.9), 0)
	_add_star(Vector3(3.6, 0.58, -1.1), 1)
	_add_star(Vector3(-2.0, 0.58, -6.7), 2)

	# Scenery
	_add_prop("pine_tree", Vector3(-4.3, -0.1, 7.6), Vector3.ONE * 1.15, 0.9)
	_add_prop("round_tree", Vector3(4.6, -0.1, 7.2), Vector3.ONE * 1.15, 1.7)
	_add_prop("round_tree", Vector3(6.2, -0.1, -8.8), Vector3.ONE * 1.25, 0.4)
	_add_prop("pine_tree", Vector3(-6.2, -0.1, -3.2), Vector3.ONE * 1.1, 2.2)
	_add_prop("bush_flowers", Vector3(-2.5, -0.05, -8.8), Vector3.ONE * 1.2, 0.6)
	_add_prop("bush_flowers", Vector3(4.2, -0.05, -8.6), Vector3.ONE * 1.2, 1.4)
	_add_prop("rock_cluster", Vector3(-6.2, -0.1, -8.2), Vector3.ONE * 1.4, 0.2)
	_add_prop("rock_cluster", Vector3(6.2, -0.1, -0.5), Vector3.ONE * 1.2, 2.5)


# -------------------------------------------------------------------------
# PIECE BUILDERS
# -------------------------------------------------------------------------
func _add_fairway_box(pos: Vector3, sz: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = _grass_mat
	body.add_child(mi)
	_hole_root.add_child(body)
	return body


func _add_bridge_slab(pos: Vector3, sz: Vector3, rot: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = _bridge_mat
	body.add_child(mi)
	_hole_root.add_child(body)
	return body


func _add_wall(pos: Vector3, sz: Vector3, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.72
	phys.friction = 0.22
	body.physics_material_override = phys

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = _wood_mat
	body.add_child(mi)

	# Decorative rounded wooden cap posts at each end of the rail for handcrafted diorama polish
	var long_x := sz.x >= sz.z
	var half_len := (sz.x if long_x else sz.z) * 0.5
	for side: float in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.21
		cm.bottom_radius = 0.23
		cm.height = sz.y + 0.14
		cm.radial_segments = 12
		post.mesh = cm
		post.material_override = _wood_mat
		post.position = Vector3(side * half_len, 0.05, 0.0) if long_x else Vector3(0.0, 0.05, side * half_len)
		body.add_child(post)

	_hole_root.add_child(body)
	return body


func _add_bumper_rail(pos: Vector3, sz: Vector3, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	var phys := PhysicsMaterial.new()
	phys.bounce = 0.78
	phys.friction = 0.15
	body.physics_material_override = phys

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = _bumper_wood_mat
	body.add_child(mi)
	_bumper_rails_root.add_child(body)
	return body


func _add_island_skirt(pos: Vector3, scl: Vector3) -> void:
	var sk := _load_model("island_skirt")
	sk.position = pos
	sk.scale = scl
	_hole_root.add_child(sk)


func _add_prop(model_name: String, pos: Vector3, scl: Vector3 = Vector3.ONE, rot_y: float = 0.0) -> Node3D:
	var inst := _load_model(model_name)
	inst.position = pos
	inst.scale = scl
	inst.rotation.y = rot_y
	_hole_root.add_child(inst)
	return inst


func _add_mushroom(pos: Vector3, scl: float = 1.0) -> void:
	var root := Node3D.new()
	root.position = pos
	_hole_root.add_child(root)

	var vis := _load_model("bumper_mushroom")
	vis.scale = Vector3.ONE * scl
	root.add_child(vis)

	var body := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.48 * scl
	cyl.height = 1.0 * scl
	c.shape = cyl
	c.position = Vector3(0, 0.5 * scl, 0)
	body.add_child(c)
	root.add_child(body)

	var area := Area3D.new()
	var ac := CollisionShape3D.new()
	var acy := CylinderShape3D.new()
	acy.radius = 0.72 * scl
	acy.height = 1.1 * scl
	ac.shape = acy
	ac.position = Vector3(0, 0.55 * scl, 0)
	area.add_child(ac)
	root.add_child(area)

	area.body_entered.connect(func(b: Node3D) -> void:
		if b is GolfBall:
			b.apply_bouncy_bump(root.global_position, 9.6)
			var tw := create_tween()
			tw.tween_property(vis, "scale", Vector3(scl * 1.28, scl * 0.72, scl * 1.28), 0.08).set_trans(Tween.TRANS_BACK)
			tw.tween_property(vis, "scale", Vector3.ONE * scl, 0.24).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	)


func _add_bowling_pin(pos: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.position = pos
	rb.mass = 0.28
	rb.contact_monitor = true
	rb.max_contacts_reported = 2
	rb.linear_damp = 0.25
	rb.angular_damp = 0.35

	var vis := _load_model("bowling_pin")
	rb.add_child(vis)

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.16
	cyl.height = 0.90
	col.shape = cyl
	col.position = Vector3(0, 0.45, 0)
	rb.add_child(col)

	rb.body_entered.connect(func(other: Node) -> void:
		if (other is GolfBall or other is RigidBody3D) and _pin_sound_cooldown <= 0.0:
			_pin_sound_cooldown = 0.08
			if _sound:
				_sound.play("pin_hit", -4.0, 0.14)
	)
	_hole_root.add_child(rb)


func _add_star(pos: Vector3, idx: int) -> void:
	var area := Area3D.new()
	area.position = pos
	area.set_meta("base_y", pos.y)
	area.set_meta("phase", idx * 1.4)
	area.set_meta("collected", false)

	var vis := _load_model("star_coin")
	vis.scale = Vector3.ONE * 1.15
	area.add_child(vis)

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.68
	col.shape = sp
	area.add_child(col)

	area.body_entered.connect(func(b: Node3D) -> void:
		if b is GolfBall and not area.get_meta("collected"):
			area.set_meta("collected", true)
			b.spawn_burst(area.global_position, Color("#FFD43B"))
			if _sound:
				_sound.play("star", -2.0, 0.05)
			star_collected.emit(idx)
			var tw := create_tween()
			tw.tween_property(area, "scale", Vector3.ONE * 1.6, 0.14).set_trans(Tween.TRANS_BACK)
			tw.parallel().tween_property(area, "position:y", area.position.y + 1.0, 0.22)
			tw.tween_callback(area.queue_free)
	)
	_hole_root.add_child(area)
	_spinning_stars.append(area)


func _add_boost_pad(pos: Vector3, sz: Vector3, launch_vel: Vector3) -> void:
	var area := Area3D.new()
	area.position = pos
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = _boost_mat
	area.add_child(mi)

	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz + Vector3(0.0, 0.55, 0.0)
	col.shape = sh
	col.position = Vector3(0, 0.25, 0)
	area.add_child(col)

	area.body_entered.connect(func(b: Node3D) -> void:
		if b is GolfBall:
			b.apply_boost(launch_vel)
	)
	_hole_root.add_child(area)


func _place_cup_and_flag(pos: Vector3) -> void:
	var flag := _load_model("flag_pole")
	flag.position = pos + Vector3(0, 0.01, 0)
	_hole_root.add_child(flag)

	# Glowing soft target ring around the cup so a 4-year-old spots the goal instantly
	_cup_beacon_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.52
	tm.outer_radius = 0.64
	tm.rings = 24
	tm.ring_segments = 12
	_cup_beacon_ring.mesh = tm
	_cup_beacon_ring.position = pos + Vector3(0, 0.03, 0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("#FFE066")
	rmat.emission_enabled = true
	rmat.emission = Color("#FFD43B")
	rmat.emission_energy_multiplier = 1.6
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cup_beacon_ring.material_override = rmat
	_hole_root.add_child(_cup_beacon_ring)

	# Joyful multi-colored confetti fountain!
	_cup_confetti = CPUParticles3D.new()
	_cup_confetti.position = pos + Vector3(0, 0.35, 0)
	_cup_confetti.one_shot = true
	_cup_confetti.explosiveness = 0.90
	_cup_confetti.amount = 64
	_cup_confetti.lifetime = 1.65
	_cup_confetti.emitting = false
	var cm := BoxMesh.new()
	cm.size = Vector3(0.14, 0.14, 0.04)
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.material = cmat
	_cup_confetti.mesh = cm
	_cup_confetti.direction = Vector3(0, 1, 0)
	_cup_confetti.spread = 58.0
	_cup_confetti.initial_velocity_min = 4.5
	_cup_confetti.initial_velocity_max = 9.0
	_cup_confetti.angular_velocity_min = -360.0
	_cup_confetti.angular_velocity_max = 360.0
	_cup_confetti.gravity = Vector3(0, -8.5, 0)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color("#FF4F5E"), Color("#FFD43B"), Color("#49D46E"), Color("#38BDF8"), Color("#C084FC")
	])
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	_cup_confetti.color_initial_ramp = grad
	_hole_root.add_child(_cup_confetti)


func _process(delta: float) -> void:
	_time += delta
	_pin_sound_cooldown = maxf(0.0, _pin_sound_cooldown - delta)

	# Drift fluffy clouds
	for c in _clouds:
		var node: Node3D = c["node"]
		var base: Vector3 = c["base_pos"]
		var ph: float = c["phase"]
		node.position.x = base.x + sin(_time * 0.08 * c["speed"] + ph) * 6.0
		node.position.y = base.y + sin(_time * 0.45 + ph) * 0.45

	# Bob & sail miniature toy boats
	for b in _boats:
		var node: Node3D = b["node"]
		var ctr: Vector3 = b["center"]
		var rad: float = b["radius"]
		var ang: float = _time * b["speed"] + b["phase"]
		node.position = Vector3(ctr.x + cos(ang) * rad, ctr.y + sin(_time * 2.1 + b["phase"]) * 0.14, ctr.z + sin(ang) * rad)
		var tang := Vector2(-sin(ang), cos(ang)) * signf(b["speed"])
		node.rotation.y = atan2(tang.x, tang.y)
		node.rotation.z = sin(_time * 1.9 + b["phase"]) * 0.07

	# Spin & bob golden collectible stars
	for s in _spinning_stars:
		if is_instance_valid(s):
			s.rotation.y += delta * 2.2
			var ph: float = s.get_meta("phase")
			s.position.y = s.get_meta("base_y") + sin(_time * 3.0 + ph) * 0.14

	# Spin Dutch windmill sails smoothly
	if is_instance_valid(_windmill_blades):
		_windmill_blades.rotation.z += delta * 1.15

	# Sweep Lighthouse golden beacon
	if is_instance_valid(_lighthouse_beam):
		_lighthouse_beam.rotation.y += delta * 0.9

	# Gently pulse cup target ring
	if is_instance_valid(_cup_beacon_ring):
		var sc := 1.0 + sin(_time * 3.4) * 0.08
		_cup_beacon_ring.scale = Vector3(sc, 1.0, sc)
