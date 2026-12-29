extends Node3D
## Kristal Mağara: köyün doğusunda, kaya bloklarından örülmüş bir mağara.
## İçeriyi pastel kristaller aydınlatır; tam ortada kristal bir kaide üstünde
## gizli bir ışık tozu yuvası durur. Giriş köye bakar, girişte ipucu kristalleri var.

const DUST_NEST := preload("res://scripts/dust_nest.gd")
const CENTER := Vector3(58, 0, 42)
const RADIUS := 8.0
const WALL_BLOCK := 3.4
## Girişin genişliği (radyan).
const ENTRANCE_WIDTH := 0.75
const CRYSTAL_COLORS := [Color(0.55, 0.9, 1.0), Color(1.0, 0.6, 0.85), Color(0.75, 0.6, 1.0)]


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1618
	var body := StaticBody3D.new()
	add_child(body)
	var to_village := -CENTER
	var entrance_angle := atan2(to_village.z, to_village.x)
	var parts := []
	parts.append_array(_walls_and_roof(rng, body, entrance_angle))
	parts.append_array(_crystals(rng, entrance_angle))
	add_child(MeshKit.instance(parts))
	_add_light(CENTER + Vector3(0, 3.0, 0), Color(0.6, 0.85, 1.0))
	_add_light(CENTER + Vector3(2.5, 2.0, 2.0), Color(1.0, 0.65, 0.9))

	var nest := DUST_NEST.new()
	nest.position = CENTER + Vector3(0, 1.3, 0)
	add_child(nest)


func _walls_and_roof(rng: RandomNumberGenerator, body: StaticBody3D, entrance_angle: float) -> Array:
	var stone := [MeshKit.toon(Color(0.66, 0.6, 0.78), 0.2), MeshKit.toon(Color(0.58, 0.54, 0.72), 0.2)]
	var moss := MeshKit.toon(Color(0.52, 0.78, 0.5), 0.3)
	var floor_mat := MeshKit.toon(Color(0.5, 0.45, 0.62), 0.1)
	var parts := [MeshKit.part(MeshKit.cylinder(1.0, 24), floor_mat, CENTER + Vector3(0, 0.03, 0), Vector3(RADIUS * 2, 0.06, RADIUS * 2))]
	# Duvar: iki sıra blok, girişte boşluk.
	var count := 14
	for row in 2:
		for i in count:
			var angle := TAU * i / count + row * 0.2
			if absf(wrapf(angle - entrance_angle, -PI, PI)) < ENTRANCE_WIDTH:
				continue
			var r := WALL_BLOCK * rng.randf_range(0.9, 1.15)
			var pos := CENTER + Vector3(cos(angle) * RADIUS, 1.6 + row * 3.0, sin(angle) * RADIUS)
			parts.append(MeshKit.part(MeshKit.sphere(1), stone[(i + row) % 2], pos, Vector3(2.0, 1.8, 2.0) * r * 0.5 * 2.0))
			_add_sphere(body, pos, r * 0.9)
	# Giriş kemerinin üstü ve tavan: büyük yassı kayalar.
	var arch := CENTER + Vector3(cos(entrance_angle), 0, sin(entrance_angle)) * RADIUS + Vector3(0, 6.2, 0)
	parts.append(MeshKit.part(MeshKit.sphere(1), stone[0], arch, Vector3(7.0, 3.6, 5.0)))
	_add_sphere(body, arch, 2.2)
	for i in 6:
		var angle := TAU * i / 6 + 0.3
		var pos := CENTER + Vector3(cos(angle) * 3.8, 8.0 + rng.randf_range(-0.3, 0.4), sin(angle) * 3.8)
		parts.append(MeshKit.part(MeshKit.sphere(1), stone[i % 2], pos, Vector3(7.5, 3.5, 7.5)))
		_add_sphere(body, pos, 3.0)
	parts.append(MeshKit.part(MeshKit.sphere(1), stone[1], CENTER + Vector3(0, 9.0, 0), Vector3(8.5, 4.0, 8.5)))
	# Tepesinde yosun ve birkaç çiçek: dışarıdan tatlı bir tepe gibi görünsün.
	for i in 5:
		var angle := TAU * i / 5
		parts.append(MeshKit.part(MeshKit.sphere(1), moss, CENTER + Vector3(cos(angle) * 2.5, 10.6, sin(angle) * 2.5), Vector3(4.0, 1.2, 4.0)))
	return parts


func _crystals(rng: RandomNumberGenerator, entrance_angle: float) -> Array:
	var parts := []
	# Ortadaki kaide.
	var pedestal := MeshKit.toon(Color(0.66, 0.58, 0.82), 0.2)
	parts.append(MeshKit.part(MeshKit.cylinder(0.7, 6), pedestal, CENTER + Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 1.6)))
	# Duvar diplerinde kristal kümeleri.
	for i in 9:
		var angle := TAU * i / 9 + 0.2
		if absf(wrapf(angle - entrance_angle, -PI, PI)) < ENTRANCE_WIDTH:
			continue
		var base := CENTER + Vector3(cos(angle), 0, sin(angle)) * (RADIUS - WALL_BLOCK - 0.8)
		parts.append_array(_cluster(rng, base, CRYSTAL_COLORS[i % CRYSTAL_COLORS.size()], rng.randf_range(0.9, 1.5)))
	# Girişin iki yanında ipucu kristalleri.
	var outward := Vector3(cos(entrance_angle), 0, sin(entrance_angle))
	var side := Vector3(-outward.z, 0, outward.x)
	for s in [-1.0, 1.0]:
		parts.append_array(_cluster(rng, CENTER + outward * (RADIUS + 2.5) + side * s * 3.0, CRYSTAL_COLORS[0 if s < 0 else 1], 0.8))
	return parts


## Yukarı ve biraz dışa doğru uzanan sivri altıgen kristaller.
func _cluster(rng: RandomNumberGenerator, base: Vector3, color: Color, size: float) -> Array:
	var body := MeshKit.toon(color.darkened(0.15), 0.25)
	var glow := MeshKit.glow(color * 1.15)
	var parts := []
	for i in rng.randi_range(4, 6):
		var dir := Vector3(rng.randf_range(-0.5, 0.5), 1.0, rng.randf_range(-0.5, 0.5)).normalized()
		var length := rng.randf_range(1.0, 2.2) * size
		var width := length * 0.22
		var start := base + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		var basis := Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(width, length, width))
		parts.append([MeshKit.cylinder(0.75, 6), Transform3D(basis, start + dir * length * 0.4), body])
		var tip_basis := Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(width * 0.75, length * 0.35, width * 0.75))
		parts.append([MeshKit.cylinder(0.0, 6), Transform3D(tip_basis, start + dir * length * 0.97), glow])
	return parts


func _add_light(pos: Vector3, color: Color) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.55
	light.omni_range = 7.0
	light.position = pos
	add_child(light)


func _add_sphere(body: StaticBody3D, pos: Vector3, radius: float) -> void:
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	shape.position = pos
	body.add_child(shape)
