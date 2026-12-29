extends Node3D
## Şelale Vadisi: derenin doğduğu yer. Pastel kayalardan bir yar, tepesinden akan
## şelale, dibinde nilüferli bir gölet ve sis. Şelalenin arkasındaki oyukta gizli
## bir ışık tozu yuvası saklı. Yar kayaları çarpışmalı; su değil, içinden geçilebilir.

const DUST_NEST := preload("res://scripts/dust_nest.gd")
## Bölgenin merkezi (dere x=32 boyunca akar).
const CENTER := Vector3(32, 0, -70)
const CLIFF_Z := -79.0
const CLIFF_HEIGHT := 13.0
const FALL_WIDTH := 5.0
const POND_RADIUS := 7.5

const WATERFALL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.72, 0.9, 1.0, 0.7);
void fragment() {
	// Dikey akan köpük çizgileri: her sütun biraz farklı hızda ve evrede akar.
	float column = floor(UV.x * 14.0);
	float offset = fract(sin(column * 12.9898) * 43758.5453);
	float flow = fract(UV.y * 2.5 - TIME * (0.9 + offset * 0.5) + offset);
	float foam = smoothstep(0.75, 1.0, flow) + smoothstep(0.85, 1.0, UV.y) * 0.8;
	float edge = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALBEDO = mix(tint.rgb, vec3(1.0), foam * 0.7);
	ALPHA = tint.a * edge * (0.75 + 0.25 * foam);
}
"""


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	var body := StaticBody3D.new()
	add_child(body)
	var parts := []
	parts.append_array(_cliff(rng, body))
	parts.append_array(_pond_rocks(rng, body))
	parts.append_array(_lily_pads(rng))
	add_child(MeshKit.instance(parts))
	_build_water()
	_build_mist()

	var nest := DUST_NEST.new()
	nest.position = Vector3(CENTER.x, 2.2, CLIFF_Z + 5.2)
	add_child(nest)


## Yar: üst üste yığılmış yumuşak kayalar; tepeleri yosunlu.
func _cliff(rng: RandomNumberGenerator, body: StaticBody3D) -> Array:
	var stone := [MeshKit.toon(Color(0.68, 0.6, 0.78), 0.2), MeshKit.toon(Color(0.6, 0.54, 0.72), 0.2)]
	var moss := MeshKit.toon(Color(0.55, 0.8, 0.5), 0.3)
	var parts := []
	for row in 4:
		var y := 1.5 + row * 3.4
		var count := 9 - row
		for i in count:
			var x := CENTER.x - 16.0 + (32.0 / (count - 1)) * i + rng.randf_range(-1.0, 1.0)
			var r := rng.randf_range(3.2, 4.4) * (1.0 - row * 0.08)
			var pos := Vector3(x, y, CLIFF_Z + rng.randf_range(-1.5, 1.0) - row * 0.6)
			parts.append(MeshKit.part(MeshKit.sphere(1), stone[(row + i) % 2], pos, Vector3(2.0, 1.6, 1.8) * r))
			if row == 3:
				parts.append(MeshKit.part(MeshKit.sphere(1), moss, pos + Vector3(0, r * 0.7, 0), Vector3(1.8, 0.5, 1.6) * r))
			_add_sphere_collision(body, pos, r * 0.85)
	# Yarın tepesindeki küçük dere ve kıyısındaki çiçekler.
	var petal := MeshKit.toon(Color(1.0, 0.6, 0.8), 0.3)
	var center := MeshKit.toon(Color(1.0, 0.85, 0.35))
	var stem := MeshKit.toon(Color(0.42, 0.72, 0.4))
	for i in 10:
		var pos := Vector3(CENTER.x + rng.randf_range(-12, 12), CLIFF_HEIGHT + 0.6, CLIFF_Z - rng.randf_range(2, 6))
		if absf(pos.x - CENTER.x) < 3.0:
			continue
		parts.append_array(MeshKit.moved(MeshKit.flower("daisy", petal, center, stem, 0.5),
			Transform3D(Basis(Vector3.UP, rng.randf() * TAU), pos)))
	return parts


func _pond_rocks(rng: RandomNumberGenerator, body: StaticBody3D) -> Array:
	var stone := MeshKit.toon(Color(0.74, 0.68, 0.82), 0.2)
	var parts := []
	var pond := Vector3(CENTER.x, 0, CLIFF_Z + 11.0)
	for i in 14:
		var angle := TAU * i / 14 + rng.randf_range(-0.1, 0.1)
		# Gölün dereye açılan tarafını boş bırak.
		if sin(angle) > 0.85:
			continue
		var pos := pond + Vector3(cos(angle), 0, sin(angle)) * (POND_RADIUS + 0.4)
		var size := rng.randf_range(0.9, 1.6)
		parts.append(MeshKit.pebble(rng, stone, pos, size))
	return parts


func _lily_pads(rng: RandomNumberGenerator) -> Array:
	var pad := MeshKit.toon(Color(0.45, 0.75, 0.45), 0.2)
	var petal := MeshKit.toon(Color(1.0, 0.75, 0.88), 0.3)
	var center := MeshKit.toon(Color(1.0, 0.88, 0.4))
	var parts := []
	var pond := Vector3(CENTER.x, 0.1, CLIFF_Z + 11.0)
	for i in 7:
		var angle := rng.randf() * TAU
		var pos := pond + Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(2.5, POND_RADIUS - 1.0)
		var size := rng.randf_range(0.7, 1.1)
		parts.append(MeshKit.part(MeshKit.cylinder(1.0, 14), pad, pos, Vector3(size, 0.05, size)))
		if i % 2 == 0:
			parts.append_array(MeshKit.moved(MeshKit.tulip(petal, 6), Transform3D(Basis.from_scale(Vector3.ONE * 1.4), pos + Vector3(0, 0.05, 0))))
			parts.append(MeshKit.part(MeshKit.sphere(0), center, pos + Vector3(0, 0.12, 0), Vector3.ONE * 0.1))
	return parts


func _build_water() -> void:
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.55, 0.85, 1.0, 0.65)
	water.metallic_specular = 1.0
	water.roughness = 0.05
	water.rim_enabled = true

	var pond := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = POND_RADIUS
	disk.bottom_radius = POND_RADIUS
	disk.height = 0.05
	disk.radial_segments = 32
	disk.material = water
	pond.mesh = disk
	pond.position = Vector3(CENTER.x, 0.04, CLIFF_Z + 11.0)
	add_child(pond)

	# Yarın tepesinden şelaleye akan dere.
	var top_stream := MeshInstance3D.new()
	var strip := PlaneMesh.new()
	strip.size = Vector2(FALL_WIDTH - 1.0, 14.0)
	strip.material = water
	top_stream.mesh = strip
	top_stream.position = Vector3(CENTER.x, CLIFF_HEIGHT + 0.4, CLIFF_Z - 4.0)
	add_child(top_stream)

	var shader := Shader.new()
	shader.code = WATERFALL_SHADER
	var fall_mat := ShaderMaterial.new()
	fall_mat.shader = shader
	var fall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(FALL_WIDTH, CLIFF_HEIGHT + 0.5)
	quad.material = fall_mat
	fall.mesh = quad
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.position = Vector3(CENTER.x, (CLIFF_HEIGHT + 0.5) * 0.5, CLIFF_Z + 6.5)
	add_child(fall)


func _build_mist() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	# Yumuşak kenarlı yuvarlak sis lekesi (kare görünmesin).
	var soft := Gradient.new()
	soft.set_color(0, Color(1, 1, 1, 1))
	soft.set_color(1, Color(1, 1, 1, 0))
	var blob := GradientTexture2D.new()
	blob.gradient = soft
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(0.5, 0.0)
	blob.width = 64
	blob.height = 64
	mat.albedo_texture = blob
	var puff := QuadMesh.new()
	puff.size = Vector2(1.2, 1.2)
	puff.material = mat
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var mist := CPUParticles3D.new()
	mist.amount = 40
	mist.lifetime = 2.5
	mist.mesh = puff
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(FALL_WIDTH * 0.5, 0.2, 0.6)
	mist.position = Vector3(CENTER.x, 0.4, CLIFF_Z + 7.0)
	mist.direction = Vector3(0, 1, 1)
	mist.spread = 40.0
	mist.initial_velocity_min = 0.5
	mist.initial_velocity_max = 1.4
	mist.gravity = Vector3.ZERO
	mist.scale_amount_min = 1.0
	mist.scale_amount_max = 2.5
	mist.color_ramp = fade
	add_child(mist)


func _add_sphere_collision(body: StaticBody3D, pos: Vector3, radius: float) -> void:
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	shape.position = pos
	body.add_child(shape)
