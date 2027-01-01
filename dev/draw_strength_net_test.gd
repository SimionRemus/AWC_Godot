# DEV ONLY, not shipped. Two-process test of Draw Strength (debug stage). Host first, client about 3 s later:
#   dev/agent_test.sh script res://dev/draw_strength_net_test.gd -- nosteam host
#   dev/agent_test.sh script res://dev/draw_strength_net_test.gd -- nosteam client
# Client: fires one arrow straight up at Draw Strength level 0, 1, 2, 3 (buying between shots) and reads arrow_speed on its own arrow copy.
# Host: reads arrow_speed on ITS copy of each client arrow. Expected on both: base_speed * (1, 1.5, 2, 2.5).
extends SceneTree

var role := ""
var f := 0
var t0 := 0
var w
var me
var stage := 0
var step_t := 0
var shots := 0
var mine := []		# client copies
var seen := []		# host copies
var last_seen = null
var done_t := 0
var results := []
var want := []

func _initialize():
	role = "host" if "host" in OS.get_cmdline_user_args() else "client"
	root.add_child(load("res://Scenes/World.tscn").instantiate())

func say(m: String):
	print("[draw:%s] %s" % [role, m])

func check(name: String, ok: bool, detail: String):
	var line := "[CHECK] %s: %s %s" % [name, detail, "ok" if ok else "BAD"]
	results.append(line)
	say(line)

func now() -> int:
	return Time.get_ticks_msec()

func finish():
	say("---- summary ----")
	for r in results:
		say(r)
	quit()

func same(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for k in a.size():
		if abs(a[k] - b[k]) > 0.01:
			return false
	return true

func _process(_d):
	f += 1
	var nm = root.get_node("NetworkManager")
	if f == 5:
		if role == "host":
			nm.host_local()
		else:
			nm.join_local("127.0.0.1")
		t0 = now()
	w = root.get_node_or_null("World")
	if w == null:
		return false
	if role == "host":
		if now() - t0 > 60000 and t0 > 0:
			say("timeout quit")
			finish()
		for p in get_nodes_in_group("Players"):
			if p.name == "1":
				continue
			var a = p.bow.last_arrow
			if a != null and is_instance_valid(a) and a != last_seen:
				last_seen = a
				seen.append(a.arrow_speed)
				say("host copy of %s speed %.2f" % [a.name, a.arrow_speed])
		if seen.size() >= 4:
			if done_t == 0:
				done_t = now()
				var base: float = get_nodes_in_group("Players")[0].bow.base_speed
				check("host copies", same(seen, [base, base * 1.5, base * 2.0, base * 2.5]), str(seen))
			elif now() - done_t > 5000:	# stay up so the client can finish its refund step
				finish()
		return false
	me = w.get_node_or_null(str(root.multiplayer.get_unique_id()))
	if me == null or not me.is_physics_processing() or f < 200 or not me.on_floor:
		return false
	var e := now() - step_t
	match stage:
		0:
			# fire, then read our own copy after a moment
			me.bow.shot_counter += 1
			me.bow.rpc("fire", Transform3D(Basis.IDENTITY, me.global_position + Vector3.UP * 3.0), me.bow.shot_counter)
			stage = 1
			step_t = now()
		1:
			if e > 500:
				mine.append(me.bow.last_arrow.arrow_speed)
				shots += 1
				if shots >= 4:
					var base: float = me.bow.base_speed
					check("client copies", same(mine, [base, base * 1.5, base * 2.0, base * 2.5]), str(mine))
					check("draw_level on client", me.draw_level == 3, str(me.draw_level))
					for k in 3:
						w.request_refund.rpc_id(1, "DrawStrength")
					stage = 2
				else:
					w.request_buy.rpc_id(1, "DrawStrength")
					stage = 3
				step_t = now()
		3:
			if e > 500:
				stage = 0
		2:
			if e > 800:
				check("refunded", me.draw_level == 0, str(me.draw_level))
				finish()
	return false
