extends BaseSkill

 
signal disguise_triggered
var active:bool=false

@export var skill_level=3 as int

@onready var player = $"../../.." as Player
@onready var skill_tree = $"../.." 

@onready var activate = $Activate
@onready var deactivate = $Deactivate


func _ready():
	SignalRouter.player_disguise_finished.connect(call_rpc_skill_ended)


func call_rpc_skill_ended():
	if not is_multiplayer_authority() or not active:
		return
	rpc("skill_ended",multiplayer.get_unique_id())


@rpc("any_peer","call_local")
func use_skill(id)->void:
	active=true
	activate.play()
	player.movement.walkSpeed=player.movement.default_walkSpeed*((skill_level-1)/2.0)
	player.movement.runSpeed=player.movement.default_runSpeed*((skill_level-1)/2.0)
	player.movement.crouchSpeed=player.movement.default_crouchSpeed*((skill_level-1)/2.0)
	player.get_node("Archer_packed").visible=false
	player.get_node("Decoy").visible=true
	disguise_triggered.emit()

@rpc("any_peer","call_local")
func skill_ended(id)->void:
	active=false
	deactivate.play()
	player.movement.walkSpeed=player.movement.default_walkSpeed
	player.movement.runSpeed=player.movement.default_runSpeed
	player.movement.crouchSpeed=player.movement.default_crouchSpeed
	player.get_node("Archer_packed").visible=true
	player.get_node("Decoy").visible=false
	
