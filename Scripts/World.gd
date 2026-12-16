extends Node3D

@onready var animation_player = $AnimationPlayer
@onready var spawn_points = $SpawnPoints
@export var use_full_stage:bool=false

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
	call_deferred("add_child",player_node)
	var tf:Transform3D=get_free_spawn_transform()
	player_node.position=tf.origin
	player_node.rotation=tf.basis.get_euler()

	#var spawnpoint=spawn_point_array[randi() % spawn_point_array.size()]
	#player_node.position=spawnpoint.position
	#player_node.rotation=spawnpoint.rotation
#	print_debug(player_node.name)

#func get_random_spawn_transform() -> Transform3D:
	#return get_free_spawn_transform()

func get_free_spawn_transform() -> Transform3D:
	var free:Array=[]
	for sp in spawn_point_array:
		var taken:bool=false
		for p in get_tree().get_nodes_in_group("Players"):
			if p.global_position.distance_to(sp.global_position) < 2.0:
				taken=true
				break
		if not taken:
			free.append(sp)
	if free.is_empty():
		free=spawn_point_array
	return free[randi() % free.size()].transform
