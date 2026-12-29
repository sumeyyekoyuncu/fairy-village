extends Node3D
## Bölgeler: oyuncu yeni bir bölgeye ilk kez girdiğinde büyük bir başlık çıkar
## ("Şelale Vadisi · Yeni bölge keşfedildi!"). Köyün kenarlarına bölgeleri gösteren
## tabelalar diker. İki gizli yuva da (ağaç tepesi, tepe) burada yerleştirilir.

const DUST_NEST := preload("res://scripts/dust_nest.gd")
const REGIONS := [
	{"id": "waterfall", "name": "Şelale Vadisi", "center": Vector3(32, 0, -70), "radius": 17.0},
	{"id": "forest", "name": "Fısıltı Ormanı", "center": Vector3(-58, 0, -12), "radius": 22.0},
	{"id": "cave", "name": "Kristal Mağara", "center": Vector3(58, 0, 42), "radius": 13.0},
]
## [konum, yazı, ok yönündeki bölge merkezi]
const SIGNS := [
	[Vector3(-22, 0, -6), "Fısıltı Ormanı", Vector3(-58, 0, -12)],
	[Vector3(22, 0, -32), "Şelale Vadisi", Vector3(32, 0, -70)],
	[Vector3(24, 0, 26), "Kristal Mağara", Vector3(58, 0, 42)],
]
## Bölgelerin dışındaki gizli yuvalar: yaşlı ağacın tepesi ve en yüksek tepe.
const EXTRA_NESTS := [Vector3(0, 18.6, -18), Vector3(-18, 12.6, -86)]

var _discovered := {}
var _player: Node3D


func _ready() -> void:
	for sign_data in SIGNS:
		_build_sign(sign_data[0], sign_data[1], sign_data[2])
	for pos in EXTRA_NESTS:
		var nest := DUST_NEST.new()
		nest.position = pos
		add_child(nest)


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	var p := _player.global_position
	for region in REGIONS:
		if _discovered.has(region["id"]):
			continue
		var c: Vector3 = region["center"]
		if Vector2(p.x - c.x, p.z - c.z).length() < region["radius"]:
			_discovered[region["id"]] = true
			GameManager.record("regions_discovered")
			GameManager.region_discovered.emit(region["name"])
			GameManager.gain_xp("ring")


## Ahşap direk, ok biçiminde tahta ve üstünde bölge adı.
func _build_sign(pos: Vector3, text: String, target: Vector3) -> void:
	var wood := MeshKit.toon(Color(0.68, 0.5, 0.38), 0.15)
	var board := MeshKit.toon(Color(0.95, 0.85, 0.7), 0.2)
	# Tahtanın uzun kenarı ve sivri ucu bölgeyi gösterir.
	var dir := Vector3(target.x - pos.x, 0, target.z - pos.z).normalized()
	var yaw := atan2(-dir.z, dir.x)
	var board_center := Vector3(0, 2.0, 0) + dir * 0.35
	var parts := [
		MeshKit.part(MeshKit.cylinder(0.85, 8), wood, Vector3(0, 1.1, 0), Vector3(0.18, 2.2, 0.18)),
		MeshKit.part(MeshKit.box(), board, board_center, Vector3(1.5, 0.42, 0.1), Vector3(0, yaw, 0)),
		# Ok ucu: 45° döndürülmüş kare, tahtanın ucunda baklava gibi durur.
		[MeshKit.box(), Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI / 4) * Basis.from_scale(Vector3(0.42, 0.42, 0.1)),
			board_center + dir * 0.75), board],
	]
	var node := MeshKit.instance(parts)
	node.position = pos
	add_child(node)

	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.008
	label.font_size = 40
	label.outline_size = 12
	label.modulate = Color(0.6, 0.2, 0.48)
	label.outline_modulate = Color.WHITE
	label.position = pos + Vector3(0, 2.75, 0)
	add_child(label)
