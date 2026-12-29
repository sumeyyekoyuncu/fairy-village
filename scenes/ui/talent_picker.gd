extends CanvasLayer
## Oyunun başında "Hangi peri yeteneğine sahipsin?" ekranı.
## Perini Yarat ekranından sonra açılır; seçim yapılana kadar oyun bekler.

@onready var root: Control = $Root
@onready var cards: HBoxContainer = %Cards


func _ready() -> void:
	root.hide()
	add_to_group("talent_picker")
	for id in GameManager.TALENTS:
		cards.add_child(_make_card(id))


func open() -> void:
	if GameManager.talent != "":
		return
	root.show()
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.5)
	GameManager.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _choose(id: String) -> void:
	root.hide()
	GameManager.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	GameManager.choose_talent(id)
	GameManager.notify("Artık bir %s oldun, %s!" % [GameManager.TALENTS[id]["name"], GameManager.player_name])


func _make_card(id: String) -> Button:
	var talent: Dictionary = GameManager.TALENTS[id]
	var color: Color = talent["color"]
	var card := Button.new()
	card.custom_minimum_size = Vector2(250, 210)
	card.focus_mode = Control.FOCUS_NONE
	card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.text = "%s\n\n%s" % [talent["name"], talent["description"]]
	card.add_theme_font_size_override("font_size", 19)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		card.add_theme_color_override(state, Color(0.45, 0.2, 0.4))

	var looks := {
		"normal": [color.lerp(Color.WHITE, 0.6), 0.0],
		"hover": [color.lerp(Color.WHITE, 0.35), 4.0],
		"pressed": [color.lerp(Color.WHITE, 0.2), 4.0],
	}
	for state in looks:
		var box := StyleBoxFlat.new()
		box.bg_color = looks[state][0]
		box.border_color = Color.WHITE
		box.set_border_width_all(int(looks[state][1]) + 3)
		box.set_corner_radius_all(22)
		box.set_content_margin_all(18)
		card.add_theme_stylebox_override(state, box)
	card.pressed.connect(_choose.bind(id))
	return card
