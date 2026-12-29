extends CharacterBody3D
## Oyuncunun kontrol ettiği peri: WASD hareket, fare ile kamera,
## Space/Ctrl ile yüksel/alçal. Yerçekimi yok, peri havada süzülür.

@export var move_speed := 7.0
@export var vertical_speed := 5.0
@export var acceleration := 6.0
@export var turn_speed := 10.0
@export var max_height := 40.0
## Haritanın yarıçapı; peri bunun dışına uçamaz.
@export var map_radius := 94.0
## Bu kadar saniye hareketsiz kalınca peri yüzünü kameraya döner.
@export var idle_face_delay := 1.2
@export_group("Camera")
@export var mouse_sensitivity := 0.003
@export var min_pitch_deg := -70.0
@export var max_pitch_deg := 20.0
@export var camera_follow_speed := 10.0
@export var camera_height := 0.7

@onready var visual: FairyModel = $Visual
@onready var trail: GPUParticles3D = $DustTrail
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D

var _idle_time := 0.0


func _ready() -> void:
	add_to_group("player")
	# Pivot kendi başına dünyada durur ve periyi yumuşakça takip eder.
	camera_pivot.top_level = true
	camera_pivot.global_position = global_position + Vector3.UP * camera_height
	spring_arm.add_excluded_object(get_rid())
	spring_arm.rotation.x = deg_to_rad(-12.0)
	# Oyun açılırken peri kameraya dönük başlar: ilk karşılaşma yüz yüze.
	visual.rotation.y = PI
	_idle_time = idle_face_delay
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Quests.quest_completed.connect(func(_quest): celebrate())
	GameManager.talent_chosen.connect(_on_talent_chosen)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)
		spring_arm.rotation.x = clampf(
			spring_arm.rotation.x - event.relative.y * mouse_sensitivity,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)
	elif event.is_action_pressed("ui_cancel") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not GameManager.ui_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	var input_dir := Vector2.ZERO
	var vertical := 0.0
	if not GameManager.ui_open:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		vertical = Input.get_axis("fly_down", "fly_up")

	# Hareket kameranın baktığı yöne göre (sadece yatay düzlemde).
	var yaw_basis := Basis(Vector3.UP, camera_pivot.rotation.y)
	var direction := yaw_basis * Vector3(input_dir.x, 0.0, input_dir.y)

	var target := direction * move_speed * GameManager.speed_bonus()
	target.y = vertical * vertical_speed
	velocity = velocity.lerp(target, 1.0 - exp(-acceleration * delta))
	move_and_slide()

	# Haritanın kenarı: yumuşakça içeri geri it.
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > map_radius:
		flat = flat.limit_length(map_radius)
		global_position.x = flat.x
		global_position.z = flat.y

	if global_position.y > max_height:
		global_position.y = max_height
		velocity.y = minf(velocity.y, 0.0)

	if direction.length() > 0.1:
		_idle_time = 0.0
		var target_yaw := atan2(-direction.x, -direction.z)
		visual.rotation.y = lerp_angle(visual.rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))
	else:
		_idle_time += delta
		if _idle_time > idle_face_delay:
			var face_camera_yaw := camera_pivot.rotation.y + PI
			visual.rotation.y = lerp_angle(visual.rotation.y, face_camera_yaw, 1.0 - exp(-2.5 * delta))

	# Hızlandıkça iz yoğunlaşır; dururken hafif bir parıltı kalır.
	trail.amount_ratio = clampf(velocity.length() / (move_speed * GameManager.speed_bonus()), 0.05, 1.0)


func _process(delta: float) -> void:
	var target := global_position + Vector3.UP * camera_height
	camera_pivot.global_position = camera_pivot.global_position.lerp(
		target, 1.0 - exp(-camera_follow_speed * delta)
	)

	visual.speed_factor = clampf(velocity.length() / (move_speed * GameManager.speed_bonus()), 0.0, 1.0)


## Görev tamamlanınca: el salla ve etrafa bir pırıltı patlaması saç.
func celebrate() -> void:
	visual.wave()
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.9
	burst.amount = 60
	burst.lifetime = 1.4
	burst.direction = Vector3.UP
	burst.spread = 180.0
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 4.0
	burst.gravity = Vector3(0, -2.0, 0)
	burst.damping_min = 1.5
	burst.damping_max = 2.5
	burst.mesh = trail.draw_pass_1
	var colors := Gradient.new()
	colors.set_color(0, Color(1.0, 0.85, 1.0))
	colors.set_color(1, Color(1.0, 0.95, 0.6, 0.0))
	burst.color_ramp = colors
	add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)

# Kanatlar oyuncunun seçimi; yetenek ise ardındaki ışık tozu izinin rengini belirler.
func _on_talent_chosen(id: String) -> void:
	var color: Color = GameManager.TALENTS[id]["color"]
	var sparkle: StandardMaterial3D = trail.draw_pass_1.material
	sparkle.albedo_color = color.lerp(Color.WHITE, 0.35) * 1.3
	celebrate()