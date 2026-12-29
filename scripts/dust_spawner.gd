extends Node3D
## Işık tozlarını küçük kümeler halinde, yere yakın serpiştirir.
## Kümeler sayesinde bir uçuşta art arda birkaç toz toplanır.

const PIXIE_DUST := preload("res://scripts/pixie_dust.gd")

@export var cluster_count := 10
@export var dust_per_cluster := 3
@export var dust_value := 5
## Kümeler oyuncunun başlangıç noktası etrafında bu halkada yer alır.
@export var min_distance := 5.0
@export var max_distance := 28.0
@export var height_range := Vector2(0.8, 2.2)
@export var spawn_center := Vector3(0, 0, 8)


func _ready() -> void:
	for i in cluster_count:
		var center := _pick_cluster_center(i)
		for j in dust_per_cluster:
			var offset := Vector3(randf_range(-1.6, 1.6), 0.0, randf_range(-1.6, 1.6))
			var dust := PIXIE_DUST.new()
			dust.value = dust_value
			dust.position = center + offset
			dust.position.y = randf_range(height_range.x, height_range.y)
			add_child(dust)


# Kümeleri çember etrafına eşit açıyla dağıt (hafif rastgelelikle) ki
# hepsi tek bir köşeye yığılmasın; ağacın gövdesinden de uzak dur.
func _pick_cluster_center(index: int) -> Vector3:
	var angle := TAU * index / cluster_count + randf_range(-0.25, 0.25)
	var dist := randf_range(min_distance, max_distance)
	var center := spawn_center + Vector3(cos(angle), 0.0, sin(angle)) * dist
	for obstacle: Node3D in get_tree().get_nodes_in_group("obstacles"):
		var away := center - obstacle.global_position
		away.y = 0.0
		if away.length() < 5.0:
			center = obstacle.global_position + away.normalized() * 5.0
	return center
