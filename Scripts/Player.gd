extends CharacterBody3D
class_name Player

##| DEBUG and scoring|##
@onready var name_label = $Name
@onready var score_label = $Score
var score:int=0
@onready var skill_tree = $Skill_tree
var pause_mouse_movement:bool = false

##| Skill signals |##
signal player_disguise_finished

##| Game Vars |##

@onready var head=$Head
@onready var collShape=$CollisionShape3D
@onready var collShapeCrouch=$CollisionShape3D_crouch
@onready var ray_cast_3d = $RayCast3D
@onready var cam=$Head/Camera3D
@onready var animation_tree = $AnimationTree
@onready var animation_player = $Archer_packed/AnimationPlayer

@onready var bow: Bow = $Bow
@onready var movement: Movement = $Movement

var paused:bool=false
signal pause
signal unpause
@onready var signalRouter=get_node("/root/SignalRouter")
@onready var spawn_points=get_node("/root/World/SpawnPoints")

var crouch_raycast:bool=false

var was_on_floor:bool=true
var was_respawned:bool=false
var fall_reported:bool=false
var fast_reported:bool=false
var spawn_debug_frames:int=0
var disable_movement:bool=false
var mouse_mode_captured:bool=true


@export var arrow_speed:float
@warning_ignore("unused_signal") signal ready_to_shoot
var shooting:bool=false
@export var is_dead:bool
@onready var arrows_hit = $ArrowsHit
# Get the gravity from the project settings to be synced with RigidBody nodes.
var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

func _enter_tree():
	set_multiplayer_authority(name.to_int())
	
func _ready():
	#print_debug(position)
	bow.nocked_arrow.visible=false
	skill_tree.visible=false
	if not is_multiplayer_authority():
		return
	pause.connect(signalRouter._on_pause)
	unpause.connect(signalRouter._on_unpause)
	player_disguise_finished.connect(signalRouter._on_player_disguise_finished)

	if not multiplayer.is_server():
		set_physics_process(false)
		request_spawn_point.rpc_id(1)
	cam.current = is_multiplayer_authority()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	mouse_mode_captured=true
	is_dead=false
	name_label.text="Player "+name
	score_label.text=str(score)

func _process(delta):
	score_label.text=str(score)
	if is_multiplayer_authority() and Input.is_action_just_pressed("Skills"):
		skill_tree.visible= not skill_tree.visible
		if skill_tree.visible:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			pause_mouse_movement=true
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			pause_mouse_movement=false


func _input(event):
	if not is_multiplayer_authority():
		return
	if Input.is_action_just_pressed("Aim") or Input.is_action_just_released("Aim"):
		bow.rpc("updateAim",name,Input.is_action_pressed("Aim") and not pause_mouse_movement)
	if Input.is_action_just_pressed("Shoot") and bow.can_shoot():
		bow.rpc("spawnBullets")
	if Input.is_action_just_pressed("ToggleMouseCaptured"):
		if mouse_mode_captured:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			mouse_mode_captured=false
			pause.emit()
			paused=true
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			mouse_mode_captured=true
			unpause.emit()
			paused=false

func _physics_process(delta):
	if not is_multiplayer_authority():
		return
	if position.y < -15.0:
		if not fall_reported:
			fall_reported=true
			#print("[FELL] peer ",multiplayer.get_unique_id()," player ",name," pos ",position," vel ",velocity," floor ",is_on_floor()," dead ",is_dead)
	else:
		fall_reported=false
#	if is_dead:
#		print_debug(name," died")
#		return
	crouch_raycast=ray_cast_3d.is_colliding()
	if Input.is_action_pressed("Crouch"):
		movement.currentSpeed=movement.crouchSpeed
		head.position.y=lerp(head.position.y,1.8-movement.crouchDepth,delta*movement.lerp_speed)
		head.position.z=lerp(head.position.z,-0.35,delta*movement.lerp_speed)
		collShape.disabled=true
		collShapeCrouch.disabled=false
	elif !crouch_raycast:
		collShape.disabled=false
		collShapeCrouch.disabled=true
		head.position.y=lerp(head.position.y,1.8,delta*movement.lerp_speed)
		head.position.z=lerp(head.position.z,0.0,delta*movement.lerp_speed)
		if Input.is_action_pressed("Sprint"):
			movement.currentSpeed=movement.runSpeed
		else:
			movement.currentSpeed=movement.walkSpeed
	
	# Add the gravity.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Handle Jump.
	if Input.is_action_just_pressed("Jump") and is_on_floor():
		velocity.y = movement.jumpVelocity

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var input_dir = Input.get_vector("Left", "Right", "Forward", "Backward")
	movement.direction = lerp(movement.direction,(transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized(),delta*movement.lerp_speed)
	if movement.direction:
		velocity.x = movement.direction.x * movement.currentSpeed
		velocity.z = movement.direction.z * movement.currentSpeed
	else:
		if(is_on_floor()):
			velocity.x = move_toward(velocity.x, 0, 0.00001)
			velocity.z = move_toward(velocity.z, 0, 0.00001)
			
	#Animation stuff
	animation_tree.set("parameters/Onground/Crouch_walk/blend_position",input_dir)
	animation_tree.set("parameters/Onground/Stand_walk/blend_position",input_dir)
	animation_tree.set("parameters/Onground/Run/blend_position",input_dir)
	
	animation_tree.set("parameters/Onground/conditions/idle",input_dir==Vector2.ZERO and is_on_floor())
	animation_tree.set("parameters/Onground/conditions/walk",!Input.is_action_pressed("Sprint") and input_dir!=Vector2.ZERO and is_on_floor())
	animation_tree.set("parameters/Onground/conditions/crouch",Input.is_action_pressed("Crouch") and  is_on_floor())
	animation_tree.set("parameters/Onground/conditions/run",!Input.is_action_pressed("Crouch") and Input.is_action_pressed("Sprint") and is_on_floor() and input_dir!=Vector2.ZERO)
	animation_tree.set("parameters/Onground/conditions/standing",!Input.is_action_pressed("Crouch") and !Input.is_action_pressed("Sprint") and is_on_floor() and !crouch_raycast)
	animation_tree.set("parameters/conditions/jump",!is_on_floor())
	animation_tree.set("parameters/conditions/landed",!was_on_floor and is_on_floor())
	animation_tree.set("parameters/Onground/conditions/outside",!is_on_floor() or !was_on_floor and is_on_floor() or Input.is_action_just_pressed("Dance") or (Input.is_action_just_pressed("Aim") and not pause_mouse_movement))
	animation_tree.set("parameters/conditions/dance", Input.is_action_just_pressed("Dance"))
	if Input.is_action_just_pressed("Die"):
		is_dead=true
	animation_tree.set("parameters/conditions/death", Input.is_action_just_pressed("Die") or is_dead)
	
	if(was_respawned):
		animation_tree.set("parameters/conditions/respawn",false)
	was_respawned=animation_tree.get("parameters/conditions/respawn")
	was_on_floor=is_on_floor()


	if(shooting):
		bow.shoot_arrow()
	else:
		bow.shooting_sound_started=false	

	#Special states (aim,death, dance)
	#Aiming
	if(bow.aiming and not pause_mouse_movement):
		if (bow.ap_nock.playing==false and bow.aiming_sound_started==false):
			bow.ap_nock.play()
			bow.aiming_sound_started=true
			# Following line is for disguise
			player_disguise_finished.emit()
		disable_movement=true
	else:
		bow.aiming_sound_started=false
		disable_movement=false
	#Dancing
	if(Input.is_action_just_pressed("Dance")):
		disable_movement=true
	#Dying
	if(Input.is_action_just_pressed("Die") or is_dead):
		disable_movement=true
	if(disable_movement):
		if(!bow.aiming):
			velocity.x=move_toward(velocity.x, 0,0.00001)
			velocity.y=move_toward(velocity.y, 0,0.00001)
			velocity.z=move_toward(velocity.z, 0,0.00001)
		else:
			if(Input.is_action_just_pressed("Jump")):
				velocity.y -=movement.jumpVelocity
			velocity.x=move_toward(velocity.x, 0,movement.currentSpeed)
			velocity.z=move_toward(velocity.z, 0,movement.currentSpeed)
	
	#var v_before:Vector3=velocity
	move_and_slide()
	if spawn_debug_frames>0:
		spawn_debug_frames-=1
		#print("[SPAWNDBG] peer ",multiplayer.get_unique_id()," delta ",delta," pos ",position," v_before ",v_before," v_after ",velocity," dir ",direction," speed ",currentSpeed," platform_vel ",get_platform_velocity()," floor ",is_on_floor())
	if velocity.length() > 50.0:
		if not fast_reported:
			fast_reported=true
			var hits:Array=[]
			for i in get_slide_collision_count():
				hits.append(str(get_slide_collision(i).get_collider()))
			#print("[FAST] peer ",multiplayer.get_unique_id()," player ",name," pos ",position," vel ",velocity," floor ",is_on_floor()," hits ",hits," dead ",is_dead," aiming ",bow.aiming)
	elif velocity.length() < 20.0:
		fast_reported=false


func end_of_dance():
	disable_movement=false;

func spawn_rand_point():
	var sp_array=spawn_points.get_children()
	var spawnpoint=sp_array[randi() % sp_array.size()]
	position=spawnpoint.position
	rotation=spawnpoint.rotation
	
func respawn_timer():
	await get_tree().create_timer(5.0).timeout
	if is_multiplayer_authority():
		var tf:Transform3D=await get_node("/root/World").get_free_spawn_transform()
		position=tf.origin
		rotation=tf.basis.get_euler()
		velocity=Vector3.ZERO
		spawn_debug_frames=6

		#print("[spawn:respawn] peer ",multiplayer.get_unique_id()," player ",name," at ",tf.origin," vel ",velocity)
	is_dead=false
	animation_tree.set("parameters/conditions/respawn",true)
	disable_movement=false;
	for a in arrows_hit.get_children():
		a.queue_free()
	bow.cancel_aim()


###RPCs
@rpc("any_peer","reliable")
func request_spawn_point():
	var asker=multiplayer.get_remote_sender_id()
	var tf=await get_node("/root/World").get_free_spawn_transform()
	#print("[spawn:request] host sends ",asker," to ",tf.origin)
	set_spawn.rpc_id(asker,tf)
	
@rpc("any_peer","reliable")
func set_spawn(tf:Transform3D):
	#print("[spawn:set_spawn] peer ",multiplayer.get_unique_id()," from ",position," vel ",velocity," to ",tf.origin)
	transform=tf
	velocity=Vector3.ZERO
	set_physics_process(true)
	spawn_debug_frames=6
	#print("spawned at ", tf.origin)

func connect_skill_signals()->void:
	skill_tree.get_node("Skill_container/Disguise").connect("disguise_triggered",on_disguise_triggered)
	
func on_disguise_triggered()->void:
	get_node("Archer_packed").visible=false
	
