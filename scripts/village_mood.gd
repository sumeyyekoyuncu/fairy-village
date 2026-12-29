extends Node
## Köy mutluluğu: köylülerin kalpleri, köydeki periler, bahçeler ve fenerlerden
## 0-100 arası bir puan hesaplar. Puan arttıkça köy seviye atlar (Sakin → Masalsı);
## dünya da buna tepki verir (çiçekler açar, kelebekler çoğalır, ışıklar parlar).

const LEVELS := [
	{"name": "Sakin", "min": 0},
	{"name": "Neşeli", "min": 20},
	{"name": "Mutlu", "min": 40},
	{"name": "Çok Mutlu", "min": 60},
	{"name": "Masalsı", "min": 80},
]
## Her yeni seviyeye ilk kez ulaşınca verilen ödül (seviye başına).
const LEVEL_REWARD := 20
const UPDATE_INTERVAL := 1.0

var _timer := 0.0
var _best_level := 0


func _ready() -> void:
	_recalculate()


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = UPDATE_INTERVAL
		_recalculate()


## Puanın parçaları; HUD ve testler de okuyabilsin diye ayrı.
func breakdown() -> Dictionary:
	var hearts := 0
	var villagers := 0
	var waiting_wishes := 0
	for v: Villager in get_tree().get_nodes_in_group("villagers"):
		if v.is_guide:
			continue
		villagers += 1
		hearts += v.hearts
		if not v.wish.is_empty():
			waiting_wishes += 1
	var gardens := 0
	var watered := 0
	var lanterns := 0
	for building: Node3D in get_tree().get_nodes_in_group("buildings"):
		match building.get_meta("building_id", ""):
			"flower_garden":
				gardens += 1
				if building.is_watered():
					watered += 1
			"lantern":
				lanterns += 1
	return {
		"hearts": mini(hearts * 3, 50),
		"villagers": mini(villagers * 5, 20),
		"gardens": mini(gardens * 5, 15),
		"lanterns": mini(lanterns * 4, 12),
		"watered": mini(watered * 4, 12),
		"rainbow": 5 if GameManager.weather == "rainbow" else 0,
		"wishes": -mini(waiting_wishes * 2, 10),
	}


func _recalculate() -> void:
	var score := 0
	for value in breakdown().values():
		score += value
	score = clampi(score, 0, 100)
	var level := 0
	for i in LEVELS.size():
		if score >= LEVELS[i]["min"]:
			level = i
	var changed: bool = level != GameManager.mood_level
	GameManager.happiness = score / 100.0
	GameManager.mood_level = level
	GameManager.mood_name = LEVELS[level]["name"]
	if changed:
		GameManager.mood_changed.emit(level, GameManager.mood_name)
	GameManager.record_max("mood_level", level)

	# Bir seviyeye ilk kez ulaşıldıysa kutla ve ödül ver.
	if level > _best_level:
		_best_level = level
		var reward := LEVEL_REWARD * level
		GameManager.add_dust(reward)
		GameManager.notify("Köy artık %s! (+%d ışık tozu)" % [GameManager.mood_name, reward])
		var player := get_tree().get_first_node_in_group("player")
		if player:
			player.celebrate()
