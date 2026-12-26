class_name ImperialAmbientVFX
extends Control

## Living Imperial Jade & Lacquer atmospheric VFX layer for Menus, Gameplay & Splash.
## Uses GL-Compatibility-safe CPUParticles2D + CanvasItem shaders (zero GPU compute requirements),
## procedural anti-aliased bokeh & 4-point star textures (100% copyright-free),
## and respects the SaveManager reduced_motion accessibility toggle.

@export_enum("courtyard", "table", "splash") var atmosphere_mode: String = "courtyard"

const SHADER_LANTERN_GLOW = "res://assets/shaders/lantern_glow.gdshader"

static var _bokeh_tex: ImageTexture = null
static var _star_tex: ImageTexture = null

var _lantern_left: ColorRect = null
var _lantern_right: ColorRect = null
var _center_halo: ColorRect = null
var _motes_emitter: CPUParticles2D = null
var _sparkles_emitter: CPUParticles2D = null
var _shader_mats: Array[ShaderMaterial] = []

static func get_bokeh_texture() -> ImageTexture:
	if _bokeh_tex != null:
		return _bokeh_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 1.9)
			var core := pow(clampf(1.0 - d * 1.4, 0.0, 1.0), 2.4)
			img.set_pixel(x, y, Color(1.0, 0.97 + 0.03 * core, 0.85 + 0.15 * core, a))
	_bokeh_tex = ImageTexture.create_from_image(img)
	return _bokeh_tex

static func get_star_texture() -> ImageTexture:
	if _star_tex != null:
		return _star_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := absf(float(x) - half) / half
			var dy := absf(float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			# Crisp 4-point star flare + soft glowing center
			var spike_x := clampf(1.0 - dx, 0.0, 1.0) * pow(clampf(1.0 - dy * 4.5, 0.0, 1.0), 1.8)
			var spike_y := clampf(1.0 - dy, 0.0, 1.0) * pow(clampf(1.0 - dx * 4.5, 0.0, 1.0), 1.8)
			var core := pow(clampf(1.0 - d * 1.35, 0.0, 1.0), 2.2)
			var a := clampf(maxf(maxf(spike_x, spike_y), core), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.96, 0.80, a))
	_star_tex = ImageTexture.create_from_image(img)
	return _star_tex

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	_build_layers()
	_sync_layout()
	_apply_motion_setting()

	var sm := _get_save_manager()
	if sm and sm.has_signal("settings_changed") and not sm.settings_changed.is_connected(_apply_motion_setting):
		sm.settings_changed.connect(_apply_motion_setting)

func _exit_tree() -> void:
	var sm := _get_save_manager()
	if sm and sm.has_signal("settings_changed") and sm.settings_changed.is_connected(_apply_motion_setting):
		sm.settings_changed.disconnect(_apply_motion_setting)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_sync_layout()

func _get_save_manager() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root and tree.root.has_node("SaveManager"):
		return tree.root.get_node("SaveManager")
	return null

func _make_glow_rect(col: Color, speed: float, phase: float, softness: float) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(1, 1, 1, 1)
	var sh := load(SHADER_LANTERN_GLOW) as Shader
	if sh:
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("glow_color", col)
		mat.set_shader_parameter("pulse_speed", speed)
		mat.set_shader_parameter("pulse_amount", 0.16)
		mat.set_shader_parameter("phase_offset", phase)
		mat.set_shader_parameter("softness", softness)
		rect.material = mat
		_shader_mats.append(mat)
	else:
		rect.color = Color(col.r, col.g, col.b, col.a * 0.25)
	return rect

func _build_layers() -> void:
	_shader_mats.clear()

	if atmosphere_mode == "courtyard":
		# Warm pulsing amber lantern halos aligned with the hanging courtyard silk lanterns
		_lantern_left = _make_glow_rect(Color(1.0, 0.68, 0.22, 0.44), 1.45, 0.0, 2.2)
		add_child(_lantern_left)

		_lantern_right = _make_glow_rect(Color(1.0, 0.68, 0.22, 0.44), 1.32, 2.1, 2.2)
		add_child(_lantern_right)

		# Radiant soft champagne sunrise aura behind the ZEN MAHJONG phoenix crest
		_center_halo = _make_glow_rect(Color(1.0, 0.90, 0.56, 0.30), 0.85, 1.0, 2.6)
		add_child(_center_halo)
	elif atmosphere_mode == "splash":
		_center_halo = _make_glow_rect(Color(0.98, 0.82, 0.40, 0.36), 1.0, 0.0, 2.3)
		add_child(_center_halo)

	# Layer 1: Rising Warm Golden Incense Motes / Fireflies
	_motes_emitter = CPUParticles2D.new()
	_motes_emitter.name = "GoldenMotes"
	_motes_emitter.texture = get_bokeh_texture()
	_motes_emitter.amount = 28 if atmosphere_mode == "courtyard" else (14 if atmosphere_mode == "table" else 22)
	_motes_emitter.lifetime = 6.2 if atmosphere_mode == "courtyard" else 7.5
	_motes_emitter.preprocess = 2.0
	_motes_emitter.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes_emitter.direction = Vector2(0.0, -1.0)
	_motes_emitter.spread = 32.0
	_motes_emitter.gravity = Vector2(0.0, -4.0)
	_motes_emitter.initial_velocity_min = 10.0
	_motes_emitter.initial_velocity_max = 26.0
	_motes_emitter.tangential_accel_min = -6.0
	_motes_emitter.tangential_accel_max = 6.0
	_motes_emitter.scale_amount_min = 0.22
	_motes_emitter.scale_amount_max = 0.62 if atmosphere_mode == "courtyard" else 0.42
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	var peak_alpha := 0.72 if atmosphere_mode == "courtyard" else 0.34
	grad.colors = PackedColorArray([
		Color(1.0, 0.82, 0.36, 0.0),
		Color(1.0, 0.88, 0.48, peak_alpha),
		Color(0.98, 0.78, 0.34, peak_alpha * 0.75),
		Color(1.0, 0.90, 0.55, 0.0)
	])
	_motes_emitter.color_ramp = grad
	add_child(_motes_emitter)

	# Layer 2: Twinkling Imperial Gold Star Glints (Courtyard & Splash)
	if atmosphere_mode != "table":
		_sparkles_emitter = CPUParticles2D.new()
		_sparkles_emitter.name = "ImperialSparkles"
		_sparkles_emitter.texture = get_star_texture()
		_sparkles_emitter.amount = 16 if atmosphere_mode == "courtyard" else 12
		_sparkles_emitter.lifetime = 3.2
		_sparkles_emitter.preprocess = 1.2
		_sparkles_emitter.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_sparkles_emitter.direction = Vector2(0.0, -1.0)
		_sparkles_emitter.spread = 180.0
		_sparkles_emitter.gravity = Vector2(0.0, -2.0)
		_sparkles_emitter.initial_velocity_min = 2.0
		_sparkles_emitter.initial_velocity_max = 9.0
		_sparkles_emitter.angular_velocity_min = -35.0
		_sparkles_emitter.angular_velocity_max = 35.0
		_sparkles_emitter.scale_amount_min = 0.28
		_sparkles_emitter.scale_amount_max = 0.68
		var s_grad := Gradient.new()
		s_grad.offsets = PackedFloat32Array([0.0, 0.35, 0.65, 1.0])
		s_grad.colors = PackedColorArray([
			Color(1.0, 0.94, 0.68, 0.0),
			Color(1.0, 0.92, 0.56, 0.85),
			Color(0.62, 0.96, 0.76, 0.65),
			Color(1.0, 0.96, 0.80, 0.0)
		])
		_sparkles_emitter.color_ramp = s_grad
		add_child(_sparkles_emitter)

func _sync_layout() -> void:
	var sz := size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = Vector2(1280.0, 720.0)

	if _lantern_left:
		var lr := minf(sz.x, sz.y) * 0.44
		_lantern_left.size = Vector2(lr, lr)
		_lantern_left.position = Vector2(sz.x * 0.223 - lr * 0.5, sz.y * 0.25 - lr * 0.5)
	if _lantern_right:
		var rr := minf(sz.x, sz.y) * 0.44
		_lantern_right.size = Vector2(rr, rr)
		_lantern_right.position = Vector2(sz.x * 0.777 - rr * 0.5, sz.y * 0.25 - rr * 0.5)
	if _center_halo:
		var cr := minf(sz.x, sz.y) * 0.72
		_center_halo.size = Vector2(cr, cr * 0.82)
		var cy := 0.34 if atmosphere_mode == "courtyard" else 0.46
		_center_halo.position = Vector2(sz.x * 0.5 - cr * 0.5, sz.y * cy - cr * 0.41)

	if _motes_emitter:
		_motes_emitter.position = Vector2(sz.x * 0.5, sz.y * 0.58)
		_motes_emitter.emission_rect_extents = Vector2(sz.x * 0.46, sz.y * 0.42)
	if _sparkles_emitter:
		_sparkles_emitter.position = Vector2(sz.x * 0.5, sz.y * 0.36)
		_sparkles_emitter.emission_rect_extents = Vector2(sz.x * 0.34, sz.y * 0.24)

func _apply_motion_setting() -> void:
	var sm := _get_save_manager()
	var reduced := bool(sm.get_setting("reduced_motion", false)) if sm else false
	for mat in _shader_mats:
		if is_instance_valid(mat):
			mat.set_shader_parameter("reduced_motion", 1.0 if reduced else 0.0)
	if _motes_emitter:
		_motes_emitter.emitting = not reduced
		_motes_emitter.visible = not reduced
	if _sparkles_emitter:
		_sparkles_emitter.emitting = not reduced
		_sparkles_emitter.visible = not reduced
