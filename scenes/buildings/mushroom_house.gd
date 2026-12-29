extends StaticBody3D
## Mantar evin ayrıntıları: yuvarlak kapı, çerçeveli iki pencere, çiçek
## kutuları, basamak taşları, baca ve yanında minik mantarlar.
## Gövde ve şapka sahnede; buradakiler "Model" altına tek mesh olarak eklenir.

## Gövdenin (silindir) yerden yüksekliğe göre yarıçapı.
const STEM_BOTTOM_R := 1.2
const STEM_TOP_R := 1.0
const STEM_HEIGHT := 2.2


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var parts := []
	parts.append_array(_door())
	for side in [-1.0, 1.0]:
		parts.append_array(_window(side))
	parts.append_array(_gills_and_chimney())
	parts.append_array(_path_and_mushrooms(rng))
	$Model.add_child(MeshKit.instance(parts))


func _stem_radius(y: float) -> float:
	return lerpf(STEM_BOTTOM_R, STEM_TOP_R, y / STEM_HEIGHT)


func _door() -> Array:
	var wood := MeshKit.toon(Color(0.62, 0.42, 0.32), 0.15)
	var frame := MeshKit.toon(Color(0.98, 0.8, 0.55), 0.25)
	var z := _stem_radius(0.6) - 0.02
	return [
		MeshKit.part(MeshKit.cylinder(1.0, 20), wood, Vector3(0, 0.62, z), Vector3(0.78, 0.14, 1.2), Vector3(PI / 2, 0, 0)),
		MeshKit.part(MeshKit.torus(0.14), frame, Vector3(0, 0.8, z + 0.04), Vector3(0.92, 0.6, 0.92), Vector3(PI / 2, 0, 0)),
		MeshKit.part(MeshKit.sphere(0), frame, Vector3(0.22, 0.6, z + 0.1), Vector3.ONE * 0.09),
	]


func _window(side: float) -> Array:
	var glass := MeshKit.glow(Color(2.0, 1.6, 0.9))
	var frame := MeshKit.toon(Color(0.98, 0.8, 0.55), 0.25)
	var box := MeshKit.toon(Color(0.62, 0.42, 0.32), 0.15)
	var yaw := side * PI / 4
	var outward := Vector3(sin(yaw), 0, cos(yaw))
	var y := 1.5
	var center := outward * (_stem_radius(y) - 0.04) + Vector3(0, y, 0)
	var parts := [
		MeshKit.part(MeshKit.sphere(1), glass, center, Vector3(0.42, 0.48, 0.1), Vector3(0, yaw, 0)),
		MeshKit.part(MeshKit.torus(0.2), frame, center + outward * 0.03, Vector3(0.52, 0.3, 0.6), Vector3(PI / 2, yaw, 0)),
		# Pencere altındaki çiçek kutusu ve içindeki minik çiçekler.
		MeshKit.part(MeshKit.cylinder(1.0, 4), box, center + outward * 0.12 - Vector3(0, 0.36, 0),
			Vector3(0.55, 0.16, 0.2), Vector3(0, yaw + PI / 4, 0)),
	]
	var petal := MeshKit.toon(Color(1.0, 0.45, 0.7) if side > 0 else Color(0.7, 0.5, 1.0), 0.3)
	var middle := MeshKit.toon(Color(1.0, 0.85, 0.35))
	var stem := MeshKit.toon(Color(0.42, 0.72, 0.4))
	var tangent := Vector3(cos(yaw), 0, -sin(yaw))
	for i in 3:
		var pos := center + outward * 0.14 + tangent * (i - 1) * 0.16 - Vector3(0, 0.3, 0)
		var flower := MeshKit.flower("daisy", petal, middle, stem, 0.16)
		parts.append_array(MeshKit.moved(flower, Transform3D(Basis.from_scale(Vector3.ONE * 0.8), pos)))
	return parts


func _gills_and_chimney() -> Array:
	var cream := MeshKit.toon(Color(1.0, 0.92, 0.84), 0.15)
	var stone := MeshKit.toon(Color(0.88, 0.84, 0.8), 0.2)
	var cap := MeshKit.toon(Color(0.95, 0.45, 0.55), 0.4)
	var base := Vector3(0.75, 3.25, -0.75)
	var top := base + Vector3(0.08, 0.6, -0.04)
	return [
		# Şapkanın altındaki krem renkli "solungaç" diski.
		MeshKit.part(MeshKit.cylinder(1.0, 24), cream, Vector3(0, 2.08, 0), Vector3(3.7, 0.06, 3.7)),
		MeshKit.tube(base, top, 0.18, 0.15, stone, 10),
		MeshKit.part(MeshKit.hemisphere(1), cap, top, Vector3(0.48, 0.35, 0.48)),
	]


func _path_and_mushrooms(rng: RandomNumberGenerator) -> Array:
	var stone := MeshKit.toon(Color(0.88, 0.85, 0.8), 0.2)
	var parts := []
	for i in 3:
		parts.append(MeshKit.pebble(rng, stone, Vector3(rng.randf_range(-0.15, 0.15), 0, 1.75 + i * 0.6), 0.5))
	var stem := MeshKit.toon(Color(1.0, 0.95, 0.88), 0.2)
	var caps := [MeshKit.toon(Color(1.0, 0.55, 0.65), 0.4), MeshKit.toon(Color(0.8, 0.62, 1.0), 0.4)]
	var dot := MeshKit.toon(Color.WHITE, 0.2)
	var spots := [Vector3(1.5, 0, 1.1), Vector3(1.85, 0, 0.6), Vector3(-1.55, 0, 0.95)]
	for i in spots.size():
		var s := rng.randf_range(0.7, 1.1)
		var p: Vector3 = spots[i]
		parts.append(MeshKit.part(MeshKit.cylinder(0.8, 8), stem, p + Vector3(0, 0.15 * s, 0), Vector3(0.14, 0.3, 0.14) * s))
		parts.append(MeshKit.part(MeshKit.hemisphere(1), caps[i % 2], p + Vector3(0, 0.28 * s, 0), Vector3(0.4, 0.3, 0.4) * s))
		parts.append(MeshKit.part(MeshKit.sphere(0), dot, p + Vector3(0.05, 0.42 * s, 0.04), Vector3(0.08, 0.04, 0.08) * s))
	return parts
