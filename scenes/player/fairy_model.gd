class_name FairyModel
extends Node3D
## Peri görünümü: oyuncu ve köylü periler bu sahneyi paylaşır.
## Görünüm (saç modeli/rengi, elbise, kanat, göz, aksesuar) apply_appearance() ile
## ayarlanır; kanat çırpma, süzülme ve el sallama da burada.

const DEFAULT_APPEARANCE := {
	"hair_style": "bun",
	"hair_color": Color(0.98, 0.74, 0.32),
	"dress_style": "classic",
	"dress_color": Color(1, 0.48, 0.74),
	"wing_style": "butterfly",
	"wing_color": Color(1.15, 0.95, 1.3, 0.45),
	"eye_color": Color(0.32, 0.18, 0.42),
	"accessory": "none",
}
const HAIR_STYLES := ["bun", "twin", "ponytail", "long"]
const DRESS_STYLES := ["classic", "tutu", "leaf"]
const WING_STYLES := ["butterfly", "dragonfly", "round"]
const ACCESSORIES := ["none", "tiara", "flower", "bow"]
## Kanat biçimleri: [üst kanat konum, üst ölçek, alt kanat konum, alt ölçek] (sağ taraf için).
const WING_SHAPES := {
	"butterfly": [Vector3(0.24, 0.14, 0), Vector2(0.42, 0.6), Vector3(0.17, -0.14, 0), Vector2(0.26, 0.34)],
	"dragonfly": [Vector3(0.32, 0.1, 0), Vector2(0.64, 0.2), Vector3(0.28, -0.04, 0), Vector2(0.54, 0.16)],
	"round": [Vector3(0.25, 0.18, 0), Vector2(0.5, 0.5), Vector3(0.19, -0.12, 0), Vector2(0.34, 0.3)],
}

## 0 = havada duruyor, 1 = tam hızla uçuyor. Sahibi her kare günceller.
var speed_factor := 0.0
var appearance := DEFAULT_APPEARANCE.duplicate()

@onready var _wing_left: Node3D = $WingPivotL
@onready var _wing_right: Node3D = $WingPivotR
@onready var _shoulder_right: Node3D = $ShoulderR

var _time := randf() * TAU
var _rest_arm_angle := 0.0
var _wave_tween: Tween
var _extras: MeshInstance3D


func _ready() -> void:
	_rest_arm_angle = _shoulder_right.rotation.z
	_rebuild()


func _process(delta: float) -> void:
	_time += delta
	position.y = sin(_time * 2.5) * 0.08
	var flap := sin(_time * lerpf(14.0, 24.0, speed_factor)) * 0.5
	_wing_left.rotation.y = 0.35 + flap
	_wing_right.rotation.y = -0.35 - flap
	rotation.x = lerpf(rotation.x, -0.25 * speed_factor, 1.0 - exp(-5.0 * delta))


## Verilen alanları değiştirir, verilmeyenler olduğu gibi kalır.
func apply_appearance(changes: Dictionary) -> void:
	appearance.merge(changes, true)
	if is_node_ready():
		_rebuild()


func set_colors(dress: Color, hair: Color, wing: Color) -> void:
	apply_appearance({"dress_color": dress, "hair_color": hair, "wing_color": wing})


func wave() -> void:
	if _wave_tween and _wave_tween.is_running():
		return
	_wave_tween = create_tween()
	_wave_tween.tween_property(_shoulder_right, "rotation:z", 2.7, 0.25)
	for i in 3:
		_wave_tween.tween_property(_shoulder_right, "rotation:z", 2.3, 0.18)
		_wave_tween.tween_property(_shoulder_right, "rotation:z", 2.8, 0.18)
	_wave_tween.tween_property(_shoulder_right, "rotation:z", _rest_arm_angle, 0.3)


func _rebuild() -> void:
	# Malzemeler sahnede paylaşımlı; her peri kendi kopyasını alır.
	var dress := _tinted($Torso.mesh.material, appearance["dress_color"])
	var hair := _tinted($HairCap.mesh.material, appearance["hair_color"])
	var wing := _tinted($WingPivotL/UpperWing.material_override, appearance["wing_color"])
	var eye := _tinted($EyeL.material_override, appearance["eye_color"])
	for node in [$Torso, $Skirt]:
		node.material_override = dress
	for node in [$HairCap, $HairBack, $HairBun, $BangL, $BangR]:
		node.material_override = hair
	for node in [$EyeL, $EyeR]:
		node.material_override = eye
	for pivot in [_wing_left, _wing_right]:
		for node in pivot.get_children():
			node.material_override = wing
	_shape_wings()

	$HairBun.visible = appearance["hair_style"] == "bun"
	$Skirt.visible = appearance["dress_style"] == "classic"
	var parts := []
	parts.append_array(_hair_parts(hair))
	parts.append_array(_dress_parts(dress))
	parts.append_array(_accessory_parts())
	if _extras:
		_extras.queue_free()
		_extras = null
	if not parts.is_empty():
		_extras = MeshKit.instance(parts, false)
		add_child(_extras)


func _shape_wings() -> void:
	var shape: Array = WING_SHAPES[appearance["wing_style"]]
	for pivot in [_wing_left, _wing_right]:
		var side := -1.0 if pivot == _wing_left else 1.0
		var upper: Node3D = pivot.get_node("UpperWing")
		var lower: Node3D = pivot.get_node("LowerWing")
		upper.position = Vector3(shape[0].x * side, shape[0].y, 0)
		upper.scale = Vector3(shape[1].x, shape[1].y, 0.03)
		lower.position = Vector3(shape[2].x * side, shape[2].y, 0)
		lower.scale = Vector3(shape[3].x, shape[3].y, 0.03)


func _hair_parts(hair: Material) -> Array:
	match appearance["hair_style"]:
		"twin":
			return [
				MeshKit.part(MeshKit.sphere(1), hair, Vector3(-0.2, 0.58, 0.07), Vector3.ONE * 0.16),
				MeshKit.part(MeshKit.sphere(1), hair, Vector3(0.2, 0.58, 0.07), Vector3.ONE * 0.16),
			]
		"ponytail":
			var parts := [MeshKit.part(MeshKit.sphere(1), hair, Vector3(0, 0.6, 0.2), Vector3.ONE * 0.12)]
			parts.append_array(MeshKit.stalk([Vector3(0, 0.6, 0.24), Vector3(0, 0.5, 0.35),
				Vector3(0, 0.32, 0.37), Vector3(0, 0.16, 0.31)], 0.075, 0.035, hair))
			parts.append(MeshKit.part(MeshKit.sphere(1), hair, Vector3(0, 0.14, 0.3), Vector3.ONE * 0.07))
			return parts
		"long":
			return [
				MeshKit.part(MeshKit.sphere(1), hair, Vector3(0, 0.28, 0.1), Vector3(0.44, 0.62, 0.26)),
				MeshKit.part(MeshKit.sphere(1), hair, Vector3(-0.19, 0.32, -0.03), Vector3(0.1, 0.32, 0.1)),
				MeshKit.part(MeshKit.sphere(1), hair, Vector3(0.19, 0.32, -0.03), Vector3(0.1, 0.32, 0.1)),
			]
	return []


func _dress_parts(dress: StandardMaterial3D) -> Array:
	var light: StandardMaterial3D = dress.duplicate()
	light.albedo_color = dress.albedo_color.lerp(Color.WHITE, 0.35)
	match appearance["dress_style"]:
		"tutu":
			# Kabarık, katmanlı kısa etek.
			return [
				MeshKit.part(MeshKit.sphere(1), dress, Vector3(0, -0.08, 0), Vector3(0.62, 0.2, 0.62)),
				MeshKit.part(MeshKit.sphere(1), light, Vector3(0, -0.15, 0), Vector3(0.56, 0.16, 0.56)),
				MeshKit.part(MeshKit.torus(0.4), light, Vector3(0, -0.05, 0), Vector3(0.6, 0.3, 0.6)),
			]
		"leaf":
			# Tinkerbell usulü: bele dizilmiş, aşağı ve dışa açılan yapraklar.
			var parts := []
			for i in 8:
				var angle := TAU * i / 8
				var dir := Vector3(cos(angle) * 0.5, -1.0, sin(angle) * 0.5).normalized()
				# Önce yaprağın yassı yüzünü dışa çevir, sonra aşağı-dışa doğru eğ.
				var basis := Basis(Quaternion(Vector3.UP, dir)) * Basis(Vector3.UP, PI / 2 - angle) \
					* Basis.from_scale(Vector3(0.14, 0.42, 0.05))
				parts.append([MeshKit.sphere(1), Transform3D(basis, Vector3(0, 0.0, 0) + dir * 0.19), dress if i % 2 == 0 else light])
			return parts
	return []


func _accessory_parts() -> Array:
	match appearance["accessory"]:
		"tiara":
			var gold := MeshKit.toon(Color(1.0, 0.85, 0.4), 0.4)
			var gem := MeshKit.glow(Color(2.0, 1.1, 1.6))
			return [
				MeshKit.part(MeshKit.torus(0.25), gold, Vector3(0, 0.62, 0), Vector3(0.38, 0.2, 0.38)),
				MeshKit.part(MeshKit.cylinder(0.0, 6), gold, Vector3(-0.08, 0.68, -0.15), Vector3(0.05, 0.09, 0.05)),
				MeshKit.part(MeshKit.cylinder(0.0, 6), gold, Vector3(0, 0.71, -0.17), Vector3(0.06, 0.13, 0.06)),
				MeshKit.part(MeshKit.cylinder(0.0, 6), gold, Vector3(0.08, 0.68, -0.15), Vector3(0.05, 0.09, 0.05)),
				MeshKit.part(MeshKit.sphere(0), gem, Vector3(0, 0.66, -0.185), Vector3.ONE * 0.05),
			]
		"flower":
			var petal := MeshKit.toon(Color(1.0, 0.97, 0.98), 0.3)
			var center := MeshKit.toon(Color(1.0, 0.8, 0.3), 0.3)
			return MeshKit.moved(MeshKit.daisy(petal, center),
				Transform3D(Basis.from_euler(Vector3(0, -0.4, -1.2)) * Basis.from_scale(Vector3.ONE * 0.9), Vector3(0.17, 0.6, -0.05)))
		"bow":
			var ribbon := MeshKit.toon(Color(1.0, 0.45, 0.65), 0.35)
			return [
				MeshKit.part(MeshKit.sphere(1), ribbon, Vector3(-0.08, 0.64, 0.17), Vector3(0.13, 0.08, 0.05), Vector3(0, 0, 0.4)),
				MeshKit.part(MeshKit.sphere(1), ribbon, Vector3(0.08, 0.64, 0.17), Vector3(0.13, 0.08, 0.05), Vector3(0, 0, -0.4)),
				MeshKit.part(MeshKit.sphere(0), ribbon, Vector3(0, 0.63, 0.19), Vector3.ONE * 0.055),
			]
	return []


func _tinted(source: StandardMaterial3D, color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = source.duplicate()
	mat.albedo_color = color
	return mat
