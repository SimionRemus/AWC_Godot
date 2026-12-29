# DEV ONLY, not shipped. Repro for "jumped next to the passable wall2, blinked straight up, ended inside the wall".
# Debug stage: wall2 x -0.68..13.30, y 2.15..15.67, z -23.86..-22.19 (layer 253 = solid, not ground).
# Run: dev/agent_test.sh script res://dev/blink_wall_test.gd nosteam
extends SceneTree

var f := 0
var me
var blink
var cases := []
var ci := -1
var t := 0
var log_until := 0

func _initialize():
	root.add_child(load("res://Scenes/World.tscn").instantiate())
	# [label, start feet position, yaw deg, pitch deg, level]
	for lvl in [1, 2, 3]:
		for dz in [0.3, 0.5, 1.0]:
			cases.append(["front side, %.1f m from face, lvl %d" % [dz, lvl], Vector3(6, 2.6, -22.19 + dz), 0.0, 90.0, lvl])
		cases.append(["front side, 0.3 m, pitch 80 toward wall, lvl %d" % lvl, Vector3(6, 2.6, -21.89), 0.0, 80.0, lvl])
		cases.append(["front side, 0.3 m, pitch 80 away, lvl %d" % lvl, Vector3(6, 2.6, -21.89), 180.0, 80.0, lvl])

func inside_wall(p: Vector3) -> bool:
	return p.x > -0.68 and p.x < 13.30 and p.z > -23.86 and p.z < -22.19 and p.y > 2.15 - 1.8 and p.y < 15.67

func _process(_d):
	f += 1
	if f == 5:
		root.get_node("NetworkManager").host_local()
	var w = root.get_node_or_null("World")
	if w:
		me = w.get_node_or_null("1")
	if me == null or f < 200:
		return false
	blink = me.skill_tree.get_node("Skill_container/Blink")
	var now := Time.get_ticks_msec()
	if ci == -1 or now > log_until:
		if ci >= 0:
			var p: Vector3 = me.global_position
			print("[wall]   end %s inside_wall=%s on_floor=%s" % [p.snapped(Vector3(0.01, 0.01, 0.01)), inside_wall(p), me.is_on_floor()])
		ci += 1
		if ci >= cases.size():
			print("[wall] done")
			quit()
			return false
		var c = cases[ci]
		me.global_position = c[1]
		me.velocity = Vector3(0, 6, 0)	# jump
		me.rotation = Vector3(0, deg_to_rad(c[2]), 0)
		me.get_node("Head").rotation = Vector3(deg_to_rad(c[3]), 0, 0)
		w.my_cooldowns.clear()
		t = now
		log_until = now + 3500
		return false
	if t > 0 and now - t > 300:
		t = 0
		var c = cases[ci]
		var before: Vector3 = me.global_position
		var dest: Vector3 = blink.find_destination(c[4])
		blink.try_use(c[4])
		if dest != Vector3.INF and inside_wall(dest):
			var cen: Vector3 = blink.active_shape().global_position if blink.has_method("active_shape") else before + Vector3(0, 0.97, 0)
			var p: Vector3 = dest + (cen - before)
			var sp = me.get_world_3d().direct_space_state
			var h1 = sp.intersect_ray(PhysicsRayQueryParameters3D.create(cen, p, 1, [me.get_rid()]))
			var h2 = sp.intersect_ray(PhysicsRayQueryParameters3D.create(p, cen, 1, [me.get_rid()]))
			print("[wall]   debug centre %s p %s fwd %d back %d first fwd hit %s (%s) first back hit %s (%s)" % [cen, p, blink.count_hits(cen, p), blink.count_hits(p, cen),
				h1.get("position"), h1.get("collider"), h2.get("position"), h2.get("collider")])
		print("[wall] %s: from %s dest %s inside_wall(dest)=%s" % [c[0], before.snapped(Vector3(0.01, 0.01, 0.01)), dest.snapped(Vector3(0.01, 0.01, 0.01)) if dest != Vector3.INF else "refused", inside_wall(dest)])
	return false
