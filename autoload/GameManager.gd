extends Node

## Round flow, scoring, and map rotation for the arena hunt game mode.

signal round_started(round_number: int, map_path: String)
signal round_ended(round_number: int, final_scores: Dictionary)
signal game_ended(standings: Array[Dictionary])
signal score_updated(peer_id: int, new_score: int)

enum GameState { LOBBY, PLAYING, ROUND_END, GAME_OVER }

const TOTAL_ROUNDS := 3
const ROUND_DURATION_SEC := 180.0
const ROUND_INTERMISSION_SEC := 5.0

var map_pool: Array[String] = [
	"res://scenes/maps/arena_ruins.tscn",
]

var state: GameState = GameState.LOBBY
var current_round: int = 0
var round_time_left: float = 0.0
var scores: Dictionary = {}
var _map_order: Array[String] = []


func _ready() -> void:
	Net.player_registered.connect(_on_player_registered)


func _physics_process(delta: float) -> void:
	if state != GameState.PLAYING:
		return
	if not Net.is_host():
		return
	round_time_left -= delta
	if round_time_left <= 0.0:
		end_round()


func start_game() -> void:
	if not Net.is_host():
		return
	scores.clear()
	for peer_id: int in Net.players:
		scores[peer_id] = 0
	current_round = 0
	_map_order = map_pool.duplicate()
	_map_order.shuffle()
	_start_next_round()


func register_kill(peer_id: int, points: int = 1) -> void:
	if not Net.is_host():
		return
	if not scores.has(peer_id):
		scores[peer_id] = 0
	scores[peer_id] += points
	_broadcast_score.rpc(peer_id, scores[peer_id])


func get_standings() -> Array[Dictionary]:
	var standings: Array[Dictionary] = []
	for peer_id: int in scores:
		var player_info: Dictionary = Net.players.get(peer_id, {})
		var player_name: String = player_info.get("name", "Hunter")
		standings.append({"peer_id": peer_id, "name": player_name, "score": scores[peer_id]})
	standings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	return standings


func end_round() -> void:
	if not Net.is_host():
		return
	state = GameState.ROUND_END
	_report_round_end.rpc(current_round, scores)
	if current_round >= TOTAL_ROUNDS:
		_report_game_end.rpc(get_standings())
	else:
		await get_tree().create_timer(ROUND_INTERMISSION_SEC).timeout
		_start_next_round()


func _start_next_round() -> void:
	current_round += 1
	round_time_left = ROUND_DURATION_SEC
	state = GameState.PLAYING
	var map_path: String = _map_order[(current_round - 1) % _map_order.size()]
	_report_round_start.rpc(current_round, map_path)


func _on_player_registered(peer_id: int, _player_info: Dictionary) -> void:
	if not scores.has(peer_id):
		scores[peer_id] = 0


@rpc("authority", "reliable", "call_local")
func _report_round_start(round_number: int, map_path: String) -> void:
	round_started.emit(round_number, map_path)


@rpc("authority", "reliable", "call_local")
func _report_round_end(round_number: int, final_scores: Dictionary) -> void:
	round_ended.emit(round_number, final_scores)


@rpc("authority", "reliable", "call_local")
func _report_game_end(standings: Array[Dictionary]) -> void:
	state = GameState.GAME_OVER
	game_ended.emit(standings)


@rpc("authority", "reliable", "call_local")
func _broadcast_score(peer_id: int, new_score: int) -> void:
	scores[peer_id] = new_score
	score_updated.emit(peer_id, new_score)
