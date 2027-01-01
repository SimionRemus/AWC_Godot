# DEV ONLY, not shipped. Single process: host fires many arrows in random directions at a given draw_level
# (default 3 = 25 m/s) and the log is searched for script errors (arrow.gd null collider). Args: nosteam [level N] [seed N]
#   dev/agent_test.sh script res://dev/fast_arrow_test.gd -- nosteam level 3
extends SceneTree

var f := 0
var shots := 0
var level := 3
var t_next := 0
var p
var rng := RandomNumberGenerator.new()

func _initialize():
	var a = OS.get_cmdline_user_args()
	var i = a.find("level")
	if i >= 0:
		level = int(a[i + 1])
	rng.seed = 7
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func _process(_d):
	f += 1
	if f == 5:
		root.get_node("NetworkManager").host_local()
	var w = root.get_node_or_null("World")
	if w == null:
		return false
	p = w.get_node_or_null("1")
	if p == null or not p.is_physics_processing() or f < 200 or not p.on_floor:
		return false
	var now = Time.get_ticks_msec()
	if now < t_next:
		return false
	if shots >= 60:
		if now > t_next + 4000:
			var arrows = root.find_children("Arrow_*", "RigidBody3D", true, false)
			var stuck = 0
			var moving = 0
			for a in arrows:
				if a.freeze:
					stuck += 1
				else:
					moving += 1
			print("[fast] done, shots ", shots, " arrows ", arrows.size(), " stuck ", stuck, " still flying ", moving)
			quit()
		return false
	if shots == 0:
		p.draw_level = level
	shots += 1
	var dir = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 0.6), rng.randf_range(-1, 1)).normalized()
	var y = dir
	var x = y.cross(Vector3.UP if abs(y.y) < 0.99 else Vector3.RIGHT).normalized()
	var z = x.cross(y).normalized()
	p.bow.shot_counter += 1
	p.bow.rpc("fire", Transform3D(Basis(x, y, z), p.global_position + Vector3.UP * 1.6 + dir * 0.5), p.bow.shot_counter)
	t_next = now + 250
	return false
