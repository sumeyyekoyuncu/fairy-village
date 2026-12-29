extends CanvasLayer
## Bahçe sulama ritim oyunu: su damlaları soldan hedef çiçeğe akar; damla hedefin
## üstündeyken Space'e (ya da E'ye) bas. Mükemmel ve güzel vuruşlar toz kazandırır;
## sulanan bahçe o gün köyü daha mutlu eder.

const DROPS := 10
## Damlalar arası ortalama süre ve bir damlanın baştan hedefe gelme süresi (saniye).
const SPACING := 0.75
const TRAVEL_TIME := 2.0
## Vuruş pencereleri: hedeften bu kadar saniye sapma mükemmel / güzel sayılır.
const PERFECT := 0.08
const GOOD := 0.18
const TRACK_SIZE := Vector2(640, 110)
const TARGET_X := 560.0
const START_X := 40.0

var _garden: Node3D
var _running := false
var _time := 0.0
## Her damla: {"t": hedefe varış zamanı, "state": "wait"/"hit"/"miss", "at": sonuç zamanı}
var _drops: Array[Dictionary] = []
var _perfect := 0
var _good := 0
var _feedback := ""
var _feedback_color := Color.WHITE
var _feedback_time := -10.0

var _panel: PanelContainer
var _track: Control
var _score_label: Label


func _ready() -> void:
	layer = 2
	add_to_group("watering_game")
	_build_ui()
	_panel.hide()


func start(garden: Node3D) -> void:
	_garden = garden
	_running = true
	_time = -1.0
	_perfect = 0
	_good = 0
	_feedback = ""
	_drops.clear()
	var arrival := TRAVEL_TIME
	for i in DROPS:
		_drops.append({"t": arrival, "state": "wait", "at": 0.0})
		arrival += SPACING + randf_range(-0.2, 0.25)
	_panel.show()
	GameManager.ui_open = true


func _process(delta: float) -> void:
	if not _running:
		return
	_time += delta
	for drop in _drops:
		if drop["state"] == "wait" and _time - drop["t"] > GOOD:
			drop["state"] = "miss"
			drop["at"] = _time
			_show_feedback("Kaçtı...", Color(0.7, 0.65, 0.8))
	_score_label.text = "Mükemmel: %d   ·   Güzel: %d   ·   Kalan: %d" % [
		_perfect, _good, _drops.filter(func(d): return d["state"] == "wait").size()]
	_track.queue_redraw()
	if _time > _drops[-1]["t"] + 0.8:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if not _running:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()
		return
	if not (event.is_action_pressed("fly_up") or event.is_action_pressed("interact")):
		return
	get_viewport().set_input_as_handled()
	var best: Dictionary = {}
	var best_diff := INF
	for drop in _drops:
		var diff := absf(_time - drop["t"])
		if drop["state"] == "wait" and diff < best_diff:
			best_diff = diff
			best = drop
	if best.is_empty() or best_diff > GOOD:
		_show_feedback("Erken!", Color(1.0, 0.8, 0.5))
		return
	best["state"] = "hit"
	best["at"] = _time
	GameManager.gain_xp("watering_note")
	if best_diff <= PERFECT:
		_perfect += 1
		_show_feedback("Mükemmel!", Color(1.0, 0.55, 0.8))
	else:
		_good += 1
		_show_feedback("Güzel!", Color(0.55, 0.8, 1.0))


func _finish() -> void:
	_running = false
	var reward := _perfect * 4 + _good * 2
	GameManager.add_dust(reward)
	GameManager.record("gardens_watered")
	GameManager.gain_xp("watering_done")
	_garden.on_watered()
	GameManager.notify("Bahçe sulandı! %d mükemmel, %d güzel  (+%d ışık tozu)" % [_perfect, _good, reward])
	get_tree().create_timer(0.6).timeout.connect(func():
		_panel.hide()
		GameManager.ui_open = false
	)


func _show_feedback(text: String, color: Color) -> void:
	_feedback = text
	_feedback_color = color
	_feedback_time = _time


# --- Çizim ---

func _draw_track() -> void:
	var mid := TRACK_SIZE.y * 0.5
	var font := ThemeDB.fallback_font
	# Akış yolu ve hedef çiçek.
	_track.draw_line(Vector2(START_X, mid), Vector2(TARGET_X, mid), Color(1, 1, 1, 0.5), 6.0, true)
	for i in 6:
		var angle := TAU * i / 6 + _time
		_track.draw_circle(Vector2(TARGET_X, mid) + Vector2(cos(angle), sin(angle)) * 22.0, 14.0, Color(1.0, 0.97, 0.99))
	_track.draw_circle(Vector2(TARGET_X, mid), 15.0, Color(1.0, 0.8, 0.3))
	_track.draw_arc(Vector2(TARGET_X, mid), 36.0, 0, TAU, 40, Color(1, 1, 1, 0.9), 3.0, true)

	for drop in _drops:
		var until: float = drop["t"] - _time
		var x := TARGET_X - until / TRAVEL_TIME * (TARGET_X - START_X)
		match drop["state"]:
			"wait":
				if x >= START_X - 10.0:
					_draw_drop(Vector2(x, mid), 1.0)
			"hit":
				# Vurulan damla hedefte büyüyen bir halkaya dönüşüp kaybolur.
				var age: float = _time - drop["at"]
				if age < 0.35:
					_track.draw_arc(Vector2(TARGET_X, mid), 36.0 + age * 90.0, 0, TAU, 40,
						Color(0.6, 0.85, 1.0, 1.0 - age / 0.35), 4.0, true)
			"miss":
				var age: float = _time - drop["at"]
				if age < 0.5:
					_draw_drop(Vector2(x, mid + age * 60.0), 1.0 - age / 0.5)

	if _time < 0.0:
		_track.draw_string(font, Vector2(0, mid - 30), "Hazır...", HORIZONTAL_ALIGNMENT_CENTER, TRACK_SIZE.x, 28, Color.WHITE)
	elif _time - _feedback_time < 0.5:
		_track.draw_string(font, Vector2(TARGET_X - 80, 20), _feedback, HORIZONTAL_ALIGNMENT_CENTER, 160, 22, _feedback_color)


func _draw_drop(pos: Vector2, alpha: float) -> void:
	var blue := Color(0.4, 0.68, 1.0, alpha)
	_track.draw_circle(pos + Vector2(0, 4), 15.0, blue)
	_track.draw_colored_polygon(PackedVector2Array([pos + Vector2(-13, -2), pos + Vector2(13, -2), pos + Vector2(0, -24)]), blue)
	_track.draw_circle(pos + Vector2(-5, 0), 4.5, Color(1, 1, 1, alpha * 0.85))


func _build_ui() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.95, 0.6, 0.8, 0.92)
	box.border_color = Color.WHITE
	box.set_border_width_all(4)
	box.set_corner_radius_all(26)
	box.set_content_margin_all(20)

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", box)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -TRACK_SIZE.x * 0.5 - 20
	_panel.offset_right = TRACK_SIZE.x * 0.5 + 20
	_panel.offset_top = -330
	_panel.offset_bottom = -120
	add_child(_panel)

	var vbox := VBoxContainer.new()
	_panel.add_child(vbox)
	var title := Label.new()
	title.text = "Bahçeyi Sula!  Damla çiçeğe gelince Space'e bas"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_color_override("font_outline_color", Color(0.75, 0.3, 0.55))
	title.add_theme_constant_override("outline_size", 8)
	vbox.add_child(title)

	_track = Control.new()
	_track.custom_minimum_size = TRACK_SIZE
	_track.draw.connect(_draw_track)
	vbox.add_child(_track)

	_score_label = Label.new()
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score_label.add_theme_font_size_override("font_size", 17)
	_score_label.add_theme_color_override("font_color", Color.WHITE)
	_score_label.add_theme_color_override("font_outline_color", Color(0.75, 0.3, 0.55))
	_score_label.add_theme_constant_override("outline_size", 6)
	vbox.add_child(_score_label)
