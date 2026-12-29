extends Node
## Sırayla ilerleyen küçük görevler (autoload: Quests).
## Her görev GameManager.stats içindeki bir sayaca bakar; hedefe ulaşınca
## ödül tozu verilir ve sıradakine geçilir. Rehber peri Lila güncel görevi anlatır.

signal quest_changed(quest: Dictionary, progress: int)
signal quest_completed(quest: Dictionary)

const QUESTS := [
	{
		"title": "5 ışık tozu topla",
		"hint": "Tozların yakınından uç, kendiliğinden sana gelirler!",
		"stat": "dust_orbs", "goal": 5, "reward": 10,
	},
	{
		"title": "İlk mantar evini kur",
		"hint": "B tuşuyla inşa menüsünü aç.",
		"stat": "built_mushroom_house", "goal": 1, "reward": 20,
	},
	{
		"title": "Yeni komşuna merhaba de",
		"hint": "Mantar evine taşınan perinin yanına uç.",
		"stat": "greeted", "goal": 1, "reward": 15,
	},
	{
		"title": "Yeni bir bölge keşfet",
		"hint": "Köyün kenarındaki tabelaları takip et: orman, şelale ya da mağara.",
		"stat": "regions_discovered", "goal": 1, "reward": 30,
	},
	{
		"title": "Gizli bir ışık tozu yuvası bul",
		"hint": "Gökyüzüne yükselen soluk pırıltıları ara. Şelalenin arkasına baktın mı?",
		"stat": "nests_found", "goal": 1, "reward": 40,
	},
	{
		"title": "Bir komşunun dileğini gerçekleştir",
		"hint": "Başının üstünde ! olan perilerin yanına git, E ile konuş.",
		"stat": "wishes_granted", "goal": 1, "reward": 20,
	},
	{
		"title": "Bir çiçek bahçesi kur",
		"hint": "Komşuların çiçekleri çok sever.",
		"stat": "built_flower_garden", "goal": 1, "reward": 20,
	},
	{
		"title": "Köyde 3 peri yaşasın",
		"hint": "Her yeni mantar eve bir peri taşınır.",
		"stat": "villagers", "goal": 3, "reward": 30,
	},
	{
		"title": "Köyü bir ışık feneriyle aydınlat",
		"hint": "Fenerler geceleri herkesi güvende tutar.",
		"stat": "built_lantern", "goal": 1, "reward": 40,
	},
	{
		"title": "Bir periyi 3 kalbe ulaştır",
		"hint": "Aynı komşunun dileklerini gerçekleştirmeye devam et.",
		"stat": "max_hearts", "goal": 3, "reward": 50,
	},
	{
		"title": "Köyün mutluluğunu 'Mutlu' seviyesine çıkar",
		"hint": "Dilekleri gerçekleştir, bahçe ve fener kur; sol üstteki göstergeyi izle.",
		"stat": "mood_level", "goal": 2, "reward": 60,
	},
	{
		"title": "Bir bahçeyi sula",
		"hint": "Bir çiçek bahçesinin yanında E'ye bas; damlalar çiçeğe gelince Space!",
		"stat": "gardens_watered", "goal": 1, "reward": 30,
	},
	{
		"title": "Halka yarışını tamamla",
		"hint": "Yaşlı ağacın yanındaki pembe halkadan geçerek başla.",
		"stat": "race_finished", "goal": 1, "reward": 40,
	},
	{
		"title": "Gece 3 ışık tozu topla",
		"hint": "Geceleri tozlar iki kat değerlidir; ateş böceklerine eşlik et!",
		"stat": "night_dust", "goal": 3, "reward": 30,
	},
	{
		"title": "Bir gökkuşağı tozu yakala",
		"hint": "Yağmur gündüz dinince gökyüzüne bak!",
		"stat": "rainbow_dust", "goal": 1, "reward": 40,
	},
	{
		"title": "Yeteneğini 3. seviyeye çıkar",
		"hint": "Yeteneğine uygun işler yap; sol üstteki ✦ çubuğu dolsun.",
		"stat": "talent_level", "goal": 3, "reward": 60,
	},
	{
		"title": "Üç bölgenin hepsini keşfet",
		"hint": "Fısıltı Ormanı, Şelale Vadisi ve Kristal Mağara.",
		"stat": "regions_discovered", "goal": 3, "reward": 60,
	},
	{
		"title": "Beş gizli yuvanın hepsini bul",
		"hint": "Biri yaşlı ağacın en tepesinde, biri en yüksek tepede...",
		"stat": "nests_found", "goal": 5, "reward": 100,
	},
]

var index := 0


func _ready() -> void:
	GameManager.stat_changed.connect(_on_stat_changed)


func current() -> Dictionary:
	if is_finished():
		return {}
	return QUESTS[index]


func progress() -> int:
	var quest := current()
	if quest.is_empty():
		return 0
	return mini(GameManager.get_stat(quest["stat"]), quest["goal"])


func is_finished() -> bool:
	return index >= QUESTS.size()


func _on_stat_changed(stat: String, _value: int) -> void:
	var quest := current()
	if quest.is_empty() or stat != quest["stat"]:
		return
	if progress() >= quest["goal"]:
		_complete()
	else:
		quest_changed.emit(quest, progress())


func _complete() -> void:
	var quest := current()
	index += 1
	GameManager.add_dust(quest["reward"])
	quest_completed.emit(quest)
	# Sıradaki görev zaten yapılmış olabilir (ör. bina önceden kurulduysa).
	# Kutlama ekranda görünsün diye kontrolü biraz geciktir.
	get_tree().create_timer(3.0).timeout.connect(_recheck)


func _recheck() -> void:
	var quest := current()
	if quest.is_empty():
		return
	if progress() >= quest["goal"]:
		_complete()
	else:
		quest_changed.emit(quest, progress())
