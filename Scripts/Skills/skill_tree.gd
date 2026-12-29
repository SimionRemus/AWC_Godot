extends Control
class_name SkillTree

@onready var skill_disguise = $Skill_container/Disguise
@onready var skill_blink = $Skill_container/Blink
@onready var skill_hide = $Skill_container/Hide
@onready var player = $".."
#Skill buttons:
@onready var disguise_button = $UI_skill_tree/MarginContainer/SkillTree/Deception/GridContainer/Disguise
@onready var hide_button=$UI_skill_tree/MarginContainer/SkillTree/Deception/GridContainer/Hide
@onready var blink_button = $UI_skill_tree/MarginContainer/SkillTree/Mobility/GridContainer/Blink

# Called when the node enters the scene tree for the first time.
func _ready():
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta):
	if not is_multiplayer_authority():
		return
	var world = get_node("/root/World")
	for i in world.my_slots.size():
		if Input.is_action_just_pressed("Trigger_Skill_" + str(i + 1)):
			use_slot(i, world.my_slots[i])

func use_slot(index:int, skill_name:String):
	if skill_name == "" or player.is_dancing():
		return
	match skill_name:
		"Disguise":
			skill_disguise.try_use(disguise_button.level)
		"Blink":
			skill_blink.try_use(blink_button.level)
		"Hide":
			skill_hide.try_use(hide_button.level)
