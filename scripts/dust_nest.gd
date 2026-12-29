extends Area3D
## Gizli ışık tozu yuvası: dallardan örülmüş küçük bir yuvada parlayan tozlar.
## Üstünden yükselen soluk pırıltılar uzaktan ipucu verir. Bir kez bulunur;
## bulunca bol toz ve "Gizli yuva 2/5" bildirimi gelir.

const TOTAL_NESTS := 5

@export var value := 40

var _found := false
var _visual: Node3D


func _ready() -> void:
	add_to_group("dust_nests")
	collision_layer = 0
	collision_mask = 2  # player
	monitorable = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.2
	shape.shape = sphere
	add_child(shape)
	_build()
	body_entered.connect(_on_body_entered)


func _process(_delta: float) -> void:
	if not _found:
		_visual.rotation.y += 0.01


func _on_body_entered(body: Node3D) -> void:
	if _found or not body.is_in_group("player"):
		return
	_found = true
	GameManager.add_dust(value)
	GameManager.record("nests_found")
	GameManager.gain_xp("rainbow_dust")
	var count := GameManager.get_stat("nests_found")
	GameManager.notify("Gizli bir ışık tozu yuvası buldun! (%d/%d)  +%d ışık tozu" % [count, TOTAL_NESTS, value])
	body.celebrate()
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3.ONE * 1.4, 0.2)
	tween.tween_property(_visual, "scale", Vector3.ZERO, 0.4)
	tween.tween_callback(queue_free)


func _build() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	var twig := MeshKit.toon(Color(0.6, 0.45, 0.35), 0.15)
	var twig_light := MeshKit.toon(Color(0.75, 0.6, 0.45), 0.15)
	var parts := [
		MeshKit.part(MeshKit.torus(0.35), twig, Vector3.ZERO, Vector3(1.1, 0.7, 1.1)),
		MeshKit.part(MeshKit.torus(0.3), twig_light, Vector3(0, 0.08, 0), Vector3(0.95, 0.5, 0.95), Vector3(0, 0.6, 0)),
		MeshKit.part(MeshKit.hemisphere(1), twig, Vector3(0, 0.02, 0), Vector3(0.9, 0.5, 0.9), Vector3(PI, 0, 0)),
	]
	var colors := [Color(2.2, 1.9, 1.0), Color(2.0, 1.4, 1.9), Color(1.4, 1.7, 2.2)]
	for i in 5:
		var angle := TAU * i / 5
		var pos := Vector3(cos(angle) * 0.2, 0.15 + (i % 2) * 0.1, sin(angle) * 0.2)
		parts.append(MeshKit.part(MeshKit.sphere(1), MeshKit.glow(colors[i % colors.size()]), pos, Vector3.ONE * 0.2))
	_visual.add_child(MeshKit.instance(parts, false))

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.85, 0.6)
	light.light_energy = 1.2
	light.omni_range = 3.5
	light.position = Vector3(0, 0.5, 0)
	_visual.add_child(light)

	# Uzaktan görülen ipucu: yukarı süzülen soluk pırıltı sütunu.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(2.0, 1.8, 1.2)
	var mote := SphereMesh.new()
	mote.radius = 0.06
	mote.height = 0.12
	mote.radial_segments = 6
	mote.rings = 3
	mote.material = mat
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0))
	var sparkles := CPUParticles3D.new()
	sparkles.amount = 24
	sparkles.lifetime = 3.0
	sparkles.mesh = mote
	sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkles.emission_sphere_radius = 0.4
	sparkles.direction = Vector3.UP
	sparkles.spread = 10.0
	sparkles.initial_velocity_min = 1.0
	sparkles.initial_velocity_max = 1.8
	sparkles.gravity = Vector3.ZERO
	sparkles.color_ramp = fade
	add_child(sparkles)
