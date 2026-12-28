extends Node3D

@onready var animation_player = $AnimationPlayer
@onready var spawn_points = $SpawnPoints
@export var use_full_stage:bool=false
@export var spawn_clear_distance:float = 2.0
@export var spawn_retry_delay:float=0.5
var scores:Dictionary = {}
@onready var scoreboard = $UI/CanvasLayer/GameplayUI/Scoreboard

var spawn_point_array:Array[Node]


# Called when the node enters the scene tree for the first time.
func _ready():
	print("Session "+str(self)+" started.")
	randomize()
	if use_full_stage:
		$Stage.queue_free()
	else:
		$Stage2.queue_free()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

	spawn_point_array=spawn_points.get_children()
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
	var text:String = ""
	for r in rows:
		text += "Player %s  %d\n" % [r[0], r[1]]
	scoreboard.text = text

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
