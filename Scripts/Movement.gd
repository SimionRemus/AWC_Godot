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
