extends CharacterBody3D

## Networked player controller: WASD movement, mouse-look third-person camera, jump/sprint, weapon firing.
## Instantiated by a spawner that renames this node to str(peer_id) before adding it to the tree,
## which is what determines multiplayer authority below.

signal died(peer_id: int)
signal health_changed(current: int, max: int)

const WALK_SPEED := 6.0
const SPRINT_SPEED := 10.0
const JUMP_VELOCITY := 7.5
const MOUSE_SENSITIVITY := 0.005
const CAMERA_PITCH_MIN_DEG := -60.0
const CAMERA_PITCH_MAX_DEG := 30.0
const MAX_HEALTH := 100

@export var weapon_scene: PackedScene

@onready var _camera_mount: SpringArm3D = $CameraMount
@onready var _camera: Camera3D = $CameraMount/Camera3D
@onready var _model: Node3D = $Model
@onready var _weapon_mount: Node3D = $WeaponMount
@onready var _nametag: Label3D = $Nametag
@onready var _synchronizer: MultiplayerSynchronizer = $MultiplayerSynchronizer

var health: int = MAX_HEALTH
var _camera_yaw: float = 0.0
var _camera_pitch: float = 0.0
var _current_weapon: Node = null


func _ready() -> void:
	add_to_group("players")
	_setup_replication()
	set_multiplayer_authority(str(name).to_int())
	_camera.current = is_multiplayer_authority()
	if is_multiplayer_authority():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if weapon_scene != null:
		_current_weapon = weapon_scene.instantiate()
		_weapon_mount.add_child(_current_weapon)


func set_player_name(player_name: String) -> void:
	_nametag.text = player_name


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event
		_camera_yaw -= motion.relative.x * MOUSE_SENSITIVITY
		_camera_pitch = clampf(
			_camera_pitch - motion.relative.y * MOUSE_SENSITIVITY,
			deg_to_rad(CAMERA_PITCH_MIN_DEG),
			deg_to_rad(CAMERA_PITCH_MAX_DEG)
		)
	if event.is_action_pressed("pause_menu"):
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if captured else Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	rotation.y = _camera_yaw
	_camera_mount.rotation.x = _camera_pitch
	_apply_gravity(delta)
	_apply_jump()
	_apply_movement()
	move_and_slide()
	if Input.is_action_just_pressed("fire"):
		_fire()


func take_damage(amount: int) -> void:
	if not multiplayer.is_server():
		return
	health = maxi(health - amount, 0)
	_report_health.rpc(health)
	if health <= 0:
		died.emit(str(name).to_int())


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
		velocity.y -= gravity * delta


func _apply_jump() -> void:
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY


func _apply_movement() -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	var move_direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	velocity.x = move_direction.x * speed
	velocity.z = move_direction.z * speed
	if move_direction.length() > 0.1:
		_model.rotation.y = atan2(move_direction.x, move_direction.z)


func _fire() -> void:
	if _current_weapon != null and _current_weapon.has_method("fire"):
		_current_weapon.fire()


@rpc("authority", "reliable", "call_local")
func _report_health(new_health: int) -> void:
	health = new_health
	health_changed.emit(health, MAX_HEALTH)


func _setup_replication() -> void:
	var config := SceneReplicationConfig.new()
	for prop: String in [".:position", ".:rotation", "Model:rotation"]:
		config.add_property(NodePath(prop))
		config.property_set_replication_mode(NodePath(prop), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	_synchronizer.replication_config = config
