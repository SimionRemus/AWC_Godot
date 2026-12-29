extends BaseSkill

@export var base_duration:float = 3.0	# seconds at level 1 (level 2 = x1.5, level 3 = x2)

@onready var player = $"../../.." as Player
@onready var world = get_node("/root/World")
@onready var disguise = $"../Disguise"
@onready var activate = $Activate
@onready var deactivate = $Deactivate

var active:bool = false
var end_ms:int = 0	# host only: when Hide runs out, host clock

func get_duration(level:int)->float:
	return base_duration * (1.0 + (level - 1) / 2.0)

# Owner side: ask the host to start Hide.
func try_use(level:int)->void:
	if level <= 0 or active or player.is_dead or player.bow.aiming or player.pause_mouse_movement or not world.my_skill_ready(skill_name):
		return
	SignalRouter.player_disguise_finished.emit()
	request_hide.rpc_id(1)

# Runs on the host's copy of this player.
@rpc("any_peer","call_local","reliable")
func request_hide():
	if not multiplayer.is_server():
		return
	var owner_id:int = player.get_multiplayer_authority()
	if multiplayer.get_remote_sender_id() != owner_id:
		return
	var id:String = str(owner_id)
	var level:int = world.skill_level(id, skill_name)
	if level <= 0 or active or not world.skill_ready(id, skill_name) or player.is_dead or player.bow.aiming or player.dancing:
		print("[HIDE] host refused player ", id, " level ", level, " ready ", world.skill_ready(id, skill_name))
		return
	end_ms = Time.get_ticks_msec() + int(get_duration(level) * 1000)
	world.start_cooldown(id, skill_name, cooldown)
	set_hidden.rpc(true)

# Host only: end Hide when the time is up or something breaks it.
func _process(_delta):
	if not multiplayer.is_server() or not active:
		return
	if Time.get_ticks_msec() >= end_ms or player.is_dead or player.bow.aiming or player.dancing or disguise.active:
		set_hidden.rpc(false)

# Runs on every peer, accepted only from the host.
@rpc("any_peer","call_local","reliable")
func set_hidden(on:bool):
	if multiplayer.get_remote_sender_id() != 1:
		return
	active = on
	if not is_multiplayer_authority():
		player.get_node("Archer_packed").visible = not on and not disguise.active
		player.get_node("Name").visible = not on
	var sfx = activate if on else deactivate
	sfx.global_position = player.global_position
	sfx.play()
