extends Control

## Host/join screen: wires the UI to the Net autoload and hands off to the game world on connect.

const GAME_SCENE_PATH := "res://scenes/Game.tscn"
const DEFAULT_NAME := "Hunter"

@onready var _name_input: LineEdit = $Center/Panel/Content/PlayerNameInput
@onready var _address_input: LineEdit = $Center/Panel/Content/JoinRow/AddressInput
@onready var _host_button: Button = $Center/Panel/Content/HostButton
@onready var _join_button: Button = $Center/Panel/Content/JoinRow/JoinButton
@onready var _status_label: Label = $Center/Panel/Content/StatusLabel


func _ready() -> void:
	_host_button.pressed.connect(_on_host_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	Net.connection_failed.connect(_on_connection_failed)
	multiplayer.connected_to_server.connect(_on_connected)


func _on_host_pressed() -> void:
	Net.local_player_name = _resolve_player_name()
	var error := Net.host_game()
	if error != OK:
		_status_label.text = "Failed to host: %s" % error_string(error)
		return
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_join_pressed() -> void:
	Net.local_player_name = _resolve_player_name()
	var address := _address_input.text.strip_edges()
	if address.is_empty():
		address = "127.0.0.1"
	_status_label.text = "Connecting to %s..." % address
	var error := Net.join_game(address)
	if error != OK:
		_status_label.text = "Failed to connect: %s" % error_string(error)


func _on_connected() -> void:
	get_tree().change_scene_to_file(GAME_SCENE_PATH)


func _on_connection_failed() -> void:
	_status_label.text = "Could not reach host."


func _resolve_player_name() -> String:
	var typed := _name_input.text.strip_edges()
	return typed if not typed.is_empty() else DEFAULT_NAME
