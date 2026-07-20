extends CanvasLayer

## In-round overlay: health/ammo for the local player, round timer, score, and a toggleable scoreboard.

@onready var _health_bar: ProgressBar = $Root/BottomLeftMargin/StatsBox/HealthBar
@onready var _ammo_label: Label = $Root/BottomLeftMargin/StatsBox/AmmoLabel
@onready var _round_timer_label: Label = $Root/TopCenterBox/RoundTimerLabel
@onready var _round_label: Label = $Root/TopCenterBox/RoundLabel
@onready var _score_label: Label = $Root/TopRightMargin/ScoreLabel
@onready var _scoreboard_panel: Panel = $Root/ScoreboardPanel
@onready var _entries_list: VBoxContainer = $Root/ScoreboardPanel/ScoreboardBox/EntriesList

var _local_peer_id: int = 0


func _ready() -> void:
	GameManager.round_started.connect(_on_round_started)
	GameManager.score_updated.connect(_on_score_updated)


func _process(_delta: float) -> void:
	if GameManager.state == GameManager.GameState.PLAYING:
		_round_timer_label.text = _format_time(GameManager.round_time_left)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_scoreboard"):
		_refresh_scoreboard()
		_scoreboard_panel.visible = true
	elif event.is_action_released("toggle_scoreboard"):
		_scoreboard_panel.visible = false


func bind_player(player: CharacterBody3D) -> void:
	_local_peer_id = multiplayer.get_unique_id()
	player.health_changed.connect(_on_health_changed)
	_on_health_changed(player.health, player.MAX_HEALTH)


func bind_weapon(weapon: Node) -> void:
	weapon.ammo_changed.connect(_on_ammo_changed)
	_on_ammo_changed(weapon.ammo, weapon.MAX_AMMO)


func _on_health_changed(current: int, max_health: int) -> void:
	_health_bar.max_value = max_health
	_health_bar.value = current


func _on_ammo_changed(current: int, max_ammo: int) -> void:
	_ammo_label.text = "Ammo: %d / %d" % [current, max_ammo]


func _on_round_started(round_number: int, _map_path: String) -> void:
	_round_label.text = "Round %d / %d" % [round_number, GameManager.TOTAL_ROUNDS]


func _on_score_updated(peer_id: int, new_score: int) -> void:
	if peer_id == _local_peer_id:
		_score_label.text = "Score: %d" % new_score


func _refresh_scoreboard() -> void:
	for child in _entries_list.get_children():
		child.queue_free()
	for entry: Dictionary in GameManager.get_standings():
		var row := Label.new()
		row.text = "%s — %d" % [entry["name"], entry["score"]]
		_entries_list.add_child(row)


func _format_time(seconds: float) -> String:
	var total := maxi(int(seconds), 0)
	return "%02d:%02d" % [total / 60, total % 60]
