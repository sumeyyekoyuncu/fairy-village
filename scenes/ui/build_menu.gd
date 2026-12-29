extends CanvasLayer
## B ile açılan inşa menüsü. Seçilen bina BuildingPlacer'a sinyalle iletilir.

signal building_selected(id: String)

@onready var panel: Control = $Panel
@onready var button_list: VBoxContainer = %ButtonList

var _buttons := {}


func _ready() -> void:
	panel.hide()
	for id in GameManager.BUILDINGS:
		var button := Button.new()
		button.custom_minimum_size = Vector2(300, 46)
		button.focus_mode = Control.FOCUS_NONE
		_style_button(button)
		button.pressed.connect(_on_button_pressed.bind(id))
		button_list.add_child(button)
		_buttons[id] = button
	GameManager.dust_changed.connect(func(_amount): _refresh())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("build_menu") and (panel.visible or not GameManager.ui_open):
		if panel.visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif panel.visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	_refresh()
	panel.show()
	GameManager.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	panel.hide()
	GameManager.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _refresh() -> void:
	# Fiyatlar yeteneğe göre değişebilir, menü her açılışta tazelenir.
	for id in _buttons:
		var cost := GameManager.building_cost(id)
		_buttons[id].text = "%s  —  %d toz" % [GameManager.BUILDINGS[id]["name"], cost]
		_buttons[id].disabled = not GameManager.can_afford(cost)


func _style_button(button: Button) -> void:
	var states := {
		"normal": Color(1.0, 0.97, 0.99),
		"hover": Color(1.0, 0.88, 0.95),
		"pressed": Color(0.98, 0.78, 0.9),
		"disabled": Color(1.0, 1.0, 1.0, 0.45),
	}
	for state in states:
		var box := StyleBoxFlat.new()
		box.bg_color = states[state]
		box.set_corner_radius_all(14)
		box.set_content_margin_all(10)
		button.add_theme_stylebox_override(state, box)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(color_name, Color(0.7, 0.3, 0.55))
	button.add_theme_color_override("font_disabled_color", Color(0.7, 0.3, 0.55, 0.5))
	button.add_theme_font_size_override("font_size", 18)


func _on_button_pressed(id: String) -> void:
	close()
	building_selected.emit(id)
