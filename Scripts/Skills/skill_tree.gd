extends Control
class_name SkillTree

@onready var disguise = $Skill_container/Disguise
@onready var player = $".."
#Skill buttons:
@onready var disguise_button = $UI_skill_tree/MarginContainer/SkillTree/Deception/GridContainer/Disguise


# Called when the node enters the scene tree for the first time.
func _ready():
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta):
	if not is_multiplayer_authority():
		return
	if Input.is_action_just_pressed("Trigger_Skill_1") and not player.is_dancing():
		if disguise.active:
			disguise.call_rpc_skill_ended()
		elif disguise_button.level>0:
			disguise.skill_level=disguise_button.level
			disguise.rpc("use_skill",multiplayer.get_unique_id())
