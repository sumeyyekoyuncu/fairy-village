extends Node3D
## Gün döngüsü: gökyüzü, güneş/ay, sis ve ortam ışığı saate göre değişir.
## Gece yıldızlar ve ateş böcekleri çıkar, "night_lights" grubundaki ışıklar parlar.
## Yağmur (GameManager.rain_amount) renkleri griye çeker ve sisi artırır.

## Gerçek dakika cinsinden bir tam gün (24 oyun saati).
@export var day_length_minutes := 8.0
@export var start_hour := 9.0
## F3 basılıyken zaman bu kadar hızlı akar.
@export var debug_speed := 40.0

## Saat anahtarları; aradaki saatler yumuşakça karıştırılır.
const KEYS := [
	{"h": 0.0, "top": Color(0.16, 0.15, 0.38), "horizon": Color(0.38, 0.3, 0.56), "light": Color(0.72, 0.72, 1.0), "energy": 0.35, "ambient": 0.45, "fog": Color(0.32, 0.28, 0.5)},
	{"h": 4.5, "top": Color(0.18, 0.17, 0.4), "horizon": Color(0.42, 0.33, 0.58), "light": Color(0.72, 0.72, 1.0), "energy": 0.35, "ambient": 0.45, "fog": Color(0.34, 0.3, 0.52)},
	{"h": 6.5, "top": Color(0.6, 0.6, 0.92), "horizon": Color(1.0, 0.72, 0.68), "light": Color(1.0, 0.78, 0.62), "energy": 0.6, "ambient": 0.48, "fog": Color(1.0, 0.8, 0.82)},
	{"h": 9.0, "top": Color(0.72, 0.7, 1.0), "horizon": Color(1.0, 0.8, 0.88), "light": Color(1.0, 0.9, 0.82), "energy": 0.85, "ambient": 0.55, "fog": Color(1.0, 0.86, 0.93)},
	{"h": 16.0, "top": Color(0.72, 0.7, 1.0), "horizon": Color(1.0, 0.8, 0.88), "light": Color(1.0, 0.9, 0.82), "energy": 0.85, "ambient": 0.55, "fog": Color(1.0, 0.86, 0.93)},
	{"h": 18.5, "top": Color(0.66, 0.56, 0.95), "horizon": Color(1.0, 0.64, 0.55), "light": Color(1.0, 0.7, 0.45), "energy": 0.7, "ambient": 0.48, "fog": Color(1.0, 0.75, 0.72)},
	{"h": 20.0, "top": Color(0.32, 0.26, 0.58), "horizon": Color(0.85, 0.5, 0.62), "light": Color(0.9, 0.62, 0.82), "energy": 0.4, "ambient": 0.42, "fog": Color(0.6, 0.45, 0.62)},
	{"h": 21.5, "top": Color(0.16, 0.15, 0.38), "horizon": Color(0.38, 0.3, 0.56), "light": Color(0.72, 0.72, 1.0), "energy": 0.35, "ambient": 0.45, "fog": Color(0.32, 0.28, 0.5)},
	{"h": 24.0, "top": Color(0.16, 0.15, 0.38), "horizon": Color(0.38, 0.3, 0.56), "light": Color(0.72, 0.72, 1.0), "energy": 0.35, "ambient": 0.45, "fog": Color(0.32, 0.28, 0.5)},
]
const RAIN_TINT := Color(0.62, 0.62, 0.72)
const BASE_FOG_DENSITY := 0.0025

@onready var _env: Environment = $WorldEnvironment.environment
@onready var _sky: ProceduralSkyMaterial = _env.sky.sky_material
@onready var _sun: DirectionalLight3D = $Sun
@onready var _motes: GPUParticles3D = $FloatingMotes

var _star_mat: StandardMaterial3D
var _fireflies: CPUParticles3D
var _was_night := false


func _ready() -> void:
	GameManager.hour = start_hour
	_build_stars()
	_build_fireflies()
	_apply()


func _process(delta: float) -> void:
	var speed := 24.0 / (day_length_minutes * 60.0)
	if Input.is_action_pressed("debug_time"):
		speed *= debug_speed
	var previous := GameManager.hour
	GameManager.hour = fposmod(GameManager.hour + delta * speed, 24.0)
	if previous < 6.0 and GameManager.hour >= 6.0:
		GameManager.day += 1
		GameManager.day_started.emit(GameManager.day)
		GameManager.notify("Günaydın! %d. gün başladı." % GameManager.day)
	_apply()


func _apply() -> void:
	var hour := GameManager.hour
	var key := _sample(hour)
	var rain := GameManager.rain_amount

	GameManager.night_amount = _night_amount(hour)
	var night := GameManager.night_amount
	if night > 0.5 and not _was_night:
		GameManager.night_started.emit()
		GameManager.notify("Gece oluyor... Işık tozları artık iki kat değerli!")
	_was_night = night > 0.5

	var top: Color = key["top"].lerp(RAIN_TINT * 0.8, rain * 0.5)
	var horizon: Color = key["horizon"].lerp(RAIN_TINT, rain * 0.5)
	_sky.sky_top_color = top
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = Color(0.55, 0.7, 0.55) * lerpf(1.0, 0.45, night)
	_env.ambient_light_energy = key["ambient"]
	_env.fog_light_color = key["fog"].lerp(RAIN_TINT, rain * 0.6)
	_env.fog_density = BASE_FOG_DENSITY + 0.006 * rain

	# Gündüz güneş, gece ay aynı ışıkla gökyüzünde yay çizer.
	var is_day := hour >= 6.0 and hour < 18.0
	var progress := (hour - 6.0) / 12.0 if is_day else fposmod(hour - 18.0, 24.0) / 12.0
	var elevation := sin(progress * PI)
	_sun.rotation = Vector3(-(0.12 + elevation * 0.95), lerpf(1.6, -1.6, progress), 0.0)
	_sun.light_color = key["light"]
	# Ufka yakınken zayıflar; güneşten aya geçişte gölgeler sıçramasın.
	var horizon_fade := lerpf(0.3, 1.0, smoothstep(0.0, 0.25, elevation))
	_sun.light_energy = key["energy"] * horizon_fade * (1.0 - 0.45 * rain)

	_star_mat.albedo_color.a = night * (1.0 - rain)
	_fireflies.emitting = night > 0.3 and rain < 0.5
	# Mutlu köyde ışıklar daha parlak, havada daha çok ışık zerresi uçuşur.
	var joy := GameManager.happiness
	var glow := lerpf(0.4, 1.7, night) * lerpf(0.85, 1.35, joy)
	for light: Light3D in get_tree().get_nodes_in_group("night_lights"):
		if not light.has_meta("base_energy"):
			light.set_meta("base_energy", light.light_energy)
		light.light_energy = light.get_meta("base_energy") * glow
	_motes.amount_ratio = lerpf(0.35, 1.0, joy)


func _sample(hour: float) -> Dictionary:
	for i in KEYS.size() - 1:
		var a: Dictionary = KEYS[i]
		var b: Dictionary = KEYS[i + 1]
		if hour >= a["h"] and hour <= b["h"]:
			var t := smoothstep(0.0, 1.0, (hour - a["h"]) / (b["h"] - a["h"]))
			var result := {}
			for field in a:
				result[field] = lerp(a[field], b[field], t)
			return result
	return KEYS[0]


## Akşam 19.0-21.5 arası kararır, sabah 4.5-6.5 arası aydınlanır.
func _night_amount(hour: float) -> float:
	if hour >= 21.5 or hour < 4.5:
		return 1.0
	if hour >= 19.0:
		return smoothstep(19.0, 21.5, hour)
	if hour < 6.5:
		return 1.0 - smoothstep(4.5, 6.5, hour)
	return 0.0


func _build_stars() -> void:
	_star_mat = StandardMaterial3D.new()
	_star_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_star_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_star_mat.disable_fog = true
	_star_mat.albedo_color = Color(1.6, 1.5, 1.8, 0.0)
	var star := SphereMesh.new()
	star.radius = 0.35
	star.height = 0.7
	star.radial_segments = 6
	star.rings = 3
	star.material = _star_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = star
	mm.instance_count = 450
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in mm.instance_count:
		# Gökyüzü kubbesinin üst kısmına rastgele dağıt; bazıları daha iri.
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.12, 1.0), rng.randf_range(-1, 1)).normalized()
		var size := rng.randf_range(0.5, 1.6)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), dir * 170.0))
	var stars := MultiMeshInstance3D.new()
	stars.multimesh = mm
	stars.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stars)


func _build_fireflies() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.8, 2.0, 0.9)
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = mat
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])

	_fireflies = CPUParticles3D.new()
	_fireflies.amount = 160
	_fireflies.lifetime = 6.0
	_fireflies.preprocess = 6.0
	_fireflies.mesh = mesh
	_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies.emission_box_extents = Vector3(35, 1.2, 35)
	_fireflies.position = Vector3(0, 1.4, 0)
	_fireflies.direction = Vector3.UP
	_fireflies.spread = 180.0
	_fireflies.initial_velocity_min = 0.1
	_fireflies.initial_velocity_max = 0.4
	_fireflies.gravity = Vector3.ZERO
	_fireflies.color_ramp = fade
	_fireflies.emitting = false
	add_child(_fireflies)
