extends Node
class_name AnimationDriver

@onready var player: Player = get_parent()
@onready var animation_tree = $"../AnimationTree"

var dance_until_ms:int=0
var stuck_since_ms:int=0
var stuck_reported:bool=false

func update(input_dir:Vector2,crouching:bool):
	if Input.is_action_just_pressed("Dance") and not crouching:
		dance_until_ms=Time.get_ticks_msec()+500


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
	animation_tree.set("parameters/conditions/landed",player.on_floor)
	animation_tree.set("parameters/Onground/Crouch_walk/blend_position",player.input_dir)
	animation_tree.set("parameters/Onground/Stand_walk/blend_position",player.input_dir)
	animation_tree.set("parameters/Onground/Run/blend_position",player.input_dir)
	animation_tree.set("parameters/Onground/conditions/idle",player.input_dir==Vector2.ZERO and player.on_floor)
	animation_tree.set("parameters/Onground/conditions/walk",(not player.sprinting or player.crouching) and player.input_dir!=Vector2.ZERO and player.on_floor)
	animation_tree.set("parameters/Onground/conditions/crouch",player.crouching and player.on_floor)
	animation_tree.set("parameters/Onground/conditions/run",not player.crouching and player.sprinting and player.on_floor and player.input_dir!=Vector2.ZERO)
	animation_tree.set("parameters/Onground/conditions/standing",not player.crouching and not player.sprinting and player.on_floor)
	
	var node_name=animation_tree.get("parameters/playback").get_current_node()
	var dance_wanted:bool
	if player.is_multiplayer_authority():
		dance_wanted=Time.get_ticks_msec()<dance_until_ms and node_name!="Dance"
	else:
		dance_wanted=player.dancing and node_name!="Dance"
	animation_tree.set("parameters/conditions/dance",dance_wanted)
	animation_tree.set("parameters/Onground/conditions/outside",not player.on_floor or dance_wanted or player.bow.aiming)
	animation_tree.set("parameters/conditions/death",player.is_dead)
	animation_tree.set("parameters/conditions/respawn",not player.is_dead and animation_tree.get("parameters/playback").get_current_node()=="Death")
