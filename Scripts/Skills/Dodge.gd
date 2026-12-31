extends BaseSkill

@export var base_duration:float = 1.0	# seconds at level 1 (level 2 = x1.5, level 3 = x2)

@onready var player = $"../../.." as Player
@onready var world = get_node("/root/World")
@onready var activate = $Activate
@onready var deactivate = $Deactivate

var active:bool = false
var end_ms:int = 0	# host only: when Dodge runs out, host clock
@export var tint:Color = Color(0.3, 0.7, 1.0, 0.35)

var saved_layer:int = 0
var tint_material:StandardMaterial3D



func get_duration(level:int)->float:
	return base_duration * (1.0 + (level - 1) / 2.0)

# Owner side: ask the host to start Dodge.
func try_use(level:int)->void:
	if level <= 0 or active or player.is_dead or player.pause_mouse_movement or not world.my_skill_ready(skill_name):
		return
	request_dodge.rpc_id(1)

# Runs on the host's copy of this player.
@rpc("any_peer","call_local","reliable")
func request_dodge():
	if not multiplayer.is_server():
		return
	var owner_id:int = player.get_multiplayer_authority()
	if multiplayer.get_remote_sender_id() != owner_id:
		return
	var id:String = str(owner_id)
	var level:int = world.skill_level(id, skill_name)
	if level <= 0 or active or not world.skill_ready(id, skill_name) or player.is_dead or player.dancing:
		print("[DODGE] host refused player ", id, " level ", level)
		return
	end_ms = Time.get_ticks_msec() + int(get_duration(level) * 1000)
	world.start_cooldown(id, skill_name, cooldown)
	set_dodging.rpc(true)

# Host only: end Dodge on timeout or death.
func _process(_delta):
	if not multiplayer.is_server() or not active:
		return
	if Time.get_ticks_msec() >= end_ms or player.is_dead:
		set_dodging.rpc(false)

# Runs on every peer, accepted only from the host.
@rpc("any_peer","call_local","reliable")
func set_dodging(on:bool):
	if multiplayer.get_remote_sender_id() != 1:
		return
	active = on
	if on:
		saved_layer = player.collision_layer
		player.collision_layer = 0
	else:
		player.collision_layer = saved_layer
	if tint_material == null:
		tint_material = StandardMaterial3D.new()
		tint_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tint_material.albedo_color = tint
	player.get_node("Archer_packed/Armature/GeneralSkeleton/Akai").material_overlay = tint_material if on else null

	print("[DODGE] ", player.name, " active ", on)
	var sfx = activate if on else deactivate
	sfx.global_position = player.global_position
	sfx.play()
