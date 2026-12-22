extends Node
class_name Bow

@onready var player: Player = get_parent()
const draw_time:float=1.07 #this is directly tied to the animation drawing the bow. ONLY CHANGE TOGETHER.
var aiming:bool=false
var reloading:bool=false
var aim_started_ms:int=0
var aiming_sound_started:bool=false

var shooting_sound_started:bool=false
var arrow_scene=preload("res://Scenes/arrow.tscn")

@onready var ap_nock = $"../AP_container/AP_nock"
@onready var ap_release = $"../AP_container/AP_release"
@onready var reload_timer = $"../Reload_Timer"
@onready var aim_ik = $"../Archer_packed/Armature/GeneralSkeleton/Aim_IK"
@onready var nocked_arrow = $"../Archer_packed/Armature/GeneralSkeleton/BA3D_ArrowHand/ArrowSlot"
@onready var general_skeleton = $"../Archer_packed/Armature/GeneralSkeleton"
@onready var animation_tree = $"../AnimationTree"


func _ready():
	pass

func _process(_delta):
	if animation_tree.get("parameters/playback").get_current_node()=="Death" and aim_ik.is_running():
		aim_ik.stop()
		nocked_arrow.visible=false

func can_shoot()->bool:
	return not player.pause_mouse_movement and aiming and not reloading and !player.crouch_raycast and Time.get_ticks_msec()-aim_started_ms>=draw_time*1000 and not player.is_dead

func cancel_aim():
	aiming=false
	aim_ik.stop()
	animation_tree.set("parameters/conditions/Aim",false)
	animation_tree.set("parameters/conditions/NotAim",true)
	nocked_arrow.visible=false


func shoot_arrow():
	if player.pause_mouse_movement:
		return
	nocked_arrow.visible=false
	if (ap_release.playing==false and shooting_sound_started==false):
		ap_release.play()
		shooting_sound_started=true
	var arrow=arrow_scene.instantiate()
	arrow.set_multiplayer_authority(player.name.to_int())
	player.add_collision_exception_with(arrow)
	#get_tree().get_root().get_node("World").get_node("Arrow_Holder").
	player.add_child(arrow,true)
	arrow.global_position=nocked_arrow.global_position
	arrow.global_rotation=nocked_arrow.global_rotation
	arrow.global_transform=nocked_arrow.global_transform
	arrow.arrow_speed=10
	player.ready_to_shoot.emit()
	reload_timer.start()
	reloading=true
	_on_reload_timer()
	aiming=false
	aim_ik.stop()
	general_skeleton.clear_bones_global_pose_override()
	animation_tree.set("parameters/conditions/Aim",false)
	animation_tree.set("parameters/conditions/NotAim",true)

func _on_reload_timer():
	await reload_timer.timeout
	reloading=false
	if aiming:
		nocked_arrow.visible=true

func update_aim_sound():
	if aiming and not player.pause_mouse_movement:
		if ap_nock.playing==false and aiming_sound_started==false:
			ap_nock.play()
			aiming_sound_started=true
			# Following line is for disguise
			player.player_disguise_finished.emit()
	else:
		aiming_sound_started=false


@rpc("reliable","any_peer","call_local")
func updateAim(id,aim):
	if !is_multiplayer_authority():
		if player.name==id:
			aiming=aim
	else:
		aiming=Input.is_action_pressed("Aim") and not player.pause_mouse_movement and not player.crouch_raycast and not player.is_dancing()


	if aiming and !player.crouch_raycast:
		aim_started_ms=Time.get_ticks_msec()
		aim_ik.start()
		animation_tree.set("parameters/conditions/Aim",aiming)
		animation_tree.set("parameters/conditions/NotAim",!aiming)
		if(not reloading):
			nocked_arrow.visible=true
	else:
		aim_ik.stop()
		general_skeleton.clear_bones_global_pose_override()
		animation_tree.set("parameters/conditions/Aim",aiming)
		animation_tree.set("parameters/conditions/NotAim",!aiming)
		nocked_arrow.visible=false

@rpc("reliable","authority","call_local")
func spawnBullets():
	shoot_arrow()
