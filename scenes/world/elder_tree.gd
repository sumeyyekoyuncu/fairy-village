extends StaticBody3D
## Köyün kalbi olan yaşlı çiçek ağacı. Pixie Hollow'daki "Ev Ağacı" gibi
## gövdesinde yuvarlak bir kapı ve sıcak ışıklı pencereler, dallarından
## sarkan peri ışıkları var. Görsel kodla kurulur; çarpışma şekilleri sahnede.

const HEIGHT := 16.0
## Kapı ve pencereler oyuncunun başladığı yöne (+Z) bakar.
const FRONT := Vector3(0, 0, 1)


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	var bark := MeshKit.toon(Color(0.55, 0.38, 0.3), 0.15)
	var leaves := [
		MeshKit.toon(Color(1.0, 0.52, 0.74), 0.25),
		MeshKit.toon(Color(1.0, 0.64, 0.8), 0.25),
		MeshKit.toon(Color(0.74, 0.56, 1.0), 0.25),
	]
	var tree := MeshKit.blossom_tree(rng, HEIGHT, bark, leaves, MeshKit.toon(Color(1, 0.97, 0.98), 0.3), false)
	var parts: Array = tree["parts"]
	var trunk_r: float = tree["trunk_radius"]
	parts.append_array(_bark_ridges(trunk_r))
	parts.append_array(_door_and_windows(trunk_r))
	parts.append_array(_fairy_lights(rng, tree["crown_center"], tree["crown_radius"]))
	add_child(MeshKit.instance(parts))

	# Kapının önünde sıcak bir ışık; tacı aydınlatmasın diye alçakta.
	_add_light(FRONT * (trunk_r + 1.5) + Vector3(0, 1.2, 0), 0.5, 4.0)


func _door_and_windows(trunk_r: float) -> Array:
	# Kapı gövdeden ayrışsın diye boyalı: yumuşak pembe.
	var wood := MeshKit.toon(Color(0.95, 0.55, 0.7), 0.2)
	var frame := MeshKit.toon(Color(0.95, 0.85, 0.6), 0.2)
	var warm := MeshKit.glow(Color(2.0, 1.5, 0.8))
	var parts := []
	# Yuvarlak tepeli kapı: gövdeye gömülü yassı silindir + çerçeve + kulp.
	var door_z := _trunk_radius(trunk_r, 1.0) - 0.02
	parts.append(MeshKit.part(MeshKit.cylinder(), wood, Vector3(0, 1.0, door_z), Vector3(1.1, 0.15, 1.9), Vector3(PI / 2, 0, 0)))
	parts.append(MeshKit.part(MeshKit.torus(0.12), frame, Vector3(0, 1.25, door_z + 0.06), Vector3(1.3, 1.3, 1.3), Vector3(PI / 2, 0, 0)))
	parts.append(MeshKit.part(MeshKit.sphere(0), frame, Vector3(0.32, 0.95, door_z + 0.12), Vector3.ONE * 0.12))
	# Kapı önünde basamak taşları.
	var stone := MeshKit.toon(Color(0.85, 0.82, 0.78), 0.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 3:
		parts.append(MeshKit.pebble(rng, stone, Vector3(rng.randf_range(-0.2, 0.2), 0, door_z + 0.9 + i * 0.75), 0.55))
	# Pencereler: gövde boyunca yükselen, parlayan yuvarlak camlar.
	var windows := [[Vector3(-0.45, 3.6, 0), 0.45], [Vector3(0.4, 6.0, 0), 0.38]]
	for w in windows:
		var r := _trunk_radius(trunk_r, w[0].y) - 0.03
		var pos: Vector3 = w[0] + FRONT * sqrt(maxf(0.0, r * r - w[0].x * w[0].x))
		var size: float = w[1]
		parts.append(MeshKit.part(MeshKit.sphere(1), warm, pos, Vector3(size, size * 1.2, 0.12)))
		parts.append(MeshKit.part(MeshKit.torus(0.18), frame, pos + FRONT * 0.05, Vector3(size, size * 0.6, size * 1.2) * 1.25, Vector3(PI / 2, 0, 0)))
	return parts


## Tacın altından ipe bağlı sarkan küçük parlak toplar.
func _fairy_lights(rng: RandomNumberGenerator, crown_center: Vector3, crown_r: float) -> Array:
	var string_mat := MeshKit.toon(Color(0.95, 0.9, 0.8), 0.0)
	var colors := [Color(2.2, 1.8, 1.0), Color(2.2, 1.3, 1.8), Color(1.6, 1.4, 2.2)]
	var parts := []
	for i in 12:
		var angle := TAU * i / 12 + rng.randf_range(-0.2, 0.2)
		var dist := crown_r * rng.randf_range(0.75, 1.05)
		var anchor := crown_center + Vector3(cos(angle) * dist, -crown_r * 0.45, sin(angle) * dist)
		var drop := rng.randf_range(0.5, 1.3)
		var bulb := anchor - Vector3(0, drop, 0)
		parts.append(MeshKit.tube(anchor, bulb, 0.012, 0.012, string_mat, 4))
		parts.append(MeshKit.part(MeshKit.sphere(0), MeshKit.glow(colors[i % colors.size()]), bulb, Vector3.ONE * 0.22))
	return parts


func _add_light(pos: Vector3, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = Color(1.0, 0.82, 0.6)
	light.light_energy = energy
	light.omni_range = light_range
	light.add_to_group("night_lights")
	add_child(light)


## Gövdenin verilen yükseklikteki yarıçapı (MeshKit.blossom_tree ile aynı incelme).
func _trunk_radius(base_r: float, y: float) -> float:
	return lerpf(base_r, base_r * 0.55, clampf(y / (HEIGHT * 0.62), 0.0, 1.0))


## Gövde boyunca uzanan kabuk kabartmaları; kapı ve pencerelerin önünü boş bırakır.
func _bark_ridges(trunk_r: float) -> Array:
	var ridge := MeshKit.toon(Color(0.47, 0.32, 0.25), 0.1)
	var parts := []
	for i in 10:
		var angle := TAU * i / 10 + 0.3
		var dir := Vector3(sin(angle), 0, cos(angle))
		if dir.dot(FRONT) > 0.8:
			continue
		var points := []
		for y in [0.2, 3.0, 6.0, HEIGHT * 0.55]:
			points.append(dir * (_trunk_radius(trunk_r, y) * 0.96) + Vector3(0, y, 0))
		parts.append_array(MeshKit.stalk(points, 0.16, 0.07, ridge))
	return parts