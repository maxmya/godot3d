extends Node

## Top-level game world: swaps in the round's map, spawns players/monsters (host-authoritative),
## and drives the HUD/podium from GameManager's signals.

const MAX_ACTIVE_MONSTERS := 6
const MONSTER_RESPAWN_DELAY_SEC := 4.0
const PLAYER_SCENE_PATH := "res://scenes/player/Player.tscn"
const MONSTER_SCENE_PATH := "res://scenes/monsters/Monster.tscn"

@onready var _map_holder: Node3D = $MapHolder
@onready var _players: Node3D = $Players
@onready var _monsters: Node3D = $Monsters
@onready var _hud: CanvasLayer = $HUD
@onready var _podium: Control = $Podium

var _current_map: Node = null
var _local_player_bound: bool = false
var _next_monster_id: int = 0


func _ready() -> void:
	GameManager.round_started.connect(_on_round_started)
	GameManager.game_ended.connect(_on_game_ended)
	_players.child_entered_tree.connect(_on_player_spawned)
	if multiplayer.is_server():
		GameManager.start_game()


func _on_round_started(_round_number: int, map_path: String) -> void:
	if _current_map != null:
		_current_map.queue_free()
	var map_scene: PackedScene = load(map_path)
	_current_map = map_scene.instantiate()
	_map_holder.add_child(_current_map)
	if multiplayer.is_server():
		await get_tree().process_frame
		_spawn_all_players()
		_spawn_initial_monsters()


func _spawn_all_players() -> void:
	var spawn_points: Array[Marker3D] = _current_map.get_player_spawn_points()
	var i := 0
	for peer_id: int in Net.players:
		if _players.has_node(str(peer_id)):
			continue
		_spawn_player(peer_id, spawn_points[i % spawn_points.size()].global_position)
		i += 1


func _spawn_player(peer_id: int, spawn_position: Vector3) -> void:
	var scene: PackedScene = load(PLAYER_SCENE_PATH)
	var player: Node3D = scene.instantiate()
	player.name = str(peer_id)
	player.position = spawn_position
	_players.add_child(player)


func _spawn_initial_monsters() -> void:
	for i in MAX_ACTIVE_MONSTERS:
		_spawn_monster()


func _spawn_monster() -> void:
	if _current_map == null:
		return
	var spawn_points: Array[Marker3D] = _current_map.get_monster_spawn_points()
	if spawn_points.is_empty():
		return
	var spawn_point: Marker3D = spawn_points[randi() % spawn_points.size()]
	var scene: PackedScene = load(MONSTER_SCENE_PATH)
	var monster: Node3D = scene.instantiate()
	_next_monster_id += 1
	monster.name = "Monster_%d" % _next_monster_id
	monster.position = spawn_point.global_position
	monster.died.connect(_on_monster_died)
	_monsters.add_child(monster, true)


func _on_monster_died(_monster: Node) -> void:
	if not multiplayer.is_server():
		return
	await get_tree().create_timer(MONSTER_RESPAWN_DELAY_SEC).timeout
	if GameManager.state == GameManager.GameState.PLAYING:
		_spawn_monster()


func _on_player_spawned(player: Node) -> void:
	if _local_player_bound:
		return
	if player.name != str(multiplayer.get_unique_id()):
		return
	_local_player_bound = true
	await get_tree().process_frame
	player.set_player_name(Net.local_player_name)
	_hud.bind_player(player)
	var weapon: Node = player.get_node("WeaponMount").get_child(0)
	_hud.bind_weapon(weapon)


func _on_game_ended(standings: Array[Dictionary]) -> void:
	_podium.show_standings(standings)
