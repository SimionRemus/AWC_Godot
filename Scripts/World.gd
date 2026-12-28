extends Node3D

@onready var animation_player = $AnimationPlayer
@onready var spawn_points = $SpawnPoints
@export var use_full_stage:bool=false
@export var spawn_clear_distance:float = 2.0
@export var spawn_retry_delay:float=0.5


var spawn_point_array:Array[Node]


# Called when the node enters the scene tree for the first time.
func _ready():
	print("Session "+str(self)+" started.")
	randomize()
	if use_full_stage:
		$Stage.queue_free()
	else:
		$Stage2.queue_free()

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
	
@rpc("authority","call_local","reliable")
func arrow_hit(victim_name:String,shooter_name:String):
	var victim=get_node_or_null(victim_name)
	var shooter=get_node_or_null(shooter_name)
	if victim==null or shooter==null:
		return
	victim.is_dead=true
	shooter.score+=1

	
