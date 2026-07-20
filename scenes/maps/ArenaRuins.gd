extends Node3D

## Arena map root: bakes the navigation mesh at load so monster AI can path immediately.

@onready var _navigation: NavigationRegion3D = $Navigation


func _ready() -> void:
	_navigation.bake_navigation_mesh()


func get_player_spawn_points() -> Array[Marker3D]:
	var points: Array[Marker3D] = []
	for child in $PlayerSpawnPoints.get_children():
		if child is Marker3D:
			points.append(child)
	return points


func get_monster_spawn_points() -> Array[Marker3D]:
	var points: Array[Marker3D] = []
	for child in $MonsterSpawnPoints.get_children():
		if child is Marker3D:
			points.append(child)
	return points
