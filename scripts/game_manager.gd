extends Node
## Global oyun durumu (autoload: GameManager).
## Işık tozu bakiyesi, bina tanımları, peri yetenekleri ve input haritası burada tutulur.

signal dust_changed(amount: int)
signal message(text: String)
signal stat_changed(stat: String, value: int)
signal building_built(id: String, building: Node3D)
signal dialogue(speaker: String, text: String)
signal talent_chosen(id: String)
## Oyuncu bir köylüyle selamlaştı ya da konuştu ("selam ilet" dilekleri bunu dinler).
signal villager_met(villager_name: String)
## Ekranın altındaki "E: ..." ipucu; boş metin gizler.
signal prompt_changed(text: String)
signal day_started(day: int)
signal night_started
signal weather_changed(state: String)
signal mood_changed(level: int, mood: String)
signal talent_xp_changed(xp: int, level: int)
signal region_discovered(region_name: String)
## Mini oyunların ekranın üstündeki durum yazısı; boş metin gizler.
signal minigame_status(text: String)

const BUILDINGS := {
	"mushroom_house": {
		"name": "Mantar Ev",
		"cost": 50,
		"scene": "res://scenes/buildings/mushroom_house.tscn",
	},
	"flower_garden": {
		"name": "Çiçek Bahçesi",
		"cost": 30,
		"scene": "res://scenes/buildings/flower_garden.tscn",
	},
	"lantern": {
		"name": "Işık Feneri",
		"cost": 70,
		"scene": "res://scenes/buildings/lantern.tscn",
	},
}

## Pixie Hollow'daki gibi her perinin bir yeteneği var. Oyuncunun yeteneği
## oyun tarzını değiştirir; köylülerin yeteneği elbise rengini ve dileklerini belirler.
const TALENTS := {
	"light": {
		"name": "Işık Perisi",
		"description": "Işık tozları sana iki kat uzaktan süzülür.",
		"you_are": "Demek sen bir ışık perisisin! Tozlar sana bayılacak.",
		"level_up": "Mıknatısın güçlendi, tozlar daha da uzaktan geliyor.",
		"color": Color(1.0, 0.82, 0.3),
	},
	"garden": {
		"name": "Bahçe Perisi",
		"description": "Çiçek bahçeleri daha ucuz, binaların çevresinde iki kat çiçek açar.",
		"you_are": "Demek sen bir bahçe perisisin! Köyümüz çiçek açacak.",
		"level_up": "Bahçeler daha ucuz, binaların çevresinde daha çok çiçek açıyor.",
		"color": Color(0.5, 0.85, 0.5),
	},
	"wind": {
		"name": "Rüzgâr Perisi",
		"description": "Rüzgârla dostsun: çok daha hızlı uçarsın.",
		"you_are": "Demek sen bir rüzgâr perisisin! Seni yakalamak zor olacak.",
		"level_up": "Kanatların güçlendi, artık daha da hızlı uçuyorsun.",
		"color": Color(0.6, 0.7, 1.0),
	},
	"tinker": {
		"name": "Tamirci Peri",
		"description": "Elin her işe yatkın: tüm binalar %20 daha ucuz.",
		"you_are": "Demek sen bir tamirci perisin! Köyü birlikte inşa edeceğiz.",
		"level_up": "Ustalaştın: binalar artık daha da ucuz.",
		"color": Color(1.0, 0.62, 0.4),
	},
}

## Yetenek deneyimi: her olay hangi yetenek için kaç XP verir. "wish" hepsine verir.
const TALENT_XP := {
	"light": {"dust": 1, "night_dust": 1, "rainbow_dust": 4},
	"garden": {"garden_built": 12, "watering_note": 2, "watering_done": 6},
	"wind": {"ring": 2, "race_finish": 10},
	"tinker": {"building": 8},
}
const WISH_XP := 4
## Seviye 2, 3, 4, 5 için gereken toplam XP.
const LEVEL_XP := [25, 70, 140, 240]
const MAX_TALENT_LEVEL := 5

var dust := 0
## Bir menü açıkken true olur; peri hareketi ve fare yakalama durur.
var ui_open := false
## Görevlerin takip ettiği sayaçlar: "dust_orbs", "built_<id>", "greeted",
## "villagers", "wishes_granted", "max_hearts".
var stats := {}
## Oyuncunun seçtiği yetenek (TALENTS anahtarı); seçilene kadar boş.
var talent := ""
var talent_xp := 0
var talent_level := 1
## Perini Yarat ekranında seçilen isim ve görünüm (FairyModel.apply_appearance biçimi).
var player_name := "Peri"
var appearance := {}

# Zaman ve hava: DayNight ve Weather düğümleri günceller, diğerleri okur.
var hour := 9.0
var day := 1
## 0 = tam gündüz, 1 = tam gece; şafak ve alacakaranlıkta arada.
var night_amount := 0.0
## 0 = açık hava, 1 = tam yağmur.
var rain_amount := 0.0
## "clear", "rain" ya da "rainbow".
var weather := "clear"

# Köy mutluluğu: VillageMood günceller.
## 0-1 arası puan (0-100'ün yüzdesi).
var happiness := 0.0
var mood_level := 0
var mood_name := "Sakin"


func _ready() -> void:
	_setup_input_map()


func add_dust(amount: int) -> void:
	dust += amount
	dust_changed.emit(dust)


func can_afford(cost: int) -> bool:
	return dust >= cost


func spend_dust(cost: int) -> bool:
	if not can_afford(cost):
		return false
	dust -= cost
	dust_changed.emit(dust)
	return true


func notify(text: String) -> void:
	message.emit(text)


## Dünyadan toplanan toz (görev ödülleri add_dust ile gelir, sayılmaz).
func collect_dust(amount: int) -> void:
	add_dust(amount)
	record("dust_orbs")


func report_building(id: String, building: Node3D) -> void:
	building_built.emit(id, building)
	record("built_" + id)


func record(stat: String, amount := 1) -> void:
	stats[stat] = get_stat(stat) + amount
	stat_changed.emit(stat, stats[stat])


## Sayaç yalnızca yeni değer daha büyükse güncellenir (ör. en yüksek kalp sayısı).
func record_max(stat: String, value: int) -> void:
	if value > get_stat(stat):
		stats[stat] = value
		stat_changed.emit(stat, value)


func get_stat(stat: String) -> int:
	return stats.get(stat, 0)


func is_night() -> bool:
	return night_amount > 0.5


# --- Yetenekler ---

func choose_talent(id: String) -> void:
	talent = id
	talent_chosen.emit(id)


## Yeteneğe uygun bir şey yapıldı: XP ver, seviye atladıysa kutla.
func gain_xp(event: String) -> void:
	if talent == "":
		return
	var amount: int = WISH_XP if event == "wish" else TALENT_XP[talent].get(event, 0)
	if amount == 0 or talent_level >= MAX_TALENT_LEVEL:
		return
	talent_xp += amount
	var new_level := 1
	for threshold in LEVEL_XP:
		if talent_xp >= threshold:
			new_level += 1
	if new_level > talent_level:
		talent_level = new_level
		record_max("talent_level", talent_level)
		notify("%s seviyesi %d! %s" % [TALENTS[talent]["name"], talent_level, TALENTS[talent]["level_up"]])
		var player := get_tree().get_first_node_in_group("player")
		if player:
			player.celebrate()
	talent_xp_changed.emit(talent_xp, talent_level)


## Bir sonraki seviyeye ilerleme (0-1); son seviyede 1.
func level_progress() -> float:
	if talent_level >= MAX_TALENT_LEVEL:
		return 1.0
	var start: int = 0 if talent_level == 1 else LEVEL_XP[talent_level - 2]
	var end: int = LEVEL_XP[talent_level - 1]
	return float(talent_xp - start) / float(end - start)


func building_cost(id: String) -> int:
	var cost: int = BUILDINGS[id]["cost"]
	var bonus_levels := talent_level - 1
	if talent == "garden" and id == "flower_garden":
		cost = 20 - 2 * bonus_levels
	if talent == "tinker":
		cost = roundi(cost * (0.8 - 0.05 * bonus_levels))
	return cost


func magnet_bonus() -> float:
	return 2.0 + 0.25 * (talent_level - 1) if talent == "light" else 1.0


func speed_bonus() -> float:
	return 1.4 + 0.08 * (talent_level - 1) if talent == "wind" else 1.0


func flora_bonus() -> int:
	return 2 + (talent_level - 1) / 2 if talent == "garden" else 1


# Aksiyonlar kodda tanımlanıyor ki project.godot elle düzenlenebilir kalsın.
# Editörde Project Settings > Input Map'e eklenirse oradakiler önceliklidir.
func _setup_input_map() -> void:
	_add_action("move_forward", [KEY_W, KEY_UP])
	_add_action("move_back", [KEY_S, KEY_DOWN])
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("fly_up", [KEY_SPACE])
	_add_action("fly_down", [KEY_CTRL, KEY_C])
	_add_action("build_menu", [KEY_B])
	_add_action("interact", [KEY_E])
	# Test kısayolları: F3 basılıyken zaman hızlı akar, F4 yağmuru açar/kapatır.
	_add_action("debug_time", [KEY_F3])
	_add_action("debug_rain", [KEY_F4])


func _add_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)
