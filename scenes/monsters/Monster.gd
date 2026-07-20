extends CharacterBody3D

## Server-authoritative arena monster: wanders/chases the nearest player and attacks in melee range.
## Killed by Weapon hits calling take_damage(); death awards points through GameManager.

signal died(monster: CharacterBody3D)

const MAX_HEALTH := 60
const MOVE_SPEED := 4.0
const CHASE_RANGE := 14.0
const ATTACK_DAMAGE := 10
const ATTACK_COOLDOWN_SEC := 1.2
const POINTS_ON_KILL := 5

@onready var _model: Node3D = $Model
@onready var _nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var _attack_area: Area3D = $AttackArea
@onready var _health_label: Label3D = $HealthLabel
@onready var _synchronizer: MultiplayerSynchronizer = $MultiplayerSynchronizer

var health: int = MAX_HEALTH:
	set(value):
		health = value
		if is_inside_tree():
			_health_label.text = str(health)

var _last_attacker_peer_id: int = 0
var _attack_cooldown: float = 0.0
var _target_player: Node3D = null


func _ready() -> void:
	add_to_group("monsters")
	_setup_replication()
	_health_label.text = str(health)
	_attack_area.body_entered.connect(_on_attack_area_body_entered)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	_update_target()
	_chase_and_attack(delta)


func take_damage(amount: int, attacker_peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	if health <= 0:
		return
	health = maxi(health - amount, 0)
	_last_attacker_peer_id = attacker_peer_id
	if health <= 0:
		_die()


func _update_target() -> void:
	var nearest: Node3D = null
	var nearest_dist := CHASE_RANGE
	for player in get_tree().get_nodes_in_group("players"):
		if not (player is Node3D):
			continue
		var dist: float = global_position.distance_to((player as Node3D).global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = player
	_target_player = nearest


func _chase_and_attack(delta: float) -> void:
	if _target_player != null:
		_nav_agent.target_position = _target_player.global_position
	_apply_gravity(delta)
	if _target_player == null or _nav_agent.is_navigation_finished():
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		var next_point: Vector3 = _nav_agent.get_next_path_position()
		var direction: Vector3 = next_point - global_position
		direction.y = 0.0
		direction = direction.normalized()
		velocity.x = direction.x * MOVE_SPEED
		velocity.z = direction.z * MOVE_SPEED
		if direction.length() > 0.1:
			_model.rotation.y = atan2(direction.x, direction.z)
	move_and_slide()


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
		velocity.y -= gravity * delta


func _on_attack_area_body_entered(body: Node3D) -> void:
	if not multiplayer.is_server():
		return
	if _attack_cooldown > 0.0:
		return
	if body.is_in_group("players") and body.has_method("take_damage"):
		body.take_damage(ATTACK_DAMAGE)
		_attack_cooldown = ATTACK_COOLDOWN_SEC


func _die() -> void:
	died.emit(self)
	GameManager.register_kill(_last_attacker_peer_id, POINTS_ON_KILL)
	queue_free()


func _setup_replication() -> void:
	var config := SceneReplicationConfig.new()
	for prop: String in [".:position", ".:rotation", ".:health"]:
		config.add_property(NodePath(prop))
		config.property_set_replication_mode(NodePath(prop), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	_synchronizer.replication_config = config
