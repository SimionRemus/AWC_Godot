extends RigidBody3D

@export var arrow_speed:float
var hit_something:bool=false
var player:Node3D
const tip_offset:float=0.3828

var ignored:Array[String]=[]
var ignored_by:Dictionary={}	# victim name -> skill that saved them (UncannyReflexes or Blur)
@export var pass_radius:float=0.4	# tip-to-body distance (m) that counts as "passing through" an ignored player
var passed:Array[String]=[]

#var gravity:float =ProjectSettings.get_setting("physics/3d/default_gravity")
# Called when the node enters the scene tree for the first time.
func _ready():
	player=get_parent()
	await get_parent().ready_to_shoot
	top_level=true
	apply_impulse(get_transform().basis.y.normalized()*arrow_speed)

func _integrate_forces(state):
	if hit_something:
		return
	var lin_v=state.linear_velocity
	if lin_v.length()<1.0:
		return
	var bas=state.transform.basis
	state.transform.basis=Basis(Quaternion(bas.y,lin_v.normalized()))*bas
	bas=state.transform.basis
	var tip=state.transform.origin+bas.y*tip_offset
	var query=PhysicsRayQueryParameters3D.create(tip,tip+lin_v*state.step,collision_mask,[get_rid(),player.get_rid()])
	var hit=state.get_space_state().intersect_ray(query)
	if hit and not (hit.collider != null and hit.collider.is_in_group("Players")):	# collider is null for ProtonScatter bodies (raw physics-server bodies)
		hit_something=true
		state.transform.origin=hit.position-bas.y*tip_offset
		state.linear_velocity=Vector3.ZERO
		state.angular_velocity=Vector3.ZERO
		call_deferred("stick_to",hit.collider)

func _physics_process(_delta):
	if hit_something or ignored.is_empty():
		return
	var tip=global_position+global_transform.basis.y*tip_offset
	for n in ignored:
		if passed.has(n):
			continue
		var victim=get_node_or_null("/root/World/"+n)
		if victim==null:
			continue
		var closest=Geometry3D.get_closest_point_to_segment(tip,victim.global_position+Vector3(0,0.3,0),victim.global_position+Vector3(0,1.6,0))
		if closest.distance_to(tip)<pass_radius:
			passed.append(n)
			victim.get_node("Skill_tree/Skill_container/"+ignored_by[n]).play_fx()


func stick_to(body):
	freeze=true
	if body!=null:	# null = scatter body with no node: stay where we are (top_level keeps the world position)
		top_level=false
		reparent(body)

func _on_body_entered(body):
	if ignored.has(str(body.name)):
		return
	if hit_something:
		return
	hit_something=true
	if(body!=get_parent()):
		print_debug("it hit ",body,get_multiplayer_authority())
		top_level=false
		freeze=true
		if body.is_in_group("Players"):
			if multiplayer.is_server() and not body.is_dead:
				get_node("/root/World").arrow_hit.rpc(body.name,player.name)
			call_deferred("attach_to_bone",body)
		else:
			call_deferred("reparent",body)
			
func attach_to_bone(victim):
	$Arrow_Collision.disabled=true
	var skel:Skeleton3D=victim.get_node("%GeneralSkeleton")
	var tip=$Arrow_Collision.global_position
	var best=0
	var best_d=INF
	for i in skel.get_bone_count():
		var d=(skel.global_transform*skel.get_bone_global_pose(i)).origin.distance_squared_to(tip)
		if d<best_d:
			best_d=d
			best=i
	var bone_global=skel.global_transform*skel.get_bone_global_pose(best)
	var arrow_global=global_transform
	var holder=BoneAttachment3D.new()
	victim.get_node("ArrowsHit").add_child(holder)
	holder.use_external_skeleton=true
	holder.external_skeleton=holder.get_path_to(skel)
	holder.bone_name=skel.get_bone_name(best)
	reparent(holder,false)
	transform=bone_global.affine_inverse()*arrow_global

func _on_timer_timeout():
	if(hit_something==false):
		queue_free()

func ignore_player(victim_name:String, skill:String):
	var victim=get_node_or_null("/root/World/"+victim_name)
	if victim==null:
		return
	ignored.append(victim_name)
	ignored_by[victim_name]=skill
	add_collision_exception_with(victim)
