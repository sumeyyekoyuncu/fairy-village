extends Node3D
## Bina yerleştirme: BuildMenu'den seçilen binanın hayalet önizlemesini
## perinin önünde gösterir; sol tıkla toz harcayıp inşa eder, sağ tıkla iptal.
## Her yeni binanın çevresine çiçek ve küçük ağaçlar filizlenir.

@export var player_path: NodePath
@export var build_menu_path: NodePath
@export var place_distance := 6.0
@export var building_spacing := 4.5
@export var obstacle_spacing := 7.0
@export var flora_count := 8

const FLOWER_COLORS := [
	Color(1.0, 0.42, 0.68),  # pembe
	Color(0.68, 0.45, 1.0),  # mor
	Color(1.0, 0.82, 0.25),  # sarı
	Color(1.0, 0.58, 0.38),  # turuncu
]

const TREE_PALETTES := [
	[Color(1.0, 0.56, 0.76), Color(1.0, 0.68, 0.84)],
	[Color(0.5, 0.8, 0.48), Color(0.62, 0.86, 0.52)],
	[Color(0.72, 0.56, 1.0), Color(0.82, 0.68, 1.0)],
]

var _player: Node3D
var _ghost: Node3D
var _ghost_meshes: Array[MeshInstance3D] = []
var _current_id := ""
var _valid := false
var _mat_ok: StandardMaterial3D
var _mat_bad: StandardMaterial3D


func _ready() -> void:
	_player = get_node(player_path)
	get_node(build_menu_path).building_selected.connect(start_placement)
	_mat_ok = _make_ghost_material(Color(0.55, 1.0, 0.65, 0.45))
	_mat_bad = _make_ghost_material(Color(1.0, 0.45, 0.45, 0.45))


func start_placement(id: String) -> void:
	cancel_placement()
	var data: Dictionary = GameManager.BUILDINGS[id]
	var cost := GameManager.building_cost(id)
	if not GameManager.can_afford(cost):
		GameManager.notify("Yeterli ışık tozu yok! %s için %d toz gerekli." % [data["name"], cost])
		return
	_current_id = id
	_ghost = load(data["scene"]).instantiate()
	# Bazı binalar modelini _ready'de kurar; önizleme sahneye eklendikten sonra hazırlanır.
	add_child(_ghost)
	_prepare_ghost(_ghost)
	_update_ghost()
	GameManager.notify("Sol tık: yerleştir  ·  Sağ tık: iptal")


func cancel_placement() -> void:
	if _ghost:
		_ghost.queue_free()
	_ghost = null
	_ghost_meshes.clear()
	_current_id = ""


func _process(_delta: float) -> void:
	if _ghost:
		_update_ghost()


func _unhandled_input(event: InputEvent) -> void:
	if _ghost == null or not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_confirm_placement()
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		cancel_placement()
		GameManager.notify("İnşa iptal edildi")
		get_viewport().set_input_as_handled()


func _update_ghost() -> void:
	var forward := Vector3.FORWARD
	var camera := get_viewport().get_camera_3d()
	if camera:
		forward = -camera.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	forward = forward.normalized()

	var pos := _player.global_position + forward * place_distance
	pos.y = 0.0
	_ghost.global_position = pos
	# Kapı (+Z) periye dönük olsun.
	_ghost.rotation.y = atan2(-forward.x, -forward.z)

	var cost := GameManager.building_cost(_current_id)
	_valid = _is_spot_free(pos) and GameManager.can_afford(cost)
	var mat := _mat_ok if _valid else _mat_bad
	for mesh in _ghost_meshes:
		mesh.material_override = mat


func _confirm_placement() -> void:
	if not _valid:
		GameManager.notify("Buraya inşa edilemez!")
		return
	var data: Dictionary = GameManager.BUILDINGS[_current_id]
	if not GameManager.spend_dust(GameManager.building_cost(_current_id)):
		GameManager.notify("Yeterli ışık tozu yok!")
		return

	var building: Node3D = load(data["scene"]).instantiate()
	add_child(building)
	building.global_transform = _ghost.global_transform
	building.add_to_group("buildings")
	building.set_meta("building_id", _current_id)
	_pop_in(building.get_node_or_null("Model"), Vector3.ONE, 0.0)
	_spawn_flora(building.global_position)
	GameManager.notify("%s inşa edildi!" % data["name"])
	GameManager.report_building(_current_id, building)
	GameManager.gain_xp("building")
	if _current_id == "flower_garden":
		GameManager.gain_xp("garden_built")
	cancel_placement()


func _is_spot_free(pos: Vector3) -> bool:
	for building in get_tree().get_nodes_in_group("buildings"):
		if _flat_distance(building.global_position, pos) < building_spacing:
			return false
	for obstacle in get_tree().get_nodes_in_group("obstacles"):
		if _flat_distance(obstacle.global_position, pos) < obstacle_spacing:
			return false
	return true


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _prepare_ghost(node: Node) -> void:
	if node is MeshInstance3D:
		_ghost_meshes.append(node)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif node is CollisionObject3D:
		node.collision_layer = 0
		node.collision_mask = 0
	elif node is CollisionShape3D:
		node.disabled = true
	elif node is Light3D:
		node.visible = false
	elif node is GPUParticles3D or node is CPUParticles3D:
		node.emitting = false
	for child in node.get_children():
		_prepare_ghost(child)


func _make_ghost_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat


func _pop_in(node: Node3D, final_scale: Vector3, delay: float) -> void:
	if node == null:
		return
	node.scale = Vector3.ONE * 0.01
	var tween := node.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_property(node, "scale", final_scale, 0.45) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Bina çevresinde filizlenen bitkiler ---

func _spawn_flora(center: Vector3) -> void:
	for i in flora_count * GameManager.flora_bonus():
		var is_tree := randf() < 0.15
		var angle := randf() * TAU
		var dist := randf_range(4.5, 6.5) if is_tree else randf_range(2.8, 5.0)
		var plant := _make_tree() if is_tree else _make_flower(FLOWER_COLORS.pick_random())
		add_child(plant)
		plant.global_position = center + Vector3(cos(angle), 0.0, sin(angle)) * dist
		plant.rotation.y = randf() * TAU
		_pop_in(plant, Vector3.ONE * randf_range(0.8, 1.3), 0.3 + i * 0.08)


## Bir-üç çiçekten oluşan küçük öbek.
func _make_flower(color: Color) -> Node3D:
	var petal := MeshKit.toon(color, 0.35)
	var stem := MeshKit.toon(Color(0.42, 0.72, 0.4))
	var center := MeshKit.toon(Color(1.0, 0.85, 0.35))
	var kind: String = ["daisy", "tulip", "puff"].pick_random()
	var parts := []
	for i in randi_range(1, 3):
		var offset := Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)) if i > 0 else Vector3.ZERO
		var flower := MeshKit.flower(kind, petal, center, stem, randf_range(0.45, 0.7))
		parts.append_array(MeshKit.moved(flower, Transform3D(Basis(Vector3.UP, randf() * TAU), offset)))
	var node := Node3D.new()
	node.add_child(MeshKit.instance(parts, false))
	return node


func _make_tree() -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var leaves: Array = TREE_PALETTES.pick_random().map(func(c): return MeshKit.toon(c, 0.3))
	var tree := MeshKit.blossom_tree(rng, rng.randf_range(2.6, 3.4), MeshKit.toon(Color(0.58, 0.42, 0.33), 0.15),
		leaves, MeshKit.toon(Color(1.0, 0.97, 0.98), 0.3))
	var node := Node3D.new()
	node.add_child(MeshKit.instance(tree["parts"]))
	return node