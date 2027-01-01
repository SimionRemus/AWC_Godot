extends Node3D

@onready var animation_player = $AnimationPlayer
@export var use_full_stage:bool=false
@export var spawn_clear_distance:float = 2.0
@export var spawn_retry_delay:float=0.5

var scores:Dictionary = {}
@onready var scoreboard = $UI/CanvasLayer/GameplayUI/Scoreboard
@onready var message_label = $UI/CanvasLayer/GameplayUI/Message

@export var start_gold:int=50
var gold:Dictionary = {}
var streak:Dictionary = {}
var my_gold:int=1
@onready var gold_label = $UI/CanvasLayer/GameplayUI/Gold

var skills:Dictionary = {}
@export var slot_count:int = 4
var slots:Dictionary = {}	# host only: player id -> Array of skill names, "" = empty slot
var my_slots:Array = []	# this peer's own slots, pushed by the host
@onready var slot_bar = $UI/CanvasLayer/GameplayUI/SlotBar
var my_levels:Dictionary = {}	# owner copy: skill name -> level, filled by set_skill_level


var cooldowns:Dictionary = {}	# host only: player id -> {skill name: ready time in ms, host clock}
var my_cooldowns:Dictionary = {}	# this peer's own: skill name -> ready time in ms, local clock
var my_cooldown_len:Dictionary = {}	# this peer's own: skill name -> full cooldown length in ms (for the slot shade)

var pending_ignores:Dictionary = {}	# "shooter/Arrow_id" -> victim names, filled by verdicts, consumed by apply_ignores


var spawn_point_array:Array[Node]

# Called when the node enters the scene tree for the first time.
func _ready():
	print("Session "+str(self)+" started.")
	randomize()
	var stage:Node3D
	if use_full_stage:
		stage=$Stage2
		$Stage.queue_free()
	else:
		stage=$Stage
		$Stage2.queue_free()
	stage.visible=true
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	my_gold = start_gold
	
	my_slots.resize(slot_count)
	my_slots.fill("")
	
	spawn_point_array=stage.get_node("SpawnPoints").get_children()
	NetworkManager.instance_player.connect(instance_player)
	animation_player.play("MainScreenAnimation")

func instance_player(player_node:Node3D):
	var tf:Transform3D=await get_free_spawn_transform()
	#print("[spawn:instance_player] peer ",multiplayer.get_unique_id()," player ",player_node.name," at ",tf.origin)
	call_deferred("add_child",player_node)
	player_node.position=tf.origin
	player_node.rotation=tf.basis.get_euler()

func get_free_spawn_points() -> Array:
	var free:Array=[]
	for sp in spawn_point_array:
		var taken:bool=false
		for p in get_tree().get_nodes_in_group("Players"):
			if p.global_position.distance_to(sp.global_position) < spawn_clear_distance:
				taken=true
				break
		if not taken:
			free.append(sp)
	return free

func get_free_spawn_transform() -> Transform3D:
	var free:Array=get_free_spawn_points()
	while free.is_empty():
		#print("spawn full, waiting")
		await get_tree().create_timer(spawn_retry_delay).timeout
		free=get_free_spawn_points()
	return free[randi() % free.size()].global_transform
	
func _on_peer_connected(id:int):
	if multiplayer.is_server():
		set_scores.rpc_id(id, scores)
		
func _on_peer_disconnected(id:int):
	if multiplayer.is_server():
		scores.erase(str(id))
		set_scores.rpc(scores)

func _process(_delta):
	var rows:Array = []
	for p in get_tree().get_nodes_in_group("Players"):
		rows.append([p.name, scores.get(str(p.name), 0)])
	rows.sort_custom(func(a, b): return a[1] > b[1])
	var text:String = "Scoreboard: \n"
	for r in rows:
		text += "Player %s  %d\n" % [r[0], r[1]]
	scoreboard.text = text
	gold_label.text = "Gold: %d" % my_gold
	update_slot_cooldowns()



func push_gold(player_name:String):
	set_my_gold.rpc_id(player_name.to_int(), gold.get(player_name, start_gold))

func find_skill_button(id:String, skill_name:String):
	var player = get_node_or_null(id)
	if player == null:
		return null
	var button = player.skill_tree.find_child(skill_name, true, false)
	if not (button is SkillNode) or button.skill_name == "":
		return null
	return button

func get_slots(id:String)->Array:
	if not slots.has(id):
		var arr:Array = []
		arr.resize(slot_count)
		arr.fill("")
		slots[id] = arr
	return slots[id]

func skill_level(id:String, skill_name:String)->int:
	return skills.get(id, {}).get(skill_name, 0)

func skill_ready(id:String, skill_name:String)->bool:
	return Time.get_ticks_msec() >= cooldowns.get(id, {}).get(skill_name, 0)

func start_cooldown(id:String, skill_name:String, seconds:float):
	cooldowns.get_or_add(id, {})[skill_name] = Time.get_ticks_msec() + int(seconds * 1000)
	set_cooldown.rpc_id(id.to_int(), skill_name, seconds)

func my_skill_ready(skill_name:String)->bool:
	return Time.get_ticks_msec() >= my_cooldowns.get(skill_name, 0)

func start_my_cooldown(skill_name:String, seconds:float):
	my_cooldowns[skill_name] = Time.get_ticks_msec() + int(seconds * 1000)
	my_cooldown_len[skill_name] = int(seconds * 1000)

func roll_reflexes(shooter_name:String, shot_id:int):
	if not multiplayer.is_server():
		return
	for p in get_tree().get_nodes_in_group("Players"):
		if p.name == shooter_name:
			continue
		# rolled one after the other: Uncanny Reflexes first, Blur only if it failed
		for skill in ["UncannyReflexes", "Blur"]:
			var lvl:int = skill_level(p.name, skill)
			if p.get_node("Skill_tree/Skill_container/" + skill).roll(lvl):
				arrow_ignores.rpc(shooter_name, shot_id, p.name, skill)
				break

func apply_ignores(arrow):
	var key:String = str(arrow.get_parent().name) + "/" + str(arrow.name)
	for v in pending_ignores.get(key, []):
		arrow.ignore_player(v[0], v[1])
	pending_ignores.erase(key)


@rpc("authority","call_local","reliable")
func set_cooldown(skill_name:String, seconds:float):
	start_my_cooldown(skill_name, seconds)

@rpc("authority","call_local","reliable")
func set_my_gold(amount:int):
	my_gold = amount

@rpc("authority","call_local","reliable")
func show_message(text:String):
	message_label.text = text
	message_label.visible = true
	await get_tree().create_timer(2.0).timeout
	if message_label.text == text:	# a newer message replaces it, do not hide that one
		message_label.visible = false


@rpc("authority","call_local","reliable")
func arrow_hit(victim_name:String,shooter_name:String):
	var victim=get_node_or_null(victim_name)
	var shooter=get_node_or_null(shooter_name)
	if victim==null or shooter==null:
		return
	victim.is_dead=true
	if multiplayer.is_server():
		scores[shooter_name] = scores.get(shooter_name, 0) + 1
		set_scores.rpc(scores)
		streak[shooter_name] = streak.get(shooter_name, 0) + 1
		var reward:int = 2 if streak[shooter_name] >= 4 else 1
		gold[shooter_name] = gold.get(shooter_name, start_gold) + reward
		streak[victim_name] = 0
		push_gold(shooter_name)

@rpc("authority","call_local","reliable")
func set_scores(new_scores:Dictionary):
	scores = new_scores
	
@rpc("any_peer","call_local","reliable")
func report_suicide():
	if not multiplayer.is_server():
		return
	var id:String = str(multiplayer.get_remote_sender_id())
	scores[id] = scores.get(id, 0) - 1
	set_scores.rpc(scores)
	gold[id] = max(gold.get(id, start_gold) - 1, 0)
	streak[id] = 0
	push_gold(id)

@rpc("any_peer","call_local","reliable")
func request_buy(skill_name:String):
	if not multiplayer.is_server():
		return
	var id:String = str(multiplayer.get_remote_sender_id())
	var player = get_node_or_null(id)
	var button = find_skill_button(id, skill_name)
	if button == null:
		return
	var levels:Dictionary = skills.get_or_add(id, {})
	var level:int = levels.get(skill_name, 0)
	if level >= button.max_level:
		show_message.rpc_id(id.to_int(), "Already at max level")
		return
	var is_child:bool = button.get_parent() is SkillNode
	if is_child and levels.get(button.get_parent().skill_name, 0) < button.get_parent().max_level:
		show_message.rpc_id(id.to_int(), "Max the parent skill first")
		return
	var cost:int = level + (2 if is_child else 1)
	var g:int = gold.get(id, start_gold)
	if g < cost:
		show_message.rpc_id(id.to_int(), "Not enough gold (need %d)" % cost)
		return
	var slot_index:int = -1
	if button.is_active and level == 0:
		slot_index = get_slots(id).find("")
		if slot_index == -1:
			show_message.rpc_id(id.to_int(), "No free skill slot")
			return

	gold[id] = g - cost
	levels[skill_name] = level + 1
	print("[BUY] host: player ",id," bought ",skill_name," level ",level+1," for ",cost," gold, t=",Time.get_ticks_msec()," ms") # TEMP debug
	push_gold(id)
	set_skill_level.rpc_id(id.to_int(), skill_name, level + 1)
	if skill_name == "DrawStrength":
		set_draw_level.rpc(id, level + 1)
	if slot_index != -1:
		get_slots(id)[slot_index] = skill_name
		set_slot.rpc_id(id.to_int(), slot_index, skill_name)

@rpc("any_peer","call_local","reliable")
func request_refund(skill_name:String):
	if not multiplayer.is_server():
		return
	var id:String = str(multiplayer.get_remote_sender_id())
	var button = find_skill_button(id, skill_name)
	if button == null:
		return
	var levels:Dictionary = skills.get_or_add(id, {})
	var level:int = levels.get(skill_name, 0)
	if level == 0:
		show_message.rpc_id(id.to_int(), "Nothing to sell (level 0)")
		return
	for child in button.get_children():
		if child is SkillNode and levels.get(child.skill_name, 0) > 0:
			show_message.rpc_id(id.to_int(), "Sell the child skill first")
			return

	var is_child:bool = button.get_parent() is SkillNode
	var refund:int = level - 1 + (2 if is_child else 1)
	gold[id] = gold.get(id, start_gold) + refund
	levels[skill_name] = level - 1
	push_gold(id)
	set_skill_level.rpc_id(id.to_int(), skill_name, level - 1)
	if skill_name == "DrawStrength":
		set_draw_level.rpc(id, level - 1)
	if button.is_active and level == 1:
		var slot_index:int = get_slots(id).find(skill_name)
		if slot_index != -1:
			get_slots(id)[slot_index] = ""
			set_slot.rpc_id(id.to_int(), slot_index, "")

@rpc("authority","call_local","reliable")
func set_skill_level(skill_name:String, level:int):
	my_levels[skill_name] = level
	var me = get_node_or_null(str(multiplayer.get_unique_id()))
	if me == null:
		return
	var button = me.skill_tree.find_child(skill_name, true, false)
	if button is SkillNode:
		button.level = level

@rpc("authority","call_local","reliable")
func set_draw_level(player_name:String, level:int):
	var p = get_node_or_null(player_name)
	if p != null:
		p.draw_level = level
	print("[DRAWLVL] peer ",multiplayer.get_unique_id()," player ",player_name," level ",level) # TEMP debug

@rpc("any_peer","reliable")
func request_skill_state():
	if not multiplayer.is_server():
		return
	var joiner:int = multiplayer.get_remote_sender_id()
	for p in get_tree().get_nodes_in_group("Players"):
		var n:String = p.name
		set_draw_level.rpc_id(joiner, n, skill_level(n, "DrawStrength"))
		var skill_vessel = p.get_node("Skill_tree/Skill_container")
		if skill_vessel.get_node("Hide").active:
			skill_vessel.get_node("Hide").set_hidden.rpc_id(joiner, true)
		if skill_vessel.get_node("Disguise").active:
			skill_vessel.get_node("Disguise").set_disguised.rpc_id(joiner, true, skill_level(n, "Disguise"))
		if skill_vessel.get_node("Dodge").active:
			skill_vessel.get_node("Dodge").set_dodging.rpc_id(joiner, true)

@rpc("authority","call_local","reliable")
func set_slot(index:int, skill_name:String):
	my_slots[index] = skill_name
	print("[SLOT] peer ",multiplayer.get_unique_id()," slot ",index," = '",skill_name,"'") # TEMP debug
	update_slot_icon(index)

func update_slot_icon(index:int):
	var icon:Texture2D = null
	var me = get_node_or_null(str(multiplayer.get_unique_id()))
	if me != null and my_slots[index] != "":
		var button = me.skill_tree.find_child(my_slots[index], true, false)
		if button is SkillNode:
			icon = button.texture_normal
	slot_bar.get_child(index).get_node("Icon").texture = icon

func update_slot_cooldowns():
	var now:int = Time.get_ticks_msec()
	for i in my_slots.size():
		var slot = slot_bar.get_child(i)
		var left:int = my_cooldowns.get(my_slots[i], 0) - now
		var total:int = my_cooldown_len.get(my_slots[i], 0)
		if my_slots[i] == "" or left <= 0 or total <= 0:
			slot.get_node("Shade").visible = false
			slot.get_node("Time").text = ""
		else:
			slot.get_node("Shade").visible = true
			slot.get_node("Shade").value = float(left) / total
			slot.get_node("Time").text = str(ceili(left / 1000.0))

@rpc("authority","call_local","reliable")
func arrow_ignores(shooter_name:String, shot_id:int, victim_name:String, skill:String):
	var key:String = shooter_name + "/Arrow_" + str(shot_id)
	pending_ignores.get_or_add(key, []).append([victim_name, skill])
	var arrow = get_node_or_null(key)
	if arrow != null:
		apply_ignores(arrow)
