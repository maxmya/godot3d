extends Node

## Local-network multiplayer session management: hosting, joining, and the player registry.

signal player_registered(peer_id: int, player_info: Dictionary)
signal player_removed(peer_id: int)
signal connection_failed
signal server_disconnected

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 8

var players: Dictionary = {}
var local_player_name: String = "Hunter"


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host_game(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MAX_PLAYERS)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	_register_player(1, local_player_name)
	return OK


func join_game(address: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	return OK


func leave_game() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	players.clear()


func is_host() -> bool:
	return multiplayer.is_server()


func _register_player(peer_id: int, player_name: String) -> void:
	players[peer_id] = {"name": player_name, "score": 0}
	player_registered.emit(peer_id, players[peer_id])


@rpc("any_peer", "reliable")
func request_register(player_name: String) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	_register_player(sender_id, player_name)
	for peer_id: int in players:
		_receive_player.rpc_id(sender_id, peer_id, players[peer_id])
	_receive_player.rpc(sender_id, players[sender_id])


@rpc("authority", "reliable")
func _receive_player(peer_id: int, player_info: Dictionary) -> void:
	players[peer_id] = player_info
	player_registered.emit(peer_id, player_info)


func _on_peer_disconnected(peer_id: int) -> void:
	players.erase(peer_id)
	player_removed.emit(peer_id)


func _on_connected_to_server() -> void:
	request_register.rpc_id(1, local_player_name)


func _on_connection_failed() -> void:
	connection_failed.emit()


func _on_server_disconnected() -> void:
	players.clear()
	server_disconnected.emit()
