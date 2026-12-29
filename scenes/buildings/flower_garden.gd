extends Node3D
## Çiçek bahçesi: taş kenarlı yükseltilmiş toprak yatak, halkalar halinde
## dizilmiş üç çeşit çiçek, küçük çalılar ve bir sulama kabı.
## Her bahçe kendi renk paletini rastgele seçer, hiçbiri birbirinin aynısı olmaz.

const PALETTES := [
	[Color(1.0, 0.42, 0.68), Color(1.0, 0.75, 0.85), Color(1.0, 0.97, 0.97)],   # pembe-beyaz
	[Color(0.68, 0.45, 1.0), Color(0.85, 0.7, 1.0), Color(1.0, 0.82, 0.25)],    # lila-sarı
	[Color(1.0, 0.58, 0.38), Color(1.0, 0.82, 0.25), Color(1.0, 0.42, 0.68)],   # gün batımı
	[Color(0.55, 0.7, 1.0), Color(1.0, 0.97, 0.97), Color(0.85, 0.7, 1.0)],     # mavi-lila
]
const BED_RADIUS := 2.0

## Son sulandığı gün; aynı gün tekrar sulanamaz, köyü o gün mutlu eder.
var watered_day := 0


func _ready() -> void:
	add_to_group("interactables")
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var palette: Array = PALETTES[rng.randi() % PALETTES.size()]
	var parts := []
	parts.append_array(_bed(rng))
	parts.append_array(_flowers(rng, palette))
	parts.append_array(_bushes(rng))
	parts.append_array(_watering_can())

	var model := Node3D.new()
	model.name = "Model"
	add_child(model)
	model.add_child(MeshKit.instance(parts))


func is_watered() -> bool:
	return watered_day == GameManager.day


# Yerleştirme önizlemesi de bu sahneyi kullanır; yalnızca kurulmuş bahçeler sulanır.
func can_interact() -> bool:
	return is_in_group("buildings")


func interaction_prompt() -> String:
	return "Bahçe bugün sulandı" if is_watered() else "E: Bahçeyi sula"


func interact() -> void:
	if is_watered():
		GameManager.notify("Bu bahçe bugün sulandı, yarın yine gel!")
		return
	get_tree().get_first_node_in_group("watering_game").start(self)


## Sulama oyunu bitince çağrılır: bahçe sevinçle zıplar ve su pırıltıları saçar.
func on_watered() -> void:
	watered_day = GameManager.day
	var model: Node3D = $Model
	var tween := create_tween()
	tween.tween_property(model, "scale", Vector3(1.1, 1.25, 1.1), 0.15)
	tween.tween_property(model, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	var sparkles := CPUParticles3D.new()
	sparkles.one_shot = true
	sparkles.explosiveness = 0.8
	sparkles.amount = 40
	sparkles.lifetime = 1.2
	sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkles.emission_sphere_radius = BED_RADIUS
	sparkles.direction = Vector3.UP
	sparkles.spread = 30.0
	sparkles.initial_velocity_min = 1.5
	sparkles.initial_velocity_max = 3.0
	sparkles.gravity = Vector3(0, -3, 0)
	var drop := SphereMesh.new()
	drop.radius = 0.05
	drop.height = 0.1
	drop.material = MeshKit.glow(Color(0.8, 1.2, 1.8))
	sparkles.mesh = drop
	sparkles.position = Vector3(0, 0.6, 0)
	add_child(sparkles)
	sparkles.emitting = true
	sparkles.finished.connect(sparkles.queue_free)


func _bed(rng: RandomNumberGenerator) -> Array:
	var soil := MeshKit.toon(Color(0.5, 0.36, 0.28), 0.1)
	var top_soil := MeshKit.toon(Color(0.42, 0.3, 0.24), 0.1)
	var stones := [MeshKit.toon(Color(0.9, 0.87, 0.82), 0.2), MeshKit.toon(Color(0.8, 0.78, 0.76), 0.2)]
	var parts := [
		MeshKit.part(MeshKit.cylinder(0.95, 20), soil, Vector3(0, 0.12, 0), Vector3(BED_RADIUS * 2, 0.24, BED_RADIUS * 2)),
		MeshKit.part(MeshKit.sphere(2), top_soil, Vector3(0, 0.24, 0), Vector3(BED_RADIUS * 1.85, 0.18, BED_RADIUS * 1.85)),
	]
	var count := 16
	for i in count:
		var angle := TAU * i / count
		var pos := Vector3(cos(angle), 0, sin(angle)) * (BED_RADIUS + 0.12)
		var size := rng.randf_range(0.42, 0.55)
		parts.append(MeshKit.part(MeshKit.sphere(1), stones[i % 2], pos + Vector3(0, 0.12, 0),
			Vector3(size, size * 0.6, size * 0.75), Vector3(0, -angle + PI / 2, 0)))
	return parts


## Ortada uzun ponponlar, ortada laleler, kenarda papatyalar: kademeli bir tepe.
func _flowers(rng: RandomNumberGenerator, palette: Array) -> Array:
	var stem := MeshKit.toon(Color(0.42, 0.72, 0.4))
	var center := MeshKit.toon(Color(1.0, 0.85, 0.35))
	var rings := [
		{"kind": "puff", "radius": 0.35, "count": 3, "height": 0.95, "color": 0},
		{"kind": "tulip", "radius": 0.95, "count": 8, "height": 0.7, "color": 1},
		{"kind": "daisy", "radius": 1.55, "count": 13, "height": 0.45, "color": 2},
	]
	var parts := []
	for ring in rings:
		var offset := rng.randf() * TAU
		for i in ring["count"]:
			var angle: float = offset + TAU * i / ring["count"] + rng.randf_range(-0.12, 0.12)
			var r: float = ring["radius"] + rng.randf_range(-0.1, 0.1)
			var pos := Vector3(cos(angle) * r, 0.28, sin(angle) * r)
			# Çoğunlukla halkanın rengi, arada bir paletin başka bir rengi.
			var color_index: int = ring["color"] if rng.randf() < 0.8 else rng.randi() % palette.size()
			var petal := MeshKit.toon(palette[color_index], 0.35)
			var height: float = ring["height"] * rng.randf_range(0.85, 1.15)
			var flower := MeshKit.flower(ring["kind"], petal, center, stem, height)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.6)
			parts.append_array(MeshKit.moved(flower, Transform3D(basis, pos)))
	return parts


func _bushes(rng: RandomNumberGenerator) -> Array:
	var leaf := [MeshKit.toon(Color(0.45, 0.75, 0.42), 0.4), MeshKit.toon(Color(0.55, 0.82, 0.48), 0.4)]
	var parts := []
	for i in 4:
		var angle := TAU * i / 4 + PI / 4
		var base := Vector3(cos(angle), 0.3, sin(angle)) * 1.25
		base.y = 0.3
		for j in 3:
			var offset := Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(0, 0.1), rng.randf_range(-0.15, 0.15))
			parts.append(MeshKit.part(MeshKit.sphere(1), leaf[j % 2], base + offset, Vector3.ONE * rng.randf_range(0.28, 0.38)))
	return parts


## Bahçenin kenarında duran pembe sulama kabı.
func _watering_can() -> Array:
	var body := MeshKit.toon(Color(0.95, 0.62, 0.75), 0.4)
	var trim := MeshKit.toon(Color(1.0, 0.92, 0.7), 0.3)
	var base := Vector3(BED_RADIUS + 0.75, 0, 0.5)
	return [
		MeshKit.part(MeshKit.cylinder(0.85, 14), body, base + Vector3(0, 0.2, 0), Vector3(0.36, 0.4, 0.36)),
		MeshKit.part(MeshKit.torus(0.2), trim, base + Vector3(0, 0.4, 0), Vector3(0.32, 0.3, 0.32)),
		MeshKit.part(MeshKit.torus(0.15), body, base + Vector3(0, 0.45, 0), Vector3(0.3, 0.3, 0.3), Vector3(0, 0, PI / 2)),
		MeshKit.tube(base + Vector3(-0.12, 0.12, 0), base + Vector3(-0.42, 0.42, 0), 0.05, 0.03, body, 8),
		MeshKit.part(MeshKit.sphere(0), trim, base + Vector3(-0.44, 0.44, 0), Vector3(0.1, 0.06, 0.1), Vector3(0, 0, 0.8)),
	]
