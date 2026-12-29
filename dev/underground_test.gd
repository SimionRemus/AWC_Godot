# DEV ONLY, not shipped. Which Jolt queries can tell "this point is inside an obstacle"?
# Obstacle variants: primitive BoxShape3D, trimesh (concave, like the tree props), CSGBox3D (also a trimesh).
# Run: dev/agent_test.sh script res://dev/underground_test.gd
extends SceneTree

var f := 0

func add_box(x: float, kind: String):
	if kind == "csg":
		var csg := CSGBox3D.new()
		csg.size = Vector3(4, 4, 4)
		csg.use_collision = true
		csg.position = Vector3(x, 2, 0)
		root.add_child(csg)
		return
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	if kind == "box":
		var b := BoxShape3D.new()
		b.size = Vector3(4, 4, 4)
		cs.shape = b
	else:
		var m := BoxMesh.new()
		m.size = Vector3(4, 4, 4)
		cs.shape = m.create_trimesh_shape()
	body.add_child(cs)
	body.position = Vector3(x, 2, 0)	# occupies y 0..4, x-2..x+2
	root.add_child(body)

func _initialize():
	add_box(0, "box")
	add_box(100, "trimesh")
	add_box(200, "csg")

func ray(space, a: Vector3, b: Vector3, inside: bool, back: bool) -> String:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.hit_from_inside = inside
	q.hit_back_faces = back
	var h = space.intersect_ray(q)
	return "none" if h.is_empty() else "hit %s" % [h.position]

func _process(_d):
	f += 1
	if f < 5:
		return false
	var space = root.world_3d.direct_space_state
	for x in [0.0, 100.0, 200.0]:
		var c := Vector3(x, 2, 0)	# centre of the obstacle
		print("--- obstacle at x=", x)
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = c
		pq.collision_mask = 1
		print("intersect_point(centre): ", space.intersect_point(pq).size(), " results")
		print("ray from centre, hit_from_inside=true : ", ray(space, c, c + Vector3(10, 0, 0), true, false))
		print("ray from centre, hit_back_faces=true  : ", ray(space, c, c + Vector3(10, 0, 0), false, true))
		print("ray from outside into it (front face) : ", ray(space, c + Vector3(-10, 0, 0), c, false, false))
	quit()
	return false
