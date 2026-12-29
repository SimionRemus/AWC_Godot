extends BaseSkill

# Same pattern as Hide: the owner asks (try_use / request_end), the host checks and starts the cooldown,
# the host tells every peer (set_disguised). The host also ends it on death, aim, dance or Hide.
signal disguise_triggered	# kept for Player.connect_skill_signals (currently never called)
var active:bool=false

@onready var player = $"../../.." as Player
@onready var world = get_node("/root/World")
@onready var hide_skill = $"../Hide"

@onready var activate = $Activate
@onready var deactivate = $Deactivate


func _ready():
	# emitted by the owner on aim, dance, respawn, Hide and Blink
	SignalRouter.player_disguise_finished.connect(request_end)

# fraction of the normal speeds while disguised: level 1/2/3 = 0%/50%/100%
func get_speed_factor(level:int)->float:
	return (level - 1) / 2.0

# Owner side: the slot key toggles Disguise.
func try_use(level:int)->void:
	if active:
		request_end()
		return
	if level <= 0 or player.is_dead or player.bow.aiming or player.pause_mouse_movement or not world.my_skill_ready(skill_name):
		return
	request_disguise.rpc_id(1)

# Owner side: ask the host to end Disguise.
func request_end()->void:
	if not is_multiplayer_authority() or not active:
		return
	request_disguise_end.rpc_id(1)

# Runs on the host's copy of this player.
@rpc("any_peer","call_local","reliable")
func request_disguise():
	if not multiplayer.is_server():
		return
	var owner_id:int = player.get_multiplayer_authority()
	if multiplayer.get_remote_sender_id() != owner_id:
		return
	var id:String = str(owner_id)
	var level:int = world.skill_level(id, skill_name)
	if level <= 0 or active or not world.skill_ready(id, skill_name) or player.is_dead or player.bow.aiming or player.dancing:
		print("[DISGUISE] host refused player ", id, " level ", level, " ready ", world.skill_ready(id, skill_name))
		return
	world.start_cooldown(id, skill_name, cooldown)
	set_disguised.rpc(true, level)

# Runs on the host's copy of this player.
@rpc("any_peer","call_local","reliable")
func request_disguise_end():
	if not multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != player.get_multiplayer_authority():
		return
	if active:
		set_disguised.rpc(false, 0)

# Host only: end Disguise when something breaks it. Hide is not checked here: Hide.try_use already asks for
# the end (player_disguise_finished), and Hide ends itself when Disguise starts (Hide._process). Checking each
# other's `active` in both scripts could end both in the same frame.
func _process(_delta):
	if not multiplayer.is_server() or not active:
		return
	if player.is_dead or player.bow.aiming or player.dancing:
		set_disguised.rpc(false, 0)

# Runs on every peer, accepted only from the host.
@rpc("any_peer","call_local","reliable")
func set_disguised(on:bool, level:int):
	if multiplayer.get_remote_sender_id() != 1:
		return
	active = on
	var factor:float = get_speed_factor(level) if on else 1.0
	player.movement.walkSpeed = player.movement.default_walkSpeed * factor
	player.movement.runSpeed = player.movement.default_runSpeed * factor
	player.movement.crouchSpeed = player.movement.default_crouchSpeed * factor
	# others must not see a hidden archer reappear when Disguise ends
	player.get_node("Archer_packed").visible = not on and not (hide_skill.active and not is_multiplayer_authority())
	player.get_node("Decoy").visible = on
	if on:
		activate.play()
		disguise_triggered.emit()
	else:
		deactivate.play()
