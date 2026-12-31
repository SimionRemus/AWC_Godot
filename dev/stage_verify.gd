extends SceneTree
# DEV ONLY. Renders top-down and eye-level shots of Stage_1 and measures walkability.
func _shot(cam: Camera3D, path: String) -> void:
	cam.current = true
	await process_frame
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(path)

func _initialize() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.7, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.8, 0.8)
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	world.add_child(sun)
	var st: Node3D = load("res://Scenes/Stage_1.tscn").instantiate()
	world.add_child(st)
	for i in 240:
		await physics_frame
	# ---- stats
	var trees := st.get_node("Trees")
	var ground_top := 5.0
	# bodies created by scatter: find StaticBody3D under Trees output
	var bodies := trees.find_children("*", "StaticBody3D", true, false)
	print("[STAT] tree StaticBody3D count ", bodies.size())
	# ---- walkability by shape queries
	var space := world.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.92
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var blocked := 0
	var n := 4000
	var low_canopy := 0
	for i in n:
		var x := rng.randf_range(-95, 95)
		var z := rng.randf_range(-95, 95)
		q.transform = Transform3D(Basis(), Vector3(x, ground_top + 0.96 + 0.05, z))
		if space.intersect_shape(q, 1).size() > 0:
			blocked += 1
		# a jumping head: capsule centred 1.84 m higher
		q.transform = Transform3D(Basis(), Vector3(x, ground_top + 0.96 + 0.05 + 1.84, z))
		if space.intersect_shape(q, 1).size() > 0:
			low_canopy += 1
	print("[STAT] standing capsule blocked %.1f%%  jump-apex capsule blocked %.1f%% (n=%d)" % [100.0 * blocked / n, 100.0 * low_canopy / n, n])
	# crouched/standing under canopy check at height 2.2..4.2 m: any hit means a branch in head range
	var head_hit := 0
	for i in n:
		var x := rng.randf_range(-95, 95)
		var z := rng.randf_range(-95, 95)
		q.transform = Transform3D(Basis(), Vector3(x, ground_top + 0.96 + 0.05 + 1.0, z))
		if space.intersect_shape(q, 1).size() > 0:
			head_hit += 1
	print("[STAT] capsule raised 1.0 m blocked %.1f%%" % (100.0 * head_hit / n))
	# spawn points owned by the map scene (Stage at the origin here, so global == stage local)
	for sp in st.get_node("SpawnPoints").get_children():
		var p: Vector3 = sp.global_position
		q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
		var hit := space.intersect_shape(q, 4).size()
		var rq := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -30, 0))
		rq.collision_mask = 1
		var r := space.intersect_ray(rq)
		var fwd: Vector3 = -sp.global_transform.basis.z
		var to_centre := Vector3(-p.x, 0, -p.z).normalized()
		print("[SPAWN] ", sp.name, " pos ", p, " overlap=", hit, " lands_on=", r.get("collider", null), " drop=%.1f m" % (p.y - r.get("position", Vector3.ZERO).y), " facing_centre_dot=%.2f" % fwd.dot(to_centre))
	# ---- shots
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 215
	cam.far = 600
	cam.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-90)), Vector3(0, 300, 0))
	await _shot(cam, "/tmp/stage_top.png")
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 80
	cam.far = 400
	cam.transform = Transform3D(Basis.looking_at(Vector3(0.3, 0, -1)), Vector3(0, 5 + 1.8, 40))
	await _shot(cam, "/tmp/stage_eye1.png")
	cam.transform = Transform3D(Basis.looking_at(Vector3(-1, 0, -0.4)), Vector3(60, 5 + 1.8, 30))
	await _shot(cam, "/tmp/stage_eye2.png")
	quit()
