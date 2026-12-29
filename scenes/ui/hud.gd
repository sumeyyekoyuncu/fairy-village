extends CanvasLayer
## Toz sayacı, kısa bildirimler ve kontrol ipuçları.

@onready var dust_label: Label = %DustLabel
@onready var message_label: Label = %MessageLabel
@onready var welcome_title: Label = %WelcomeTitle
@onready var fade: ColorRect = %Fade
@onready var quest_panel: Control = %QuestPanel
@onready var quest_header: Label = %QuestHeader
@onready var quest_title: Label = %QuestTitle
@onready var quest_progress: Label = %QuestProgress

@onready var dialogue_box: Control = %DialogueBox
@onready var speaker_label: Label = %Speaker
@onready var dialogue_text: Label = %DialogueText
@onready var prompt_label: Label = %PromptLabel
@onready var clock_label: Label = %ClockLabel
@onready var mood_label: Label = %MoodLabel
@onready var mood_bar: ProgressBar = %MoodBar
@onready var talent_panel: Control = %TalentPanel
@onready var talent_label: Label = %TalentLabel
@onready var talent_bar: ProgressBar = %TalentBar
@onready var status_label: Label = %StatusLabel
@onready var region_title: Label = %RegionTitle

var _message_tween: Tween
var _dialogue_tween: Tween
## Kutlama gösterilirken yeni görev bilgisi beklesin.
var _celebrating := false


func _ready() -> void:
	GameManager.dust_changed.connect(_on_dust_changed)
	GameManager.message.connect(show_message)
	message_label.modulate.a = 0.0
	dust_label.text = "Işık Tozu: %d" % GameManager.dust
	Quests.quest_changed.connect(func(_quest, _progress): _show_current_quest())
	Quests.quest_completed.connect(_on_quest_completed)
	GameManager.dialogue.connect(show_dialogue)
	GameManager.region_discovered.connect(_show_region_title)
	GameManager.minigame_status.connect(func(text: String):
		status_label.text = text
		status_label.visible = text != ""
	)
	GameManager.prompt_changed.connect(func(text: String):
		prompt_label.text = text
		prompt_label.visible = text != ""
	)
	_show_current_quest()
	_play_intro()


func _process(_delta: float) -> void:
	var hour := GameManager.hour
	var icon := "☾" if GameManager.is_night() else "☀"
	if GameManager.weather == "rain":
		icon = "☂"
	clock_label.text = "%s  %d. gün · %02d:%02d" % [icon, GameManager.day, int(hour), int(fmod(hour, 1.0) * 60.0)]
	mood_label.text = "♥  Köy: %s" % GameManager.mood_name
	mood_bar.value = lerpf(mood_bar.value, GameManager.happiness, 0.05)
	talent_panel.visible = GameManager.talent != ""
	if talent_panel.visible:
		var talent_name: String = GameManager.TALENTS[GameManager.talent]["name"]
		var level_text := "Usta" if GameManager.talent_level >= GameManager.MAX_TALENT_LEVEL \
			else "Sv. %d" % GameManager.talent_level
		talent_label.text = "✦  %s · %s" % [talent_name, level_text]
		talent_bar.value = lerpf(talent_bar.value, GameManager.level_progress(), 0.1)


func show_dialogue(speaker: String, text: String) -> void:
	speaker_label.text = speaker
	dialogue_text.text = text
	dialogue_box.show()
	if _dialogue_tween:
		_dialogue_tween.kill()
	dialogue_box.modulate.a = 0.0
	_dialogue_tween = create_tween()
	_dialogue_tween.tween_property(dialogue_box, "modulate:a", 1.0, 0.25)
	# Uzun cümleler ekranda biraz daha uzun kalsın.
	_dialogue_tween.tween_interval(clampf(text.length() * 0.06, 3.5, 8.0))
	_dialogue_tween.tween_property(dialogue_box, "modulate:a", 0.0, 0.4)
	_dialogue_tween.tween_callback(dialogue_box.hide)


func _show_current_quest() -> void:
	if _celebrating:
		return
	if Quests.is_finished():
		quest_header.text = "Harika!"
		quest_title.text = "Tüm görevler tamam. Köyün çok güzel!"
		quest_progress.text = ""
		return
	var quest := Quests.current()
	quest_header.text = "Görev"
	quest_title.text = quest["title"]
	quest_progress.text = "%d / %d" % [Quests.progress(), quest["goal"]]


func _on_quest_completed(quest: Dictionary) -> void:
	_celebrating = true
	quest_header.text = "Görev tamamlandı!"
	quest_title.text = quest["title"]
	quest_progress.text = "+%d ışık tozu ödülü" % quest["reward"]
	quest_panel.modulate = Color(1.6, 1.5, 1.2)
	create_tween().tween_property(quest_panel, "modulate", Color.WHITE, 0.8)
	get_tree().create_timer(3.0).timeout.connect(func():
		_celebrating = false
		_show_current_quest()
	)


# Açılış: pembe-beyaz bir perdeden yumuşakça dünyaya açılır, karşılama yazısı süzülür.
func _play_intro() -> void:
	welcome_title.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 0.0, 2.0).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(welcome_title, "modulate:a", 1.0, 1.2).set_delay(0.6)
	tween.tween_interval(2.5)
	tween.tween_property(welcome_title, "modulate:a", 0.0, 1.0)
	tween.tween_callback(fade.hide)


func show_message(text: String) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	if _message_tween:
		_message_tween.kill()
	_message_tween = create_tween()
	_message_tween.tween_interval(2.0)
	_message_tween.tween_property(message_label, "modulate:a", 0.0, 0.6)


func _on_dust_changed(amount: int) -> void:
	dust_label.text = "Işık Tozu: %d" % amount
	dust_label.modulate = Color(2.0, 1.8, 1.0)
	create_tween().tween_property(dust_label, "modulate", Color.WHITE, 0.4)


func _show_region_title(region_name: String) -> void:
	region_title.text = region_name
	region_title.show()
	region_title.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(region_title, "modulate:a", 1.0, 0.8)
	tween.tween_interval(2.5)
	tween.tween_property(region_title, "modulate:a", 0.0, 1.0)
	tween.tween_callback(region_title.hide)