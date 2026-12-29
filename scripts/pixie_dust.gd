extends Area3D
## Toplanabilir ışık tozu topu. Görselini ve çarpışma şeklini kendisi kurar;
## sahnede bir Area3D'ye bu scripti takmak yeterli.

@export var value := 10
## Toplandıktan kaç saniye sonra yeniden belirir (0 = belirmez).
@export var respawn_time := 30.0
@export var bob_height := 0.25
@export var color := Color(1.0, 0.85, 0.45)
## Peri bu mesafeye girince toz ona doğru süzülür.
@export var magnet_radius := 4.5
@export var magnet_acceleration := 30.0
## Toplanınca ayrıca artırılacak görev sayacı (ör. gökkuşağı tozu için "rainbow_dust").
@export var stat := ""

var _active := true
var _time := 0.0
var _home := Vector3.ZERO
var _pull_speed := 0.0
var _player: Node3D
var _visual: Node3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2  # player
	monitorable = false
	_time = randf() * TAU
	_home = position
	_build()
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if not _active:
		return
	_time += delta
	_visual.scale = Vector3.ONE * (1.0 + sin(_time * 4.0) * 0.08)

	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
	var target := _player.global_position if _player else Vector3.INF
	if _pull_speed > 0.0 or global_position.distance_to(target) < magnet_radius * GameManager.magnet_bonus():
		# Mıknatıs: bir kez yakalandı mı periye ulaşana kadar hızlanarak gelir.
		_pull_speed += magnet_acceleration * delta
		global_position = global_position.move_toward(target, _pull_speed * delta)
	else:
		position.y = _home.y + sin(_time * 2.0) * bob_height


func _on_body_entered(body: Node3D) -> void:
	if not _active or not body.is_in_group("player"):
		return
	_active = false
	# Gece tozları iki kat değerli.
	GameManager.gain_xp("dust")
	if GameManager.is_night():
		GameManager.collect_dust(value * 2)
		GameManager.record("night_dust")
		GameManager.gain_xp("night_dust")
	else:
		GameManager.collect_dust(value)
	if stat != "":
		GameManager.record(stat)
		GameManager.gain_xp(stat)
	set_deferred("monitoring", false)

	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3.ONE * 1.8, 0.12)
	tween.tween_property(_visual, "scale", Vector3.ZERO, 0.18)
	tween.tween_callback(_visual.hide)

	if respawn_time > 0.0:
		get_tree().create_timer(respawn_time).timeout.connect(_respawn)


func _respawn() -> void:
	position = _home
	_pull_speed = 0.0
	_visual.scale = Vector3.ZERO
	_visual.show()
	monitoring = true
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3.ONE, 0.4) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): _active = true)


func _build() -> void:
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.9
	shape.shape = sphere
	add_child(shape)

	_visual = Node3D.new()
	add_child(_visual)

	# Parlak çekirdek (HDR renk -> glow).
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(color.r * 2.5, color.g * 2.5, color.b * 2.5)
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.18
	core_mesh.height = 0.36
	core_mesh.material = core_mat
	var core := MeshInstance3D.new()
	core.mesh = core_mesh
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(core)

	# Yumuşak hale.
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.albedo_color = Color(color.r, color.g, color.b, 0.25)
	var halo_mesh := SphereMesh.new()
	halo_mesh.radius = 0.38
	halo_mesh.height = 0.76
	halo_mesh.material = halo_mat
	var halo := MeshInstance3D.new()
	halo.mesh = halo_mesh
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(halo)

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.5
	light.omni_range = 2.0
	_visual.add_child(light)

	# Etrafında yükselen küçük pırıltılar.
	var sparkle_mat := StandardMaterial3D.new()
	sparkle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sparkle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sparkle_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sparkle_mat.vertex_color_use_as_albedo = true
	sparkle_mat.albedo_color = Color(2.0, 1.8, 1.2)
	var sparkle_mesh := SphereMesh.new()
	sparkle_mesh.radius = 0.03
	sparkle_mesh.height = 0.06
	sparkle_mesh.radial_segments = 6
	sparkle_mesh.rings = 3
	sparkle_mesh.material = sparkle_mat
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))

	var sparkles := CPUParticles3D.new()
	sparkles.amount = 14
	sparkles.lifetime = 1.6
	sparkles.mesh = sparkle_mesh
	sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkles.emission_sphere_radius = 0.5
	sparkles.direction = Vector3.UP
	sparkles.spread = 30.0
	sparkles.initial_velocity_min = 0.1
	sparkles.initial_velocity_max = 0.4
	sparkles.gravity = Vector3(0, 0.2, 0)
	sparkles.scale_amount_min = 0.5
	sparkles.scale_amount_max = 1.0
	sparkles.color_ramp = fade
	_visual.add_child(sparkles)
