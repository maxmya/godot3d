extends Node3D

## Hitscan blaster: raycasts from the muzzle for instant local feedback, then asks the server
## to validate and apply damage via RPC. Mounted under a Player's WeaponMount; fire() is called
## by the owning Player controller in response to the "fire" input action.

signal ammo_changed(current: int, max: int)

const DAMAGE := 20
const FIRE_RATE_SEC := 0.25
const MAX_AMMO := 12
const RELOAD_SEC := 1.5

@onready var _hit_scan: RayCast3D = $Muzzle/HitScan
@onready var _fire_sound: AudioStreamPlayer3D = $Muzzle/FireSound
@onready var _muzzle_flash: GPUParticles3D = $Muzzle/MuzzleFlash

var ammo: int = MAX_AMMO
var _fire_cooldown: float = 0.0
var _reloading: bool = false


func _process(delta: float) -> void:
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)


func fire() -> void:
	if _fire_cooldown > 0.0 or _reloading:
		return
	if ammo <= 0:
		_start_reload()
		return
	_fire_cooldown = FIRE_RATE_SEC
	ammo -= 1
	ammo_changed.emit(ammo, MAX_AMMO)
	_fire_sound.play()
	_muzzle_flash.restart()
	_hit_scan.force_raycast_update()
	if _hit_scan.is_colliding():
		var target: Object = _hit_scan.get_collider()
		if target is Node and (target as Node).has_method("take_damage"):
			var target_path: NodePath = (target as Node).get_path()
			_request_hit.rpc_id(1, target_path, multiplayer.get_unique_id())


func _start_reload() -> void:
	_reloading = true
	await get_tree().create_timer(RELOAD_SEC).timeout
	ammo = MAX_AMMO
	ammo_changed.emit(ammo, MAX_AMMO)
	_reloading = false


@rpc("any_peer", "reliable")
func _request_hit(target_path: NodePath, attacker_peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var node: Node = get_node_or_null(target_path)
	if node == null or not node.has_method("take_damage"):
		return
	if node.is_in_group("monsters"):
		node.take_damage(DAMAGE, attacker_peer_id)
	elif node.is_in_group("players"):
		node.take_damage(DAMAGE)
