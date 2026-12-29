extends CanvasLayer
## "Perini Yarat" ekranı: solda dönen 3D önizleme, sağda isim, saç, elbise,
## kanat, göz ve aksesuar seçenekleri. "Devam" ile yetenek seçimine geçilir.

signal finished

@export var open_delay := 5.0

const HAIR_COLORS := [
	Color(0.98, 0.74, 0.32), Color(0.85, 0.55, 0.25), Color(0.9, 0.38, 0.22), Color(1.0, 0.6, 0.78),
	Color(0.75, 0.6, 1.0), Color(0.55, 0.72, 1.0), Color(0.45, 0.3, 0.22), Color(0.97, 0.95, 1.0),
]
const DRESS_COLORS := [
	Color(1.0, 0.48, 0.74), Color(0.5, 0.85, 0.55), Color(0.72, 0.55, 1.0), Color(0.5, 0.75, 1.0),
	Color(1.0, 0.65, 0.45), Color(1.0, 0.85, 0.4), Color(1.0, 0.5, 0.5), Color(0.97, 0.95, 1.0),
]
const WING_COLORS := [
	Color(1.15, 0.95, 1.3, 0.45), Color(0.9, 1.2, 1.3, 0.45), Color(1.3, 1.2, 0.8, 0.45),
	Color(0.9, 1.3, 1.0, 0.45), Color(1.3, 0.9, 1.05, 0.45), Color(1.1, 1.1, 1.1, 0.35),
]
const EYE_COLORS := [
	Color(0.32, 0.18, 0.42), Color(0.2, 0.35, 0.6), Color(0.2, 0.45, 0.3), Color(0.35, 0.22, 0.15), Color(0.6, 0.25, 0.45),
]
const STYLE_NAMES := {
	"bun": "Topuz", "twin": "İki Topuz", "ponytail": "At Kuyruğu", "long": "Uzun Saç",
	"classic": "Klasik", "tutu": "Kabarık Tütü", "leaf": "Yaprak Elbise",
	"butterfly": "Kelebek", "dragonfly": "Yusufçuk", "round": "Yuvarlak",
	"none": "Yok", "tiara": "Taç", "flower": "Saç Çiçeği", "bow": "Fiyonk",
}
const TEXT_COLOR := Color(0.5, 0.2, 0.42)
const FAIRY_MODEL := preload("res://scenes/player/fairy_model.tscn")

var _model: FairyModel
var _root: Control
var _name_edit: LineEdit
## Her seçenek satırının değer etiketi ve renk satırlarının düğmeleri; seçimi yenilemek için.
var _option_labels := {}
var _swatches := {}
var _dragging := false
## Oyuncunun sürükleyerek verdiği dönüş; üstüne hafif bir salınım eklenir.
var _user_yaw := 0.0
var _sway_time := 0.0


func _ready() -> void:
	layer = 3
	_build_ui()
	_root.hide()
	get_tree().create_timer(open_delay).timeout.connect(open)


func open() -> void:
	if GameManager.talent != "":
		return
	_root.show()
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.5)
	GameManager.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if not _root.visible:
		return
	# Model -Z'ye bakar; PI ile kameraya döner. Sürüklenmiyorsa yüz önde kalacak şekilde salınır.
	if not _dragging:
		_sway_time += delta
	_model.rotation.y = PI + _user_yaw + sin(_sway_time * 0.7) * 0.55


func _choose(key: String, value: Variant) -> void:
	_model.apply_appearance({key: value})
	_refresh()


func _cycle(key: String, options: Array, step: int) -> void:
	var index := options.find(_model.appearance[key])
	_choose(key, options[posmod(index + step, options.size())])


func _randomize() -> void:
	_model.apply_appearance({
		"hair_style": FairyModel.HAIR_STYLES.pick_random(),
		"hair_color": HAIR_COLORS.pick_random(),
		"dress_style": FairyModel.DRESS_STYLES.pick_random(),
		"dress_color": DRESS_COLORS.pick_random(),
		"wing_style": FairyModel.WING_STYLES.pick_random(),
		"wing_color": WING_COLORS.pick_random(),
		"eye_color": EYE_COLORS.pick_random(),
		"accessory": FairyModel.ACCESSORIES.pick_random(),
	})
	_refresh()


func _finish() -> void:
	var player_name := _name_edit.text.strip_edges()
	GameManager.player_name = player_name if player_name != "" else "Peri"
	GameManager.appearance = _model.appearance.duplicate()
	var player := get_tree().get_first_node_in_group("player")
	if player:
		player.visual.apply_appearance(GameManager.appearance)
	_name_edit.release_focus()
	_root.hide()
	finished.emit()
	get_tree().get_first_node_in_group("talent_picker").open()


func _refresh() -> void:
	for key in _option_labels:
		_option_labels[key].text = STYLE_NAMES[_model.appearance[key]]
	for key in _swatches:
		for button: Button in _swatches[key]:
			var selected: bool = button.get_meta("color") == _model.appearance[key]
			var box: StyleBoxFlat = button.get_theme_stylebox("normal")
			box.set_border_width_all(4 if selected else 2)
			box.border_color = Color.WHITE if selected else Color(1, 1, 1, 0.5)


# --- Arayüz ---

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(1, 0.85, 0.93, 0.5)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	center.add_child(row)
	row.add_child(_build_preview())
	row.add_child(_build_options())
	_refresh()


func _build_preview() -> Control:
	var panel := _panel()
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_child(_title("Perini Yarat", 34))

	var container := SubViewportContainer.new()
	container.stretch = true
	container.custom_minimum_size = Vector2(400, 540)
	container.gui_input.connect(_on_preview_input)
	box.add_child(container)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.9, 0.95)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, 0.4, 0)
	sun.light_color = Color(1.0, 0.92, 0.88)
	sun.light_energy = 0.9
	viewport.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 30
	# Sahne henüz ağaçta değil; look_at yerine dönüşümü doğrudan kur.
	camera.transform = Transform3D(Basis(), Vector3(0, 0.12, 3.1)).looking_at(Vector3(0, 0.05, 0), Vector3.UP)
	viewport.add_child(camera)

	_model = FAIRY_MODEL.instantiate()
	viewport.add_child(_model)
	var hint := _label("Fareyle sürükleyerek çevir", 15)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	return panel


func _build_options() -> Control:
	var panel := _panel()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(430, 0)
	panel.add_child(box)

	box.add_child(_label("İsmin", 18))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Perinin adı"
	_name_edit.text = "Peri"
	_name_edit.max_length = 14
	_name_edit.add_theme_font_size_override("font_size", 20)
	_name_edit.add_theme_color_override("font_color", TEXT_COLOR)
	_name_edit.add_theme_color_override("caret_color", TEXT_COLOR)
	for state in ["normal", "focus"]:
		var field := StyleBoxFlat.new()
		field.bg_color = Color(1.0, 0.97, 0.99)
		field.set_corner_radius_all(14)
		field.set_content_margin_all(8)
		field.set_border_width_all(3 if state == "focus" else 0)
		field.border_color = Color(1.0, 0.85, 0.5)
		_name_edit.add_theme_stylebox_override(state, field)
	box.add_child(_name_edit)

	box.add_child(_option_row("Saç Modeli", "hair_style", FairyModel.HAIR_STYLES))
	box.add_child(_swatch_row("Saç Rengi", "hair_color", HAIR_COLORS))
	box.add_child(_option_row("Elbise", "dress_style", FairyModel.DRESS_STYLES))
	box.add_child(_swatch_row("Elbise Rengi", "dress_color", DRESS_COLORS))
	box.add_child(_option_row("Kanatlar", "wing_style", FairyModel.WING_STYLES))
	box.add_child(_swatch_row("Kanat Rengi", "wing_color", WING_COLORS))
	box.add_child(_swatch_row("Göz Rengi", "eye_color", EYE_COLORS))
	box.add_child(_option_row("Aksesuar", "accessory", FairyModel.ACCESSORIES))

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	var random := _button("Rastgele ✦", Color(1.0, 0.95, 0.98))
	random.pressed.connect(_randomize)
	var go := _button("Devam  →", Color(1.0, 0.85, 0.5))
	go.pressed.connect(_finish)
	buttons.add_child(random)
	buttons.add_child(go)
	box.add_child(Control.new())
	box.add_child(buttons)
	return panel


func _option_row(title: String, key: String, options: Array) -> Control:
	var row := HBoxContainer.new()
	var label := _label(title, 18)
	label.custom_minimum_size = Vector2(130, 0)
	row.add_child(label)
	var left := _button("‹", Color(1.0, 0.95, 0.98), Vector2(44, 38))
	left.pressed.connect(_cycle.bind(key, options, -1))
	row.add_child(left)
	var value := _label("", 19)
	value.custom_minimum_size = Vector2(170, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value)
	var right := _button("›", Color(1.0, 0.95, 0.98), Vector2(44, 38))
	right.pressed.connect(_cycle.bind(key, options, 1))
	row.add_child(right)
	_option_labels[key] = value
	return row


func _swatch_row(title: String, key: String, colors: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := _label(title, 18)
	label.custom_minimum_size = Vector2(130, 0)
	row.add_child(label)
	_swatches[key] = []
	for color: Color in colors:
		var shown := Color(minf(color.r, 1.0), minf(color.g, 1.0), minf(color.b, 1.0))
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(30, 30)
		swatch.focus_mode = Control.FOCUS_NONE
		swatch.set_meta("color", color)
		for state in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = shown.lightened(0.1) if state == "hover" else shown
			box.set_corner_radius_all(15)
			box.set_border_width_all(2)
			box.border_color = Color(1, 1, 1, 0.5)
			swatch.add_theme_stylebox_override(state, box)
		swatch.pressed.connect(_choose.bind(key, color))
		row.add_child(swatch)
		_swatches[key].append(swatch)
	return row


func _on_preview_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		_user_yaw += event.relative.x * 0.01


func _panel() -> PanelContainer:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.95, 0.6, 0.8, 0.92)
	box.border_color = Color.WHITE
	box.set_border_width_all(4)
	box.set_corner_radius_all(28)
	box.set_content_margin_all(22)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box)
	return panel


func _title(text: String, size: int) -> Label:
	var label := _label(text, size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.75, 0.3, 0.55))
	label.add_theme_constant_override("outline_size", 10)
	return label


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0.72, 0.3, 0.55))
	label.add_theme_constant_override("outline_size", 6)
	return label


func _button(text: String, color: Color, min_size := Vector2(150, 46)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = color.darkened(0.08) if state == "pressed" else (color.lightened(0.3) if state == "hover" else color)
		box.set_corner_radius_all(16)
		box.set_content_margin_all(6)
		button.add_theme_stylebox_override(state, box)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(color_name, TEXT_COLOR)
	button.add_theme_font_size_override("font_size", 20)
	return button
