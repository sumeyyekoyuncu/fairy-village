extends Node3D
## Halka yarışı: yaşlı ağacın yanındaki pembe başlangıç halkasından geçince
## köyün çevresinde gökyüzüne 12 halka dizilir. Sıradaki halka altın rengi parlar;
## hepsinden süre bitmeden geçersen ödül kazanırsın. En iyi süre saklanır.

const RING_COUNT := 12
const TIME_LIMIT := 60.0
const START_POS := Vector3(-7.0, 2.4, -8.0)
const COURSE_CENTER := Vector3(4.0, 0.0, 8.0)
const COURSE_RADIUS := 18.0
## Halkanın merkezine bu kadar yaklaşınca içinden geçilmiş sayılır.
const PASS_RADIUS := 1.8
const FINISH_REWARD := 20
const RECORD_BONUS := 10

var _start_ring: Node3D
var _start_label: Label3D
var _rings: Array[Node3D] = []
var _next := 0
var _time := 0.0
var _running := false
var _best := INF
var _cooldown := 0.0
var _player: Node3D
var _active_mat: StandardMaterial3D
var _idle_mat: StandardMaterial3D


func _ready() -> void:
	_active_mat = MeshKit.glow(Color(2.2, 1.8, 0.8))
	_idle_mat = MeshKit.glow(Color(0.85, 0.65, 1.25))
	_start_ring = _make_ring(MeshKit.glow(Color(1.35, 0.6, 1.0)), 2.1)
	_start_ring.position = START_POS
	_start_ring.basis = Basis(Vector3.RIGHT, PI / 2)
	_start_label = Label3D.new()
	_start_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_start_label.pixel_size = 0.011
	_start_label.font_size = 44
	_start_label.outline_size = 14
	_start_label.modulate = Color(0.6, 0.2, 0.48)
	_start_label.outline_modulate = Color.WHITE
	_start_label.position = START_POS + Vector3(0, 2.8, 0)
	add_child(_start_label)
	_update_start_label()

	# Parkur: başlangıç halkasının yakınından başlayıp köyün çevresinde bir tur.
	var to_start := START_POS - COURSE_CENTER
	var first_angle := atan2(to_start.z, to_start.x) + 0.4
	var points: Array[Vector3] = []
	for i in RING_COUNT:
		var angle := first_angle + TAU * i / RING_COUNT
		var height := 4.8 + 1.6 * sin(angle * 2.0)
		points.append(COURSE_CENTER + Vector3(cos(angle) * COURSE_RADIUS, height, sin(angle) * COURSE_RADIUS))
	for i in RING_COUNT:
		var tangent := (points[(i + 1) % RING_COUNT] - points[(i - 1 + RING_COUNT) % RING_COUNT]).normalized()
		var ring := _make_ring(_idle_mat, 1.6)
		ring.position = points[i]
		# Halkanın deliği uçuş yönüne baksın (torusun ekseni Y).
		ring.basis = Basis(Quaternion(Vector3.UP, tangent))
		ring.visible = false
		_rings.append(ring)


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	var pulse := 1.0 + sin(Time.get_ticks_msec() * 0.006) * 0.08
	if not _running:
		_start_ring.scale = Vector3.ONE * pulse
		_cooldown -= delta
		if _cooldown <= 0.0 and _passed(_start_ring):
			_start()
		return

	_time += delta
	_rings[_next].scale = Vector3.ONE * pulse * 1.15
	GameManager.minigame_status.emit("Halka %d / %d   ·   %.1f sn" % [_next, RING_COUNT, maxf(TIME_LIMIT - _time, 0.0)])
	if _passed(_rings[_next]):
		_ring_passed()
	elif _time >= TIME_LIMIT:
		_end(false)


func _passed(ring: Node3D) -> bool:
	return _player.global_position.distance_to(ring.global_position) < PASS_RADIUS


func _start() -> void:
	_running = true
	_time = 0.0
	_next = 0
	_start_ring.visible = false
	_start_label.visible = false
	for ring in _rings:
		ring.visible = true
		ring.scale = Vector3.ONE
		_set_ring_material(ring, _idle_mat)
	_set_ring_material(_rings[0], _active_mat)
	GameManager.notify("Yarış başladı! Altın halkaları takip et!")


func _ring_passed() -> void:
	var ring := _rings[_next]
	var tween := create_tween()
	tween.tween_property(ring, "scale", Vector3.ONE * 1.8, 0.2)
	tween.tween_callback(ring.hide)
	GameManager.gain_xp("ring")
	_next += 1
	if _next >= RING_COUNT:
		_end(true)
	else:
		_set_ring_material(_rings[_next], _active_mat)


func _end(finished: bool) -> void:
	_running = false
	_cooldown = 3.0
	GameManager.minigame_status.emit("")
	for ring in _rings:
		ring.visible = false
	_start_ring.visible = true
	_start_label.visible = true
	if finished:
		var reward := FINISH_REWARD + int(TIME_LIMIT - _time)
		var record_text := ""
		if _time < _best:
			_best = _time
			reward += RECORD_BONUS
			record_text = "  Yeni rekor!"
		GameManager.add_dust(reward)
		GameManager.record("race_finished")
		GameManager.gain_xp("race_finish")
		GameManager.notify("Yarış bitti: %.1f sn  (+%d ışık tozu)%s" % [_time, reward, record_text])
		_player.celebrate()
	else:
		var reward := _next * 2
		GameManager.add_dust(reward)
		GameManager.notify("Süre doldu! %d halkadan geçtin  (+%d ışık tozu)" % [_next, reward])
	_update_start_label()


func _update_start_label() -> void:
	var best := "" if _best == INF else "\nEn iyi: %.1f sn" % _best
	_start_label.text = "Halka Yarışı\nBaşlamak için içinden uç!%s" % best


func _make_ring(mat: StandardMaterial3D, radius: float) -> Node3D:
	var torus := TorusMesh.new()
	torus.outer_radius = radius
	torus.inner_radius = radius - 0.25
	torus.rings = 32
	torus.ring_segments = 8
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	return ring


func _set_ring_material(ring: Node3D, mat: StandardMaterial3D) -> void:
	(ring as MeshInstance3D).material_override = mat
