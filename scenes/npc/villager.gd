class_name Villager
extends Node3D
## Köyde yaşayan peri: evinin çevresinde süzülür; oyuncu yaklaşınca ona döner,
## el sallar ve konuşur. Ara sıra bir dilek tutar (başında "!"); dilekleri
## gerçekleştikçe kalpleri dolar ve mutlu periler oyuncuya toz biriktirir ("★").
## Rehber peri (is_guide) dilek tutmaz, güncel görevi anlatır.

const LINES := [
	"Merhaba! Bugün ışık tozları ne kadar parlak!",
	"Kelebekleri gördün mü? Çok tatlılar!",
	"Köyümüz her gün daha güzel oluyor.",
	"Evim çok rahat, teşekkür ederim!",
	"Çiçekleri koklamaya bayılıyorum.",
	"Bir gün birlikte şelaleye uçalım mı?",
	"Kanatlarım bugün pırıl pırıl!",
]
## Yeteneğe göre en sevilen dilek türü.
const FAVORITE_WISH := {
	"light": "build_lantern",
	"garden": "build_flower_garden",
	"wind": "say_hello",
	"tinker": "bring_dust",
}
const WISH_BUILDINGS := {
	"build_lantern": {"id": "lantern", "phrase": "bir ışık feneri"},
	"build_flower_garden": {"id": "flower_garden", "phrase": "bir çiçek bahçesi"},
}
const MAX_HEARTS := 5
const WISH_NEAR_DISTANCE := 12.0
const GIFT_INTERVAL := 30.0
const GIFT_MAX := 40
const GIFT_MIN_TO_GIVE := 5

@export var villager_name := "Peri"
@export var is_guide := false
@export var talent := ""
@export var dress_color := Color(0.6, 0.8, 1.0)
@export var hair_color := Color(0.6, 0.4, 0.3)
@export var wing_color := Color(1.1, 1.1, 1.3, 0.45)
## Saç/elbise/kanat modeli, göz rengi, aksesuar (FairyModel.apply_appearance biçimi).
@export var styles := {}
@export var wander_radius := 2.5
@export var move_speed := 1.4
@export var greet_distance := 3.5
@export var greet_cooldown := 12.0

@onready var visual: FairyModel = $Visual
@onready var name_label: Label3D = $NameLabel
@onready var bubble: Label3D = $Bubble
@onready var indicator: Label3D = $Indicator

var home := Vector3.ZERO
var hearts := 0
## Aktif dilek; boşsa dilek yok. {"type", "text", ...türe özel alanlar}
var wish := {}
var gift := 0
var _wish_timer := 10.0
var _gift_timer := 0.0
var _target := Vector3.ZERO
var _wait := 0.0
var _cooldown := 0.0
var _met_player := false
var _asleep := false
var _player: Node3D
var _bubble_tween: Tween


func _ready() -> void:
	add_to_group("villagers")
	add_to_group("interactables")
	home = position
	_target = home
	var look := {"dress_color": dress_color, "hair_color": hair_color, "wing_color": wing_color}
	if is_guide and styles.is_empty():
		# Bilge Lila: uzun beyaz saç ve küçük bir taç.
		look.merge({"hair_style": "long", "accessory": "tiara", "eye_color": Color(0.2, 0.35, 0.6)})
	look.merge(styles, true)
	visual.apply_appearance(look)
	bubble.hide()
	if not is_guide:
		GameManager.building_built.connect(_on_building_built)
		GameManager.villager_met.connect(_on_villager_met)
	_update_labels()


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	_cooldown -= delta
	if not is_guide:
		_tick_wishes_and_gifts(delta)
		if _update_sleep(delta):
			return

	var to_player := _player.global_position - global_position
	if to_player.length() < greet_distance:
		_face(to_player, delta)
		visual.speed_factor = 0.0
		if _cooldown <= 0.0:
			greet()
	else:
		_wander(delta)
	name_label.visible = to_player.length() < 15.0
	indicator.visible = name_label.visible and not bubble.visible and indicator.text != ""


func is_asleep() -> bool:
	return _asleep


func can_interact() -> bool:
	return not _asleep


func interaction_prompt() -> String:
	return "E: %s ile konuş" % villager_name


## Gece eve döner ve içeri girer (gizlenir), sabah dışarı çıkar.
## Uyurken ya da eve dönerken true döner; o karede başka bir şey yapılmaz.
func _update_sleep(delta: float) -> bool:
	var night := GameManager.is_night()
	if night and not _asleep:
		var offset := home - position
		if offset.length() > 0.2:
			position += offset.limit_length(move_speed * 1.5 * delta)
			_face(offset, delta)
			visual.speed_factor = 0.5
			indicator.visible = false
			return true
		_asleep = true
		var tween := create_tween()
		tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.4)
		tween.tween_callback(hide)
		return true
	if not night and _asleep:
		_asleep = false
		show()
		scale = Vector3.ONE * 0.01
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.5) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_wait = 1.5
		if _player and _player.global_position.distance_to(global_position) < 9.0:
			say("Günaydın! İyi uyudun mu?")
		return false
	return _asleep


## Bir süre selamlaşmayı ertele (ör. taşınma konuşması bitene kadar).
func hold_greeting(seconds: float) -> void:
	_cooldown = maxf(_cooldown, seconds)


func greet() -> void:
	_cooldown = greet_cooldown
	visual.wave()
	say(_greeting_text())
	if not is_guide:
		GameManager.record("greeted")
	GameManager.villager_met.emit(villager_name)
	_met_player = true


## Oyuncu E'ye bastı: önce dilek için toz vermeyi, sonra hediyeyi dener.
func interact() -> void:
	_cooldown = greet_cooldown
	if is_guide:
		say(_greeting_text())
		return
	GameManager.villager_met.emit(villager_name)
	if wish.get("type") == "bring_dust":
		var amount: int = wish["amount"]
		if GameManager.spend_dust(amount):
			_grant_wish("%d ışık tozu! Tam da ihtiyacım olan buydu." % amount)
			return
		say("Henüz yeterli tozun yok, %d ışık tozu lazım. Acelesi yok!" % amount)
		return
	if gift >= GIFT_MIN_TO_GIVE:
		GameManager.add_dust(gift)
		visual.wave()
		say("Senin için %d ışık tozu biriktirdim!\nKöyü güzelleştirdiğin için teşekkürler." % gift)
		gift = 0
		_update_labels()
		return
	if not wish.is_empty():
		say(wish["text"])
		return
	say(LINES.pick_random())


func say(text: String, duration := 4.5) -> void:
	# Kısa hali baloncukta görünür; oyuncu yakındaysa tamamı konuşma kutusuna gider.
	if _player and _player.global_position.distance_to(global_position) < 9.0:
		GameManager.dialogue.emit(villager_name, text)
	bubble.text = text.get_slice("\n", 0)
	bubble.show()
	if _bubble_tween:
		_bubble_tween.kill()
	bubble.scale = Vector3.ONE * 0.01
	_bubble_tween = create_tween()
	_bubble_tween.tween_property(bubble, "scale", Vector3.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bubble_tween.tween_interval(duration)
	_bubble_tween.tween_property(bubble, "scale", Vector3.ONE * 0.01, 0.25)
	_bubble_tween.tween_callback(bubble.hide)


func _greeting_text() -> String:
	if not is_guide:
		if not wish.is_empty():
			return wish["text"]
		if gift >= GIFT_MIN_TO_GIVE:
			return "Sana küçük bir hediyem var! (E ile al)"
		return LINES.pick_random()
	if Quests.is_finished():
		return "Köyümüz şu an %s!\nHer şey için teşekkürler. Komşularının dileklerini dinlemeye devam et." % GameManager.mood_name.to_lower()
	var quest := Quests.current()
	if not _met_player:
		var talent_line := ""
		if GameManager.talent != "":
			talent_line = GameManager.TALENTS[GameManager.talent]["you_are"] + "\n"
		return "Merhaba %s, hoş geldin!\n%sBen köyün bilge perisiyim. Köyü birlikte kuralım!\nİlk görevin: %s. %s" \
			% [GameManager.player_name, talent_line, quest["title"], quest["hint"]]
	return "Görevin: %s\n%s" % [quest["title"], quest["hint"]]


# --- Dilekler, kalpler, hediyeler ---

func _tick_wishes_and_gifts(delta: float) -> void:
	if wish.is_empty() and not _asleep:
		_wish_timer -= delta
		if _wish_timer <= 0.0:
			_make_wish()
	# Mutlu periler daha hızlı biriktirir; hiç kalbi olmayan da azıcık verir.
	_gift_timer += delta
	if _gift_timer >= GIFT_INTERVAL:
		_gift_timer = 0.0
		gift = mini(gift + 2 + hearts * 2, GIFT_MAX)
		_update_labels()


## Yeni bir dilek seç: çoğunlukla yeteneğinin sevdiği tür, yoksa rastgele.
func _make_wish() -> void:
	var options := _possible_wishes()
	if options.is_empty():
		_wish_timer = 20.0
		return
	var favorite: String = FAVORITE_WISH.get(talent, "")
	var type: String = favorite if favorite in options and randf() < 0.6 else options.pick_random()

	match type:
		"bring_dust":
			var amount: int = [15, 20, 25].pick_random()
			wish = {"type": type, "amount": amount,
				"text": "Bana %d ışık tozu getirir misin?\nHazır olduğunda E ile verebilirsin." % amount}
		"say_hello":
			var friend: Villager = _other_villagers().pick_random()
			wish = {"type": type, "friend": friend.villager_name,
				"text": "Komşum %s ile konuşup benden selam iletir misin?" % friend.villager_name}
		_:
			var info: Dictionary = WISH_BUILDINGS[type]
			wish = {"type": type, "building": info["id"],
				"text": "Evimin yakınında %s olsa çok mutlu olurum!" % info["phrase"]}
	_update_labels()


func _possible_wishes() -> Array:
	var options := ["bring_dust"]
	if not _other_villagers().is_empty():
		options.append("say_hello")
	for type in WISH_BUILDINGS:
		if not _has_building_nearby(WISH_BUILDINGS[type]["id"]):
			options.append(type)
	return options


func _other_villagers() -> Array:
	return get_tree().get_nodes_in_group("villagers").filter(
		func(v): return v != self and not v.is_guide)


func _has_building_nearby(id: String) -> bool:
	for building: Node3D in get_tree().get_nodes_in_group("buildings"):
		if building.get_meta("building_id", "") == id \
				and _flat_distance(building.global_position, home) <= WISH_NEAR_DISTANCE:
			return true
	return false


func _on_building_built(id: String, building: Node3D) -> void:
	if wish.get("building") == id and _flat_distance(building.global_position, home) <= WISH_NEAR_DISTANCE:
		_grant_wish("Evimin yanına %s! Çok teşekkür ederim!" % WISH_BUILDINGS[wish["type"]]["phrase"])


func _on_villager_met(other_name: String) -> void:
	if wish.get("type") == "say_hello" and wish.get("friend") == other_name:
		_grant_wish("%s selamımı almış! Sen harika bir arkadaşsın." % other_name)


func _grant_wish(thanks: String) -> void:
	wish = {}
	hearts = mini(hearts + 1, MAX_HEARTS)
	_wish_timer = randf_range(40.0, 70.0)
	visual.wave()
	say(thanks)
	GameManager.notify("%s çok mutlu oldu!  %s" % [villager_name, _hearts_text()])
	GameManager.record("wishes_granted")
	GameManager.gain_xp("wish")
	GameManager.record_max("max_hearts", hearts)
	_update_labels()


func _hearts_text() -> String:
	return "♥".repeat(hearts) + "♡".repeat(MAX_HEARTS - hearts)


func _update_labels() -> void:
	if is_guide:
		name_label.text = villager_name
		indicator.text = ""
		return
	var talent_name: String = GameManager.TALENTS[talent]["name"] if talent != "" else ""
	name_label.text = "%s\n%s  %s" % [villager_name, talent_name, _hearts_text()]
	if not wish.is_empty():
		indicator.text = "!"
		indicator.modulate = Color(0.95, 0.35, 0.6)
	elif gift >= GIFT_MIN_TO_GIVE:
		indicator.text = "★"
		indicator.modulate = Color(1.0, 0.75, 0.2)
	else:
		indicator.text = ""


# --- Dolaşma ---

func _wander(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		visual.speed_factor = 0.0
		return
	var offset := _target - position
	if offset.length() < 0.15:
		_wait = randf_range(1.5, 4.0)
		_pick_target()
		return
	position += offset.limit_length(move_speed * delta)
	_face(offset, delta)
	visual.speed_factor = 0.4


func _face(direction: Vector3, delta: float) -> void:
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return
	var yaw := atan2(-direction.x, -direction.z)
	visual.rotation.y = lerp_angle(visual.rotation.y, yaw, 1.0 - exp(-6.0 * delta))


# Evin ve ağacın içinden geçmemek için yakın hedefleri ele.
func _pick_target() -> void:
	for attempt in 6:
		var angle := randf() * TAU
		var radius := randf() * wander_radius
		var candidate := home + Vector3(cos(angle) * radius, randf_range(-0.3, 0.6), sin(angle) * radius)
		if _is_clear(candidate):
			_target = candidate
			return
	_target = home


func _is_clear(point: Vector3) -> bool:
	for group in ["buildings", "obstacles"]:
		for node: Node3D in get_tree().get_nodes_in_group(group):
			if _flat_distance(point, node.global_position) < 2.4:
				return false
	return true


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
