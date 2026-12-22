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

func update(delta)->Vector2:
	var dancing:bool = player.is_dancing()
	var locked:bool = player.is_dead or dancing

	player.crouch_raycast=ray_cast_3d.is_colliding()
	if Input.is_action_pressed("Crouch") and not dancing:
		currentSpeed=crouchSpeed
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
			currentSpeed=runSpeed
		else:
			currentSpeed=walkSpeed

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
