extends Node3D
## Her yeni mantar eve bir köylü peri taşınır: rastgele isim, yetenek ve renklerle
## kapının önünde belirir, el sallar ve kendini tanıtır.
## Ayrıca oyuncuya en yakın etkileşimli şeyi (peri, bahçe...) bulur ve E tuşunu yönetir.
## "interactables" grubundakiler can_interact(), interaction_prompt() ve interact() sağlar.

const VILLAGER := preload("res://scenes/npc/villager.tscn")
const NAMES := ["Papatya", "Işıltı", "Gül", "Minik", "Yonca", "Bulut", "Sedef", "Nane", "Lale", "İnci"]
const HAIR_COLORS := [
	Color(0.55, 0.35, 0.25), Color(0.25, 0.18, 0.2), Color(0.95, 0.55, 0.3),
	Color(0.98, 0.9, 0.7), Color(0.85, 0.45, 0.6),
]
const WING_COLORS := [
	Color(1.0, 1.1, 1.3, 0.45), Color(1.2, 1.0, 1.25, 0.45), Color(1.0, 1.25, 1.1, 0.45),
]
const INTERACT_DISTANCE := 4.0

var _names_left: Array = NAMES.duplicate()
var _talent_counts := {}
var _nearest: Node3D
var _prompt := ""
var _player: Node3D


func _ready() -> void:
	_names_left.shuffle()
	for id in GameManager.TALENTS:
		_talent_counts[id] = 0
	GameManager.building_built.connect(_on_building_built)


func _process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	var nearest: Node3D = null
	var best := INTERACT_DISTANCE
	for thing: Node3D in get_tree().get_nodes_in_group("interactables"):
		if not thing.can_interact():
			continue
		var dist := thing.global_position.distance_to(_player.global_position)
		if dist < best:
			best = dist
			nearest = thing
	_nearest = nearest
	# İpucu metni değişebilir (ör. bahçe sulanınca), her karede kontrol et.
	var text: String = nearest.interaction_prompt() if nearest and not GameManager.ui_open else ""
	if text != _prompt:
		_prompt = text
		GameManager.prompt_changed.emit(text)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _nearest and not GameManager.ui_open:
		_nearest.interact()
		get_viewport().set_input_as_handled()


func _on_building_built(id: String, building: Node3D) -> void:
	if id != "mushroom_house":
		return
	var villager_name: String = _names_left.pop_back() if not _names_left.is_empty() \
		else "Peri %d" % (GameManager.get_stat("villagers") + 1)
	var talent := _pick_talent()
	var talent_color: Color = GameManager.TALENTS[talent]["color"]

	var villager: Villager = VILLAGER.instantiate()
	villager.villager_name = villager_name
	villager.talent = talent
	villager.dress_color = talent_color.lerp(Color.WHITE, 0.15)
	villager.hair_color = HAIR_COLORS.pick_random()
	villager.wing_color = WING_COLORS.pick_random()
	villager.styles = {
		"hair_style": FairyModel.HAIR_STYLES.pick_random(),
		"dress_style": FairyModel.DRESS_STYLES.pick_random(),
		"wing_style": FairyModel.WING_STYLES.pick_random(),
		"accessory": FairyModel.ACCESSORIES.pick_random() if randf() < 0.6 else "none",
	}
	# Kapı evin +Z yönünde; peri kapının önünde, biraz havada belirir.
	var door_dir := building.global_transform.basis.z.normalized()
	villager.position = building.global_position + door_dir * 2.8 + Vector3.UP * 1.0
	add_child(villager)
	villager.hold_greeting(6.0)

	GameManager.record("villagers")
	GameManager.notify("%s köye taşındı!" % villager_name)
	var talent_name: String = GameManager.TALENTS[talent]["name"]
	get_tree().create_timer(0.9).timeout.connect(func():
		villager.visual.wave()
		villager.say("Merhaba %s! Ben %s.\nYeteneğim: %s. Yeni evime bayıldım!" % [GameManager.player_name, villager_name, talent_name])
	)


# Köyde yetenekler dengeli dağılsın: en az bulunan yeteneklerden biri seçilir.
func _pick_talent() -> String:
	var lowest: int = _talent_counts.values().min()
	var candidates := _talent_counts.keys().filter(func(id): return _talent_counts[id] == lowest)
	var talent: String = candidates.pick_random()
	_talent_counts[talent] += 1
	return talent
