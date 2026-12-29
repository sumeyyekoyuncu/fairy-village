extends Node3D
## Açılışta dünyayı süsler: çiçek tarlaları, minik mantarlar ve kelebekler.
## Çiçekler ve mantarlar MultiMesh ile çizilir; yüzlercesi tek draw call'a sığar.
## Köy mutlulaştıkça köyün çevresinde "mutluluk çiçekleri" açar ve kelebekler çoğalır;
## yeni bir binanın altında kalan çiçek ve çimenler temizlenir.

@export var layout_seed := 7
@export var patch_count := 18
@export var flowers_per_patch := Vector2i(25, 45)
@export var field_radius := 55.0
@export var toadstool_count := 30
@export var butterfly_count := 10
## Köy tamamen mutluyken açılmış olacak ek çiçek sayısı (tür başına üçe bölünür).
@export var bloom_count := 900
## Mutluluk arttıkça ortaya çıkan ek kelebekler.
@export var extra_butterflies := 14

const FLOWER_COLORS := [
	Color(1.0, 0.42, 0.68),  # pembe
	Color(0.68, 0.45, 1.0),  # lila
	Color(1.0, 0.82, 0.25),  # sarı
	Color(1.0, 0.58, 0.38),  # şeftali
	Color(1.0, 0.97, 0.97), # beyaz
]
const CAP_COLORS := [Color(1.0, 0.5, 0.62), Color(0.95, 0.4, 0.45), Color(0.8, 0.6, 1.0)]
const BUTTERFLY_COLORS := [Color(1.0, 0.7, 0.9), Color(0.75, 0.85, 1.0), Color(1.0, 0.9, 0.6)]
## Süs konmayacak alanlar: [merkez, yarıçap]. Başlangıç açıklığı ve yaşlı ağaç.
const CLEARINGS := [[Vector3(0, 0, 8), 7.0], [Vector3(0, 0, -18), 3.5],
	[Vector3(32, 0, -72), 17.0], [Vector3(-58, 0, -12), 22.0], [Vector3(58, 0, 42), 13.0]]
const STREAM_X := 32.0
const STREAM_HALF_WIDTH := 3.5
## Bina türüne göre altında temizlenecek zemin yarıçapı.
const CLEAR_RADIUS := {"mushroom_house": 2.7, "flower_garden": 2.5, "lantern": 0.9}

var _rng := RandomNumberGenerator.new()
var _butterflies: Array[Dictionary] = []
var _time := 0.0
var _ground_cover: Array[MultiMesh] = []
var _bloom: Array[MultiMesh] = []
## Şu an açık olan mutluluk çiçeklerinin oranı; mutluluğa doğru yavaşça ilerler.
var _bloom_fraction := 0.0


func _ready() -> void:
	_rng.seed = layout_seed
	_build_flower_fields()
	_build_toadstools()
	_build_bloom()
	for i in butterfly_count + extra_butterflies:
		_spawn_butterfly(i - butterfly_count)
	GameManager.building_built.connect(_clear_ground)


func _process(delta: float) -> void:
	_time += delta
	_update_bloom(delta)
	for b in _butterflies:
		# Ek kelebekler mutluluk eşiklerini geçtikçe birer birer görünür.
		b.node.visible = b.extra < 0 or GameManager.happiness > (b.extra + 1.0) / (extra_butterflies + 1.0)
		if not b.node.visible:
			continue
		var t: float = _time * b.speed + b.phase
		var pos := _butterfly_position(b, t)
		var node: Node3D = b.node
		node.position = pos
		var ahead := _butterfly_position(b, t + 0.05)
		if ahead.distance_squared_to(pos) > 0.000001:
			node.look_at(to_global(ahead), Vector3.UP)
		var flap := sin(_time * 16.0 + b.phase) * 0.9
		b.wing_l.rotation.z = flap
		b.wing_r.rotation.z = -flap


func _is_free(p: Vector3) -> bool:
	if absf(p.x - STREAM_X) < STREAM_HALF_WIDTH:
		return false
	for c in CLEARINGS:
		if Vector2(p.x - c[0].x, p.z - c[0].z).length() < c[1]:
			return false
	return true


func _random_point(radius: float) -> Vector3:
	var angle := _rng.randf() * TAU
	var dist := sqrt(_rng.randf()) * radius
	return Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)


# --- Çiçek tarlaları ---

func _build_flower_fields() -> void:
	# Üç çiçek türü; her tarlada bir tür ve bir-iki baskın renk olur.
	var kinds := ["daisy", "tulip", "puff"]
	var transforms := {}
	var colors := {}
	for kind in kinds:
		transforms[kind] = [] as Array[Transform3D]
		colors[kind] = [] as Array[Color]
	for i in patch_count:
		var center := _random_point(field_radius)
		var kind: String = kinds[_rng.randi() % kinds.size()]
		var main_color: Color = FLOWER_COLORS[_rng.randi() % FLOWER_COLORS.size()]
		var patch_radius := _rng.randf_range(3.0, 6.0)
		for j in _rng.randi_range(flowers_per_patch.x, flowers_per_patch.y):
			var p := center + _random_point(patch_radius)
			if not _is_free(p):
				continue
			var s := _rng.randf_range(0.75, 1.3)
			var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s)
			transforms[kind].append(Transform3D(basis, p))
			var color: Color = main_color if _rng.randf() < 0.7 \
				else FLOWER_COLORS[_rng.randi() % FLOWER_COLORS.size()]
			colors[kind].append(color)

	var stem := MeshKit.toon(Color(0.42, 0.72, 0.4))
	var center_mat := MeshKit.toon(Color(1.0, 0.85, 0.35))
	for kind in kinds:
		var mesh := MeshKit.combine(MeshKit.flower(kind, MeshKit.tinted(), center_mat, stem, 0.55))
		_add_multimesh(mesh, transforms[kind], colors[kind])
	_build_grass()
	_build_trees()


## Çimen tutamları: zemine doku hissi veren küçük yaprak demetleri.
func _build_grass() -> void:
	var parts := []
	for i in 5:
		var angle := TAU * i / 5
		var lean := Vector3(cos(angle) * 0.08, 0.3, sin(angle) * 0.08)
		parts.append(MeshKit.tube(Vector3(cos(angle) * 0.03, 0, sin(angle) * 0.03), lean, 0.03, 0.002, MeshKit.tinted(0.0), 4))
	var mesh := MeshKit.combine(parts)
	var transforms: Array[Transform3D] = []
	var tufts: Array[Color] = []
	for i in 900:
		var p := _random_point(field_radius + 10.0)
		if not _is_free(p):
			continue
		var s := _rng.randf_range(0.7, 1.5)
		transforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p))
		tufts.append(Color(0.4, 0.72, 0.38).lerp(Color(0.6, 0.85, 0.45), _rng.randf()))
	_add_multimesh(mesh, transforms, tufts)


## Köyün çevresinde, açık alanı kapatmadan duran çiçek ağaçları.
func _build_trees() -> void:
	var bark := MeshKit.toon(Color(0.58, 0.42, 0.33), 0.15)
	var palettes := [
		[MeshKit.toon(Color(1.0, 0.56, 0.76), 0.3), MeshKit.toon(Color(1.0, 0.68, 0.84), 0.3)],
		[MeshKit.toon(Color(0.5, 0.8, 0.48), 0.3), MeshKit.toon(Color(0.62, 0.86, 0.52), 0.3)],
		[MeshKit.toon(Color(0.72, 0.56, 1.0), 0.3), MeshKit.toon(Color(0.82, 0.68, 1.0), 0.3)],
	]
	var blossom := MeshKit.toon(Color(1.0, 0.97, 0.98), 0.3)
	var placed := 0
	var attempts := 0
	while placed < 14 and attempts < 200:
		attempts += 1
		var angle := _rng.randf() * TAU
		var p := Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(30.0, 62.0)
		if not _is_free(p) or absf(p.x - STREAM_X) < 6.0:
			continue
		placed += 1
		var tree := MeshKit.blossom_tree(_rng, _rng.randf_range(4.5, 7.5), bark,
			palettes[_rng.randi() % palettes.size()], blossom)
		var node := MeshKit.instance(tree["parts"])
		node.position = p
		node.rotation.y = _rng.randf() * TAU
		add_child(node)

# --- Minik mantarlar ---

func _build_toadstools() -> void:
	var stems: Array[Transform3D] = []
	var caps: Array[Transform3D] = []
	var cap_colors: Array[Color] = []
	var placed := 0
	while placed < toadstool_count:
		var p := _random_point(field_radius)
		if not _is_free(p):
			continue
		placed += 1
		var s := _rng.randf_range(0.6, 1.4)
		var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s)
		stems.append(Transform3D(basis, p + Vector3(0, 0.15 * s, 0)))
		caps.append(Transform3D(basis, p + Vector3(0, 0.28 * s, 0)))
		cap_colors.append(CAP_COLORS[_rng.randi() % CAP_COLORS.size()])

	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.07
	stem_mesh.bottom_radius = 0.09
	stem_mesh.height = 0.3
	stem_mesh.radial_segments = 8
	stem_mesh.material = _toon(Color(1.0, 0.96, 0.9), false)
	_add_multimesh(stem_mesh, stems, [])

	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.2
	cap_mesh.height = 0.16
	cap_mesh.is_hemisphere = true
	cap_mesh.radial_segments = 12
	cap_mesh.rings = 4
	cap_mesh.material = _toon(Color.WHITE, true)
	_add_multimesh(cap_mesh, caps, cap_colors)


func _add_multimesh(mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color]) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	_ground_cover.append(mm)
	return mm


func _toon(color: Color, use_instance_color: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = use_instance_color
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	mat.rim_enabled = true
	mat.rim = 0.4
	return mat


# --- Kelebekler ---

## extra >= 0 ise mutlulukla ortaya çıkan ek kelebek (sıra numarası).
func _spawn_butterfly(extra: int) -> void:
	var wing_mat := StandardMaterial3D.new()
	wing_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing_mat.albedo_color = BUTTERFLY_COLORS[_rng.randi() % BUTTERFLY_COLORS.size()]
	var wing_mesh := SphereMesh.new()
	wing_mesh.radius = 0.5
	wing_mesh.height = 1.0
	wing_mesh.radial_segments = 10
	wing_mesh.rings = 5
	wing_mesh.material = wing_mat

	var body := Node3D.new()
	add_child(body)
	var wings: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		body.add_child(pivot)
		var wing := MeshInstance3D.new()
		wing.mesh = wing_mesh
		wing.position = Vector3(0.11 * side, 0, 0)
		wing.scale = Vector3(0.2, 0.015, 0.16)
		wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(wing)
		wings.append(pivot)

	var center := _random_point(30.0)
	center.z += 8.0  # başlangıç noktası etrafında yoğunlaşsın
	_butterflies.append({
		"node": body,
		"wing_l": wings[0],
		"wing_r": wings[1],
		"center": center,
		"radius": _rng.randf_range(2.0, 5.0),
		"height": _rng.randf_range(0.8, 2.5),
		"speed": _rng.randf_range(0.25, 0.5),
		"phase": _rng.randf() * TAU,
		"extra": extra,
	})


func _butterfly_position(b: Dictionary, t: float) -> Vector3:
	return b.center + Vector3(
		cos(t) * b.radius,
		b.height + sin(t * 2.3) * 0.4,
		sin(t * 0.7) * b.radius
	)


# --- Mutluluk çiçekleri ---

func _build_bloom() -> void:
	var kinds := ["daisy", "tulip", "puff"]
	var stem := MeshKit.toon(Color(0.42, 0.72, 0.4))
	var center_mat := MeshKit.toon(Color(1.0, 0.85, 0.35))
	for kind in kinds:
		var transforms: Array[Transform3D] = []
		var colors: Array[Color] = []
		while transforms.size() < bloom_count / kinds.size():
			var angle := _rng.randf() * TAU
			var p := Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(3.0, 24.0) + Vector3(0, 0, 2)
			if absf(p.x - STREAM_X) < STREAM_HALF_WIDTH or p.distance_to(Vector3(0, 0, -18)) < 3.5:
				continue
			var s := _rng.randf_range(0.95, 1.5)
			transforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p))
			colors.append(FLOWER_COLORS[_rng.randi() % FLOWER_COLORS.size()])
		var mesh := MeshKit.combine(MeshKit.flower(kind, MeshKit.tinted(), center_mat, stem, 0.55))
		var mm := _add_multimesh(mesh, transforms, colors)
		mm.visible_instance_count = 0
		_bloom.append(mm)


func _update_bloom(delta: float) -> void:
	# Çiçekler bir anda değil, saniyede birkaç yüzde açılarak gelir (ya da solar).
	_bloom_fraction = move_toward(_bloom_fraction, GameManager.happiness, delta * 0.04)
	for mm in _bloom:
		mm.visible_instance_count = int(_bloom_fraction * mm.instance_count)


## Yeni binanın altında kalan çiçek, çimen ve mantarları gizle.
func _clear_ground(id: String, building: Node3D) -> void:
	var radius: float = CLEAR_RADIUS.get(id, 2.0)
	var center := building.global_position
	var hidden := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	for mm in _ground_cover:
		for i in mm.instance_count:
			var p := mm.get_instance_transform(i).origin
			if Vector2(p.x - center.x, p.z - center.z).length() < radius:
				mm.set_instance_transform(i, hidden)