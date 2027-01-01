extends Node
class_name Bow

@onready var player: Player = get_parent()
const draw_time:float=1.07 #this is directly tied to the animation drawing the bow. ONLY CHANGE TOGETHER.
@export var base_speed:float=10.0
@export var aiming:bool=false
var reloading:bool=false
var aim_started_ms:int=0
var aiming_sound_started:bool=false

var shooting_sound_started:bool=false
var arrow_scene=preload("res://Scenes/arrow.tscn")
var last_arrow:Node3D
var shot_counter:int=0	# owner only: id of the next shot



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

func can_shoot()->bool:
	return not player.pause_mouse_movement and aiming and not reloading and !player.crouch_raycast and Time.get_ticks_msec()-aim_started_ms>=draw_time*1000 and not player.is_dead

func cancel_aim():
	aiming=false
	aim_ik.stop()

func shoot_arrow(tf:Transform3D, shot_id:int=0):
	if player.pause_mouse_movement:
		return
	if (ap_release.playing==false and shooting_sound_started==false):
		ap_release.play()
		shooting_sound_started=true
	var arrow=arrow_scene.instantiate()
	arrow.set_multiplayer_authority(player.name.to_int())
	arrow.name="Arrow_"+str(shot_id)
	get_node("/root/World").roll_reflexes(player.name, shot_id)
	player.add_collision_exception_with(arrow)

	player.add_child(arrow,true)
	get_node("/root/World").apply_ignores(arrow)

	last_arrow=arrow
	arrow.global_transform=tf
	var draw = player.get_node("Skill_tree/Skill_container/DrawStrength")
	arrow.arrow_speed =base_speed * draw.get_mult(player.draw_level)

	player.ready_to_shoot.emit()
	reload_timer.start()
	reloading=true
	_on_reload_timer()
	aiming=false
	aim_ik.stop()
	general_skeleton.clear_bones_global_pose_override()
	print("[ARROW] ", player.name, "/", arrow.name)


func _on_reload_timer():
	await reload_timer.timeout
	reloading=false

func update_aim_sound():
	if aiming and not player.pause_mouse_movement:
		if ap_nock.playing==false and aiming_sound_started==false:
			ap_nock.play()
			aiming_sound_started=true
			# Following line is for disguise
			player.player_disguise_finished.emit()
	else:
		aiming_sound_started=false

var was_aiming:bool=false

func update_aim_state():
	if player.is_dead:
		last_arrow = null
	if aiming and not was_aiming:
		aim_started_ms=Time.get_ticks_msec()
		aim_ik.start()
	elif not aiming and was_aiming:
		general_skeleton.clear_bones_global_pose_override()
	was_aiming=aiming
	animation_tree.set("parameters/conditions/Aim",aiming)
	animation_tree.set("parameters/conditions/NotAim",not aiming)
	nocked_arrow.visible=aiming and not reloading and not player.is_dead



@rpc("reliable","authority","call_local")
func fire(tf:Transform3D, shot_id:int):
	shoot_arrow(tf, shot_id)
