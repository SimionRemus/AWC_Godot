extends BaseSkill

@export var base_range:float = 8.0	# metres along the aim line at level 1 (x1.5, x2)
@export var ground_mask:int = 2	# layer 2 "ground": the line stops on it and passes through everything else
@export var min_distance:float = 0.5	# metres of forward progress, shorter blinks are refused
@export var step_back:float = 0.25	# metres between checks when the end point is blocked
@export var ground_lift:float = 0.05	# metres, keeps the feet just above the ground

@export var range_margin:float = 2.0	# metres added to the range on the host check (eye height + rounding)
@export var from_tolerance:float = 5.0	# metres the reported start may differ from the host's copy (lag)
@export var blink_grace_ms:int = 1000	# plausibility check pause after an accepted blink

@onready var world = get_node("/root/World")
@onready var player = $"../../.." as Player

func get_range(level:int)->float:
	return base_range * (1.0 + (level - 1) / 2.0)

func active_shape()->CollisionShape3D:
	if player.movement.collShape.disabled:
		return player.movement.collShapeCrouch
	return player.movement.collShape


# true when the player's active capsule, with the feet at pos, touches no world collider
func is_free(pos:Vector3)->bool:
	var coll:CollisionShape3D = active_shape()
	if coll.disabled:
		coll = player.movement.collShapeCrouch
	var offset:Transform3D = player.global_transform.affine_inverse() * coll.global_transform
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = coll.shape
	query.transform = Transform3D(player.global_basis, pos) * offset
	query.collision_mask = 1 | 256
	query.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

# number of surfaces a line from 'from' to 'to' enters (rays only hit surfaces from outside)
func count_hits(from:Vector3, to:Vector3)->int:
	var space = player.get_world_3d().direct_space_state
	var dir:Vector3 = (to - from).normalized()
	var n:int = 0
	var a:Vector3 = from
	while n < 8:
		var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(a, to, 1, [player.get_rid()]))
		if hit.is_empty():
			break
		n += 1
		a = hit.position + dir * 0.01
	return n

# true when p is inside an obstacle: tthe line from the body centre enters more surfaces than it leaves before p
func is_inside(eye:Vector3, p:Vector3)->bool:
	return count_hits(eye, p) != count_hits(p, eye)

# Returns the destination (feet position), or Vector3.INF when the blink is refused.
func find_destination(level:int)->Vector3:
	var cam:Camera3D = player.get_node("Head/Camera3D")
	var eye:Vector3 = cam.global_position
	var dir:Vector3 = -cam.global_basis.z
	var reach:float = get_range(level)
	var query = PhysicsRayQueryParameters3D.create(eye, eye + dir * reach, ground_mask, [player.get_rid()])
	var hit = player.get_world_3d().direct_space_state.intersect_ray(query)
	var d:float = reach
	if hit:
		d = eye.distance_to(hit.position) - active_shape().shape.radius - ground_lift
	var body_centre:Vector3 = active_shape().global_position
	var centre_offset:Vector3 = body_centre - player.global_position
	while d >= min_distance:
		var feet:Vector3 = eye + dir * d + Vector3.UP * ground_lift
		if (feet - player.global_position).dot(dir) >= min_distance and is_free(feet) and not is_inside(body_centre, feet + centre_offset):
			return feet
		d -= step_back
	return Vector3.INF

func try_use(level:int)->void:
	if level <= 0 or player.is_dead or player.bow.aiming or player.pause_mouse_movement or not world.my_skill_ready(skill_name):
		return
	var dest:Vector3 = find_destination(level)
	if dest == Vector3.INF:
		return
	var from:Vector3 = player.global_position
	player.global_position = dest
	player.velocity.y = 0
	world.start_my_cooldown(skill_name, cooldown)
	blink_used.rpc_id(1, from, dest)
	SignalRouter.player_disguise_finished.emit()

# Runs on the host's copy of this player.
@rpc("any_peer","call_local","reliable")
func blink_used(from:Vector3, to:Vector3):
	if not multiplayer.is_server():
		return
	var owner_id:int = player.get_multiplayer_authority()
	if multiplayer.get_remote_sender_id() != owner_id:
		return
	var id:String = str(owner_id)
	var level:int = world.skill_level(id, skill_name)
	var pos:Vector3 = player.global_position
	var near:bool = min(pos.distance_to(from), pos.distance_to(to)) <= from_tolerance
	var ok:bool = level > 0 and world.skill_ready(id, skill_name) and near \
		and not player.is_dead and not player.bow.aiming and not player.dancing \
		and from.distance_to(to) <= get_range(level) + range_margin
	if not ok:
		print("[BLINK] host refused player ", id, " level ", level, " ready ", world.skill_ready(id, skill_name), " near ", near, " dist ", from.distance_to(to))
		if owner_id != 1:
			player.snap_back.rpc_id(owner_id, player.movement.last_good_pos)
		return
	player.movement.last_good_pos = to
	player.movement.grace_until_ms = Time.get_ticks_msec() + blink_grace_ms
	world.start_cooldown(id, skill_name, cooldown)
