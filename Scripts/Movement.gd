extends Node
class_name Movement

@onready var player: Player = get_parent()
@onready var head = $"../Head"
const mouse_sens:float=0.2

const default_walkSpeed:float=5.0
const default_runSpeed:float=10.0
const default_crouchSpeed:float=2.5
const default_jumpVelocity:float=6
const crouchDepth:float=0.5

var walkSpeed:float=default_walkSpeed
var runSpeed:float=default_runSpeed
var crouchSpeed:float=default_crouchSpeed
var jumpVelocity:float=default_jumpVelocity
var lerp_speed:float=10.0
var direction:Vector3=Vector3.ZERO
var currentSpeed:float=walkSpeed

var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var ray_cast_3d = $"../RayCast3D"
@onready var collShape = $"../CollisionShape3D"
@onready var collShapeCrouch = $"../CollisionShape3D_crouch"
@onready var athlete = $"../Skill_tree/Skill_container/Athlete"

### host_check vars (used to prevent teleportation)
@export var check_interval:float=1.0
@export var speed_margin:float=1.5
@export var max_fall_speed:float=40.0
@export var respawn_grace_ms:int=2000
@export var spawn_grace_ms:int=3000
var check_timer:float=0.0
var last_good_pos:Vector3
var grace_until_ms:int=0
###################################################

func update(delta)->Vector2:
	var dancing:bool = player.is_dancing()
	var locked:bool = player.is_dead or dancing
	var athlete_mult:float=athlete.get_mult(get_node("/root/World").my_levels.get("Athlete",0))
	player.crouch_raycast=ray_cast_3d.is_colliding()
	if Input.is_action_pressed("Crouch") and not dancing:
		currentSpeed=crouchSpeed*athlete_mult
		head.position.y=lerp(head.position.y,1.8-crouchDepth,delta*lerp_speed)
		head.position.z=lerp(head.position.z,-0.35,delta*lerp_speed)
		collShape.disabled=true
		collShapeCrouch.disabled=false
	elif !player.crouch_raycast:
		collShape.disabled=false
		collShapeCrouch.disabled=true
		head.position.y=lerp(head.position.y,1.8,delta*lerp_speed)
		head.position.z=lerp(head.position.z,0.0,delta*lerp_speed)
		if Input.is_action_pressed("Sprint"):
			currentSpeed=runSpeed*athlete_mult
		else:
			currentSpeed=walkSpeed*athlete_mult

	if not player.is_on_floor():
		player.velocity.y -= gravity * delta

	if Input.is_action_just_pressed("Jump") and player.is_on_floor() and not locked:
		player.velocity.y = jumpVelocity
	var input_dir = Vector2.ZERO 
	if locked:
		input_dir = Vector2.ZERO 
	else:
		input_dir = Input.get_vector("Left", "Right", "Forward", "Backward")

	direction = lerp(direction,(player.transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized(),delta*lerp_speed)
	if direction:
		player.velocity.x = direction.x * currentSpeed
		player.velocity.z = direction.z * currentSpeed
	else:
		if(player.is_on_floor()):
			player.velocity.x = move_toward(player.velocity.x, 0, 0.00001)
			player.velocity.z = move_toward(player.velocity.z, 0, 0.00001)
	return input_dir


func _input(event):
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and !player.pause_mouse_movement:
		if(!player.paused and not player.is_dead and (!player.disable_movement or player.bow.aiming)):
			player.rotate_y(deg_to_rad(-event.relative.x*mouse_sens))
			head.rotate_x(deg_to_rad(-event.relative.y*mouse_sens))
			head.rotation.x=clamp(head.rotation.x,deg_to_rad(-85),deg_to_rad(90))
			head.rotation.y=0
			head.rotation.z=0
			
func apply_lock():
	if(player.bow.aiming and not player.pause_mouse_movement):
		player.disable_movement=true
	else:
		player.disable_movement=false
	#Dancing
	if(player.is_dancing()):
		player.disable_movement=true
	#Dying
	if(Input.is_action_just_pressed("Die") or player.is_dead):
		player.disable_movement=true
	if(player.disable_movement):
		if(!player.bow.aiming):
			player.velocity.x=move_toward(player.velocity.x, 0,0.00001)
			player.velocity.y=move_toward(player.velocity.y, 0,0.00001)
			player.velocity.z=move_toward(player.velocity.z, 0,0.00001)
		else:
			if(Input.is_action_just_pressed("Jump")):
				player.velocity.y -=jumpVelocity
			player.velocity.x=move_toward(player.velocity.x, 0,currentSpeed)
			player.velocity.z=move_toward(player.velocity.z, 0,currentSpeed)

func host_check(delta):
	var now:int=Time.get_ticks_msec()
	if player.is_dead:
		grace_until_ms=now+respawn_grace_ms
	if now<grace_until_ms:
		last_good_pos=player.position
		check_timer=0.0
		return
	check_timer+=delta
	if check_timer<check_interval:
		return
	var moved:Vector3=player.position-last_good_pos
	var horizontal:float=Vector2(moved.x,moved.z).length()/check_timer
	var vertical:float=moved.y/check_timer
	var athlete_mult:float=athlete.get_mult(get_node("/root/World").skill_level(player.name,"Athlete"))
	if horizontal>default_runSpeed*athlete_mult*speed_margin or vertical>default_jumpVelocity*speed_margin or vertical<-max_fall_speed:
		print("[PLAUSIBILITY] player ",player.name," moved ",moved," in ",check_timer," s (h ",horizontal," m/s, v ",vertical," m/s)")
		player.snap_back.rpc_id(player.name.to_int(), last_good_pos)
		grace_until_ms=now+respawn_grace_ms
	else:
		last_good_pos=player.position
	check_timer=0.0
