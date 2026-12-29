class_name MeshKit
extends RefCounted
## Basit primitiflerden yumuşak, "el yapımı" görünen modeller üretir:
## yapraklı çiçekler, kıvrımlı gövdeli çiçek ağaçları, taşlar, borular.
## Bir model "parça" listesidir: [mesh, Transform3D, malzeme]. combine() parçaları
## malzemeye göre gruplayıp tek ArrayMesh yapar; her model birkaç çizim çağrısına iner.

static var _cache := {}


# --- Malzemeler ---

static func toon(color: Color, rim := 0.25) -> StandardMaterial3D:
	return _cached("toon|%s|%s" % [color, rim], func():
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
		mat.rim_enabled = rim > 0.0
		mat.rim = rim
		return mat)


## Rengi MultiMesh örnek renginden alan beyaz tabanlı malzeme.
static func tinted(rim := 0.25) -> StandardMaterial3D:
	return _cached("tinted|%s" % rim, func():
		var mat: StandardMaterial3D = toon(Color.WHITE, rim).duplicate()
		mat.vertex_color_use_as_albedo = true
		return mat)


## Kendi ışığıyla parlayan malzeme (HDR renk -> glow).
static func glow(color: Color) -> StandardMaterial3D:
	return _cached("glow|%s" % color, func():
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = color
		return mat)


# --- Primitifler (birim boyutlu, ölçek parça dönüşümünden gelir) ---

static func sphere(detail := 1) -> SphereMesh:
	return _cached("sphere|%d" % detail, func():
		var mesh := SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = 8 + detail * 6
		mesh.rings = 4 + detail * 3
		return mesh)


static func hemisphere(detail := 1) -> SphereMesh:
	return _cached("hemi|%d" % detail, func():
		var mesh: SphereMesh = sphere(detail).duplicate()
		mesh.height = 0.5
		mesh.is_hemisphere = true
		return mesh)


## Yüksekliği 1, alt yarıçapı 0.5 olan; üst yarıçap oranı top_ratio ile belirlenen silindir.
static func cylinder(top_ratio := 1.0, segments := 10) -> CylinderMesh:
	var ratio := snappedf(top_ratio, 0.05)
	return _cached("cyl|%s|%d" % [ratio, segments], func():
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.5 * ratio
		mesh.bottom_radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = segments
		mesh.rings = 1
		return mesh)


static func box() -> BoxMesh:
	return _cached("box", func(): return BoxMesh.new())


static func torus(thickness := 0.25) -> TorusMesh:
	return _cached("torus|%s" % thickness, func():
		var mesh := TorusMesh.new()
		mesh.outer_radius = 0.5
		mesh.inner_radius = 0.5 - thickness
		mesh.rings = 16
		mesh.ring_segments = 8
		return mesh)


# --- Parçalar ---

static func part(mesh: Mesh, mat: Material, pos: Vector3, size := Vector3.ONE, rot := Vector3.ZERO) -> Array:
	return [mesh, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos), mat]


## a noktasından b noktasına uzanan, uçlara doğru incelebilen boru (gövde, dal, sap).
static func tube(a: Vector3, b: Vector3, radius_a: float, radius_b: float, mat: Material, segments := 8) -> Array:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	var basis := Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(radius_a * 2.0, length, radius_a * 2.0))
	return [cylinder(radius_b / radius_a, segments), Transform3D(basis, (a + b) * 0.5), mat]


## Noktalar boyunca kıvrımlı bir sap; eklemlere küre koyarak dikişleri gizler.
static func stalk(points: Array, radius_start: float, radius_end: float, mat: Material) -> Array:
	var parts := []
	var count := points.size() - 1
	for i in count:
		var r0 := lerpf(radius_start, radius_end, float(i) / count)
		var r1 := lerpf(radius_start, radius_end, float(i + 1) / count)
		parts.append(tube(points[i], points[i + 1], r0, r1, mat))
		if i > 0:
			parts.append(part(sphere(0), mat, points[i], Vector3.ONE * r0 * 2.0))
	return parts


static func moved(parts: Array, xform: Transform3D) -> Array:
	return parts.map(func(p): return [p[0], xform * p[1], p[2]])


static func combine(parts: Array) -> ArrayMesh:
	var tools := {}
	for p in parts:
		var mat: Material = p[2]
		if not tools.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_material(mat)
			tools[mat] = st
		tools[mat].append_from(p[0], 0, p[1])
	var mesh := ArrayMesh.new()
	for mat in tools:
		tools[mat].commit(mesh)
	return mesh


static func instance(parts: Array, shadows := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = combine(parts)
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


# --- Çiçekler (baş yerel orijinde, yukarı bakar) ---

static func daisy(petal: Material, center: Material, petals := 8) -> Array:
	var parts := []
	for i in petals:
		var angle := TAU * i / petals
		var pos := Basis(Vector3.UP, angle) * Vector3(0.085, 0, 0)
		parts.append(part(sphere(0), petal, pos, Vector3(0.11, 0.025, 0.055), Vector3(0, angle, 0.3)))
	parts.append(part(sphere(1), center, Vector3(0, 0.015, 0), Vector3(0.075, 0.05, 0.075)))
	return parts


static func tulip(petal: Material, petals := 5) -> Array:
	var parts := []
	for i in petals:
		var angle := TAU * i / petals
		var pos := Basis(Vector3.UP, angle) * Vector3(0.04, 0.07, 0)
		parts.append(part(sphere(1), petal, pos, Vector3(0.075, 0.16, 0.05), Vector3(0, angle, -0.22)))
	return parts


## Ortanca gibi küçük çiçeklerden oluşan top.
static func puff(petal: Material, center: Material) -> Array:
	var parts := [part(sphere(1), center, Vector3.ZERO, Vector3.ONE * 0.12)]
	for i in 9:
		# Altın açı ile kürenin üst yarısına düzgün dağıt.
		var y := 1.0 - (i + 0.5) / 9.0 * 1.3
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var angle := i * 2.39996
		var pos := Vector3(cos(angle) * r, y, sin(angle) * r) * 0.09
		parts.append(part(sphere(0), petal, pos, Vector3.ONE * 0.075))
	return parts


## Saplı, iki yapraklı tam çiçek. kind: "daisy", "tulip" ya da "puff".
static func flower(kind: String, petal: Material, center: Material, stem: Material, height := 0.6) -> Array:
	var parts := [tube(Vector3.ZERO, Vector3(0, height, 0), 0.018, 0.012, stem, 6)]
	parts.append(part(sphere(0), stem, Vector3(0.07, height * 0.3, 0), Vector3(0.15, 0.02, 0.055), Vector3(0, 0, 0.5)))
	parts.append(part(sphere(0), stem, Vector3(-0.06, height * 0.5, 0.02), Vector3(0.13, 0.02, 0.05), Vector3(0, PI, 0.5)))
	var head: Array
	match kind:
		"tulip":
			head = tulip(petal)
		"puff":
			head = puff(petal, center)
		_:
			head = daisy(petal, center)
	# Başlar hafif öne eğik dursun, yandan bakınca da çiçek gibi görünsün.
	var tilt := Basis.from_euler(Vector3(0.35, 0, 0))
	parts.append_array(moved(head, Transform3D(tilt, Vector3(0, height, 0))))
	return parts


# --- Ağaçlar ---

## Kıvrımlı gövdeli, kökleri ve dalları olan, bulut gibi taçlı çiçek ağacı.
## Dönüş: {"parts", "crown_center", "crown_radius", "trunk_radius"}.
static func blossom_tree(rng: RandomNumberGenerator, height: float, bark: Material,
		leaves: Array, blossom: Material, curvy := true) -> Dictionary:
	var parts := []
	var base_r := height * 0.09
	var trunk_h := height * 0.62
	var bend := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() \
		* (height * 0.05 if curvy else 0.0)

	# Gövde: hafif S kıvrımlı, yukarı doğru incelen sap.
	var points := []
	for i in 5:
		var t := i / 4.0
		points.append(Vector3(0, trunk_h * t, 0) + bend * sin(t * PI * 1.2))
	parts.append_array(stalk(points, base_r, base_r * 0.55, bark))
	var top: Vector3 = points[-1]

	# Kökler: tabana yayılan yassı çıkıntılar.
	for i in 5:
		var angle := TAU * i / 5 + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(angle), 0, sin(angle))
		parts.append(part(sphere(0), bark, dir * base_r * 1.05 + Vector3(0, base_r * 0.2, 0),
			Vector3(base_r * 1.5, base_r * 0.5, base_r * 0.7), Vector3(0, -angle, -0.3)))

	# Dallar: gövdenin üstünden dışarı ve yukarı.
	var tips := []
	var branch_count := 3
	for i in branch_count:
		var angle := TAU * i / branch_count + rng.randf_range(-0.4, 0.4)
		var dir := Vector3(cos(angle), rng.randf_range(0.6, 1.0), sin(angle)).normalized()
		var start := top - Vector3(0, trunk_h * 0.15, 0)
		var tip := start + dir * height * 0.28
		parts.append(tube(start, tip, base_r * 0.5, base_r * 0.25, bark, 6))
		tips.append(tip)

	# Taç: farklı tonlarda iç içe geçmiş yumuşak toplar.
	var crown_center := top + Vector3(0, height * 0.14, 0)
	var crown_r := height * 0.3
	var blobs := [[crown_center, crown_r]]
	for tip in tips:
		blobs.append([tip + Vector3(0, crown_r * 0.2, 0), crown_r * rng.randf_range(0.6, 0.75)])
	for i in 5:
		var angle := rng.randf() * TAU
		var dir := Vector3(cos(angle), rng.randf_range(-0.2, 0.7), sin(angle)).normalized()
		blobs.append([crown_center + dir * crown_r * 0.7, crown_r * rng.randf_range(0.5, 0.7)])
	for i in blobs.size():
		var blob: Array = blobs[i]
		parts.append(part(sphere(2), leaves[i % leaves.size()], blob[0], Vector3(2.0, 1.7, 2.0) * blob[1]))

	# Taçtan dışarı taşan minik çiçekler.
	for i in int(height * 4):
		var blob: Array = blobs[rng.randi() % blobs.size()]
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 1.0), rng.randf_range(-1, 1)).normalized()
		var pos: Vector3 = blob[0] + Vector3(dir.x, dir.y * 0.85, dir.z) * blob[1] * 0.98
		parts.append(part(sphere(0), blossom, pos, Vector3.ONE * height * 0.035))

	return {"parts": parts, "crown_center": crown_center, "crown_radius": crown_r, "trunk_radius": base_r}


## Yassı, hafif düzensiz taş.
static func pebble(rng: RandomNumberGenerator, mat: Material, pos: Vector3, size: float) -> Array:
	var scale := Vector3(size * rng.randf_range(1.0, 1.4), size * rng.randf_range(0.4, 0.6), size)
	return part(sphere(0), mat, pos + Vector3(0, scale.y * 0.3, 0), scale, Vector3(0, rng.randf() * TAU, 0))


static func _cached(key: String, factory: Callable) -> Variant:
	if not _cache.has(key):
		_cache[key] = factory.call()
	return _cache[key]
