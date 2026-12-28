extends CharacterBody3D
class_name Player

##| DEBUG and scoring|##
@onready var name_label = $Name
@onready var skill_tree = $Skill_tree
var pause_mouse_movement:bool = false

##| Skill signals |##
signal player_disguise_finished

##| Game Vars |##
@export var kill_height:float=-30.0

@onready var cam=$Head/Camera3D
@onready var animation_tree = $AnimationTree
@onready var animation_player = $Archer_packed/AnimationPlayer

@onready var bow: Bow = $Bow
@onready var movement: Movement = $Movement
@onready var animation_driver: AnimationDriver = $AnimationDriver

var paused:bool=false
signal pause
signal unpause
@onready var signalRouter=get_node("/root/SignalRouter")
@onready var spawn_points=get_node("/root/World/SpawnPoints")

@export var on_floor:bool=false
@export var input_dir:Vector2=Vector2.ZERO
@export var crouching:bool=false
@export var sprinting:bool=false
@export var dancing:bool=false

#var _dbg_on_floor:bool=false
var crouch_raycast:bool=false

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



func _enter_tree():
	set_multiplayer_authority(name.to_int())
	
func _ready():
	#print_debug(position)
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

func _process(delta):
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
		bow.aiming=Input.is_action_pressed("Aim") and not pause_mouse_movement and not crouch_raycast and not is_dancing()
	if Input.is_action_just_pressed("Shoot") and bow.can_shoot():
		bow.rpc("fire",bow.nocked_arrow.global_transform)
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
	animation_driver.update_synced()
	bow.update_aim_state()
	if multiplayer.is_server() and not is_multiplayer_authority():
		movement.host_check(delta)
	if not is_multiplayer_authority():
		return
	if position.y < kill_height:
		if not fall_reported:
			fall_reported=true
			if not is_dead:
				get_node("/root/World").report_suicide.rpc()
			is_dead=true
	else:
		fall_reported=false
	input_dir=movement.update(delta)	
	crouching=is_crouching()
	sprinting=Input.is_action_pressed("Sprint")

	if Input.is_action_just_pressed("Dance") and not crouching:
		player_disguise_finished.emit()
	if Input.is_action_just_pressed("Die"):
		if not is_dead:
			get_node("/root/World").report_suicide.rpc()
		is_dead=true
	animation_driver.update(crouching)
	dancing=animation_tree.get("parameters/playback").get_current_node()=="Dance"
	if(shooting):
		bow.shoot_arrow(bow.nocked_arrow.global_transform)
	else:
		bow.shooting_sound_started=false	
	#var v_before:Vector3=velocity
	bow.update_aim_sound()
	movement.apply_lock()
	move_and_slide()
	on_floor=is_on_floor()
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
	player_disguise_finished.emit()

func connect_skill_signals()->void:
	skill_tree.get_node("Skill_container/Disguise").connect("disguise_triggered",on_disguise_triggered)
	
func on_disguise_triggered()->void:
	get_node("Archer_packed").visible=false
	
func is_dancing()->bool:
	# just_pressed covers the frame before the AnimationTree enters Dance. Only call this on the authority (Input is local).
	return (Input.is_action_just_pressed("Dance") and not is_crouching()) or animation_tree.get("parameters/playback").get_current_node()=="Dance"

func is_crouching()->bool:
	return Input.is_action_pressed("Crouch") or crouch_raycast

###RPCs
@rpc("any_peer","reliable")
func request_spawn_point():
	var asker=multiplayer.get_remote_sender_id()
	var tf=await get_node("/root/World").get_free_spawn_transform()
	movement.grace_until_ms=Time.get_ticks_msec()+movement.spawn_grace_ms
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

@rpc("any_peer","reliable")
func snap_back(last_good_pos:Vector3):
	if multiplayer.get_remote_sender_id()!=1:
		return
	position=last_good_pos
	velocity=Vector3.ZERO
