extends Node
class_name AnimationDriver

@onready var player: Player = get_parent()
@onready var animation_tree = $"../AnimationTree"

var was_on_floor:bool=true
var prev_floor:bool=true
var was_respawned:bool=false
var stuck_since_ms:int=0
var stuck_reported:bool=false

func update(input_dir:Vector2,crouching:bool):

	animation_tree.set("parameters/Onground/conditions/walk",(!Input.is_action_pressed("Sprint") or crouching) and input_dir!=Vector2.ZERO and player.is_on_floor())
	animation_tree.set("parameters/Onground/conditions/crouch",crouching and player.is_on_floor())
	animation_tree.set("parameters/Onground/conditions/run",!crouching and Input.is_action_pressed("Sprint") and player.is_on_floor() and input_dir!=Vector2.ZERO)
	animation_tree.set("parameters/Onground/conditions/standing",!crouching and !Input.is_action_pressed("Sprint") and player.is_on_floor() and !player.crouch_raycast)
	animation_tree.set("parameters/Onground/conditions/outside",!player.is_on_floor() or !was_on_floor and player.is_on_floor() or (Input.is_action_just_pressed("Dance") and not crouching) or (Input.is_action_just_pressed("Aim") and not player.pause_mouse_movement and not player.crouch_raycast))
	animation_tree.set("parameters/conditions/dance", Input.is_action_just_pressed("Dance") and not crouching)
	animation_tree.set("parameters/conditions/death", Input.is_action_just_pressed("Die") or player.is_dead)

	if(was_respawned):
		animation_tree.set("parameters/conditions/respawn",false)
	was_respawned=animation_tree.get("parameters/conditions/respawn")
	was_on_floor=player.is_on_floor()

	# TEMP debug [ANIMSTUCK]: tree still in Jump/Land for >2 s while on the floor
	var node_name=animation_tree.get("parameters/playback").get_current_node()
	if player.is_on_floor() and (node_name=="Jump" or node_name=="Land"):
		if stuck_since_ms==0:
			stuck_since_ms=Time.get_ticks_msec()
		elif Time.get_ticks_msec()-stuck_since_ms>2000 and not stuck_reported:
			stuck_reported=true
			print("[ANIMSTUCK] peer ",multiplayer.get_unique_id()," player ",player.name," node ",node_name," floor ",player.is_on_floor()," jump_cond ",animation_tree.get("parameters/conditions/jump")," landed_cond ",animation_tree.get("parameters/conditions/landed")," vel ",player.velocity," dancing ",player.is_dancing()," dead ",player.is_dead," aiming ",player.bow.aiming," fps ",Engine.get_frames_per_second())
	else:
		stuck_since_ms=0
		stuck_reported=false

func update_synced():
	animation_tree.set("parameters/conditions/jump",not player.on_floor)
	animation_tree.set("parameters/conditions/landed",not prev_floor and player.on_floor)
	prev_floor=player.on_floor
	animation_tree.set("parameters/Onground/Crouch_walk/blend_position",player.input_dir)
	animation_tree.set("parameters/Onground/Stand_walk/blend_position",player.input_dir)
	animation_tree.set("parameters/Onground/Run/blend_position",player.input_dir)
	animation_tree.set("parameters/Onground/conditions/idle",player.input_dir==Vector2.ZERO and player.on_floor)
