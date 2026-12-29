extends Node3D
## Fısıltı Ormanı: köyün batısında sık, serin bir orman. Uzun ağaçlar, geceleri
## parlayan dev mantarlar, eğreltiotları ve havada süzülen ışıltılı sporlar.
## Devrilmiş kovuk bir kütüğün içinde gizli bir ışık tozu yuvası var.

const DUST_NEST := preload("res://scripts/dust_nest.gd")
const CENTER := Vector3(-58, 0, -12)
const RADIUS := 22.0
const LOG_POS := Vector3(-60, 0, -4)


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2718
	var body := StaticBody3D.new()
	add_child(body)
	var occupied: Array[Vector3] = [LOG_POS]
	var parts := []
	parts.append_array(_trees(rng, body, occupied))
	parts.append_array(_mushrooms(rng, body, occupied))
	parts.append_array(_ferns(rng, occupied))
	parts.append_array(_hollow_log())
	add_child(MeshKit.instance(parts))
	_build_spores()

	var nest := DUST_NEST.new()
	nest.position = LOG_POS + Vector3(0, 0.8, 0)
	add_child(nest)


func _random_spot(rng: RandomNumberGenerator, occupied: Array[Vector3], spacing: float) -> Vector3:
	for attempt in 30:
		var angle := rng.randf() * TAU
		var p := CENTER + Vector3(cos(angle), 0, sin(angle)) * sqrt(rng.randf()) * RADIUS
		var free := true
		for other in occupied:
			if Vector2(p.x - other.x, p.z - other.z).length() < spacing:
				free = false
				break
		if free:
			occupied.append(p)
			return p
	return Vector3.INF


func _trees(rng: RandomNumberGenerator, body: StaticBody3D, occupied: Array[Vector3]) -> Array:
	var bark := MeshKit.toon(Color(0.5, 0.38, 0.32), 0.15)
	var palettes := [
		[MeshKit.toon(Color(0.4, 0.72, 0.6), 0.3), MeshKit.toon(Color(0.5, 0.8, 0.65), 0.3)],
		[MeshKit.toon(Color(0.45, 0.75, 0.45), 0.3), MeshKit.toon(Color(0.58, 0.84, 0.5), 0.3)],
		[MeshKit.toon(Color(0.62, 0.55, 0.92), 0.3), MeshKit.toon(Color(0.72, 0.65, 0.98), 0.3)],
	]
	var blossom := MeshKit.toon(Color(0.95, 1.0, 0.9), 0.3)
	var parts := []
	for i in 18:
		var p := _random_spot(rng, occupied, 6.5)
		if p == Vector3.INF:
			continue
		var height := rng.randf_range(9.0, 13.0)
		var palette: Array = palettes[0 if i % 5 < 2 else (1 if i % 5 < 4 else 2)]
		var tree := MeshKit.blossom_tree(rng, height, bark, palette, blossom)
		var xform := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p)
		parts.append_array(MeshKit.moved(tree["parts"], xform))
		_add_cylinder_collision(body, p + Vector3(0, height * 0.3, 0), tree["trunk_radius"], height * 0.6)
	return parts


## Dev mantarlar: parlak benekli şapkalar; bazıları geceleri ışık saçar.
func _mushrooms(rng: RandomNumberGenerator, body: StaticBody3D, occupied: Array[Vector3]) -> Array:
	var stem := MeshKit.toon(Color(0.95, 0.92, 0.88), 0.2)
	var caps := [Color(0.45, 0.85, 0.95), Color(0.95, 0.55, 0.8), Color(0.7, 0.55, 1.0)]
	var parts := []
	for i in 11:
		var p := _random_spot(rng, occupied, 3.5)
		if p == Vector3.INF:
			continue
		var h := rng.randf_range(2.2, 4.8)
		var cap_r := h * 0.45
		var color: Color = caps[i % caps.size()]
		var cap := MeshKit.toon(color, 0.5)
		var spots := MeshKit.glow(color.lerp(Color.WHITE, 0.5) * 1.6)
		var lean := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
		var top := p + Vector3(0, h, 0) + lean
		parts.append(MeshKit.tube(p, top, h * 0.09, h * 0.07, stem))
		parts.append(MeshKit.part(MeshKit.hemisphere(2), cap, top - Vector3(0, 0.1, 0), Vector3(2.0, 1.4, 2.0) * cap_r))
		parts.append(MeshKit.part(MeshKit.cylinder(1.0, 20), MeshKit.toon(color.lerp(Color.WHITE, 0.6), 0.2),
			top - Vector3(0, 0.12, 0), Vector3(1.85 * cap_r, 0.05, 1.85 * cap_r)))
		for s in 6:
			var angle := TAU * s / 6 + rng.randf()
			var tilt := rng.randf_range(0.3, 0.8)
			var dir := Vector3(cos(angle) * sin(tilt), cos(tilt) * 0.7, sin(angle) * sin(tilt))
			parts.append(MeshKit.part(MeshKit.sphere(0), spots, top - Vector3(0, 0.1, 0) + dir * cap_r, Vector3.ONE * cap_r * 0.22))
		_add_cylinder_collision(body, p + Vector3(0, h * 0.5, 0), h * 0.09, h)
		if i % 3 == 0:
			var light := OmniLight3D.new()
			light.light_color = color.lerp(Color.WHITE, 0.3)
			light.light_energy = 0.6
			light.omni_range = 5.0
			light.position = top - Vector3(0, 0.6, 0)
			light.add_to_group("night_lights")
			add_child(light)
	return parts


## Eğreltiotları: yere yayılmış uzun yaprak demetleri.
func _ferns(rng: RandomNumberGenerator, occupied: Array[Vector3]) -> Array:
	var leaf := [MeshKit.toon(Color(0.4, 0.7, 0.42), 0.3), MeshKit.toon(Color(0.5, 0.78, 0.48), 0.3)]
	var parts := []
	for i in 45:
		var p := _random_spot(rng, occupied, 1.2)
		if p == Vector3.INF:
			continue
		var fronds := rng.randi_range(5, 7)
		var size := rng.randf_range(0.7, 1.2)
		for f in fronds:
			var angle := TAU * f / fronds + rng.randf_range(-0.2, 0.2)
			var dir := Vector3(cos(angle), 0, sin(angle))
			parts.append(MeshKit.part(MeshKit.sphere(0), leaf[f % 2], p + dir * 0.45 * size + Vector3(0, 0.25 * size, 0),
				Vector3(1.0, 0.06, 0.28) * size, Vector3(0, -angle, 0.45)))
	return parts


## Devrilmiş kovuk kütük: içinden geçilebilir, ortasında yuva saklı.
func _hollow_log() -> Array:
	var bark := MeshKit.toon(Color(0.52, 0.38, 0.3), 0.15)
	var inner := MeshKit.toon(Color(0.78, 0.62, 0.45), 0.1)
	var moss := MeshKit.toon(Color(0.5, 0.78, 0.46), 0.3)
	var length := 6.0
	var radius := 1.3
	var rot := Vector3(0, 0, PI / 2)
	var parts := []
	# Kütük, yan yana dizilmiş halkalardan oluşan bir tüp: içi boş görünür.
	for i in 7:
		var x := -length * 0.5 + length * i / 6.0
		parts.append(MeshKit.part(MeshKit.torus(0.3), bark, LOG_POS + Vector3(x, radius, 0), Vector3(radius * 2, 3.6, radius * 2), rot))
	for side in [-1.0, 1.0]:
		parts.append(MeshKit.part(MeshKit.torus(0.22), inner, LOG_POS + Vector3(side * length * 0.5, radius, 0),
			Vector3(radius * 2.02, 0.4, radius * 2.02), rot))
	for i in 4:
		parts.append(MeshKit.part(MeshKit.sphere(1), moss, LOG_POS + Vector3(-2.0 + i * 1.3, radius * 2.0, 0.2),
			Vector3(1.0, 0.35, 0.9)))
	return parts


func _build_spores() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.8, 1.9)
	var mote := SphereMesh.new()
	mote.radius = 0.05
	mote.height = 0.1
	mote.radial_segments = 6
	mote.rings = 3
	mote.material = mat
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var spores := CPUParticles3D.new()
	spores.amount = 120
	spores.lifetime = 7.0
	spores.preprocess = 7.0
	spores.mesh = mote
	spores.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spores.emission_box_extents = Vector3(RADIUS, 3.0, RADIUS)
	spores.position = CENTER + Vector3(0, 3.0, 0)
	spores.direction = Vector3.UP
	spores.spread = 180.0
	spores.initial_velocity_min = 0.05
	spores.initial_velocity_max = 0.25
	spores.gravity = Vector3(0, 0.03, 0)
	spores.color_ramp = fade
	add_child(spores)


func _add_cylinder_collision(body: StaticBody3D, pos: Vector3, radius: float, height: float) -> void:
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	shape.shape = cylinder
	shape.position = pos
	body.add_child(shape)
