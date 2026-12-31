extends BaseSkill

@export var cooldown_by_level:Array[float] = [30.0, 20.0, 10.0]	# seconds, index = level - 1

@onready var player = $"../../.." as Player
@onready var world = get_node("/root/World")

@export var max_step_back:float = 2.5	# metres to search back along the arrow's line for a free spot
@export var step_back:float = 0.25	# metres between checks
@export var ground_lift:float = 0.05	# metres, keeps the feet just above a surface
@export var swap_grace_ms:int = 1000	# plausibility check pause after a swap

@onready var blink = $"../Blink"



func get_cooldown(level:int)->float:
	return cooldown_by_level[clampi(level - 1, 0, cooldown_by_level.size() - 1)]

# Owner side: ask the host to swap to the latest arrow.
func try_use(level:int)->void:
	if level <= 0 or player.is_dead or player.pause_mouse_movement or not world.my_skill_ready(skill_name):
		return
	request_swap.rpc_id(1)

# Host side: feet position near the arrow, or Vector3.INF when no free spot is found.
func find_destination(arrow:Node3D)->Vector3:
	var dir:Vector3 = arrow.global_basis.y.normalized()
	var tip:Vector3 = arrow.global_position + dir * arrow.tip_offset
	var body_centre:Vector3 = blink.active_shape().global_position
	var centre_offset:Vector3 = body_centre - player.global_position
	var d:float = 0.0
	while d <= max_step_back:
		var feet:Vector3 = tip - dir * d - centre_offset + Vector3.UP * ground_lift
		if blink.is_free(feet) and not blink.is_inside(body_centre, feet + centre_offset):
			return feet
		d += step_back
	return Vector3.INF

# Runs on the host's copy of this player.
@rpc("any_peer","call_local","reliable")
func request_swap():
	if not multiplayer.is_server():
		return
	var owner_id:int = player.get_multiplayer_authority()
	if multiplayer.get_remote_sender_id() != owner_id:
		return
	var id:String = str(owner_id)
	var level:int = world.skill_level(id, skill_name)
	if level <= 0 or not world.skill_ready(id, skill_name) or player.is_dead or player.dancing:
		print("[SWAP] host refused player ", id, " level ", level)
		return
	var arrow = player.bow.last_arrow
	if not is_instance_valid(arrow):
		print("[SWAP] host: no arrow for player ", id)
		return
	var tip:Vector3 = arrow.global_position + arrow.global_basis.y * arrow.tip_offset
	#print("[SWAP] host: player ", id, " arrow tip ", tip, " (player at ", player.global_position, ")")
	var dest:Vector3 = find_destination(arrow)
	if dest == Vector3.INF:
		print("[SWAP] host: no free spot near the arrow for player ", id)
		return
	player.movement.last_good_pos = dest
	player.movement.grace_until_ms = Time.get_ticks_msec() + swap_grace_ms
	world.start_cooldown(id, skill_name, get_cooldown(level))
	apply_swap.rpc_id(owner_id, dest)
	
	
# Runs on the owner, accepted only from the host.
@rpc("any_peer","call_local","reliable")
func apply_swap(dest:Vector3):
	if multiplayer.get_remote_sender_id() != 1:
		return
	player.global_position = dest
	player.velocity = Vector3.ZERO
	SignalRouter.player_disguise_finished.emit()
