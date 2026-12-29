extends Node3D
## Hava durumu: ara sıra hafif yağmur yağar. Yağmur gündüz dinerse gökyüzünde
## pastel bir gökkuşağı belirir ve köyün çevresine gökkuşağı tozları düşer;
## gökkuşağı solunca toplanmayan tozlar da kaybolur.

const PIXIE_DUST := preload("res://scripts/pixie_dust.gd")
const RAINBOW_COLORS := [
	Color(1.0, 0.55, 0.62), Color(1.0, 0.72, 0.48), Color(1.0, 0.93, 0.52),
	Color(0.62, 0.95, 0.62), Color(0.55, 0.78, 1.0), Color(0.68, 0.6, 1.0), Color(0.88, 0.62, 1.0),
]

## Açık havada bir sonraki hava değişimine kadar geçen süre (saniye).
@export var clear_duration := Vector2(90.0, 180.0)
@export var rain_chance := 0.45
@export var rain_duration := Vector2(40.0, 70.0)
@export var rainbow_duration := 45.0
@export var rainbow_dust_count := 5
@export var rainbow_dust_value := 15

var _timer := 0.0
var _rain: GPUParticles3D
var _rainbow: Node3D
var _rainbow_mat: StandardMaterial3D
var _rainbow_alpha := 0.0
var _rainbow_dust: Array[Node] = []
var _player: Node3D


func _ready() -> void:
	_timer = randf_range(clear_duration.x, clear_duration.y)
	_build_rain()
	_build_rainbow()


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	if _player:
		_rain.global_position = _player.global_position + Vector3(0, 12, 0)

	_timer -= delta
	if _timer <= 0.0:
		match GameManager.weather:
			"clear":
				if randf() < rain_chance:
					start_rain()
				else:
					_timer = randf_range(clear_duration.x, clear_duration.y)
			"rain":
				stop_rain()
			"rainbow":
				_end_rainbow()

	# Yağmur ve gökkuşağı yumuşakça gelip gider.
	var rain_target := 1.0 if GameManager.weather == "rain" else 0.0
	GameManager.rain_amount = move_toward(GameManager.rain_amount, rain_target, delta / 4.0)
	_rain.amount_ratio = GameManager.rain_amount
	_rain.emitting = GameManager.rain_amount > 0.01
	var rainbow_target := 0.45 if GameManager.weather == "rainbow" else 0.0
	_rainbow_alpha = move_toward(_rainbow_alpha, rainbow_target, delta / 5.0)
	_rainbow.visible = _rainbow_alpha > 0.001
	for band: MeshInstance3D in _rainbow.get_children():
		var mat: StandardMaterial3D = band.material_override
		mat.albedo_color.a = _rainbow_alpha


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_rain"):
		if GameManager.weather == "rain":
			stop_rain()
		else:
			start_rain()


func start_rain() -> void:
	if GameManager.weather == "rainbow":
		_end_rainbow()
	_set_weather("rain")
	_timer = randf_range(rain_duration.x, rain_duration.y)
	GameManager.notify("Hafif bir yağmur başladı... Çiçekler çok mutlu!")


func stop_rain() -> void:
	# Gökkuşağı yalnızca gündüz çıkar.
	if GameManager.night_amount < 0.3:
		_start_rainbow()
	else:
		_set_weather("clear")
		_timer = randf_range(clear_duration.x, clear_duration.y)


func _start_rainbow() -> void:
	_set_weather("rainbow")
	_timer = rainbow_duration
	GameManager.notify("Gökkuşağı çıktı! Gökkuşağı tozlarını yakala!")
	for i in rainbow_dust_count:
		var angle := randf() * TAU
		var dust := PIXIE_DUST.new()
		dust.value = rainbow_dust_value
		dust.respawn_time = 0.0
		dust.stat = "rainbow_dust"
		dust.color = RAINBOW_COLORS[i % RAINBOW_COLORS.size()]
		dust.position = Vector3(cos(angle), 0, sin(angle)) * randf_range(6.0, 22.0) + Vector3(0, randf_range(1.0, 2.2), 6.0)
		add_child(dust)
		_rainbow_dust.append(dust)


func _end_rainbow() -> void:
	for dust in _rainbow_dust:
		if is_instance_valid(dust):
			dust.queue_free()
	_rainbow_dust.clear()
	_set_weather("clear")
	_timer = randf_range(clear_duration.x, clear_duration.y)


func _set_weather(state: String) -> void:
	GameManager.weather = state
	GameManager.weather_changed.emit(state)


func _build_rain() -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(18, 0.5, 18)
	process.direction = Vector3(0.05, -1, 0)
	process.spread = 2.0
	process.initial_velocity_min = 14.0
	process.initial_velocity_max = 18.0
	process.gravity = Vector3.ZERO

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.9, 1.0, 0.35)
	var drop := BoxMesh.new()
	drop.size = Vector3(0.015, 0.45, 0.015)
	drop.material = mat

	_rain = GPUParticles3D.new()
	_rain.amount = 900
	_rain.lifetime = 1.0
	_rain.process_material = process
	_rain.draw_pass_1 = drop
	_rain.visibility_aabb = AABB(Vector3(-25, -20, -25), Vector3(50, 25, 50))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.emitting = false
	_rain.top_level = true
	add_child(_rain)


## Yedi ince halka; yarısı yerin altında kaldığı için gökyüzünde yay gibi görünür.
func _build_rainbow() -> void:
	_rainbow = Node3D.new()
	_rainbow.position = Vector3(-10, -12, -120)
	_rainbow.visible = false
	add_child(_rainbow)
	var radius := 70.0
	var width := 2.4
	for i in RAINBOW_COLORS.size():
		var band := TorusMesh.new()
		band.outer_radius = radius - i * width
		band.inner_radius = band.outer_radius - width * 1.2
		band.rings = 64
		band.ring_segments = 6
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_fog = true
		var c: Color = RAINBOW_COLORS[i]
		mat.albedo_color = Color(c.r, c.g, c.b, 0.0)
		var node := MeshInstance3D.new()
		node.mesh = band
		node.material_override = mat
		node.rotation.x = PI / 2
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rainbow.add_child(node)
